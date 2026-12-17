#include "core/EasyTierModels.h"
#include "core/LanDetector.h"
#include "core/ThemeData.h"
#include "ffi/EasyTierFfiBridge.h"
#include "ui/ThemeObject.h"

#include <QCoreApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QString>
#include <QUuid>

#include <cmath>
#include <cstdlib>
#include <iostream>

namespace {

int g_failures = 0;

void check(bool cond, const char* expr, int line, const QString& detail = {})
{
    if (!cond) {
        ++g_failures;
        std::cerr << "[FAIL] CoreTests.cpp:" << line << " -> " << expr;
        if (!detail.isEmpty()) {
            std::cerr << " (" << detail.toStdString() << ")";
        }
        std::cerr << "\n";
    }
}

#define ET_ASSERT(cond) check((cond), #cond, __LINE__)
#define ET_ASSERT_MSG(cond, msg) check((cond), #cond, __LINE__, (msg))

void testDefaultProfileAndTomlRoundTrip()
{
    const et::NetworkProfile def = et::defaultProfile(QStringLiteral("office-net"));
    ET_ASSERT(!def.instanceId.isEmpty());
    ET_ASSERT(!def.instanceId.contains(QLatin1Char('{')));
    ET_ASSERT(!QUuid::fromString(def.instanceId).isNull());
    ET_ASSERT(def.instanceName == QLatin1String("office-net"));
    ET_ASSERT(def.dhcp);
    ET_ASSERT(def.networkingMethod == QLatin1String("public"));
    ET_ASSERT(def.publicServerUrl == QLatin1String("tcp://public.easytier.cn:11010"));
    ET_ASSERT(def.listenerUrls.size() == 3);

    const QString toml = et::generateTomlFromProfile(def);
    ET_ASSERT(toml.contains(QStringLiteral("instance_name = \"office-net\"")));
    ET_ASSERT(toml.contains(QStringLiteral("dhcp = true")));
    ET_ASSERT(toml.contains(QStringLiteral("[[peer]]")));
    ET_ASSERT(toml.contains(QStringLiteral("tcp://public.easytier.cn:11010")));

    et::NetworkProfile parsed;
    QString err;
    ET_ASSERT_MSG(et::parseProfileFromToml(toml, &parsed, &err), err);
    ET_ASSERT(!parsed.rawTomlMode);
    ET_ASSERT(parsed.instanceId == def.instanceId);
    ET_ASSERT(parsed.instanceName == def.instanceName);
    ET_ASSERT(parsed.networkName == def.networkName);
    ET_ASSERT(parsed.dhcp == def.dhcp);
    ET_ASSERT(parsed.networkingMethod == QLatin1String("public"));
    ET_ASSERT(parsed.publicServerUrl == def.publicServerUrl);
    ET_ASSERT(parsed.listenerUrls == def.listenerUrls);

    et::NetworkProfile cred = et::defaultProfile(QStringLiteral("cred-node"));
    cred.networkingMethod = QStringLiteral("standalone");
    cred.dhcp = false;
    cred.ipv4 = QStringLiteral("10.144.144.10");
    cred.networkLength = 24;
    cred.useCredentialMode = true;
    cred.credentialFile = QStringLiteral("C:\\Users\\demo\\cred.toml");

    const QString credToml = et::generateTomlFromProfile(cred);
    ET_ASSERT(credToml.contains(QStringLiteral("ipv4 = \"10.144.144.10/24\"")));
    ET_ASSERT(credToml.contains(QStringLiteral("[secure_mode]")));
    ET_ASSERT(!credToml.contains(QStringLiteral("network_secret")));
    ET_ASSERT(credToml.contains(QStringLiteral("credential_file = \"C:\\\\Users\\\\demo\\\\cred.toml\"")));

    et::NetworkProfile credParsed;
    ET_ASSERT_MSG(et::parseProfileFromToml(credToml, &credParsed, &err), err);
    ET_ASSERT(!credParsed.rawTomlMode);
    ET_ASSERT(!credParsed.dhcp);
    ET_ASSERT(credParsed.ipv4 == QLatin1String("10.144.144.10"));
    ET_ASSERT(credParsed.networkLength == 24);
    ET_ASSERT(credParsed.useCredentialMode);
    ET_ASSERT(credParsed.networkingMethod == QLatin1String("standalone"));
    ET_ASSERT(credParsed.credentialFile == cred.credentialFile);

    et::NetworkProfile bad;
    QString badErr;
    ET_ASSERT(!et::parseProfileFromToml(QStringLiteral("instance_name = \"unterminated\n"), &bad, &badErr));
    ET_ASSERT(!badErr.isEmpty());
}

et::NetworkProfile makeComplexProfile()
{
    et::NetworkProfile p = et::defaultProfile(QStringLiteral("mesh-full"));
    p.hostname = QStringLiteral("win-node-01");
    p.networkName = QStringLiteral("team-mesh");
    p.networkSecret = QStringLiteral("s3cr3t\"pass\\1");
    p.networkingMethod = QStringLiteral("manual");
    p.peerUrls = {
        QStringLiteral("tcp://1.2.3.4:11010"),
        QStringLiteral("udp://5.6.7.8:11010"),
    };
    p.mappedListeners = {QStringLiteral("tcp://203.0.113.10:11010")};
    p.proxyCidrs = {
        QStringLiteral("192.168.10.0/24"),
        QStringLiteral("192.168.20.0/24->10.20.0.0/24"),
    };
    p.enableManualRoutes = true;
    p.routes = {QStringLiteral("10.88.0.0/16")};
    p.exitNodes = {QStringLiteral("10.144.144.1")};
    p.enableSocks5 = true;
    p.socks5Proxy = QStringLiteral("socks5://0.0.0.0:10808");
    p.devName = QStringLiteral("et_mesh0");
    p.enableVpnPortal = true;
    p.vpnPortalListen = QStringLiteral("0.0.0.0:22022");
    p.vpnPortalClientNetwork = QStringLiteral("10.14.14.2/24");
    p.portForwards = {
        et::PortForwardEntry{QStringLiteral("tcp"), QStringLiteral("0.0.0.0:18080"),
                             QStringLiteral("10.144.144.5:8080")},
        et::PortForwardEntry{QStringLiteral("udp"), QStringLiteral("127.0.0.1:5353"),
                             QStringLiteral("10.144.144.6:53")},
    };
    p.mtu = 1360;
    p.defaultProtocol = QStringLiteral("udp");
    p.encryptionAlgorithm = QStringLiteral("chacha20");
    p.enableEncryption = false;
    p.enableIpv6 = false;
    p.latencyFirst = true;
    p.enableExitNode = true;
    p.noTun = true;
    p.useSmoltcp = true;
    p.relayNetworkWhitelist = QStringLiteral("team-* ops-*");
    p.disableP2p = true;
    p.p2pOnly = false;
    p.relayAllPeerRpc = true;
    p.disableUdpHolePunching = true;
    p.disableTcpHolePunching = true;
    p.disableSymHolePunching = true;
    p.multiThread = false;
    p.bindDevice = false;
    p.enableKcpProxy = true;
    p.enableQuicProxy = true;
    p.acceptDns = true;
    p.privateMode = true;
    p.proxyForwardBySystem = true;
    p.enableUdpFec = true;
    p.dataCompressAlgo = QStringLiteral("Zstd");
    return p;
}

void testComplexTomlAndRawModePreservation()
{
    const et::NetworkProfile p = makeComplexProfile();
    const QString toml = et::generateTomlFromProfile(p);

    ET_ASSERT(toml.contains(QStringLiteral("[[port_forward]]")));
    ET_ASSERT(toml.contains(QStringLiteral("bind_addr = \"0.0.0.0:18080\"")));
    ET_ASSERT(toml.contains(QStringLiteral("dst_addr = \"10.144.144.5:8080\"")));
    ET_ASSERT(toml.contains(QStringLiteral("[vpn_portal_config]")));
    ET_ASSERT(toml.contains(QStringLiteral("[[vpn_portal_config.clients]]")));
    ET_ASSERT(!toml.contains(QStringLiteral("client_cidr")));
    ET_ASSERT(toml.contains(QStringLiteral("enable_udp_fec = true")));
    ET_ASSERT(toml.contains(QStringLiteral("data_compress_algo = \"Zstd\"")));

    et::NetworkProfile parsed;
    QString err;
    ET_ASSERT_MSG(et::parseProfileFromToml(toml, &parsed, &err), err);
    ET_ASSERT(!parsed.rawTomlMode);
    ET_ASSERT(parsed.peerUrls == p.peerUrls);
    ET_ASSERT(parsed.proxyCidrs == p.proxyCidrs);
    ET_ASSERT(parsed.portForwards == p.portForwards);
    ET_ASSERT(parsed.enableVpnPortal);
    ET_ASSERT(parsed.vpnPortalListen == p.vpnPortalListen);
    ET_ASSERT(parsed.vpnPortalClientNetwork == p.vpnPortalClientNetwork);
    ET_ASSERT(parsed.enableManualRoutes && parsed.routes == p.routes);
    ET_ASSERT(parsed.exitNodes == p.exitNodes);
    ET_ASSERT(parsed.enableSocks5 && parsed.socks5Proxy == p.socks5Proxy);
    ET_ASSERT(parsed.mtu == 1360 && parsed.encryptionAlgorithm == QLatin1String("chacha20"));
    ET_ASSERT(parsed.enableUdpFec && parsed.dataCompressAlgo == QLatin1String("Zstd"));
    ET_ASSERT(parsed.networkSecret == p.networkSecret);

    const QString advancedToml = QStringLiteral(R"(
instance_name = "acl-node"
dhcp = "10.200.0.0/24"

[network_identity]
network_name = "sec-net"
network_secret = "pw"

[flags]
mtu = 1400
socket_mark = 66

[acl.acl_v1.group]
members = ["ops"]

[[managed_credentials]]
credential_id = "cred-1"
credential_secret = "secret-key"
expiry_unix = 2000000000
)");

    et::NetworkProfile adv;
    ET_ASSERT_MSG(et::parseProfileFromToml(advancedToml, &adv, &err), err);
    ET_ASSERT(adv.rawTomlMode);
    ET_ASSERT(adv.rawToml == advancedToml);
    ET_ASSERT(adv.instanceName == QLatin1String("acl-node"));
    ET_ASSERT(adv.dhcp);
    ET_ASSERT(adv.mtu == 1400);
    ET_ASSERT(et::generateTomlFromProfile(adv) == advancedToml);
}

void testRunningInfoAndVpnPortalJsonParsing()
{
    // 10.144.144.1 = (10<<24)|(144<<16)|(144<<8)|1 = 177246209
    // 10.144.144.3 = 177246211
    const QString runningJson = QStringLiteral(R"({
        "running": true,
        "dev_name": "et_test0",
        "my_node_info": {
            "peer_id": 1001,
            "virtual_ipv4": { "address": { "addr": 177246209 }, "network_length": 24 },
            "hostname": "local-pc",
            "version": "2.7.1",
            "stun_info": { "udp_nat_type": "FullCone" },
            "listeners": [
                { "url": "tcp://0.0.0.0:11010" },
                { "url": "udp://0.0.0.0:11010" }
            ]
        },
        "peer_route_pairs": [
            {
                "route": {
                    "peer_id": 2002,
                    "ipv4_addr": "10.144.144.2/24",
                    "cost": 1,
                    "hostname": "peer-alpha",
                    "version": "2.7.1",
                    "stun_info": { "udp_nat_type": 5 },
                    "proxy_cidrs": ["192.168.50.0/24"]
                },
                "peer": {
                    "peer_id": 2002,
                    "default_conn_id": { "part1": 1, "part2": 2, "part3": 3, "part4": 4 },
                    "conns": [
                        {
                            "conn_id": "00000001-0000-0002-0000-000300000004",
                            "tunnel": {
                                "tunnel_type": "tcp",
                                "local_addr": { "url": "tcp://192.168.1.2:40000" }
                            },
                            "stats": {
                                "tx_bytes": "1048576",
                                "rx_bytes": 2097152,
                                "latency_us": 12500
                            },
                            "loss_rate": 0.025,
                            "is_closed": false
                        },
                        {
                            "conn_id": "00000009-0000-0000-0000-000000000009",
                            "tunnel": {
                                "tunnel_type": "udp",
                                "local_addr": { "url": "udp://[2001:db8::1]:11010" }
                            },
                            "stats": {
                                "tx_bytes": 512,
                                "rx_bytes": 1024,
                                "latency_us": 8000
                            },
                            "loss_rate": 0.0,
                            "is_closed": false
                        },
                        {
                            "conn_id": "closed-conn",
                            "tunnel": {
                                "tunnel_type": "ws",
                                "local_addr": { "url": "ws://1.2.3.4:11011" }
                            },
                            "stats": { "tx_bytes": 999999, "rx_bytes": 999999, "latency_us": 1000 },
                            "is_closed": true
                        }
                    ]
                }
            },
            {
                "route": {
                    "peer_id": 3003,
                    "ipv4_addr": { "address": { "addr": 177246211 }, "network_length": 24 },
                    "cost": 2,
                    "hostname": "public-relay",
                    "version": "2.7.1",
                    "stun_info": { "udp_nat_type": 6 },
                    "feature_flag": { "is_public_server": true, "avoid_relay_data": false }
                }
            }
        ],
        "events": [
            "{\"time\":\"2026-11-25T04:00:00Z\",\"event\":{\"TunDeviceReady\":\"et_test0\"}}",
            "{\"time\":\"2026-11-25T04:01:00Z\",\"event\":{\"DhcpIpv4Changed\":[\"10.144.144.1/24\",\"10.144.144.9/24\"]}}",
            "{\"time\":\"2026-11-25T04:02:00Z\",\"event\":{\"ConnectError\":[\"tcp://1.2.3.4:11010\",\"timeout\"]}}"
        ]
    })");

    const et::NetworkRuntimeInfo info = et::parseRunningInfoJson(QStringLiteral("mesh-full"), runningJson);
    ET_ASSERT(info.running);
    ET_ASSERT(info.errorMsg.isEmpty());
    ET_ASSERT(info.devName == QLatin1String("et_test0"));
    ET_ASSERT(info.myPeerId == 1001u);
    ET_ASSERT(info.virtualIpv4 == QLatin1String("10.144.144.1/24"));
    ET_ASSERT(info.hostname == QLatin1String("local-pc"));
    ET_ASSERT(info.version == QLatin1String("2.7.1"));
    ET_ASSERT(info.natType == QStringLiteral("完全锥形"));
    ET_ASSERT(info.listeners.size() == 2);
    ET_ASSERT(info.proxyCidrs.contains(QStringLiteral("192.168.50.0/24")));
    ET_ASSERT(info.peers.size() == 2);

    const et::PeerRuntimeInfo& p1 = info.peers.at(0);
    ET_ASSERT(p1.ipv4 == QLatin1String("10.144.144.2/24"));
    ET_ASSERT(p1.cost == 1 && p1.routeType == QLatin1String("P2P"));
    ET_ASSERT(p1.tunnelProto == QLatin1String("tcp,udp6"));
    ET_ASSERT(std::abs(p1.latencyMs - 12.5) < 0.01);
    ET_ASSERT(p1.latencyText == QLatin1String("12.5 ms"));
    ET_ASSERT(p1.lossRateText == QLatin1String("2.5%"));
    ET_ASSERT(p1.txBytes == 1048576ull + 512ull);
    ET_ASSERT(p1.rxBytes == 2097152ull + 1024ull);
    ET_ASSERT(p1.natType == QStringLiteral("端口受限锥形"));

    const et::PeerRuntimeInfo& p2 = info.peers.at(1);
    ET_ASSERT(p2.ipv4 == QLatin1String("10.144.144.3/24"));
    ET_ASSERT(p2.cost == 2 && p2.routeType == QStringLiteral("中转 (2跳)"));
    ET_ASSERT(p2.isPublicServer);
    ET_ASSERT(p2.natType == QStringLiteral("对称型"));

    ET_ASSERT(info.totalTxBytes == p1.txBytes);
    ET_ASSERT(info.totalRxBytes == p1.rxBytes);
    ET_ASSERT(info.events.size() == 3);
    ET_ASSERT(info.events.at(0).title == QStringLiteral("TUN 设备就绪"));
    ET_ASSERT(!info.events.at(0).timeText.isEmpty());
    ET_ASSERT(info.events.at(1).title == QStringLiteral("DHCP IPv4 地址变更"));
    ET_ASSERT(info.events.at(1).summary == QLatin1String("10.144.144.1/24 -> 10.144.144.9/24"));
    ET_ASSERT(info.events.at(2).severity == QLatin1String("error"));

    ET_ASSERT(et::formatHumanBytes(0) == QLatin1String("0 B"));
    ET_ASSERT(et::formatHumanBytes(512) == QLatin1String("512 B"));
    ET_ASSERT(et::formatHumanBytes(1536) == QLatin1String("1.5 KiB"));
    ET_ASSERT(et::formatHumanBytes(1048576) == QLatin1String("1.0 MiB"));

    const QVariantMap vm = info.toVariantMap();
    ET_ASSERT(vm.value(QStringLiteral("running")).toBool());
    ET_ASSERT(vm.value(QStringLiteral("virtualIpv4")).toString() == QLatin1String("10.144.144.1/24"));

    const QString portalJson = QStringLiteral(R"({
        "vpn_portal_info": {
            "vpn_type": "wireguard",
            "listener": "udp://0.0.0.0:22022",
            "clients": [
                {
                    "name": "alice",
                    "virtual_ip": "10.14.14.2/24",
                    "groups": ["ops"],
                    "state": "VPN_PORTAL_CLIENT_STATE_ONLINE",
                    "peer_id": 42,
                    "endpoint": "198.51.100.2:51820",
                    "tunnel_ip": "10.14.14.2",
                    "client_config": "[Interface]\nAddress = 10.14.14.2/24\n"
                }
            ]
        }
    })");
    const et::VpnPortalSummary portal = et::parseVpnPortalInfoJson(portalJson);
    ET_ASSERT(portal.available);
    ET_ASSERT(portal.vpnType == QLatin1String("wireguard"));
    ET_ASSERT(portal.listener == QLatin1String("udp://0.0.0.0:22022"));
    ET_ASSERT(portal.clients.size() == 1);
    ET_ASSERT(portal.clients.at(0).state == QStringLiteral("在线"));
    ET_ASSERT(portal.clientConfig.contains(QStringLiteral("[Interface]")));
    ET_ASSERT(portal.connectedClients.contains(QStringLiteral("198.51.100.2:51820")));
}

void testProfileListAndRemoteConfigJsonRoundTrip()
{
    const et::NetworkProfile p1 = et::defaultProfile(QStringLiteral("net-a"));
    const et::NetworkProfile p2 = makeComplexProfile();
    const QList<et::NetworkProfile> list = {p1, p2};

    const QJsonArray arr = et::profilesToJsonArray(list);
    const QList<et::NetworkProfile> restored = et::profilesFromJsonArray(arr);
    ET_ASSERT(restored.size() == 2);
    ET_ASSERT(restored.at(0) == p1);
    ET_ASSERT(restored.at(1) == p2);

    const et::NetworkProfile fromVm = et::NetworkProfile::fromVariantMap(p2.toVariantMap());
    ET_ASSERT(fromVm == p2);

    et::RemoteConfigServerSettings remote;
    remote.enabled = true;
    remote.serverUrl = QStringLiteral("udp://127.0.0.1:22020/admin");
    remote.hostname = QStringLiteral("workstation-01");
    remote.machineId = QUuid::createUuid().toString(QUuid::WithoutBraces);
    remote.secureMode = false;

    const et::RemoteConfigServerSettings remoteFromJson =
        et::RemoteConfigServerSettings::fromJson(remote.toJson());
    ET_ASSERT(remoteFromJson == remote);

    const et::RemoteConfigServerSettings remoteFromVm =
        et::RemoteConfigServerSettings::fromVariantMap(remote.toVariantMap());
    ET_ASSERT(remoteFromVm == remote);
}


void testAutoBypassModelsAndDecisionEngine()
{
    ET_ASSERT(et::normalizeMacAddress(QStringLiteral("CC-D8-43-C7-5D-8D")) == QLatin1String("cc:d8:43:c7:5d:8d"));
    ET_ASSERT(et::normalizeMacAddress(QStringLiteral("bc:24:11:25:0a:cb")) == QLatin1String("bc:24:11:25:0a:cb"));
    ET_ASSERT(et::normalizeMacAddress(QStringLiteral("00:00:00:00:00:00")).isEmpty());
    ET_ASSERT(et::normalizeMacAddress(QStringLiteral("not-a-mac")).isEmpty());

    QString host;
    quint16 port = 0;
    ET_ASSERT(et::parseHostPortTarget(QStringLiteral("10.66.66.201:22"), &host, &port));
    ET_ASSERT(host == QLatin1String("10.66.66.201") && port == 22);
    ET_ASSERT(!et::parseHostPortTarget(QStringLiteral("10.66.66.999:22"), &host, &port));
    ET_ASSERT(!et::parseHostPortTarget(QStringLiteral("10.66.66.201:0"), &host, &port));
    ET_ASSERT(!et::parseHostPortTarget(QStringLiteral("10.66.66.201"), &host, &port));

    ET_ASSERT(et::isVirtualOrTunnelAdapterName(QStringLiteral("et_hp845"), QStringLiteral("Wintun Userspace Tunnel")));
    ET_ASSERT(et::isVirtualOrTunnelAdapterName(QStringLiteral("et201"), QStringLiteral("Custom Adapter")));
    ET_ASSERT(!et::isVirtualOrTunnelAdapterName(QStringLiteral("WLAN"), QStringLiteral("Intel(R) Wi-Fi 6E AX211 160MHz")));
    ET_ASSERT(!et::isVirtualOrTunnelAdapterName(QStringLiteral("以太网"), QStringLiteral("Realtek PCIe GbE Family Controller")));

    et::AutoBypassSettings cfg;
    cfg.enabled = true;
    cfg.probeAllAnchors = true;
    cfg.probeTimeoutMs = 450;
    cfg.debounceMs = 1200;
    cfg.probeTargets = {QStringLiteral("10.66.66.201:22"), QStringLiteral("10.88.88.102:443")};
    cfg.trustedGatewayMacs = {QStringLiteral("cc:d8:43:c7:5d:8d")};
    cfg.trustedSsids = {QStringLiteral("OfficeWifi")};

    const et::AutoBypassSettings fromJson = et::AutoBypassSettings::fromJson(cfg.toJson());
    ET_ASSERT(fromJson == cfg);
    const et::AutoBypassSettings fromVm = et::AutoBypassSettings::fromVariantMap(cfg.toVariantMap());
    ET_ASSERT(fromVm == cfg);

    // 1. Disabled -> None
    et::AutoBypassSettings disabledCfg = cfg;
    disabledCfg.enabled = false;
    et::NetworkEnvironmentSnapshot env;
    auto ev = et::evaluateAutoBypassDecision(disabledCfg, QStringLiteral("auto"), env);
    ET_ASSERT(ev.action == et::AutoBypassAction::None && ev.state == QLatin1String("disabled"));

    // 2. No physical interfaces -> no_network
    ev = et::evaluateAutoBypassDecision(cfg, QStringLiteral("auto"), env);
    ET_ASSERT(ev.action == et::AutoBypassAction::None && ev.state == QLatin1String("no_network"));

    // 3. Trusted gateway MAC fast-path -> Standby
    et::PhysicalInterfaceInfo nic;
    nic.ifIndex = 12;
    nic.friendlyName = QStringLiteral("WLAN");
    nic.localIpv4 = QStringLiteral("192.168.6.188");
    nic.gatewayIpv4 = QStringLiteral("192.168.6.1");
    nic.gatewayMac = QStringLiteral("CC-D8-43-C7-5D-8D");
    env.interfaces = {nic};
    ev = et::evaluateAutoBypassDecision(cfg, QStringLiteral("auto"), env);
    ET_ASSERT(ev.action == et::AutoBypassAction::Standby && ev.state == QLatin1String("standby"));

    // 4. Probe-all mode: only 1 of 2 anchors reachable -> Active (must cover both office & home!)
    env.interfaces[0].gatewayMac = QStringLiteral("aa:bb:cc:dd:ee:01");
    env.probeResults = {
        {QStringLiteral("10.66.66.201:22"), true, QStringLiteral("WLAN"), 12},
        {QStringLiteral("10.88.88.102:443"), false, QString(), -1},
    };
    ev = et::evaluateAutoBypassDecision(cfg, QStringLiteral("auto"), env);
    ET_ASSERT(ev.action == et::AutoBypassAction::Active && ev.state == QLatin1String("active"));

    // 5. Probe-all mode: both anchors reachable -> Standby
    env.probeResults[1].reachable = true;
    env.probeResults[1].viaInterface = QStringLiteral("WLAN");
    env.probeResults[1].latencyMs = 42;
    ev = et::evaluateAutoBypassDecision(cfg, QStringLiteral("auto"), env);
    ET_ASSERT(ev.action == et::AutoBypassAction::Standby && ev.state == QLatin1String("standby"));

    // 6. Probe-any mode: 1 of 2 reachable -> Standby
    cfg.probeAllAnchors = false;
    env.probeResults[1].reachable = false;
    ev = et::evaluateAutoBypassDecision(cfg, QStringLiteral("auto"), env);
    ET_ASSERT(ev.action == et::AutoBypassAction::Standby && ev.state == QLatin1String("standby"));

    // 7. Workshop / external network: 0 reachable -> Active
    env.probeResults[0].reachable = false;
    ev = et::evaluateAutoBypassDecision(cfg, QStringLiteral("auto"), env);
    ET_ASSERT(ev.action == et::AutoBypassAction::Active && ev.state == QLatin1String("active"));

    // 8. Manual overrides take precedence
    env.probeResults[0].reachable = true;
    env.probeResults[1].reachable = true;
    ev = et::evaluateAutoBypassDecision(cfg, QStringLiteral("force_on"), env);
    ET_ASSERT(ev.action == et::AutoBypassAction::Active && ev.state == QLatin1String("forced_on"));

    env.probeResults[0].reachable = false;
    env.probeResults[1].reachable = false;
    ev = et::evaluateAutoBypassDecision(cfg, QStringLiteral("force_off"), env);
    ET_ASSERT(ev.action == et::AutoBypassAction::Standby && ev.state == QLatin1String("forced_off"));
}

void testOptionalLiveFfiParseConfig()
{
    const QString dllDir = qEnvironmentVariable("EASYTIER_FFI_DLL_DIR").trimmed();
    if (dllDir.isEmpty()) {
        std::cout << "[SKIP] EASYTIER_FFI_DLL_DIR not set; skipping live easytier_ffi.dll test.\n";
        return;
    }

    et::EasyTierFfiBridge bridge;
    QString err;
    ET_ASSERT_MSG(bridge.load(dllDir, &err), err);
    ET_ASSERT(bridge.isLoaded());
    ET_ASSERT(bridge.loadError().isEmpty());

    const QString defToml = et::generateTomlFromProfile(et::defaultProfile(QStringLiteral("ffi-def")));
    ET_ASSERT_MSG(bridge.parseConfig(defToml, &err), err);

    const QString fullToml = et::generateTomlFromProfile(makeComplexProfile());
    ET_ASSERT_MSG(bridge.parseConfig(fullToml, &err), err);

    et::NetworkProfile cred = et::defaultProfile(QStringLiteral("ffi-cred"));
    cred.useCredentialMode = true;
    ET_ASSERT_MSG(bridge.parseConfig(et::generateTomlFromProfile(cred), &err), err);

    QString invalidErr;
    const bool invalidOk = bridge.parseConfig(
        QStringLiteral("dhcp = \"not_a_cidr\"\n[flags]\nunknown_flag = 123\n"), &invalidErr);
    ET_ASSERT(!invalidOk);
    ET_ASSERT(!invalidErr.isEmpty());
}

void testThemeObjectV040Palette()
{
    et::ThemeObject theme;

    // Dark theme: FlClash 4-level neutral surfaces + EasyTier emerald teal (#2DD4BF)
    theme.update(et::ThemeData::fromAppearance(QStringLiteral("zh"), QStringLiteral("dark"), QJsonObject{}));
    ET_ASSERT(theme.dark());
    ET_ASSERT(theme.page() == QColor(QStringLiteral("#FF111317")));
    ET_ASSERT(theme.sidebarBackground() == QColor(QStringLiteral("#FF16181D")));
    ET_ASSERT(theme.surface() == QColor(QStringLiteral("#FF1D2026")));
    ET_ASSERT(theme.cardSurface() == QColor(QStringLiteral("#FF262A32")));
    ET_ASSERT(theme.insetSurface() == QColor(QStringLiteral("#FF303540")));
    ET_ASSERT(theme.accent() == QColor(QStringLiteral("#FF2DD4BF")));

    // Light theme: FlClash 4-level neutral surfaces + EasyTier emerald teal (#0D9488)
    theme.update(et::ThemeData::fromAppearance(QStringLiteral("zh"), QStringLiteral("light"), QJsonObject{}));
    ET_ASSERT(!theme.dark());
    ET_ASSERT(theme.page() == QColor(QStringLiteral("#FFECEEF2")));
    ET_ASSERT(theme.sidebarBackground() == QColor(QStringLiteral("#FFE4E7EC")));
    ET_ASSERT(theme.surface() == QColor(QStringLiteral("#FFFAFBFD")));
    ET_ASSERT(theme.cardSurface() == QColor(QStringLiteral("#FFF0F2F6")));
    ET_ASSERT(theme.insetSurface() == QColor(QStringLiteral("#FFE5E8EE")));
    ET_ASSERT(theme.accent() == QColor(QStringLiteral("#FF0D9488")));

    // Typography & new FlClash tokens
    ET_ASSERT(theme.fontSizeCaption() >= 12);
    ET_ASSERT(theme.fontSizeSmall() >= theme.fontSizeCaption());
    ET_ASSERT(theme.fontSizeBody() >= theme.fontSizeSmall());
    ET_ASSERT(theme.fontSizeTitle() >= theme.fontSizeBody());
    ET_ASSERT(theme.fontSizeHero() >= theme.fontSizeTitle());
    ET_ASSERT(theme.insetSurface().isValid());
    ET_ASSERT(theme.hairline().isValid() && theme.hairline().alpha() > 0);
    ET_ASSERT(theme.accentSoft().isValid() && theme.accentSoft().alpha() > 0);
    ET_ASSERT(theme.cardShadow().isValid() && theme.cardShadow().alpha() > 0);
    ET_ASSERT(theme.delayGood().isValid());
    ET_ASSERT(theme.delayWarn().isValid());
    ET_ASSERT(theme.delayBad().isValid());
}

} // namespace

int main(int argc, char* argv[])
{
    QCoreApplication app(argc, argv);

    testDefaultProfileAndTomlRoundTrip();
    testComplexTomlAndRawModePreservation();
    testRunningInfoAndVpnPortalJsonParsing();
    testProfileListAndRemoteConfigJsonRoundTrip();
    testAutoBypassModelsAndDecisionEngine();
    testThemeObjectV040Palette();
    testOptionalLiveFfiParseConfig();

    if (g_failures > 0) {
        std::cerr << "CoreTests FAILED with " << g_failures << " failure(s).\n";
        return EXIT_FAILURE;
    }
    std::cout << "CoreTests PASSED (all test suites succeeded).\n";
    return EXIT_SUCCESS;
}
