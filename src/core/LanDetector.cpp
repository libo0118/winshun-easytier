#include "core/LanDetector.h"

#include <QDateTime>
#include <QElapsedTimer>
#include <QHash>
#include <QSet>

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>
#include <iphlpapi.h>
#include <netioapi.h>
#include <wlanapi.h>

#include <algorithm>
#include <cstring>
#include <mutex>
#include <vector>

namespace et {

namespace {

struct WsaInitGuard {
    WsaInitGuard()
    {
        WSADATA wsa{};
        ::WSAStartup(MAKEWORD(2, 2), &wsa);
    }
    ~WsaInitGuard()
    {
        ::WSACleanup();
    }
};

void ensureWinsockInitialized()
{
    static WsaInitGuard guard;
    Q_UNUSED(guard);
}

QString ipv4ToString(const IN_ADDR& addr)
{
    char buf[INET_ADDRSTRLEN]{};
    if (!::inet_ntop(AF_INET, const_cast<IN_ADDR*>(&addr), buf, sizeof(buf))) {
        return {};
    }
    return QString::fromLatin1(buf);
}

bool isUsableLocalIpv4(const IN_ADDR& addr)
{
    const quint32 ip = ::ntohl(addr.S_un.S_addr);
    const quint8 b0 = static_cast<quint8>((ip >> 24) & 0xFF);
    const quint8 b1 = static_cast<quint8>((ip >> 16) & 0xFF);
    if (ip == 0 || b0 == 127 || (b0 == 169 && b1 == 254)) {
        return false;
    }
    return true;
}

QString formatMacBytes(const BYTE* bytes, ULONG len)
{
    if (!bytes || len != 6) {
        return {};
    }
    bool allZero = true;
    bool allFF = true;
    for (ULONG i = 0; i < 6; ++i) {
        if (bytes[i] != 0x00) {
            allZero = false;
        }
        if (bytes[i] != 0xFF) {
            allFF = false;
        }
    }
    if (allZero || allFF) {
        return {};
    }
    return QStringLiteral("%1:%2:%3:%4:%5:%6")
        .arg(bytes[0], 2, 16, QLatin1Char('0'))
        .arg(bytes[1], 2, 16, QLatin1Char('0'))
        .arg(bytes[2], 2, 16, QLatin1Char('0'))
        .arg(bytes[3], 2, 16, QLatin1Char('0'))
        .arg(bytes[4], 2, 16, QLatin1Char('0'))
        .arg(bytes[5], 2, 16, QLatin1Char('0'))
        .toLower();
}

QHash<QString, QString> loadWifiSsidsByGuid()
{
    QHash<QString, QString> result;
    HMODULE wlanMod = ::LoadLibraryW(L"wlanapi.dll");
    if (!wlanMod) {
        return result;
    }
    using WlanOpenHandleFn = DWORD(WINAPI*)(DWORD, PVOID, PDWORD, PHANDLE);
    using WlanCloseHandleFn = DWORD(WINAPI*)(HANDLE, PVOID);
    using WlanEnumInterfacesFn = DWORD(WINAPI*)(HANDLE, PVOID, PWLAN_INTERFACE_INFO_LIST*);
    using WlanQueryInterfaceFn = DWORD(WINAPI*)(HANDLE, const GUID*, WLAN_INTF_OPCODE, PVOID, PDWORD, PVOID*, PWLAN_OPCODE_VALUE_TYPE);
    using WlanFreeMemoryFn = VOID(WINAPI*)(PVOID);

    const auto openFn = reinterpret_cast<WlanOpenHandleFn>(::GetProcAddress(wlanMod, "WlanOpenHandle"));
    const auto closeFn = reinterpret_cast<WlanCloseHandleFn>(::GetProcAddress(wlanMod, "WlanCloseHandle"));
    const auto enumFn = reinterpret_cast<WlanEnumInterfacesFn>(::GetProcAddress(wlanMod, "WlanEnumInterfaces"));
    const auto queryFn = reinterpret_cast<WlanQueryInterfaceFn>(::GetProcAddress(wlanMod, "WlanQueryInterface"));
    const auto freeFn = reinterpret_cast<WlanFreeMemoryFn>(::GetProcAddress(wlanMod, "WlanFreeMemory"));

    if (!openFn || !closeFn || !enumFn || !queryFn || !freeFn) {
        ::FreeLibrary(wlanMod);
        return result;
    }

    DWORD negotiated = 0;
    HANDLE client = nullptr;
    if (openFn(2, nullptr, &negotiated, &client) != ERROR_SUCCESS || !client) {
        ::FreeLibrary(wlanMod);
        return result;
    }

    PWLAN_INTERFACE_INFO_LIST ifList = nullptr;
    if (enumFn(client, nullptr, &ifList) == ERROR_SUCCESS && ifList) {
        for (DWORD i = 0; i < ifList->dwNumberOfItems; ++i) {
            const WLAN_INTERFACE_INFO& info = ifList->InterfaceInfo[i];
            if (info.isState != wlan_interface_state_connected) {
                continue;
            }
            DWORD dataSize = 0;
            PWLAN_CONNECTION_ATTRIBUTES connAttr = nullptr;
            WLAN_OPCODE_VALUE_TYPE opcodeType = wlan_opcode_value_type_invalid;
            if (queryFn(client, &info.InterfaceGuid, wlan_intf_opcode_current_connection,
                        nullptr, &dataSize, reinterpret_cast<PVOID*>(&connAttr), &opcodeType) == ERROR_SUCCESS
                && connAttr) {
                const DOT11_SSID& dotSsid = connAttr->wlanAssociationAttributes.dot11Ssid;
                if (dotSsid.uSSIDLength > 0 && dotSsid.uSSIDLength <= DOT11_SSID_MAX_LENGTH) {
                    const QString ssid = QString::fromUtf8(
                        reinterpret_cast<const char*>(dotSsid.ucSSID),
                        static_cast<int>(dotSsid.uSSIDLength));
                    const GUID& g = info.InterfaceGuid;
                    const QString guidStr = QStringLiteral("{%1-%2-%3-%4%5-%6%7%8%9%10%11}")
                        .arg(g.Data1, 8, 16, QLatin1Char('0'))
                        .arg(g.Data2, 4, 16, QLatin1Char('0'))
                        .arg(g.Data3, 4, 16, QLatin1Char('0'))
                        .arg(g.Data4[0], 2, 16, QLatin1Char('0'))
                        .arg(g.Data4[1], 2, 16, QLatin1Char('0'))
                        .arg(g.Data4[2], 2, 16, QLatin1Char('0'))
                        .arg(g.Data4[3], 2, 16, QLatin1Char('0'))
                        .arg(g.Data4[4], 2, 16, QLatin1Char('0'))
                        .arg(g.Data4[5], 2, 16, QLatin1Char('0'))
                        .arg(g.Data4[6], 2, 16, QLatin1Char('0'))
                        .arg(g.Data4[7], 2, 16, QLatin1Char('0'))
                        .toLower();
                    result.insert(guidStr, ssid);
                }
                freeFn(connAttr);
            }
        }
        freeFn(ifList);
    }

    closeFn(client, nullptr);
    ::FreeLibrary(wlanMod);
    return result;
}

QHash<QString, QString> loadArpTable()
{
    QHash<QString, QString> map;
    PMIB_IPNET_TABLE2 table = nullptr;
    if (::GetIpNetTable2(AF_INET, &table) != NO_ERROR || !table) {
        return map;
    }
    for (ULONG i = 0; i < table->NumEntries; ++i) {
        const MIB_IPNET_ROW2& row = table->Table[i];
        if (row.State == NlnsUnreachable || row.State == NlnsIncomplete) {
            continue;
        }
        const QString ip = ipv4ToString(row.Address.Ipv4.sin_addr);
        const QString mac = formatMacBytes(row.PhysicalAddress, row.PhysicalAddressLength);
        if (!ip.isEmpty() && !mac.isEmpty()) {
            map.insert(QStringLiteral("%1|%2").arg(row.InterfaceIndex).arg(ip), mac);
        }
    }
    ::FreeMibTable(table);
    return map;
}

QString resolveGatewayMac(quint32 ifIndex, const QString& localIp, const QString& gwIp, const QHash<QString, QString>& arpTable)
{
    const QString key = QStringLiteral("%1|%2").arg(ifIndex).arg(gwIp);
    const auto it = arpTable.constFind(key);
    if (it != arpTable.constEnd()) {
        return it.value();
    }
    IN_ADDR dstAddr{};
    IN_ADDR srcAddr{};
    if (::inet_pton(AF_INET, gwIp.toLatin1().constData(), &dstAddr) != 1) {
        return {};
    }
    if (::inet_pton(AF_INET, localIp.toLatin1().constData(), &srcAddr) != 1) {
        srcAddr.S_un.S_addr = 0;
    }
    BYTE macBuf[8]{};
    ULONG macLen = 6;
    if (::SendARP(dstAddr.S_un.S_addr, srcAddr.S_un.S_addr, macBuf, &macLen) == NO_ERROR) {
        return formatMacBytes(macBuf, macLen);
    }
    return {};
}

QList<PhysicalInterfaceInfo> enumeratePhysicalInterfaces()
{
    QList<PhysicalInterfaceInfo> out;
    ULONG bufLen = 32 * 1024;
    std::vector<BYTE> buffer(bufLen);
    ULONG rc = ::GetAdaptersAddresses(
        AF_INET,
        GAA_FLAG_INCLUDE_GATEWAYS | GAA_FLAG_SKIP_ANYCAST | GAA_FLAG_SKIP_MULTICAST | GAA_FLAG_SKIP_DNS_SERVER,
        nullptr,
        reinterpret_cast<PIP_ADAPTER_ADDRESSES>(buffer.data()),
        &bufLen);
    if (rc == ERROR_BUFFER_OVERFLOW) {
        buffer.resize(bufLen);
        rc = ::GetAdaptersAddresses(
            AF_INET,
            GAA_FLAG_INCLUDE_GATEWAYS | GAA_FLAG_SKIP_ANYCAST | GAA_FLAG_SKIP_MULTICAST | GAA_FLAG_SKIP_DNS_SERVER,
            nullptr,
            reinterpret_cast<PIP_ADAPTER_ADDRESSES>(buffer.data()),
            &bufLen);
    }
    if (rc != ERROR_SUCCESS) {
        return out;
    }

    const QHash<QString, QString> arpTable = loadArpTable();
    const QHash<QString, QString> wifiSsids = loadWifiSsidsByGuid();

    for (PIP_ADAPTER_ADDRESSES aa = reinterpret_cast<PIP_ADAPTER_ADDRESSES>(buffer.data()); aa; aa = aa->Next) {
        if (aa->OperStatus != IfOperStatusUp) {
            continue;
        }
        if (aa->IfType == IF_TYPE_SOFTWARE_LOOPBACK || aa->IfType == IF_TYPE_TUNNEL) {
            continue;
        }
        const QString friendly = aa->FriendlyName ? QString::fromWCharArray(aa->FriendlyName) : QString();
        const QString desc = aa->Description ? QString::fromWCharArray(aa->Description) : QString();
        if (isVirtualOrTunnelAdapterName(friendly, desc)) {
            continue;
        }

        QString gwIp;
        for (PIP_ADAPTER_GATEWAY_ADDRESS_LH gw = aa->FirstGatewayAddress; gw; gw = gw->Next) {
            if (gw->Address.lpSockaddr && gw->Address.lpSockaddr->sa_family == AF_INET) {
                const auto* sin = reinterpret_cast<const sockaddr_in*>(gw->Address.lpSockaddr);
                if (sin->sin_addr.S_un.S_addr != 0) {
                    gwIp = ipv4ToString(sin->sin_addr);
                    break;
                }
            }
        }
        if (gwIp.isEmpty()) {
            continue;
        }

        QString localIp;
        for (PIP_ADAPTER_UNICAST_ADDRESS ua = aa->FirstUnicastAddress; ua; ua = ua->Next) {
            if (ua->Address.lpSockaddr && ua->Address.lpSockaddr->sa_family == AF_INET) {
                const auto* sin = reinterpret_cast<const sockaddr_in*>(ua->Address.lpSockaddr);
                if (isUsableLocalIpv4(sin->sin_addr)) {
                    localIp = ipv4ToString(sin->sin_addr);
                    break;
                }
            }
        }
        if (localIp.isEmpty()) {
            continue;
        }

        PhysicalInterfaceInfo info;
        info.ifIndex = static_cast<quint32>(aa->IfIndex);
        info.friendlyName = friendly;
        info.description = desc;
        info.localIpv4 = localIp;
        info.gatewayIpv4 = gwIp;
        info.gatewayMac = resolveGatewayMac(info.ifIndex, localIp, gwIp, arpTable);
        info.isWifi = (aa->IfType == IF_TYPE_IEEE80211);
        if (info.isWifi && aa->AdapterName) {
            const QString guidKey = QString::fromLatin1(aa->AdapterName).toLower();
            info.ssid = wifiSsids.value(guidKey);
        }
        out.append(std::move(info));
    }
    return out;
}

struct PendingProbe {
    SOCKET sock = INVALID_SOCKET;
    int anchorIndex = -1;
    QString ifaceName;
    bool done = false;
    bool connected = false;
    int latencyMs = -1;
};

QList<AnchorProbeResult> probeAnchorsViaPhysicalInterfaces(
    const QList<PhysicalInterfaceInfo>& interfaces,
    const QStringList& rawTargets,
    int timeoutMs)
{
    ensureWinsockInitialized();

    struct ParsedAnchor {
        QString label;
        IN_ADDR addr{};
        quint16 port = 0;
    };
    QList<ParsedAnchor> anchors;
    QSet<QString> seen;
    for (const QString& raw : rawTargets) {
        QString host;
        quint16 port = 0;
        if (!parseHostPortTarget(raw, &host, &port)) {
            continue;
        }
        const QString label = QStringLiteral("%1:%2").arg(host).arg(port);
        if (seen.contains(label)) {
            continue;
        }
        IN_ADDR addr{};
        if (::inet_pton(AF_INET, host.toLatin1().constData(), &addr) != 1) {
            continue;
        }
        seen.insert(label);
        anchors.append({label, addr, port});
    }

    QList<AnchorProbeResult> results;
    results.reserve(anchors.size());
    for (const ParsedAnchor& a : anchors) {
        AnchorProbeResult r;
        r.target = a.label;
        results.append(r);
    }
    if (anchors.isEmpty() || interfaces.isEmpty()) {
        return results;
    }

    const int effectiveTimeout = qBound(200, timeoutMs, 3000);
    std::vector<PendingProbe> probes;
    probes.reserve(static_cast<size_t>(interfaces.size() * anchors.size()));

    QElapsedTimer timer;
    timer.start();

    for (int ai = 0; ai < anchors.size(); ++ai) {
        const ParsedAnchor& anchor = anchors.at(ai);
        for (const PhysicalInterfaceInfo& iface : interfaces) {
            if (probes.size() >= 48) {
                break;
            }
            SOCKET s = ::socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
            if (s == INVALID_SOCKET) {
                continue;
            }
            u_long nonBlocking = 1;
            if (::ioctlsocket(s, FIONBIO, &nonBlocking) != 0) {
                ::closesocket(s);
                continue;
            }
            const DWORD netIfIndex = ::htonl(iface.ifIndex);
            if (::setsockopt(s, IPPROTO_IP, IP_UNICAST_IF,
                             reinterpret_cast<const char*>(&netIfIndex), sizeof(netIfIndex)) != 0) {
                ::closesocket(s);
                continue;
            }
            sockaddr_in localSin{};
            localSin.sin_family = AF_INET;
            localSin.sin_port = 0;
            if (::inet_pton(AF_INET, iface.localIpv4.toLatin1().constData(), &localSin.sin_addr) != 1
                || ::bind(s, reinterpret_cast<const sockaddr*>(&localSin), sizeof(localSin)) != 0) {
                ::closesocket(s);
                continue;
            }

            sockaddr_in dstSin{};
            dstSin.sin_family = AF_INET;
            dstSin.sin_addr = anchor.addr;
            dstSin.sin_port = ::htons(anchor.port);

            PendingProbe p;
            p.sock = s;
            p.anchorIndex = ai;
            p.ifaceName = iface.friendlyName;

            const int rc = ::connect(s, reinterpret_cast<const sockaddr*>(&dstSin), sizeof(dstSin));
            if (rc == 0) {
                p.done = true;
                p.connected = true;
                p.latencyMs = static_cast<int>(timer.elapsed());
                ::closesocket(s);
                p.sock = INVALID_SOCKET;
            } else {
                const int werr = ::WSAGetLastError();
                if (werr != WSAEWOULDBLOCK && werr != WSAEINPROGRESS) {
                    p.done = true;
                    p.connected = false;
                    ::closesocket(s);
                    p.sock = INVALID_SOCKET;
                }
            }
            probes.push_back(std::move(p));
        }
    }

    while (timer.elapsed() < effectiveTimeout) {
        fd_set writeFds;
        fd_set exceptFds;
        FD_ZERO(&writeFds);
        FD_ZERO(&exceptFds);
        int pendingCount = 0;
        for (const PendingProbe& p : probes) {
            if (!p.done && p.sock != INVALID_SOCKET) {
                FD_SET(p.sock, &writeFds);
                FD_SET(p.sock, &exceptFds);
                ++pendingCount;
            }
        }
        if (pendingCount == 0) {
            break;
        }
        const qint64 remainingMs = std::max<qint64>(1, effectiveTimeout - timer.elapsed());
        timeval tv{};
        tv.tv_sec = static_cast<long>(remainingMs / 1000);
        tv.tv_usec = static_cast<long>((remainingMs % 1000) * 1000);

        const int ready = ::select(0, nullptr, &writeFds, &exceptFds, &tv);
        if (ready <= 0) {
            break;
        }
        const int nowMs = static_cast<int>(timer.elapsed());
        for (PendingProbe& p : probes) {
            if (p.done || p.sock == INVALID_SOCKET) {
                continue;
            }
            if (FD_ISSET(p.sock, &writeFds)) {
                int soErr = 0;
                int soLen = sizeof(soErr);
                const bool ok = (::getsockopt(p.sock, SOL_SOCKET, SO_ERROR,
                                              reinterpret_cast<char*>(&soErr), &soLen) == 0 && soErr == 0);
                p.done = true;
                p.connected = ok;
                p.latencyMs = ok ? nowMs : -1;
                ::closesocket(p.sock);
                p.sock = INVALID_SOCKET;
            } else if (FD_ISSET(p.sock, &exceptFds)) {
                p.done = true;
                p.connected = false;
                ::closesocket(p.sock);
                p.sock = INVALID_SOCKET;
            }
        }
    }

    for (PendingProbe& p : probes) {
        if (p.sock != INVALID_SOCKET) {
            ::closesocket(p.sock);
            p.sock = INVALID_SOCKET;
        }
        if (p.connected && p.anchorIndex >= 0 && p.anchorIndex < results.size()) {
            AnchorProbeResult& res = results[p.anchorIndex];
            if (!res.reachable || (p.latencyMs >= 0 && (res.latencyMs < 0 || p.latencyMs < res.latencyMs))) {
                res.reachable = true;
                res.viaInterface = p.ifaceName;
                res.latencyMs = p.latencyMs;
            }
        }
    }

    return results;
}

bool isIgnoredLuidForWatcher(const NET_LUID& luid)
{
    if (luid.Value == 0) {
        return false;
    }
    WCHAR aliasBuf[NDIS_IF_MAX_STRING_SIZE + 1]{};
    QString alias;
    if (::ConvertInterfaceLuidToAlias(&luid, aliasBuf, NDIS_IF_MAX_STRING_SIZE + 1) == NO_ERROR) {
        alias = QString::fromWCharArray(aliasBuf);
    }
    MIB_IF_ROW2 row{};
    row.InterfaceLuid = luid;
    QString desc;
    if (::GetIfEntry2(&row) == NO_ERROR) {
        if (row.Type == IF_TYPE_SOFTWARE_LOOPBACK || row.Type == IF_TYPE_TUNNEL) {
            return true;
        }
        desc = QString::fromWCharArray(row.Description);
    }
    return isVirtualOrTunnelAdapterName(alias, desc);
}

} // namespace

bool isVirtualOrTunnelAdapterName(const QString& friendlyName, const QString& description)
{
    const QString f = friendlyName.trimmed().toLower();
    const QString d = description.trimmed().toLower();
    if (f.startsWith(QLatin1String("et_")) || f.startsWith(QLatin1String("et-"))) {
        return true;
    }
    if (f.size() >= 3 && f.startsWith(QLatin1String("et")) && f.at(2).isDigit()) {
        return true;
    }
    static const QStringList kVirtualTokens = {
        QStringLiteral("wintun"),
        QStringLiteral("easytier"),
        QStringLiteral("wireguard"),
        QStringLiteral("tap-windows"),
        QStringLiteral("tailscale"),
        QStringLiteral("zerotier"),
        QStringLiteral("openvpn"),
        QStringLiteral("bluetooth"),
        QStringLiteral("vmware"),
        QStringLiteral("virtualbox"),
        QStringLiteral("vbox"),
        QStringLiteral("hyper-v"),
        QStringLiteral("vethernet"),
        QStringLiteral("loopback"),
        QStringLiteral("npcap"),
        QStringLiteral("sing-box"),
        QStringLiteral("clash"),
        QStringLiteral("mihomo"),
        QStringLiteral("utun"),
        QStringLiteral("meta"),
    };
    for (const QString& tok : kVirtualTokens) {
        if (f.contains(tok) || d.contains(tok)) {
            return true;
        }
    }
    return false;
}

NetworkEnvironmentSnapshot captureNetworkEnvironment(
    const AutoBypassSettings& settings,
    bool forceRunProbes)
{
    NetworkEnvironmentSnapshot snap;
    snap.checkedAt = QDateTime::currentDateTime().toString(QStringLiteral("HH:mm:ss"));
    snap.interfaces = enumeratePhysicalInterfaces();
    if (snap.interfaces.isEmpty()) {
        return snap;
    }

    bool fastMatched = false;
    if (!forceRunProbes) {
        QSet<QString> macSet;
        for (const QString& m : settings.trustedGatewayMacs) {
            const QString norm = normalizeMacAddress(m);
            if (!norm.isEmpty()) {
                macSet.insert(norm);
            }
        }
        for (const PhysicalInterfaceInfo& iface : snap.interfaces) {
            if (!macSet.isEmpty() && macSet.contains(normalizeMacAddress(iface.gatewayMac))) {
                fastMatched = true;
                break;
            }
            if (!iface.ssid.isEmpty()) {
                for (const QString& s : settings.trustedSsids) {
                    if (iface.ssid.compare(s.trimmed(), Qt::CaseInsensitive) == 0) {
                        fastMatched = true;
                        break;
                    }
                }
            }
            if (fastMatched) {
                break;
            }
        }
    }

    if (!fastMatched && !settings.probeTargets.isEmpty()) {
        snap.probeResults = probeAnchorsViaPhysicalInterfaces(
            snap.interfaces, settings.probeTargets, settings.probeTimeoutMs);
    }
    return snap;
}

struct NetworkChangeWatcher::Impl {
    std::shared_ptr<std::atomic<bool>> alive = std::make_shared<std::atomic<bool>>(false);
    Callback callback;
    HANDLE ifaceHandle = nullptr;
    HANDLE routeHandle = nullptr;

    static VOID NETIOAPI_API_ onInterfaceChange(PVOID callerContext, PMIB_IPINTERFACE_ROW row, MIB_NOTIFICATION_TYPE)
    {
        auto* self = static_cast<Impl*>(callerContext);
        if (!self || !self->alive || !self->alive->load(std::memory_order_acquire)) {
            return;
        }
        if (row && isIgnoredLuidForWatcher(row->InterfaceLuid)) {
            return;
        }
        if (self->callback) {
            self->callback();
        }
    }

    static VOID NETIOAPI_API_ onRouteChange(PVOID callerContext, PMIB_IPFORWARD_ROW2 row, MIB_NOTIFICATION_TYPE)
    {
        auto* self = static_cast<Impl*>(callerContext);
        if (!self || !self->alive || !self->alive->load(std::memory_order_acquire)) {
            return;
        }
        if (row && isIgnoredLuidForWatcher(row->InterfaceLuid)) {
            return;
        }
        if (self->callback) {
            self->callback();
        }
    }
};

NetworkChangeWatcher::NetworkChangeWatcher()
    : m_impl(std::make_unique<Impl>())
{
}

NetworkChangeWatcher::~NetworkChangeWatcher()
{
    stop();
}

bool NetworkChangeWatcher::start(Callback onChange)
{
    stop();
    m_impl->callback = std::move(onChange);
    m_impl->alive->store(true, std::memory_order_release);

    const DWORD rc1 = ::NotifyIpInterfaceChange(
        AF_INET, &Impl::onInterfaceChange, m_impl.get(), FALSE, &m_impl->ifaceHandle);
    const DWORD rc2 = ::NotifyRouteChange2(
        AF_INET, &Impl::onRouteChange, m_impl.get(), FALSE, &m_impl->routeHandle);

    if (rc1 != NO_ERROR && rc2 != NO_ERROR) {
        stop();
        return false;
    }
    return true;
}

void NetworkChangeWatcher::stop()
{
    if (!m_impl) {
        return;
    }
    m_impl->alive->store(false, std::memory_order_release);
    if (m_impl->ifaceHandle) {
        ::CancelMibChangeNotify2(m_impl->ifaceHandle);
        m_impl->ifaceHandle = nullptr;
    }
    if (m_impl->routeHandle) {
        ::CancelMibChangeNotify2(m_impl->routeHandle);
        m_impl->routeHandle = nullptr;
    }
    m_impl->callback = nullptr;
}

bool NetworkChangeWatcher::isRunning() const
{
    return m_impl && m_impl->alive->load(std::memory_order_acquire)
        && (m_impl->ifaceHandle != nullptr || m_impl->routeHandle != nullptr);
}

} // namespace et
