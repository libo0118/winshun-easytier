import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: configRoot

    Component.onDestruction: controller.setDialogOpen(false)

    // Mode & UI state
    property bool tomlMode: false
    property bool dirty: false
    property bool loadingDraft: false
    property bool advancedExpanded: false
    property bool showSecret: false
    property string validationMsg: ""
    property bool validationOk: true

    // TOML inline editor state
    property bool rawModeEnabled: false
    property bool loadingToml: false
    property bool tomlDirty: false
    property bool tomlValidOk: true
    property string tomlValidationText: ""

    // Draft metadata & reactive state (100% profile schema parity)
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

    readonly property var methodValues: ["public", "manual", "standalone"]
    readonly property var methodLabels: ["公共服务器", "手动节点", "独立组网"]
    readonly property int currentMethodIndex: {
        const idx = methodValues.indexOf(dNetworkingMethod)
        return idx >= 0 ? idx : 0
    }

    readonly property var protocolOptions: ["tcp", "udp", "wg", "ws", "wss"]
    readonly property var encryptionOptions: [
        "aes-gcm", "aes-256-gcm", "chacha20", "xor",
        "openssl-aes128-gcm", "openssl-aes256-gcm", "openssl-chacha20"
    ]
    readonly property var compressOptions: ["None", "Zstd", "Lzo"]
    readonly property var compressLabels: ["不压缩 (None)", "Zstd 压缩", "Lzo 压缩"]

    readonly property string currentInstanceName: {
        const p = controller.selectedProfile || ({})
        if (p.instanceName && String(p.instanceName).length > 0) return String(p.instanceName)
        if (p.networkName && String(p.networkName).length > 0) return String(p.networkName)
        return "未选择实例"
    }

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

    function handleEscape() {
        if (importTextPopup.visible) {
            importTextPopup.close()
            return true
        }
        if (instanceMenu.visible) {
            instanceMenu.close()
            return true
        }
        if (tomlMode) {
            tomlMode = false
            return true
        }
        return false
    }

    function markDirty() {
        if (!loadingDraft) {
            dirty = true
            validationMsg = ""
        }
    }

    function cloneMap(src) {
        const out = {}
        if (!src) return out
        const keys = Object.keys(src)
        for (let i = 0; i < keys.length; ++i) {
            out[keys[i]] = src[keys[i]]
        }
        return out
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
            const item = src[i] || ({})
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
        const p = controller.selectedProfile || ({})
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
        syncTomlFromProfile()
    }

    function syncTomlFromProfile() {
        loadingToml = true
        const p = controller.selectedProfile || ({})
        rawModeEnabled = Boolean(p.rawTomlMode)
        if (rawModeEnabled && p.rawToml && String(p.rawToml).trim().length > 0) {
            tomlArea.text = String(p.rawToml)
        } else {
            tomlArea.text = controller.generateTomlPreview(p)
        }
        tomlDirty = false
        loadingToml = false
        runTomlValidation()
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

    function addPortForward() {
        const bind = pfBindField.text.trim()
        const dst = pfDstField.text.trim()
        if (bind.length === 0 || dst.length === 0) return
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

    function validateDraft() {
        const map = buildProfileMap()
        const toml = controller.generateTomlPreview(map)
        const res = controller.validateToml(toml)
        validationOk = Boolean(res && res.ok)
        validationMsg = validationOk
            ? "配置校验通过"
            : ("校验失败：" + (res && res.error ? String(res.error) : "无效配置"))
    }

    function saveDraft(restartIfRunning) {
        const payload = buildProfileMap()
        payload.rawTomlMode = false
        const ok = controller.saveNetworkProfile(payload, restartIfRunning)
        if (ok) {
            dirty = false
            dRawTomlMode = false
            validationOk = true
            validationMsg = restartIfRunning ? "已保存并应用" : "已保存"
        }
    }

    function runTomlValidation() {
        const txt = tomlArea.text
        if (txt.trim().length === 0) {
            tomlValidOk = false
            tomlValidationText = "TOML 内容为空"
            return false
        }
        const res = controller.validateToml(txt)
        tomlValidOk = Boolean(res && res.ok)
        tomlValidationText = tomlValidOk
            ? "TOML 校验通过"
            : ("校验失败：" + (res && res.error ? String(res.error) : "无效的 TOML"))
        return tomlValidOk
    }

    function regenerateFromForm() {
        const p = buildProfileMap()
        p.rawTomlMode = false
        p.rawToml = ""
        loadingToml = true
        tomlArea.text = controller.generateTomlPreview(p)
        loadingToml = false
        tomlDirty = true
        runTomlValidation()
    }

    function applyTomlToForm() {
        if (!runTomlValidation()) return
        const res = controller.parseTomlToProfileMap(tomlArea.text)
        if (!res || !res.ok || !res.profile) {
            tomlValidOk = false
            tomlValidationText = "解析失败：" + (res && res.error ? String(res.error) : "格式不兼容")
            return
        }
        const cur = controller.selectedProfile || ({})
        const merged = cloneMap(res.profile)
        if (cur.instanceId) merged.instanceId = cur.instanceId
        merged.desiredEnabled = Boolean(cur.desiredEnabled)
        merged.rawToml = tomlArea.text
        if (controller.saveNetworkProfile(merged, false)) {
            tomlDirty = false
            rawModeEnabled = Boolean(merged.rawTomlMode)
            tomlValidationText = merged.rawTomlMode ? "已保留高级原始 TOML 字段" : "已同步到表单"
            tomlMode = false
        }
    }

    function saveToml(restartIfRunning) {
        if (!runTomlValidation()) return
        const cur = controller.selectedProfile || ({})
        let payload = null
        if (rawModeEnabled) {
            payload = cloneMap(cur)
            payload.rawTomlMode = true
            payload.rawToml = tomlArea.text
        } else {
            const parsed = controller.parseTomlToProfileMap(tomlArea.text)
            if (parsed && parsed.ok && parsed.profile) {
                payload = cloneMap(parsed.profile)
                if (cur.instanceId) payload.instanceId = cur.instanceId
                payload.desiredEnabled = Boolean(cur.desiredEnabled)
                payload.rawToml = tomlArea.text
            } else {
                payload = cloneMap(cur)
                payload.rawTomlMode = true
                payload.rawToml = tomlArea.text
            }
        }
        if (controller.saveNetworkProfile(payload, restartIfRunning)) {
            tomlDirty = false
            rawModeEnabled = Boolean(payload.rawTomlMode)
            tomlValidOk = true
            tomlValidationText = restartIfRunning ? "TOML 已保存并应用" : "TOML 已保存"
        }
    }

    function suggestedExportName() {
        const name = instanceNameField.text.trim()
        return (name.length > 0 ? name : "easytier") + ".toml"
    }

    function toggleTomlView() {
        if (!tomlMode) {
            if (!dRawTomlMode && dirty) {
                loadingToml = true
                tomlArea.text = controller.generateTomlPreview(buildProfileMap())
                loadingToml = false
                runTomlValidation()
            } else if (!tomlDirty) {
                syncTomlFromProfile()
            }
            tomlMode = true
        } else {
            tomlMode = false
        }
    }

    function requestDeleteCurrent() {
        if (controller.selectedInstanceId.length === 0 || controller.totalCount <= 1) return
        if (typeof mainWindow !== "undefined" && mainWindow && typeof mainWindow.requestDeleteInstance === "function") {
            mainWindow.requestDeleteInstance(controller.selectedInstanceId, configRoot.currentInstanceName)
        } else {
            controller.deleteNetwork(controller.selectedInstanceId)
        }
    }

    Timer {
        id: liveValidateTimer
        interval: 420
        repeat: false
        onTriggered: configRoot.runTomlValidation()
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
        spacing: 0

        // =====================================================================
        // 58px Autonomous View Header
        // =====================================================================
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 58

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 22
                anchors.rightMargin: 22
                spacing: 8

                // Clickable Instance Dropdown Trigger
                Rectangle {
                    id: instTrigger
                    implicitWidth: Math.min(260, instTriggerRow.implicitWidth + 20)
                    implicitHeight: 36
                    radius: theme.rounded ? 18 : 0
                    color: instTriggerMouse.containsMouse || instanceMenu.visible
                        ? theme.surface
                        : "transparent"
                    Behavior on color { ColorAnimation { duration: 90 } }

                    RowLayout {
                        id: instTriggerRow
                        anchors.centerIn: parent
                        width: Math.min(240, implicitWidth)
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            text: configRoot.currentInstanceName
                            color: theme.text
                            font.pixelSize: theme.fontSizeTitle
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        EtIcon {
                            name: "chevron_down"
                            size: 16
                            color: theme.subtext
                        }
                    }

                    MouseArea {
                        id: instTriggerMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const pt = instTrigger.mapToItem(configRoot, 0, instTrigger.height)
                            instanceMenu.x = Math.max(12, Math.floor(pt.x))
                            instanceMenu.y = Math.floor(pt.y + 4)
                            instanceMenu.open()
                        }
                    }
                }

                UiControls.EtBadge {
                    visible: configRoot.dRawTomlMode
                    text: "原始 TOML"
                    tone: "accent"
                    compact: true
                }

                UiControls.EtBadge {
                    visible: configRoot.tomlMode ? configRoot.tomlDirty : configRoot.dirty
                    text: "未保存"
                    tone: "warning"
                    compact: true
                }

                Item { Layout.fillWidth: true }

                // Inline TOML Source Toggle
                UiControls.EtButton {
                    compact: true
                    pill: true
                    tonalStyle: configRoot.tomlMode
                    iconName: "code"
                    text: configRoot.tomlMode ? "返回表单" : "TOML 源码"
                    onClicked: configRoot.toggleTomlView()
                }

                UiControls.EtButton {
                    compact: true
                    pill: true
                    subtleStyle: true
                    text: "校验"
                    enabled: !controller.busy && controller.ffiLoaded
                    onClicked: configRoot.tomlMode ? configRoot.runTomlValidation() : configRoot.validateDraft()
                }

                UiControls.EtButton {
                    compact: true
                    pill: true
                    tonalStyle: true
                    text: "保存"
                    enabled: !controller.busy && controller.selectedInstanceId.length > 0
                    onClicked: configRoot.tomlMode ? configRoot.saveToml(false) : configRoot.saveDraft(false)
                }

                UiControls.EtButton {
                    compact: true
                    pill: true
                    primaryStyle: true
                    text: "保存并应用"
                    enabled: !controller.busy && controller.selectedInstanceId.length > 0
                    onClicked: configRoot.tomlMode ? configRoot.saveToml(true) : configRoot.saveDraft(true)
                }
            }
        }

        // =====================================================================
        // Body: Form Mode vs Inline TOML Mode
        // =====================================================================
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // -----------------------------------------------------------------
            // A. Structured Form Mode
            // -----------------------------------------------------------------
            ScrollView {
                id: formScroll
                visible: !configRoot.tomlMode
                anchors.fill: parent
                contentWidth: availableWidth
                clip: true
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 6 }

                Item {
                    width: formScroll.availableWidth
                    implicitHeight: formCol.implicitHeight + 24

                    ColumnLayout {
                        id: formCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 22
                        anchors.rightMargin: 22
                        anchors.topMargin: 4
                        spacing: 14

                        // Validation Feedback Strip
                        Rectangle {
                            visible: configRoot.validationMsg.length > 0
                            Layout.fillWidth: true
                            implicitHeight: valTxt.implicitHeight + 16
                            radius: theme.rounded ? 12 : 0
                            color: configRoot.validationOk
                                ? theme.withAlpha(theme.delayGood, theme.dark ? 0.18 : 0.12)
                                : theme.withAlpha(theme.delayBad, theme.dark ? 0.20 : 0.12)

                            Text {
                                id: valTxt
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                text: configRoot.validationMsg
                                color: configRoot.validationOk ? theme.delayGood : theme.delayBad
                                font.pixelSize: theme.fontSizeSmall
                                wrapMode: Text.WordWrap
                            }
                        }

                        // Raw TOML Mode Notice
                        UiControls.EtCard {
                            visible: configRoot.dRawTomlMode
                            Layout.fillWidth: true
                            blockTone: true
                            customRadius: 14
                            implicitHeight: rawNoticeRow.implicitHeight + 18

                            RowLayout {
                                id: rawNoticeRow
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 10

                                EtIcon {
                                    name: "code"
                                    size: 16
                                    color: theme.accent
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: "当前以原始 TOML 运行，保存表单将切换回表单生成模式"
                                    color: theme.subtext
                                    font.pixelSize: theme.fontSizeSmall
                                    elide: Text.ElideRight
                                }

                                UiControls.EtButton {
                                    compact: true
                                    tonalStyle: true
                                    pill: true
                                    text: "编辑 TOML"
                                    onClicked: configRoot.toggleTomlView()
                                }
                            }
                        }

                        // Card 1: Basic Identity & IPv4
                        UiControls.EtCard {
                            Layout.fillWidth: true
                            elevated: true
                            customRadius: 20
                            implicitHeight: basicCol.implicitHeight + 32

                            ColumnLayout {
                                id: basicCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 16
                                spacing: 14

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    Text {
                                        text: "基础组网"
                                        color: theme.text
                                        font.pixelSize: theme.fontSizeSection
                                        font.weight: Font.Bold
                                    }

                                    Item { Layout.fillWidth: true }

                                    UiControls.EtSegmentedBar {
                                        Layout.preferredWidth: 280
                                        compact: true
                                        items: configRoot.methodLabels
                                        currentIndex: configRoot.currentMethodIndex
                                        onActivated: (idx) => {
                                            if (idx >= 0 && idx < configRoot.methodValues.length) {
                                                configRoot.dNetworkingMethod = configRoot.methodValues[idx]
                                                configRoot.markDirty()
                                            }
                                        }
                                    }
                                }

                                // Instance Name + Hostname
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        spacing: 4

                                        Text {
                                            text: "实例名称"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                        }

                                        UiControls.EtTextField {
                                            id: instanceNameField
                                            Layout.fillWidth: true
                                            placeholderText: "default"
                                            onTextEdited: configRoot.markDirty()
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        spacing: 4

                                        Text {
                                            text: "节点主机名"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                        }

                                        UiControls.EtTextField {
                                            id: hostnameField
                                            Layout.fillWidth: true
                                            placeholderText: "留空使用系统主机名"
                                            onTextEdited: configRoot.markDirty()
                                        }
                                    }
                                }

                                // Network Name & Secret OR Credential File
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    Text {
                                        Layout.fillWidth: true
                                        text: "身份认证"
                                        color: theme.subtext
                                        font.pixelSize: theme.fontSizeSmall
                                        font.weight: Font.Bold
                                    }

                                    FlagSwitch {
                                        text: "使用凭据文件"
                                        switchValue: configRoot.dUseCredentialMode
                                        onSwitchToggled: (v) => {
                                            configRoot.dUseCredentialMode = v
                                            configRoot.markDirty()
                                        }
                                    }
                                }

                                RowLayout {
                                    visible: !configRoot.dUseCredentialMode
                                    Layout.fillWidth: true
                                    spacing: 12

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        spacing: 4

                                        Text {
                                            text: "网络名称"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                        }

                                        UiControls.EtTextField {
                                            id: networkNameField
                                            Layout.fillWidth: true
                                            placeholderText: "easytier"
                                            onTextEdited: configRoot.markDirty()
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        spacing: 4

                                        Text {
                                            text: "网络密钥"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            UiControls.EtTextField {
                                                id: networkSecretField
                                                Layout.fillWidth: true
                                                echoMode: configRoot.showSecret ? TextInput.Normal : TextInput.Password
                                                placeholderText: "输入共享密钥"
                                                onTextEdited: configRoot.markDirty()
                                            }

                                            UiControls.EtButton {
                                                compact: true
                                                subtleStyle: true
                                                pill: true
                                                text: configRoot.showSecret ? "隐藏" : "显示"
                                                onClicked: configRoot.showSecret = !configRoot.showSecret
                                            }
                                        }
                                    }
                                }

                                ColumnLayout {
                                    visible: configRoot.dUseCredentialMode
                                    Layout.fillWidth: true
                                    spacing: 4

                                    Text {
                                        text: "凭据文件路径"
                                        color: theme.subtext
                                        font.pixelSize: theme.fontSizeCaption
                                    }

                                    UiControls.EtTextField {
                                        id: credentialFileField
                                        Layout.fillWidth: true
                                        monoFont: true
                                        placeholderText: "C:\\path\\to\\credential.et"
                                        onTextEdited: configRoot.markDirty()
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 1
                                    color: theme.hairline
                                }

                                // Virtual IPv4 / DHCP
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    Text {
                                        Layout.fillWidth: true
                                        text: "虚拟 IPv4 地址（DHCP 自动分配）"
                                        color: theme.text
                                        font.pixelSize: theme.fontSizeBody
                                    }

                                    FlagSwitch {
                                        switchValue: configRoot.dDhcp
                                        onSwitchToggled: (v) => {
                                            configRoot.dDhcp = v
                                            configRoot.markDirty()
                                        }
                                    }
                                }

                                RowLayout {
                                    visible: !configRoot.dDhcp
                                    Layout.fillWidth: true
                                    spacing: 12

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 3
                                        spacing: 4

                                        Text {
                                            text: "静态虚拟 IPv4"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                        }

                                        UiControls.EtTextField {
                                            id: ipv4Field
                                            Layout.fillWidth: true
                                            monoFont: true
                                            placeholderText: "10.126.126.1"
                                            onTextEdited: configRoot.markDirty()
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        spacing: 4

                                        Text {
                                            text: "前缀长度"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                        }

                                        UiControls.EtTextField {
                                            id: networkLengthField
                                            Layout.fillWidth: true
                                            monoFont: true
                                            placeholderText: "24"
                                            onTextEdited: configRoot.markDirty()
                                        }
                                    }
                                }
                            }
                        }

                        // Card 2: Connection Targets (Public Server / Manual Peers)
                        UiControls.EtCard {
                            visible: configRoot.dNetworkingMethod !== "standalone"
                            Layout.fillWidth: true
                            elevated: true
                            customRadius: 20
                            implicitHeight: connCol.implicitHeight + 32

                            ColumnLayout {
                                id: connCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 16
                                spacing: 12

                                // Public Server
                                ColumnLayout {
                                    visible: configRoot.dNetworkingMethod === "public"
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: "公共服务器地址"
                                        color: theme.text
                                        font.pixelSize: theme.fontSizeSection
                                        font.weight: Font.Bold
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
                                            subtleStyle: true
                                            pill: true
                                            text: "tcp://public.easytier.cn:11010"
                                            onClicked: {
                                                publicServerField.text = "tcp://public.easytier.cn:11010"
                                                configRoot.markDirty()
                                            }
                                        }

                                        UiControls.EtButton {
                                            compact: true
                                            subtleStyle: true
                                            pill: true
                                            text: "wss://public.easytier.cn:11012"
                                            onClicked: {
                                                publicServerField.text = "wss://public.easytier.cn:11012"
                                                configRoot.markDirty()
                                            }
                                        }
                                    }
                                }

                                // Manual Peers
                                UiControls.EtStringListEditor {
                                    visible: configRoot.dNetworkingMethod === "manual"
                                    Layout.fillWidth: true
                                    title: "对端节点地址 (Peers)"
                                    items: configRoot.dPeerUrls
                                    placeholder: "tcp://1.2.3.4:11010"
                                    addLabel: "添加节点"
                                    emptyHint: "暂无对端节点"
                                    presets: ["tcp://public.easytier.cn:11010", "udp://public.easytier.cn:11010"]
                                    onListEdited: (next) => {
                                        configRoot.dPeerUrls = next
                                        configRoot.markDirty()
                                    }
                                }
                            }
                        }

                        // Card 3: Collapsible Advanced Settings & All 20 Flags (Default Collapsed)
                        UiControls.EtCard {
                            Layout.fillWidth: true
                            elevated: true
                            customRadius: 20
                            implicitHeight: advOuterCol.implicitHeight + 28

                            ColumnLayout {
                                id: advOuterCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 14
                                spacing: 14

                                // Collapsible Header Row
                                Item {
                                    Layout.fillWidth: true
                                    implicitHeight: 34

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 4
                                        anchors.rightMargin: 4
                                        spacing: 8

                                        EtIcon {
                                            name: "config"
                                            size: 16
                                            color: theme.accent
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: "高级组网参数与 Flags"
                                            color: theme.text
                                            font.pixelSize: theme.fontSizeSection
                                            font.weight: Font.Bold
                                        }

                                        UiControls.EtBadge {
                                            text: "子网 · 转发 · 20 Flags"
                                            tone: "neutral"
                                            compact: true
                                        }

                                        EtIcon {
                                            name: configRoot.advancedExpanded ? "chevron_down" : "chevron_right"
                                            size: 15
                                            color: theme.subtext
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: configRoot.advancedExpanded = !configRoot.advancedExpanded
                                    }
                                }

                                // Expanded Advanced Body
                                ColumnLayout {
                                    visible: configRoot.advancedExpanded
                                    Layout.fillWidth: true
                                    spacing: 16

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 1
                                        color: theme.hairline
                                    }

                                    // 1. Listeners, Mapped Listeners, Subnet Proxy
                                    UiControls.EtStringListEditor {
                                        Layout.fillWidth: true
                                        title: "本地监听地址 (Listeners)"
                                        items: configRoot.dListenerUrls
                                        placeholder: "tcp://0.0.0.0:11010"
                                        addLabel: "添加监听"
                                        emptyHint: "默认不额外监听"
                                        presets: ["tcp://0.0.0.0:11010", "udp://0.0.0.0:11010", "wg://0.0.0.0:11011"]
                                        onListEdited: (next) => {
                                            configRoot.dListenerUrls = next
                                            configRoot.markDirty()
                                        }
                                    }

                                    UiControls.EtStringListEditor {
                                        Layout.fillWidth: true
                                        title: "公网映射地址 (Mapped Listeners)"
                                        items: configRoot.dMappedListeners
                                        placeholder: "tcp://your.domain.com:11010"
                                        addLabel: "添加映射"
                                        emptyHint: "未配置映射地址"
                                        onListEdited: (next) => {
                                            configRoot.dMappedListeners = next
                                            configRoot.markDirty()
                                        }
                                    }

                                    UiControls.EtStringListEditor {
                                        Layout.fillWidth: true
                                        title: "子网代理 CIDR (Proxy Networks)"
                                        items: configRoot.dProxyCidrs
                                        placeholder: "192.168.10.0/24"
                                        addLabel: "添加网段"
                                        emptyHint: "未配置子网代理"
                                        presets: ["192.168.10.0/24", "192.168.6.0/24"]
                                        onListEdited: (next) => {
                                            configRoot.dProxyCidrs = next
                                            configRoot.markDirty()
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 1
                                        color: theme.hairline
                                    }

                                    // 2. Manual Routes & Exit Nodes
                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            Layout.fillWidth: true
                                            text: "手动子网路由 (Manual Routes)"
                                            color: theme.text
                                            font.pixelSize: theme.fontSizeBody
                                        }

                                        FlagSwitch {
                                            switchValue: configRoot.dEnableManualRoutes
                                            onSwitchToggled: (v) => {
                                                configRoot.dEnableManualRoutes = v
                                                configRoot.markDirty()
                                            }
                                        }
                                    }

                                    UiControls.EtStringListEditor {
                                        visible: configRoot.dEnableManualRoutes
                                        Layout.fillWidth: true
                                        items: configRoot.dRoutes
                                        placeholder: "192.168.100.0/24"
                                        addLabel: "添加路由"
                                        emptyHint: "未配置手动路由"
                                        onListEdited: (next) => {
                                            configRoot.dRoutes = next
                                            configRoot.markDirty()
                                        }
                                    }

                                    UiControls.EtStringListEditor {
                                        Layout.fillWidth: true
                                        title: "出口节点虚拟 IP (Exit Nodes)"
                                        items: configRoot.dExitNodes
                                        placeholder: "10.126.126.1"
                                        addLabel: "添加出口"
                                        emptyHint: "未指定出口节点"
                                        onListEdited: (next) => {
                                            configRoot.dExitNodes = next
                                            configRoot.markDirty()
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 1
                                        color: theme.hairline
                                    }

                                    // 3. SOCKS5, Virtual NIC, WireGuard VPN Portal
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 12

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.preferredWidth: 1
                                            spacing: 6

                                            FlagSwitch {
                                                text: "启用 SOCKS5 代理"
                                                switchValue: configRoot.dEnableSocks5
                                                onSwitchToggled: (v) => {
                                                    configRoot.dEnableSocks5 = v
                                                    configRoot.markDirty()
                                                }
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

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.preferredWidth: 1
                                            spacing: 6

                                            Text {
                                                text: "虚拟网卡名称 (dev_name)"
                                                color: theme.subtext
                                                font.pixelSize: theme.fontSizeSmall
                                                font.weight: Font.Bold
                                            }

                                            UiControls.EtTextField {
                                                id: devNameField
                                                Layout.fillWidth: true
                                                monoFont: true
                                                placeholderText: "留空自动分配"
                                                onTextEdited: configRoot.markDirty()
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        FlagSwitch {
                                            text: "启用 WireGuard VPN Portal"
                                            switchValue: configRoot.dEnableVpnPortal
                                            onSwitchToggled: (v) => {
                                                configRoot.dEnableVpnPortal = v
                                                configRoot.markDirty()
                                            }
                                        }

                                        RowLayout {
                                            visible: configRoot.dEnableVpnPortal
                                            Layout.fillWidth: true
                                            spacing: 12

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                Layout.preferredWidth: 1
                                                spacing: 4

                                                Text {
                                                    text: "服务端监听地址"
                                                    color: theme.subtext
                                                    font.pixelSize: theme.fontSizeCaption
                                                }

                                                UiControls.EtTextField {
                                                    id: vpnListenField
                                                    Layout.fillWidth: true
                                                    monoFont: true
                                                    placeholderText: "0.0.0.0:22022"
                                                    onTextEdited: configRoot.markDirty()
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                Layout.preferredWidth: 1
                                                spacing: 4

                                                Text {
                                                    text: "客户端虚拟网段"
                                                    color: theme.subtext
                                                    font.pixelSize: theme.fontSizeCaption
                                                }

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

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 1
                                        color: theme.hairline
                                    }

                                    // 4. Port Forwards
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Text {
                                            text: "端口转发 (Port Forwards)"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeSmall
                                            font.weight: Font.Bold
                                        }

                                        Repeater {
                                            model: Array.isArray(configRoot.dPortForwards) ? configRoot.dPortForwards : []
                                            delegate: Rectangle {
                                                required property var modelData
                                                required property int index
                                                Layout.fillWidth: true
                                                implicitHeight: 38
                                                radius: theme.rounded ? 10 : 0
                                                color: theme.cardSurface

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 10
                                                    anchors.rightMargin: 6
                                                    spacing: 8

                                                    UiControls.EtBadge {
                                                        text: String(modelData.proto || "tcp").toUpperCase()
                                                        tone: "accent"
                                                        compact: true
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: String(modelData.bindAddr || "") + "  →  " + String(modelData.dstAddr || "")
                                                        color: theme.text
                                                        font.pixelSize: theme.fontSizeSmall
                                                        font.family: "Consolas"
                                                        elide: Text.ElideMiddle
                                                    }

                                                    UiControls.EtIconButton {
                                                        iconName: "trash"
                                                        iconSize: 14
                                                        compact: true
                                                        dangerStyle: true
                                                        tooltipText: "删除"
                                                        onClicked: configRoot.removePortForward(index)
                                                    }
                                                }
                                            }
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 8

                                            UiControls.EtComboBox {
                                                id: pfProtoCombo
                                                Layout.preferredWidth: 84
                                                model: ["tcp", "udp"]
                                                optionLabels: ["TCP", "UDP"]
                                            }

                                            UiControls.EtTextField {
                                                id: pfBindField
                                                Layout.fillWidth: true
                                                Layout.preferredWidth: 1
                                                monoFont: true
                                                placeholderText: "本地监听 0.0.0.0:8080"
                                            }

                                            UiControls.EtTextField {
                                                id: pfDstField
                                                Layout.fillWidth: true
                                                Layout.preferredWidth: 1
                                                monoFont: true
                                                placeholderText: "目标 10.126.126.2:80"
                                            }

                                            UiControls.EtButton {
                                                tonalStyle: true
                                                pill: true
                                                text: "添加"
                                                enabled: pfBindField.text.trim().length > 0 && pfDstField.text.trim().length > 0
                                                onClicked: configRoot.addPortForward()
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 1
                                        color: theme.hairline
                                    }

                                    // 5. Transport & Encryption Parameters
                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: 2
                                        columnSpacing: 12
                                        rowSpacing: 10

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Text { text: "MTU"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
                                            UiControls.EtTextField {
                                                id: mtuField
                                                Layout.fillWidth: true
                                                monoFont: true
                                                placeholderText: "1380"
                                                onTextEdited: configRoot.markDirty()
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Text { text: "默认传输协议"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
                                            UiControls.EtComboBox {
                                                id: defaultProtoCombo
                                                Layout.fillWidth: true
                                                model: configRoot.protocolOptions
                                                onActivated: configRoot.markDirty()
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Text { text: "加密算法"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
                                            UiControls.EtComboBox {
                                                id: encAlgoCombo
                                                Layout.fillWidth: true
                                                model: configRoot.encryptionOptions
                                                onActivated: configRoot.markDirty()
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Text { text: "数据压缩"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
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

                                        Text {
                                            text: "中继网络白名单 (relay_network_whitelist)"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                        }

                                        UiControls.EtTextField {
                                            id: relayWhitelistField
                                            Layout.fillWidth: true
                                            monoFont: true
                                            placeholderText: "*"
                                            onTextEdited: configRoot.markDirty()
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 1
                                        color: theme.hairline
                                    }

                                    // 6. All 20 Core Boolean Flags
                                    Text {
                                        text: "内核 Flags（20 项）"
                                        color: theme.subtext
                                        font.pixelSize: theme.fontSizeSmall
                                        font.weight: Font.Bold
                                    }

                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: configRoot.width >= 720 ? 2 : 1
                                        columnSpacing: 16
                                        rowSpacing: 8

                                        FlagCheck { Layout.fillWidth: true; text: "启用传输加密 (enable_encryption)"; flagValue: configRoot.dEnableEncryption; onFlagToggled: (v) => { configRoot.dEnableEncryption = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "启用 IPv6 (enable_ipv6)"; flagValue: configRoot.dEnableIpv6; onFlagToggled: (v) => { configRoot.dEnableIpv6 = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "低延迟优先 (latency_first)"; flagValue: configRoot.dLatencyFirst; onFlagToggled: (v) => { configRoot.dLatencyFirst = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "作为出口节点 (enable_exit_node)"; flagValue: configRoot.dEnableExitNode; onFlagToggled: (v) => { configRoot.dEnableExitNode = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "无 TUN 模式 (no_tun)"; flagValue: configRoot.dNoTun; onFlagToggled: (v) => { configRoot.dNoTun = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "用户态协议栈 (use_smoltcp)"; flagValue: configRoot.dUseSmoltcp; onFlagToggled: (v) => { configRoot.dUseSmoltcp = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "禁用 P2P 直连 (disable_p2p)"; flagValue: configRoot.dDisableP2p; onFlagToggled: (v) => { configRoot.dDisableP2p = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "仅允许 P2P (p2p_only)"; flagValue: configRoot.dP2pOnly; onFlagToggled: (v) => { configRoot.dP2pOnly = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "中继全部 Peer RPC (relay_all_peer_rpc)"; flagValue: configRoot.dRelayAllPeerRpc; onFlagToggled: (v) => { configRoot.dRelayAllPeerRpc = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "禁用 UDP 打洞 (disable_udp_hole_punching)"; flagValue: configRoot.dDisableUdpHolePunching; onFlagToggled: (v) => { configRoot.dDisableUdpHolePunching = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "禁用 TCP 打洞 (disable_tcp_hole_punching)"; flagValue: configRoot.dDisableTcpHolePunching; onFlagToggled: (v) => { configRoot.dDisableTcpHolePunching = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "禁用对称 NAT 打洞 (disable_sym_hole_punching)"; flagValue: configRoot.dDisableSymHolePunching; onFlagToggled: (v) => { configRoot.dDisableSymHolePunching = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "多线程引擎 (multi_thread)"; flagValue: configRoot.dMultiThread; onFlagToggled: (v) => { configRoot.dMultiThread = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "绑定物理网卡 (bind_device)"; flagValue: configRoot.dBindDevice; onFlagToggled: (v) => { configRoot.dBindDevice = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "启用 KCP 代理 (enable_kcp_proxy)"; flagValue: configRoot.dEnableKcpProxy; onFlagToggled: (v) => { configRoot.dEnableKcpProxy = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "启用 QUIC 代理 (enable_quic_proxy)"; flagValue: configRoot.dEnableQuicProxy; onFlagToggled: (v) => { configRoot.dEnableQuicProxy = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "启用魔法 DNS (accept_dns)"; flagValue: configRoot.dAcceptDns; onFlagToggled: (v) => { configRoot.dAcceptDns = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "私有网络模式 (private_mode)"; flagValue: configRoot.dPrivateMode; onFlagToggled: (v) => { configRoot.dPrivateMode = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "系统内核转发子网代理 (proxy_forward_by_system)"; flagValue: configRoot.dProxyForwardBySystem; onFlagToggled: (v) => { configRoot.dProxyForwardBySystem = v; configRoot.markDirty() } }
                                        FlagCheck { Layout.fillWidth: true; text: "启用 UDP FEC 抗丢包 (enable_udp_fec)"; flagValue: configRoot.dEnableUdpFec; onFlagToggled: (v) => { configRoot.dEnableUdpFec = v; configRoot.markDirty() } }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // B. Inline TOML Source Mode
            // -----------------------------------------------------------------
            ColumnLayout {
                visible: configRoot.tomlMode
                anchors.fill: parent
                anchors.leftMargin: 22
                anchors.rightMargin: 22
                anchors.topMargin: 4
                anchors.bottomMargin: 18
                spacing: 12

                // TOML Toolbar Card
                UiControls.EtCard {
                    Layout.fillWidth: true
                    elevated: true
                    customRadius: 18
                    implicitHeight: tomlBarFlow.implicitHeight + 24

                    Flow {
                        id: tomlBarFlow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 12
                        spacing: 8

                        FlagSwitch {
                            text: "保留原始 TOML"
                            switchValue: configRoot.rawModeEnabled
                            onSwitchToggled: (v) => {
                                configRoot.rawModeEnabled = v
                                configRoot.tomlDirty = true
                            }
                        }

                        UiControls.EtButton {
                            compact: true
                            pill: true
                            tonalStyle: true
                            text: "从表单生成"
                            onClicked: configRoot.regenerateFromForm()
                        }

                        UiControls.EtButton {
                            compact: true
                            pill: true
                            tonalStyle: true
                            text: "同步到表单"
                            enabled: !controller.busy && controller.ffiLoaded
                            onClicked: configRoot.applyTomlToForm()
                        }

                        UiControls.EtButton {
                            compact: true
                            pill: true
                            subtleStyle: true
                            text: "导入文件"
                            enabled: !controller.busy
                            onClicked: controller.importTomlFile()
                        }

                        UiControls.EtButton {
                            compact: true
                            pill: true
                            subtleStyle: true
                            text: "粘贴导入"
                            enabled: !controller.busy
                            onClicked: {
                                pasteTomlArea.text = ""
                                importTextPopup.open()
                            }
                        }

                        UiControls.EtButton {
                            compact: true
                            pill: true
                            subtleStyle: true
                            text: "导出"
                            onClicked: controller.exportTomlFile(tomlArea.text, configRoot.suggestedExportName())
                        }

                        UiControls.EtButton {
                            compact: true
                            pill: true
                            subtleStyle: true
                            iconName: "copy"
                            text: "复制"
                            onClicked: controller.copyText(tomlArea.text)
                        }
                    }
                }

                // Validation Status Strip
                Rectangle {
                    visible: configRoot.tomlValidationText.length > 0
                    Layout.fillWidth: true
                    implicitHeight: tomlValTxt.implicitHeight + 14
                    radius: theme.rounded ? 10 : 0
                    color: configRoot.tomlValidOk
                        ? theme.withAlpha(theme.delayGood, theme.dark ? 0.18 : 0.12)
                        : theme.withAlpha(theme.delayBad, theme.dark ? 0.20 : 0.12)

                    Text {
                        id: tomlValTxt
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        text: configRoot.tomlValidationText
                        color: configRoot.tomlValidOk ? theme.delayGood : theme.delayBad
                        font.pixelSize: theme.fontSizeSmall
                        wrapMode: Text.WordWrap
                    }
                }

                // TOML Editor Area
                UiControls.EtTextArea {
                    id: tomlArea
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    monospace: true
                    placeholderText: "# EasyTier TOML 配置"
                    onTextChanged: {
                        if (!configRoot.loadingToml) {
                            configRoot.tomlDirty = true
                            liveValidateTimer.restart()
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // Instance Selector Dropdown Popup
    // =========================================================================
    Popup {
        id: instanceMenu
        width: 280
        padding: 8
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: Rectangle {
            radius: theme.rounded ? 16 : 0
            color: theme.surface
            border.width: 1
            border.color: theme.hairline
        }

        contentItem: ColumnLayout {
            spacing: 4

            Repeater {
                model: controller.networkModel
                delegate: Rectangle {
                    id: instRow
                    required property string instanceId
                    required property string instanceName
                    required property string networkName
                    required property string virtualIp
                    required property bool running
                    required property bool isSelected

                    Layout.fillWidth: true
                    implicitHeight: 42
                    radius: theme.rounded ? 10 : 0
                    color: instRow.isSelected
                        ? theme.accentSoft
                        : (instRowMouse.containsMouse ? theme.hover : "transparent")

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 7
                            Layout.preferredHeight: 7
                            radius: 3.5
                            color: instRow.running ? theme.delayGood : theme.faint
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: instRow.instanceName.length > 0
                                    ? instRow.instanceName
                                    : (instRow.networkName.length > 0 ? instRow.networkName : "未命名实例")
                                color: instRow.isSelected ? theme.accent : theme.text
                                font.pixelSize: theme.fontSizeSmall
                                font.weight: instRow.isSelected ? Font.Bold : Font.Normal
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: instRow.virtualIp.length > 0
                                Layout.fillWidth: true
                                text: instRow.virtualIp
                                color: theme.subtext
                                font.pixelSize: theme.fontSizeCaption
                                font.family: "Consolas"
                                elide: Text.ElideRight
                            }
                        }

                        EtIcon {
                            visible: instRow.isSelected
                            name: "check"
                            size: 14
                            color: theme.accent
                        }
                    }

                    MouseArea {
                        id: instRowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            controller.selectNetwork(instRow.instanceId)
                            instanceMenu.close()
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 2
                Layout.bottomMargin: 2
                Layout.preferredHeight: 1
                color: theme.hairline
            }

            // New Instance
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                radius: theme.rounded ? 10 : 0
                color: newInstMouse.containsMouse ? theme.hover : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    EtIcon { name: "plus"; size: 15; color: theme.accent }
                    Text {
                        Layout.fillWidth: true
                        text: "新建实例"
                        color: theme.text
                        font.pixelSize: theme.fontSizeSmall
                    }
                }

                MouseArea {
                    id: newInstMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    enabled: !controller.busy
                    onClicked: {
                        instanceMenu.close()
                        controller.createNetwork()
                    }
                }
            }

            // Duplicate Instance
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                radius: theme.rounded ? 10 : 0
                color: dupInstMouse.containsMouse ? theme.hover : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    EtIcon { name: "duplicate"; size: 15; color: theme.subtext }
                    Text {
                        Layout.fillWidth: true
                        text: "复制副本"
                        color: controller.selectedInstanceId.length > 0 ? theme.text : theme.faint
                        font.pixelSize: theme.fontSizeSmall
                    }
                }

                MouseArea {
                    id: dupInstMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    enabled: !controller.busy && controller.selectedInstanceId.length > 0
                    onClicked: {
                        instanceMenu.close()
                        controller.duplicateNetwork(controller.selectedInstanceId)
                    }
                }
            }

            // Delete Instance
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                radius: theme.rounded ? 10 : 0
                color: delInstMouse.containsMouse && delInstMouse.enabled
                    ? theme.withAlpha(theme.delayBad, 0.14)
                    : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    EtIcon {
                        name: "trash"
                        size: 15
                        color: delInstMouse.enabled ? theme.delayBad : theme.faint
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "删除当前实例"
                        color: delInstMouse.enabled ? theme.delayBad : theme.faint
                        font.pixelSize: theme.fontSizeSmall
                    }
                }

                MouseArea {
                    id: delInstMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    enabled: !controller.busy && controller.selectedInstanceId.length > 0 && controller.totalCount > 1
                    onClicked: {
                        instanceMenu.close()
                        configRoot.requestDeleteCurrent()
                    }
                }
            }
        }
    }

    // =========================================================================
    // Paste TOML Text Import Popup
    // =========================================================================
    Popup {
        id: importTextPopup
        modal: true
        focus: true
        padding: 18
        anchors.centerIn: Overlay.overlay
        width: Math.max(320, Math.min(560, configRoot.width - 48))
        height: Math.max(300, Math.min(440, configRoot.height - 48))
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        property bool replaceSelectedVal: false

        onOpened: controller.setDialogOpen(true)
        onClosed: controller.setDialogOpen(false)

        Overlay.modal: Rectangle {
            color: theme.withAlpha("#000000", theme.dark ? 0.54 : 0.28)
        }

        background: Rectangle {
            radius: theme.rounded ? 20 : 0
            color: theme.surface
            border.width: 1
            border.color: theme.hairline
        }

        contentItem: ColumnLayout {
            spacing: 12

            RowLayout {
                Layout.fillWidth: true

                Text {
                    Layout.fillWidth: true
                    text: "粘贴导入 TOML"
                    color: theme.text
                    font.pixelSize: theme.fontSizeSection
                    font.weight: Font.Bold
                }

                UiControls.EtCloseButton {
                    onClicked: importTextPopup.close()
                }
            }

            UiControls.EtTextArea {
                id: pasteTomlArea
                Layout.fillWidth: true
                Layout.fillHeight: true
                monospace: true
                placeholderText: "粘贴完整的 EasyTier TOML 配置文本…"
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                FlagSwitch {
                    text: "覆盖当前选中实例"
                    switchValue: importTextPopup.replaceSelectedVal
                    onSwitchToggled: (v) => { importTextPopup.replaceSelectedVal = v }
                }

                Item { Layout.fillWidth: true }

                UiControls.EtButton {
                    subtleStyle: true
                    pill: true
                    text: "取消"
                    onClicked: importTextPopup.close()
                }

                UiControls.EtButton {
                    primaryStyle: true
                    pill: true
                    text: "导入"
                    enabled: pasteTomlArea.text.trim().length > 0 && !controller.busy
                    onClicked: {
                        if (controller.importTomlText(pasteTomlArea.text, importTextPopup.replaceSelectedVal)) {
                            importTextPopup.close()
                        }
                    }
                }
            }
        }
    }
}
