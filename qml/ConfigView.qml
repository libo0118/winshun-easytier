import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: configRoot

    signal switchToTomlRequested()

    property bool dirty: false
    property bool loadingDraft: false
    property bool advancedExpanded: false
    property bool showSecret: false
    property string validationMsg: ""
    property bool validationOk: true

    // Draft metadata & reactive state
    property string dInstanceId: ""
    property bool dDesiredEnabled: false
    property bool dRawTomlMode: false
    property string dRawToml: ""
    property string dNetworkingMethod: "public"
    property bool dUseCredentialMode: false
    property bool dDhcp: true
    property var dPeerUrls: []
    property var dListenerUrls: []
    property var dMappedListeners: []
    property var dProxyCidrs: []
    property bool dEnableManualRoutes: false
    property var dRoutes: []
    property var dExitNodes: []
    property bool dEnableSocks5: false
    property bool dEnableVpnPortal: false
    property var dPortForwards: []

    // 20 Core Boolean Flags
    property bool dEnableEncryption: true
    property bool dEnableIpv6: true
    property bool dLatencyFirst: false
    property bool dEnableExitNode: false
    property bool dNoTun: false
    property bool dUseSmoltcp: false
    property bool dDisableP2p: false
    property bool dP2pOnly: false
    property bool dRelayAllPeerRpc: false
    property bool dDisableUdpHolePunching: false
    property bool dDisableTcpHolePunching: false
    property bool dDisableSymHolePunching: false
    property bool dMultiThread: true
    property bool dBindDevice: true
    property bool dEnableKcpProxy: false
    property bool dEnableQuicProxy: false
    property bool dAcceptDns: false
    property bool dPrivateMode: false
    property bool dProxyForwardBySystem: false
    property bool dEnableUdpFec: false

    readonly property var protocolOptions: ["tcp", "udp", "wg", "ws", "wss"]
    readonly property var encryptionOptions: [
        "aes-gcm", "aes-256-gcm", "chacha20", "xor",
        "openssl-aes128-gcm", "openssl-aes256-gcm", "openssl-chacha20"
    ]
    readonly property var compressOptions: ["None", "Zstd", "Lzo"]
    readonly property var compressLabels: ["不压缩 (None)", "Zstd 压缩", "Lzo 压缩"]

    component FlagCheck: Item {
        id: fcWrap
        property string text: ""
        property bool flagValue: false
        signal flagToggled(bool v)
        implicitWidth: fcInner.implicitWidth
        implicitHeight: fcInner.implicitHeight

        UiControls.EtCheckBox {
            id: fcInner
            anchors.fill: parent
            text: fcWrap.text
            checked: fcWrap.flagValue
            onToggled: {
                const v = fcInner.checked
                fcInner.checked = Qt.binding(function() { return fcWrap.flagValue })
                fcWrap.flagToggled(v)
            }
        }
    }

    component FlagSwitch: Item {
        id: fsWrap
        property string text: ""
        property bool switchValue: false
        signal switchToggled(bool v)
        implicitWidth: fsInner.implicitWidth
        implicitHeight: fsInner.implicitHeight

        UiControls.EtSwitch {
            id: fsInner
            anchors.fill: parent
            text: fsWrap.text
            checked: fsWrap.switchValue
            onToggled: {
                const v = fsInner.checked
                fsInner.checked = Qt.binding(function() { return fsWrap.switchValue })
                fsWrap.switchToggled(v)
            }
        }
    }

    function markDirty() {
        if (!loadingDraft) {
            dirty = true
            validationMsg = ""
        }
    }

    function cloneStringArray(src) {
        const out = []
        if (!src || src.length === undefined) return out
        for (let i = 0; i < src.length; ++i) {
            out.push(String(src[i]))
        }
        return out
    }

    function clonePortForwards(src) {
        const out = []
        if (!src || src.length === undefined) return out
        for (let i = 0; i < src.length; ++i) {
            const item = src[i] || {}
            out.push({
                proto: item.proto ? String(item.proto) : "tcp",
                bindAddr: item.bindAddr ? String(item.bindAddr) : "",
                dstAddr: item.dstAddr ? String(item.dstAddr) : ""
            })
        }
        return out
    }

    function selectComboValue(combo, options, rawValue) {
        const target = String(rawValue || "").toLowerCase()
        for (let i = 0; i < options.length; ++i) {
            if (String(options[i]).toLowerCase() === target) {
                combo.currentIndex = i
                return
            }
        }
        combo.currentIndex = 0
    }

    function syncFromSelectedProfile() {
        loadingDraft = true
        const p = controller.selectedProfile || {}
        dInstanceId = p.instanceId ? String(p.instanceId) : ""
        dDesiredEnabled = Boolean(p.desiredEnabled)
        dRawTomlMode = Boolean(p.rawTomlMode)
        dRawToml = p.rawToml ? String(p.rawToml) : ""

        const m = p.networkingMethod ? String(p.networkingMethod).toLowerCase() : "public"
        dNetworkingMethod = (m === "manual" || m === "standalone") ? m : "public"

        instanceNameField.text = p.instanceName ? String(p.instanceName) : "default"
        networkNameField.text = p.networkName !== undefined ? String(p.networkName) : "easytier"
        networkSecretField.text = p.networkSecret !== undefined ? String(p.networkSecret) : ""
        credentialFileField.text = p.credentialFile ? String(p.credentialFile) : ""
        dUseCredentialMode = Boolean(p.useCredentialMode)

        hostnameField.text = p.hostname ? String(p.hostname) : ""
        dDhcp = p.dhcp !== undefined ? Boolean(p.dhcp) : true
        ipv4Field.text = p.ipv4 ? String(p.ipv4) : ""
        networkLengthField.text = String(p.networkLength !== undefined ? Number(p.networkLength) : 24)

        publicServerField.text = p.publicServerUrl !== undefined
            ? String(p.publicServerUrl)
            : "tcp://public.easytier.cn:11010"
        dPeerUrls = cloneStringArray(p.peerUrls)
        dListenerUrls = cloneStringArray(p.listenerUrls)
        dMappedListeners = cloneStringArray(p.mappedListeners)
        dProxyCidrs = cloneStringArray(p.proxyCidrs)
        dEnableManualRoutes = Boolean(p.enableManualRoutes)
        dRoutes = cloneStringArray(p.routes)
        dExitNodes = cloneStringArray(p.exitNodes)

        dEnableSocks5 = Boolean(p.enableSocks5)
        socks5Field.text = p.socks5Proxy !== undefined ? String(p.socks5Proxy) : "socks5://0.0.0.0:1080"
        devNameField.text = p.devName ? String(p.devName) : ""

        dEnableVpnPortal = Boolean(p.enableVpnPortal)
        vpnListenField.text = p.vpnPortalListen !== undefined ? String(p.vpnPortalListen) : "0.0.0.0:22022"
        vpnClientNetField.text = p.vpnPortalClientNetwork !== undefined
            ? String(p.vpnPortalClientNetwork)
            : "10.14.14.2/24"
        dPortForwards = clonePortForwards(p.portForwards)

        mtuField.text = String(p.mtu !== undefined ? Number(p.mtu) : 1380)
        selectComboValue(defaultProtoCombo, protocolOptions, p.defaultProtocol || "tcp")
        selectComboValue(encAlgoCombo, encryptionOptions, p.encryptionAlgorithm || "aes-gcm")
        selectComboValue(compressCombo, compressOptions, p.dataCompressAlgo || "None")
        relayWhitelistField.text = p.relayNetworkWhitelist !== undefined
            ? String(p.relayNetworkWhitelist)
            : "*"

        dEnableEncryption = p.enableEncryption !== undefined ? Boolean(p.enableEncryption) : true
        dEnableIpv6 = p.enableIpv6 !== undefined ? Boolean(p.enableIpv6) : true
        dLatencyFirst = Boolean(p.latencyFirst)
        dEnableExitNode = Boolean(p.enableExitNode)
        dNoTun = Boolean(p.noTun)
        dUseSmoltcp = Boolean(p.useSmoltcp)
        dDisableP2p = Boolean(p.disableP2p)
        dP2pOnly = Boolean(p.p2pOnly)
        dRelayAllPeerRpc = Boolean(p.relayAllPeerRpc)
        dDisableUdpHolePunching = Boolean(p.disableUdpHolePunching)
        dDisableTcpHolePunching = Boolean(p.disableTcpHolePunching)
        dDisableSymHolePunching = Boolean(p.disableSymHolePunching)
        dMultiThread = p.multiThread !== undefined ? Boolean(p.multiThread) : true
        dBindDevice = p.bindDevice !== undefined ? Boolean(p.bindDevice) : true
        dEnableKcpProxy = Boolean(p.enableKcpProxy)
        dEnableQuicProxy = Boolean(p.enableQuicProxy)
        dAcceptDns = Boolean(p.acceptDns)
        dPrivateMode = Boolean(p.privateMode)
        dProxyForwardBySystem = Boolean(p.proxyForwardBySystem)
        dEnableUdpFec = Boolean(p.enableUdpFec)

        dirty = false
        validationMsg = ""
        loadingDraft = false
    }

    function addPortForward() {
        const bind = pfBindField.text.trim()
        const dst = pfDstField.text.trim()
        if (bind.length === 0 || dst.length === 0) {
            return
        }
        const proto = pfProtoCombo.currentIndex === 1 ? "udp" : "tcp"
        const next = clonePortForwards(dPortForwards)
        next.push({ proto: proto, bindAddr: bind, dstAddr: dst })
        dPortForwards = next
        pfBindField.text = ""
        pfDstField.text = ""
        markDirty()
    }

    function removePortForward(idx) {
        const next = []
        const src = Array.isArray(dPortForwards) ? dPortForwards : []
        for (let i = 0; i < src.length; ++i) {
            if (i !== idx) next.push(src[i])
        }
        dPortForwards = next
        markDirty()
    }

    function buildProfileMap() {
        const netLenParsed = parseInt(networkLengthField.text.trim(), 10)
        const netLen = (!isNaN(netLenParsed) && netLenParsed >= 1 && netLenParsed <= 32) ? netLenParsed : 24
        const mtuParsed = parseInt(mtuField.text.trim(), 10)
        const mtuVal = (!isNaN(mtuParsed) && mtuParsed >= 576 && mtuParsed <= 65535) ? mtuParsed : 1380

        return {
            instanceId: dInstanceId,
            instanceName: instanceNameField.text.trim().length > 0 ? instanceNameField.text.trim() : "default",
            desiredEnabled: dDesiredEnabled,
            rawTomlMode: dRawTomlMode,
            rawToml: dRawToml,
            networkingMethod: dNetworkingMethod,
            networkName: networkNameField.text.trim(),
            networkSecret: networkSecretField.text,
            credentialFile: credentialFileField.text.trim(),
            useCredentialMode: dUseCredentialMode,
            hostname: hostnameField.text.trim(),
            dhcp: dDhcp,
            ipv4: ipv4Field.text.trim(),
            networkLength: netLen,
            publicServerUrl: publicServerField.text.trim(),
            peerUrls: cloneStringArray(dPeerUrls),
            listenerUrls: cloneStringArray(dListenerUrls),
            mappedListeners: cloneStringArray(dMappedListeners),
            proxyCidrs: cloneStringArray(dProxyCidrs),
            enableManualRoutes: dEnableManualRoutes,
            routes: cloneStringArray(dRoutes),
            exitNodes: cloneStringArray(dExitNodes),
            enableSocks5: dEnableSocks5,
            socks5Proxy: socks5Field.text.trim(),
            devName: devNameField.text.trim(),
            enableVpnPortal: dEnableVpnPortal,
            vpnPortalListen: vpnListenField.text.trim(),
            vpnPortalClientNetwork: vpnClientNetField.text.trim(),
            portForwards: clonePortForwards(dPortForwards),
            mtu: mtuVal,
            defaultProtocol: protocolOptions[Math.max(0, defaultProtoCombo.currentIndex)],
            encryptionAlgorithm: encryptionOptions[Math.max(0, encAlgoCombo.currentIndex)],
            enableEncryption: dEnableEncryption,
            enableIpv6: dEnableIpv6,
            latencyFirst: dLatencyFirst,
            enableExitNode: dEnableExitNode,
            noTun: dNoTun,
            useSmoltcp: dUseSmoltcp,
            relayNetworkWhitelist: relayWhitelistField.text.trim(),
            disableP2p: dDisableP2p,
            p2pOnly: dP2pOnly,
            relayAllPeerRpc: dRelayAllPeerRpc,
            disableUdpHolePunching: dDisableUdpHolePunching,
            disableTcpHolePunching: dDisableTcpHolePunching,
            disableSymHolePunching: dDisableSymHolePunching,
            multiThread: dMultiThread,
            bindDevice: dBindDevice,
            enableKcpProxy: dEnableKcpProxy,
            enableQuicProxy: dEnableQuicProxy,
            acceptDns: dAcceptDns,
            privateMode: dPrivateMode,
            proxyForwardBySystem: dProxyForwardBySystem,
            enableUdpFec: dEnableUdpFec,
            dataCompressAlgo: compressOptions[Math.max(0, compressCombo.currentIndex)]
        }
    }

    function validateDraft() {
        const map = buildProfileMap()
        const toml = controller.generateTomlPreview(map)
        const res = controller.validateToml(toml)
        validationOk = Boolean(res && res.ok)
        validationMsg = validationOk
            ? "配置校验通过（生成的 TOML 符合 EasyTier v2.7.1 规范）"
            : ("校验失败：" + (res && res.error ? String(res.error) : "未知错误"))
    }

    function saveDraft(restartIfRunning) {
        const ok = controller.saveNetworkProfile(buildProfileMap(), restartIfRunning)
        if (ok) {
            dirty = false
            validationOk = true
            validationMsg = restartIfRunning ? "配置已保存并应用" : "配置已保存"
        }
    }

    Component.onCompleted: syncFromSelectedProfile()

    Connections {
        target: controller
        function onSelectionChanged() {
            configRoot.syncFromSelectedProfile()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        ScrollView {
            id: configScroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 6 }

            Item {
                width: configScroll.availableWidth
                implicitHeight: configCol.implicitHeight + 8

                ColumnLayout {
                    id: configCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.rightMargin: 8
                    spacing: 12

                    // Raw TOML Mode Notice Banner
                    Rectangle {
                        visible: configRoot.dRawTomlMode
                        Layout.fillWidth: true
                        implicitHeight: rawBannerRow.implicitHeight + 16
                        color: theme.infoBg
                        radius: theme.cardRadius
                        border.width: 1
                        border.color: theme.infoBorder

                        RowLayout {
                            id: rawBannerRow
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: "当前网络启用了「原始 TOML 模式」，运行时将直接使用 TOML 源码。如需改为表单驱动，请切换回表单模式。"
                                color: theme.infoText
                                font.pixelSize: theme.fontSizeSmall
                                wrapMode: Text.WordWrap
                            }

                            UiControls.EtButton {
                                compact: true
                                text: "前往 TOML"
                                onClicked: configRoot.switchToTomlRequested()
                            }

                            UiControls.EtButton {
                                compact: true
                                text: "切回表单模式"
                                onClicked: {
                                    configRoot.dRawTomlMode = false
                                    configRoot.markDirty()
                                }
                            }
                        }
                    }

                    // Basic Configuration Card
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: basicCol.implicitHeight + 24
                        color: theme.surface
                        radius: theme.cardRadius
                        border.width: 1
                        border.color: theme.softBorder

                        ColumnLayout {
                            id: basicCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 12
                            spacing: 10

                            Text {
                                Layout.fillWidth: true
                                text: "基础组网配置"
                                color: theme.text
                                font.pixelSize: theme.fontSizeSection
                                font.weight: Font.DemiBold
                            }

                            // Networking Method Segmented Selector
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 5

                                Text {
                                    text: "组网方式"
                                    color: theme.subtext
                                    font.pixelSize: theme.fontSizeSmall
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    UiControls.EtButton {
                                        Layout.fillWidth: true; Layout.preferredWidth: 1
                                        primaryStyle: configRoot.dNetworkingMethod === "public"
                                        text: "公共服务器"
                                        onClicked: { configRoot.dNetworkingMethod = "public"; configRoot.markDirty() }
                                    }
                                    UiControls.EtButton {
                                        Layout.fillWidth: true; Layout.preferredWidth: 1
                                        primaryStyle: configRoot.dNetworkingMethod === "manual"
                                        text: "手动指定 Peer"
                                        onClicked: { configRoot.dNetworkingMethod = "manual"; configRoot.markDirty() }
                                    }
                                    UiControls.EtButton {
                                        Layout.fillWidth: true; Layout.preferredWidth: 1
                                        primaryStyle: configRoot.dNetworkingMethod === "standalone"
                                        text: "独立模式"
                                        onClicked: { configRoot.dNetworkingMethod = "standalone"; configRoot.markDirty() }
                                    }
                                }
                            }

                            // Instance Name & Hostname
                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 12
                                rowSpacing: 8

                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.preferredWidth: 1
                                    spacing: 4
                                    Text { text: "实例名称 (instance_name)"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
                                    UiControls.EtTextField {
                                        id: instanceNameField
                                        Layout.fillWidth: true
                                        placeholderText: "default"
                                        onTextEdited: configRoot.markDirty()
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.preferredWidth: 1
                                    spacing: 4
                                    Text { text: "主机名 (hostname)"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
                                    UiControls.EtTextField {
                                        id: hostnameField
                                        Layout.fillWidth: true
                                        placeholderText: "留空则使用本机计算机名"
                                        onTextEdited: configRoot.markDirty()
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.preferredWidth: 1
                                    spacing: 4
                                    Text { text: "网络名称 (network_name)"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
                                    UiControls.EtTextField {
                                        id: networkNameField
                                        Layout.fillWidth: true
                                        placeholderText: "easytier"
                                        onTextEdited: configRoot.markDirty()
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.preferredWidth: 1
                                    spacing: 4
                                    Text {
                                        text: configRoot.dUseCredentialMode ? "Credential 凭据文件路径" : "网络密钥 (network_secret)"
                                        color: theme.subtext
                                        font.pixelSize: theme.fontSizeCaption
                                    }

                                    RowLayout {
                                        visible: !configRoot.dUseCredentialMode
                                        Layout.fillWidth: true
                                        spacing: 6

                                        UiControls.EtTextField {
                                            id: networkSecretField
                                            Layout.fillWidth: true
                                            echoMode: configRoot.showSecret ? TextInput.Normal : TextInput.Password
                                            placeholderText: "输入共享密钥（可留空）"
                                            onTextEdited: configRoot.markDirty()
                                        }

                                        UiControls.EtButton {
                                            compact: true
                                            implicitHeight: 32
                                            text: configRoot.showSecret ? "隐藏" : "显示"
                                            onClicked: configRoot.showSecret = !configRoot.showSecret
                                        }
                                    }

                                    UiControls.EtTextField {
                                        id: credentialFileField
                                        visible: configRoot.dUseCredentialMode
                                        Layout.fillWidth: true
                                        monoFont: true
                                        placeholderText: "例如 C:\\path\\to\\credential.json"
                                        onTextEdited: configRoot.markDirty()
                                    }
                                }
                            }

                            FlagSwitch {
                                text: "启用 Credential 凭据文件认证（安全模式，省略共享密钥）"
                                switchValue: configRoot.dUseCredentialMode
                                onSwitchToggled: (v) => { configRoot.dUseCredentialMode = v; configRoot.markDirty() }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: theme.softBorder
                            }

                            // Virtual IPv4 & DHCP
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                FlagSwitch {
                                    text: "DHCP 自动分配 IPv4"
                                    switchValue: configRoot.dDhcp
                                    onSwitchToggled: (v) => { configRoot.dDhcp = v; configRoot.markDirty() }
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    visible: !configRoot.dDhcp
                                    text: "静态 IPv4 / 前缀:"
                                    color: theme.subtext
                                    font.pixelSize: theme.fontSizeCaption
                                }

                                UiControls.EtTextField {
                                    id: ipv4Field
                                    visible: !configRoot.dDhcp
                                    Layout.preferredWidth: 150
                                    monoFont: true
                                    placeholderText: "10.126.126.1"
                                    onTextEdited: configRoot.markDirty()
                                }

                                Text {
                                    visible: !configRoot.dDhcp
                                    text: "/"
                                    color: theme.subtext
                                    font.pixelSize: theme.fontSizeBody
                                }

                                UiControls.EtTextField {
                                    id: networkLengthField
                                    visible: !configRoot.dDhcp
                                    Layout.preferredWidth: 54
                                    monoFont: true
                                    maximumLength: 2
                                    inputMethodHints: Qt.ImhDigitsOnly
                                    placeholderText: "24"
                                    onTextEdited: configRoot.markDirty()
                                }
                            }

                            // Public Server URL (when networkingMethod === "public")
                            ColumnLayout {
                                visible: configRoot.dNetworkingMethod === "public"
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: "公共服务器地址 (Public Server URL)"
                                    color: theme.subtext
                                    font.pixelSize: theme.fontSizeCaption
                                }

                                UiControls.EtTextField {
                                    id: publicServerField
                                    Layout.fillWidth: true
                                    monoFont: true
                                    placeholderText: "tcp://public.easytier.cn:11010"
                                    onTextEdited: configRoot.markDirty()
                                }

                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    UiControls.EtButton {
                                        compact: true
                                        text: "默认官方 CN"
                                        onClicked: {
                                            publicServerField.text = "tcp://public.easytier.cn:11010"
                                            configRoot.markDirty()
                                        }
                                    }
                                    UiControls.EtButton {
                                        compact: true
                                        text: "公共节点 TOP"
                                        onClicked: {
                                            publicServerField.text = "tcp://public.easytier.top:11010"
                                            configRoot.markDirty()
                                        }
                                    }
                                }
                            }

                            // Manual Peer URLs (when networkingMethod === "manual")
                            ColumnLayout {
                                visible: configRoot.dNetworkingMethod === "manual"
                                Layout.fillWidth: true
                                spacing: 5

                                Text {
                                    text: "手动对等节点列表 ([[peer]] uri)"
                                    color: theme.subtext
                                    font.pixelSize: theme.fontSizeCaption
                                }

                                UiControls.EtStringListEditor {
                                    Layout.fillWidth: true
                                    items: configRoot.dPeerUrls
                                    placeholderText: "如 tcp://1.2.3.4:11010 或 udp://example.com:11010"
                                    addButtonText: "+ 添加节点"
                                    emptyHint: "尚未添加对等节点 URL"
                                    presets: ["tcp://public.easytier.cn:11010", "udp://127.0.0.1:11010"]
                                    onListEdited: (arr) => { configRoot.dPeerUrls = arr; configRoot.markDirty() }
                                }
                            }

                            // Standalone notice
                            Rectangle {
                                visible: configRoot.dNetworkingMethod === "standalone"
                                Layout.fillWidth: true
                                implicitHeight: standTxt.implicitHeight + 14
                                color: theme.cardSurface
                                radius: theme.controlRadius
                                border.width: 1
                                border.color: theme.softBorder

                                Text {
                                    id: standTxt
                                    anchors.left: parent.left; anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: 10; anchors.rightMargin: 10
                                    text: "独立模式不会主动连接任何公共服务器或 Peer，仅监听本地端口等待其他节点连入（可在下方高级配置调整监听 URL）。"
                                    color: theme.subtext
                                    font.pixelSize: theme.fontSizeSmall
                                    wrapMode: Text.WordWrap
                                }
                            }
                        }
                    }

                    // Collapsible Advanced Configuration Card
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: advCardCol.implicitHeight + 24
                        color: theme.surface
                        radius: theme.cardRadius
                        border.width: 1
                        border.color: theme.softBorder

                        ColumnLayout {
                            id: advCardCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 12
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    Layout.fillWidth: true
                                    text: "高级配置（监听、子网代理、端口转发、VPN Portal 与核心 Flags）"
                                    color: theme.text
                                    font.pixelSize: theme.fontSizeSection
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                UiControls.EtButton {
                                    compact: true
                                    text: configRoot.advancedExpanded ? "收起高级项 ▴" : "展开高级项 ▾"
                                    onClicked: configRoot.advancedExpanded = !configRoot.advancedExpanded
                                }
                            }

                            ColumnLayout {
                                visible: configRoot.advancedExpanded
                                Layout.fillWidth: true
                                spacing: 14

                                // Listeners & Mapped Listeners
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Text { text: "本地监听 URL (listeners)"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold }
                                    UiControls.EtStringListEditor {
                                        Layout.fillWidth: true
                                        items: configRoot.dListenerUrls
                                        placeholderText: "如 tcp://0.0.0.0:11010、udp://0.0.0.0:11010、wg://0.0.0.0:11011"
                                        emptyHint: "未设置监听地址（仅主动外连）"
                                        presets: ["tcp://0.0.0.0:11010", "udp://0.0.0.0:11010", "wg://0.0.0.0:11011", "ws://0.0.0.0:11011"]
                                        onListEdited: (arr) => { configRoot.dListenerUrls = arr; configRoot.markDirty() }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Text { text: "公网映射监听地址 (mapped_listeners)"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold }
                                    UiControls.EtStringListEditor {
                                        Layout.fillWidth: true
                                        items: configRoot.dMappedListeners
                                        placeholderText: "如 tcp://1.2.3.4:11010（端口映射后的公网可达地址）"
                                        emptyHint: "未配置公网映射监听地址"
                                        onListEdited: (arr) => { configRoot.dMappedListeners = arr; configRoot.markDirty() }
                                    }
                                }

                                // Subnet Proxy CIDRs, Routes, Exit Nodes
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Text { text: "子网代理 CIDR ([[proxy_network]]，支持 原CIDR->映射CIDR)"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold }
                                    UiControls.EtStringListEditor {
                                        Layout.fillWidth: true
                                        items: configRoot.dProxyCidrs
                                        placeholderText: "如 192.168.1.0/24 或 192.168.1.0/24->10.10.1.0/24"
                                        emptyHint: "未配置子网代理 CIDR"
                                        onListEdited: (arr) => { configRoot.dProxyCidrs = arr; configRoot.markDirty() }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    FlagSwitch {
                                        text: "手动指定静态路由 (routes)"
                                        switchValue: configRoot.dEnableManualRoutes
                                        onSwitchToggled: (v) => { configRoot.dEnableManualRoutes = v; configRoot.markDirty() }
                                    }
                                    UiControls.EtStringListEditor {
                                        visible: configRoot.dEnableManualRoutes
                                        Layout.fillWidth: true
                                        items: configRoot.dRoutes
                                        placeholderText: "如 192.168.10.0/24"
                                        emptyHint: "未配置手动路由 CIDR"
                                        onListEdited: (arr) => { configRoot.dRoutes = arr; configRoot.markDirty() }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Text { text: "出口节点虚拟 IP 列表 (exit_nodes)"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold }
                                    UiControls.EtStringListEditor {
                                        Layout.fillWidth: true
                                        items: configRoot.dExitNodes
                                        placeholderText: "如 10.126.126.1"
                                        emptyHint: "未指定出口节点"
                                        onListEdited: (arr) => { configRoot.dExitNodes = arr; configRoot.markDirty() }
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: theme.softBorder }

                                // DevName, SOCKS5 Proxy & VPN Portal
                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 2
                                    columnSpacing: 12
                                    rowSpacing: 8

                                    ColumnLayout {
                                        Layout.fillWidth: true; Layout.preferredWidth: 1
                                        spacing: 4
                                        Text { text: "虚拟网卡名称 (dev_name)"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
                                        UiControls.EtTextField {
                                            id: devNameField
                                            Layout.fillWidth: true
                                            placeholderText: "留空自动命名（如 et_xxx）"
                                            onTextEdited: configRoot.markDirty()
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true; Layout.preferredWidth: 1
                                        spacing: 4
                                        FlagSwitch {
                                            text: "启用 SOCKS5 代理 (socks5_proxy)"
                                            switchValue: configRoot.dEnableSocks5
                                            onSwitchToggled: (v) => { configRoot.dEnableSocks5 = v; configRoot.markDirty() }
                                        }
                                        UiControls.EtTextField {
                                            id: socks5Field
                                            Layout.fillWidth: true
                                            enabled: configRoot.dEnableSocks5
                                            monoFont: true
                                            placeholderText: "socks5://0.0.0.0:1080"
                                            onTextEdited: configRoot.markDirty()
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    FlagSwitch {
                                        text: "启用 WireGuard VPN Portal 服务端 (vpn_portal_config)"
                                        switchValue: configRoot.dEnableVpnPortal
                                        onSwitchToggled: (v) => { configRoot.dEnableVpnPortal = v; configRoot.markDirty() }
                                    }

                                    GridLayout {
                                        visible: configRoot.dEnableVpnPortal
                                        Layout.fillWidth: true
                                        columns: 2
                                        columnSpacing: 12

                                        ColumnLayout {
                                            Layout.fillWidth: true; Layout.preferredWidth: 1
                                            spacing: 4
                                            Text { text: "WireGuard 监听地址 (wireguard_listen)"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
                                            UiControls.EtTextField {
                                                id: vpnListenField
                                                Layout.fillWidth: true
                                                monoFont: true
                                                placeholderText: "0.0.0.0:22022"
                                                onTextEdited: configRoot.markDirty()
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true; Layout.preferredWidth: 1
                                            spacing: 4
                                            Text { text: "客户端虚拟 IP / 网段"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
                                            UiControls.EtTextField {
                                                id: vpnClientNetField
                                                Layout.fillWidth: true
                                                monoFont: true
                                                placeholderText: "10.14.14.2/24"
                                                onTextEdited: configRoot.markDirty()
                                            }
                                        }
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: theme.softBorder }

                                // Port Forwarding Dynamic Table
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        text: "端口转发规则 ([[port_forward]]：proto / bind_addr / dst_addr)"
                                        color: theme.subtext
                                        font.pixelSize: theme.fontSizeCaption
                                        font.weight: Font.DemiBold
                                    }

                                    Rectangle {
                                        visible: !Array.isArray(configRoot.dPortForwards) || configRoot.dPortForwards.length === 0
                                        Layout.fillWidth: true
                                        implicitHeight: 32
                                        color: theme.cardSurface
                                        radius: theme.controlRadius
                                        border.width: 1
                                        border.color: theme.softBorder

                                        Text {
                                            anchors.centerIn: parent
                                            text: "未配置端口转发规则"
                                            color: theme.faint
                                            font.pixelSize: theme.fontSizeCaption
                                        }
                                    }

                                    ColumnLayout {
                                        visible: Array.isArray(configRoot.dPortForwards) && configRoot.dPortForwards.length > 0
                                        Layout.fillWidth: true
                                        spacing: 4

                                        Repeater {
                                            model: Array.isArray(configRoot.dPortForwards) ? configRoot.dPortForwards : []
                                            delegate: Rectangle {
                                                required property var modelData
                                                required property int index
                                                Layout.fillWidth: true
                                                implicitHeight: 34
                                                color: theme.cardSurface
                                                radius: theme.controlRadius
                                                border.width: 1
                                                border.color: theme.softBorder

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 8
                                                    anchors.rightMargin: 6
                                                    spacing: 8

                                                    UiControls.EtBadge {
                                                        labelText: String(modelData.proto || "tcp").toUpperCase()
                                                        badgeHeight: 20
                                                        horizontalPad: 7
                                                        bgColor: theme.infoBg
                                                        borderColor: theme.infoBorder
                                                        textColor: theme.infoText
                                                        hasBorder: true
                                                        boldText: true
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: String(modelData.bindAddr || "") + "  →  " + String(modelData.dstAddr || "")
                                                        color: theme.text
                                                        font.pixelSize: theme.fontSizeSmall
                                                        font.family: "Consolas"
                                                        elide: Text.ElideMiddle
                                                    }

                                                    UiControls.EtButton {
                                                        compact: true
                                                        dangerStyle: true
                                                        text: "删除"
                                                        onClicked: configRoot.removePortForward(index)
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        UiControls.EtComboBox {
                                            id: pfProtoCombo
                                            Layout.preferredWidth: 82
                                            model: ["tcp", "udp"]
                                            optionLabels: ["TCP", "UDP"]
                                        }

                                        UiControls.EtTextField {
                                            id: pfBindField
                                            Layout.fillWidth: true; Layout.preferredWidth: 1
                                            monoFont: true
                                            placeholderText: "本地监听 (如 0.0.0.0:8080)"
                                            Keys.onReturnPressed: configRoot.addPortForward()
                                        }

                                        Text {
                                            text: "→"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeBody
                                        }

                                        UiControls.EtTextField {
                                            id: pfDstField
                                            Layout.fillWidth: true; Layout.preferredWidth: 1
                                            monoFont: true
                                            placeholderText: "目标地址 (如 10.126.126.2:80)"
                                            Keys.onReturnPressed: configRoot.addPortForward()
                                        }

                                        UiControls.EtButton {
                                            text: "+ 添加"
                                            enabled: pfBindField.text.trim().length > 0 && pfDstField.text.trim().length > 0
                                            onClicked: configRoot.addPortForward()
                                        }
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: theme.softBorder }

                                // Transport, Encryption & Compression Parameters
                                Text {
                                    text: "传输协议、加密与压缩参数 ([flags])"
                                    color: theme.subtext
                                    font.pixelSize: theme.fontSizeCaption
                                    font.weight: Font.DemiBold
                                }

                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 2
                                    columnSpacing: 12
                                    rowSpacing: 8

                                    ColumnLayout {
                                        Layout.fillWidth: true; Layout.preferredWidth: 1
                                        spacing: 4
                                        Text { text: "MTU (576 ~ 65535)"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
                                        UiControls.EtTextField {
                                            id: mtuField
                                            Layout.fillWidth: true
                                            monoFont: true
                                            maximumLength: 5
                                            inputMethodHints: Qt.ImhDigitsOnly
                                            placeholderText: "1380"
                                            onTextEdited: configRoot.markDirty()
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true; Layout.preferredWidth: 1
                                        spacing: 4
                                        Text { text: "默认传输协议 (default_protocol)"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
                                        UiControls.EtComboBox {
                                            id: defaultProtoCombo
                                            Layout.fillWidth: true
                                            model: configRoot.protocolOptions
                                            onActivated: configRoot.markDirty()
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true; Layout.preferredWidth: 1
                                        spacing: 4
                                        Text { text: "加密算法 (encryption_algorithm)"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
                                        UiControls.EtComboBox {
                                            id: encAlgoCombo
                                            Layout.fillWidth: true
                                            model: configRoot.encryptionOptions
                                            onActivated: configRoot.markDirty()
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true; Layout.preferredWidth: 1
                                        spacing: 4
                                        Text { text: "数据压缩算法 (data_compress_algo)"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
                                        UiControls.EtComboBox {
                                            id: compressCombo
                                            Layout.fillWidth: true
                                            model: configRoot.compressOptions
                                            optionLabels: configRoot.compressLabels
                                            onActivated: configRoot.markDirty()
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    Text { text: "允许转发流量的网络白名单 (relay_network_whitelist，* 表示全部，留空禁用中继)"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
                                    UiControls.EtTextField {
                                        id: relayWhitelistField
                                        Layout.fillWidth: true
                                        monoFont: true
                                        placeholderText: "*"
                                        onTextEdited: configRoot.markDirty()
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: theme.softBorder }

                                // 20 Core Flags Grid
                                Text {
                                    text: "核心功能开关 Flags"
                                    color: theme.subtext
                                    font.pixelSize: theme.fontSizeCaption
                                    font.weight: Font.DemiBold
                                }

                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: configRoot.width >= 720 ? 3 : 2
                                    columnSpacing: 12
                                    rowSpacing: 6

                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "启用通信加密"
                                        flagValue: configRoot.dEnableEncryption
                                        onFlagToggled: (v) => { configRoot.dEnableEncryption = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "启用 IPv6"
                                        flagValue: configRoot.dEnableIpv6
                                        onFlagToggled: (v) => { configRoot.dEnableIpv6 = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "延迟优先路由"
                                        flagValue: configRoot.dLatencyFirst
                                        onFlagToggled: (v) => { configRoot.dLatencyFirst = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "作为出口节点"
                                        flagValue: configRoot.dEnableExitNode
                                        onFlagToggled: (v) => { configRoot.dEnableExitNode = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "无 TUN 网卡模式"
                                        flagValue: configRoot.dNoTun
                                        onFlagToggled: (v) => { configRoot.dNoTun = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "用户态协议栈 (smoltcp)"
                                        flagValue: configRoot.dUseSmoltcp
                                        onFlagToggled: (v) => { configRoot.dUseSmoltcp = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "禁用 P2P 直连"
                                        flagValue: configRoot.dDisableP2p
                                        onFlagToggled: (v) => { configRoot.dDisableP2p = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "仅允许 P2P (p2p_only)"
                                        flagValue: configRoot.dP2pOnly
                                        onFlagToggled: (v) => { configRoot.dP2pOnly = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "转发所有节点 RPC"
                                        flagValue: configRoot.dRelayAllPeerRpc
                                        onFlagToggled: (v) => { configRoot.dRelayAllPeerRpc = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "禁用 UDP 打洞"
                                        flagValue: configRoot.dDisableUdpHolePunching
                                        onFlagToggled: (v) => { configRoot.dDisableUdpHolePunching = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "禁用 TCP 打洞"
                                        flagValue: configRoot.dDisableTcpHolePunching
                                        onFlagToggled: (v) => { configRoot.dDisableTcpHolePunching = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "禁用对称 NAT 打洞"
                                        flagValue: configRoot.dDisableSymHolePunching
                                        onFlagToggled: (v) => { configRoot.dDisableSymHolePunching = v; configRoot.markDirty() }
                                    }

                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "多线程运行时"
                                        flagValue: configRoot.dMultiThread
                                        onFlagToggled: (v) => { configRoot.dMultiThread = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "绑定物理出口网卡"
                                        flagValue: configRoot.dBindDevice
                                        onFlagToggled: (v) => { configRoot.dBindDevice = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "启用 KCP 代理"
                                        flagValue: configRoot.dEnableKcpProxy
                                        onFlagToggled: (v) => { configRoot.dEnableKcpProxy = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "启用 QUIC 代理"
                                        flagValue: configRoot.dEnableQuicProxy
                                        onFlagToggled: (v) => { configRoot.dEnableQuicProxy = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "启用魔法 DNS (accept_dns)"
                                        flagValue: configRoot.dAcceptDns
                                        onFlagToggled: (v) => { configRoot.dAcceptDns = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "私有模式 (private_mode)"
                                        flagValue: configRoot.dPrivateMode
                                        onFlagToggled: (v) => { configRoot.dPrivateMode = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "系统内核转发子网"
                                        flagValue: configRoot.dProxyForwardBySystem
                                        onFlagToggled: (v) => { configRoot.dProxyForwardBySystem = v; configRoot.markDirty() }
                                    }
                                    FlagCheck {
                                        Layout.fillWidth: true
                                        text: "启用 UDP FEC 抗丢包"
                                        flagValue: configRoot.dEnableUdpFec
                                        onFlagToggled: (v) => { configRoot.dEnableUdpFec = v; configRoot.markDirty() }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Bottom Sticky Action Bar
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: actionRow.implicitHeight + 16
            color: theme.surface
            radius: theme.cardRadius
            border.width: 1
            border.color: theme.softBorder

            RowLayout {
                id: actionRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                UiControls.EtBadge {
                    visible: configRoot.dirty
                    labelText: "有未保存修改"
                    bgColor: theme.warningBg
                    borderColor: theme.warningBorder
                    textColor: theme.warningText
                    hasBorder: true
                    boldText: true
                }

                Text {
                    Layout.fillWidth: true
                    text: configRoot.validationMsg
                    color: configRoot.validationOk ? theme.successText : theme.danger
                    font.pixelSize: theme.fontSizeCaption
                    elide: Text.ElideRight
                }

                UiControls.EtButton {
                    text: "校验配置"
                    enabled: !controller.busy && controller.selectedInstanceId.length > 0
                    onClicked: configRoot.validateDraft()
                }

                UiControls.EtButton {
                    text: "保存配置"
                    enabled: !controller.busy && controller.selectedInstanceId.length > 0
                    onClicked: configRoot.saveDraft(false)
                }

                UiControls.EtButton {
                    primaryStyle: true
                    text: "保存并应用"
                    enabled: !controller.busy && controller.selectedInstanceId.length > 0
                    onClicked: configRoot.saveDraft(true)
                }
            }
        }
    }
}
