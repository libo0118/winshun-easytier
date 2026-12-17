import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: toolsRoot

    Component.onDestruction: controller.setDialogOpen(false)

    readonly property string subpage: String(controller.toolsSubpage || "")

    // Auto-Bypass local edit state
    property bool bypassEnabled: false
    property bool bypassProbeAll: true
    property bool bypassAdvancedExpanded: false

    // Remote Config Server local edit state
    property bool remoteSecureMode: true
    property string remoteErrorText: ""

    // Events expand tracking (safe with ListView reuseItems)
    property string expandedEventKey: ""

    readonly property var netInfo: controller.detectedNetworkInfo || ({})
    readonly property var netInterfaces: Array.isArray(netInfo.interfaces) ? netInfo.interfaces : []
    readonly property var netProbes: Array.isArray(netInfo.probeResults) ? netInfo.probeResults : []

    readonly property var overrideValues: ["auto", "force_on", "force_off"]
    readonly property var overrideLabels: ["自动探测", "强制开启", "强制待机"]
    readonly property int currentOverrideIndex: {
        const idx = overrideValues.indexOf(String(controller.autoBypassOverride || "auto"))
        return idx >= 0 ? idx : 0
    }

    function handleEscape() {
        if (toolsRoot.subpage.length > 0) {
            controller.toolsSubpage = ""
            return true
        }
        return false
    }

    function bypassStateLabel() {
        const st = String(controller.autoBypassState || "")
        if (st === "standby") return "自动待机"
        if (st === "active") return "自动运行"
        if (st === "forced_on") return "强制开启"
        if (st === "forced_off") return "强制待机"
        if (st === "no_network") return "等待网络"
        if (st === "probing") return "探测中"
        return "未启用"
    }

    function bypassBadgeTone() {
        const st = String(controller.autoBypassState || "")
        if (st === "standby" || st === "forced_off") return "accent"
        if (st === "active" || st === "forced_on") return "success"
        if (st === "no_network") return "warning"
        return "neutral"
    }

    function eventSeverityColor(sev) {
        const s = String(sev || "").toLowerCase()
        if (s === "error" || s === "danger") return theme.delayBad
        if (s === "warn" || s === "warning") return theme.delayWarn
        if (s === "success" || s === "ok") return theme.delayGood
        return theme.accent
    }

    function syncBypassFromController() {
        const cfg = controller.autoBypassSettings || ({})
        bypassEnabled = Boolean(cfg.enabled)
        bypassProbeAll = cfg.probeAllAnchors !== undefined ? Boolean(cfg.probeAllAnchors) : true
        probeTargetsField.text = String(cfg.probeTargetsText || "")
        trustedMacsField.text = String(cfg.trustedGatewayMacsText || "")
        trustedSsidsField.text = String(cfg.trustedSsidsText || "")
        timeoutField.text = String(cfg.probeTimeoutMs !== undefined ? cfg.probeTimeoutMs : 500)
        debounceField.text = String(cfg.debounceMs !== undefined ? cfg.debounceMs : 1500)
    }

    function saveBypassSettings() {
        const timeoutNum = parseInt(timeoutField.text.trim(), 10)
        const debounceNum = parseInt(debounceField.text.trim(), 10)
        controller.saveAutoBypassSettings({
            enabled: bypassEnabled,
            probeAllAnchors: bypassProbeAll,
            probeTimeoutMs: isNaN(timeoutNum) ? 500 : timeoutNum,
            debounceMs: isNaN(debounceNum) ? 1500 : debounceNum,
            probeTargetsText: probeTargetsField.text,
            trustedGatewayMacsText: trustedMacsField.text,
            trustedSsidsText: trustedSsidsField.text
        })
    }

    function syncRemoteFromController() {
        const cfg = controller.remoteConfig || ({})
        serverUrlField.text = cfg.serverUrl ? String(cfg.serverUrl) : ""
        remoteHostField.text = cfg.hostname ? String(cfg.hostname) : ""
        machineIdField.text = cfg.machineId ? String(cfg.machineId) : ""
        remoteSecureMode = cfg.secureMode !== undefined ? Boolean(cfg.secureMode) : true
        remoteErrorText = ""
    }

    function connectRemote() {
        const url = serverUrlField.text.trim()
        if (url.length === 0) {
            remoteErrorText = "请输入配置服务器地址（如 udp://config-server.easytier.cn:22020/username）"
            serverUrlField.forceActiveFocus()
            return
        }
        remoteErrorText = ""
        controller.saveAndStartRemoteServer({
            enabled: true,
            serverUrl: url,
            hostname: remoteHostField.text.trim(),
            machineId: machineIdField.text.trim(),
            secureMode: remoteSecureMode
        })
    }

    function openVpnPortalEntry() {
        if (typeof mainWindow !== "undefined" && mainWindow && typeof mainWindow.openVpnPortal === "function") {
            mainWindow.openVpnPortal()
        } else if (controller.selectedInstanceId.length > 0) {
            controller.fetchVpnPortalInfo(controller.selectedInstanceId)
        }
    }

    Component.onCompleted: {
        syncBypassFromController()
        syncRemoteFromController()
    }

    Connections {
        target: controller
        function onAutoBypassChanged() {
            if (!probeTargetsField.fieldActiveFocus && !trustedMacsField.fieldActiveFocus
                && !trustedSsidsField.fieldActiveFocus && !timeoutField.activeFocus
                && !debounceField.activeFocus) {
                toolsRoot.syncBypassFromController()
            }
        }
        function onRemoteStateChanged() {
            if (!serverUrlField.activeFocus && !remoteHostField.activeFocus) {
                toolsRoot.syncRemoteFromController()
            }
        }
    }

    component ToolMenuRow: Item {
        id: menuRow
        property string iconName: ""
        property color iconColor: theme.subtext
        property string titleText: ""
        property string summaryText: ""
        property bool showChevron: true
        property bool clickable: true
        signal clicked()

        implicitHeight: 50

        Rectangle {
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            anchors.topMargin: 3
            anchors.bottomMargin: 3
            radius: theme.rounded ? 12 : 0
            color: menuRow.clickable && rowMouse.containsMouse ? theme.hover : "transparent"
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 12

            EtIcon {
                name: menuRow.iconName
                size: 18
                color: menuRow.iconColor
            }

            Text {
                Layout.fillWidth: true
                text: menuRow.titleText
                color: theme.text
                font.pixelSize: theme.fontSizeBody
                elide: Text.ElideRight
            }

            Text {
                visible: menuRow.summaryText.length > 0
                text: menuRow.summaryText
                color: theme.subtext
                font.pixelSize: theme.fontSizeSmall
                elide: Text.ElideRight
            }

            EtIcon {
                visible: menuRow.showChevron
                name: "chevron_right"
                size: 15
                color: theme.faint
            }
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: menuRow.clickable
            cursorShape: menuRow.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
            enabled: menuRow.clickable
            onClicked: menuRow.clicked()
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
                spacing: 10

                UiControls.EtIconButton {
                    visible: toolsRoot.subpage.length > 0
                    iconName: "chevron_left"
                    tooltipText: "返回"
                    onClicked: controller.toolsSubpage = ""
                }

                Text {
                    text: toolsRoot.subpage === "bypass"
                        ? "智能内网避让"
                        : (toolsRoot.subpage === "remote"
                            ? "远程配置服务器"
                            : (toolsRoot.subpage === "events" ? "运行事件时间轴" : "工具"))
                    color: theme.text
                    font.pixelSize: theme.fontSizeTitle
                    font.weight: Font.Bold
                }

                Item { Layout.fillWidth: true }

                // Bypass subpage header actions
                UiControls.EtButton {
                    visible: toolsRoot.subpage === "bypass"
                    tonalStyle: true
                    compact: true
                    pill: true
                    text: controller.autoBypassProbing ? "探测中…" : "立即探测"
                    enabled: !controller.busy && !controller.autoBypassProbing
                    onClicked: controller.triggerAutoBypassCheckNow(true)
                }

                UiControls.EtButton {
                    visible: toolsRoot.subpage === "bypass"
                    primaryStyle: true
                    compact: true
                    pill: true
                    text: "保存"
                    enabled: !controller.busy
                    onClicked: toolsRoot.saveBypassSettings()
                }

                // Remote subpage header actions
                UiControls.EtButton {
                    visible: toolsRoot.subpage === "remote" && controller.remoteConnected
                    dangerStyle: true
                    compact: true
                    pill: true
                    text: "断开"
                    enabled: !controller.busy
                    onClicked: controller.stopRemoteServer()
                }

                UiControls.EtButton {
                    visible: toolsRoot.subpage === "remote"
                    primaryStyle: true
                    compact: true
                    pill: true
                    text: "保存并连接"
                    enabled: !controller.busy && controller.ffiLoaded
                    onClicked: toolsRoot.connectRemote()
                }

                // Events subpage header actions
                UiControls.EtBadge {
                    visible: toolsRoot.subpage === "events"
                    text: controller.eventModel.count + " 条"
                    tone: "neutral"
                    compact: true
                }

                UiControls.EtIconButton {
                    visible: toolsRoot.subpage === "events"
                    iconName: "refresh"
                    tooltipText: "刷新事件"
                    enabled: !controller.busy
                    onClicked: controller.refreshNow()
                }
            }
        }

        // =====================================================================
        // Content Stack
        // =====================================================================
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // -----------------------------------------------------------------
            // 1. Tools Home (subpage === "")
            // -----------------------------------------------------------------
            ScrollView {
                id: homeScroll
                visible: toolsRoot.subpage === ""
                anchors.fill: parent
                contentWidth: availableWidth
                clip: true
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 6 }

                Item {
                    width: homeScroll.availableWidth
                    implicitHeight: homeCol.implicitHeight + 24

                    ColumnLayout {
                        id: homeCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 22
                        anchors.rightMargin: 22
                        anchors.topMargin: 4
                        spacing: 18

                        // Group 1: Mesh & Hosting
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.leftMargin: 6
                                text: "组网与托管"
                                color: theme.subtext
                                font.pixelSize: theme.fontSizeSmall
                                font.weight: Font.Bold
                            }

                            UiControls.EtCard {
                                Layout.fillWidth: true
                                elevated: true
                                customRadius: 20
                                implicitHeight: grp1Col.implicitHeight

                                ColumnLayout {
                                    id: grp1Col
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    spacing: 0

                                    ToolMenuRow {
                                        Layout.fillWidth: true
                                        iconName: "shield"
                                        iconColor: theme.accent
                                        titleText: "智能内网避让"
                                        summaryText: toolsRoot.bypassStateLabel()
                                        onClicked: controller.toolsSubpage = "bypass"
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.leftMargin: 46
                                        Layout.rightMargin: 16
                                        Layout.preferredHeight: 1
                                        color: theme.hairline
                                    }

                                    ToolMenuRow {
                                        Layout.fillWidth: true
                                        iconName: "server"
                                        iconColor: theme.accent
                                        titleText: "远程配置服务器"
                                        summaryText: controller.remoteConnected ? "已连接" : "未连接"
                                        onClicked: controller.toolsSubpage = "remote"
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.leftMargin: 46
                                        Layout.rightMargin: 16
                                        Layout.preferredHeight: 1
                                        color: theme.hairline
                                    }

                                    ToolMenuRow {
                                        Layout.fillWidth: true
                                        iconName: "vpn"
                                        iconColor: theme.accent
                                        titleText: "WireGuard VPN Portal"
                                        summaryText: controller.selectedInstanceId.length > 0 ? "查看配置" : "未选择实例"
                                        clickable: controller.selectedInstanceId.length > 0
                                        onClicked: toolsRoot.openVpnPortalEntry()
                                    }
                                }
                            }
                        }

                        // Group 2: Diagnostics & System
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.leftMargin: 6
                                text: "诊断与系统"
                                color: theme.subtext
                                font.pixelSize: theme.fontSizeSmall
                                font.weight: Font.Bold
                            }

                            UiControls.EtCard {
                                Layout.fillWidth: true
                                elevated: true
                                customRadius: 20
                                implicitHeight: grp2Col.implicitHeight

                                ColumnLayout {
                                    id: grp2Col
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    spacing: 0

                                    ToolMenuRow {
                                        Layout.fillWidth: true
                                        iconName: "log"
                                        titleText: "运行事件时间轴"
                                        summaryText: controller.eventModel.count + " 条"
                                        onClicked: controller.toolsSubpage = "events"
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.leftMargin: 46
                                        Layout.rightMargin: 16
                                        Layout.preferredHeight: 1
                                        color: theme.hairline
                                    }

                                    // Inline auto-start toggle row
                                    Item {
                                        Layout.fillWidth: true
                                        implicitHeight: 50

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 16
                                            anchors.rightMargin: 16
                                            spacing: 12

                                            EtIcon {
                                                name: "bolt"
                                                size: 18
                                                color: theme.subtext
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: "启动自动拉起已保存组网"
                                                color: theme.text
                                                font.pixelSize: theme.fontSizeBody
                                                elide: Text.ElideRight
                                            }

                                            UiControls.EtSwitch {
                                                id: autoStartSw
                                                onToggled: controller.setAutoStartSaved(checked)
                                                Binding {
                                                    target: autoStartSw
                                                    property: "checked"
                                                    value: controller.autoStartSaved
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.leftMargin: 46
                                        Layout.rightMargin: 16
                                        Layout.preferredHeight: 1
                                        color: theme.hairline
                                    }

                                    ToolMenuRow {
                                        Layout.fillWidth: true
                                        iconName: "code"
                                        titleText: "导入 TOML 文件"
                                        summaryText: "选择文件"
                                        showChevron: false
                                        onClicked: controller.importTomlFile()
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.leftMargin: 46
                                        Layout.rightMargin: 16
                                        Layout.preferredHeight: 1
                                        color: theme.hairline
                                    }

                                    ToolMenuRow {
                                        Layout.fillWidth: true
                                        iconName: "warning"
                                        titleText: "检测旧客户端冲突"
                                        summaryText: controller.legacyGuiRunning ? "检测到旧版运行" : "立即检测"
                                        showChevron: false
                                        onClicked: controller.checkLegacyGuiConflict()
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.leftMargin: 46
                                        Layout.rightMargin: 16
                                        Layout.preferredHeight: 1
                                        color: theme.hairline
                                    }

                                    ToolMenuRow {
                                        Layout.fillWidth: true
                                        iconName: "folder"
                                        titleText: "打开数据目录"
                                        summaryText: "浏览"
                                        showChevron: false
                                        onClicked: controller.openDataDir()
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.leftMargin: 46
                                        Layout.rightMargin: 16
                                        Layout.preferredHeight: 1
                                        color: theme.hairline
                                    }

                                    ToolMenuRow {
                                        Layout.fillWidth: true
                                        iconName: "info"
                                        titleText: "关于与驱动状态"
                                        summaryText: "v" + controller.appVersion + " · " + controller.coreVersionText + " · " + (controller.isElevated ? "管理员" : "普通权限")
                                        showChevron: false
                                        clickable: false
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // 2. Smart LAN Auto-Bypass Subpage (subpage === "bypass")
            // -----------------------------------------------------------------
            ScrollView {
                id: bypassScroll
                visible: toolsRoot.subpage === "bypass"
                anchors.fill: parent
                contentWidth: availableWidth
                clip: true
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 6 }

                Item {
                    width: bypassScroll.availableWidth
                    implicitHeight: bypassCol.implicitHeight + 24

                    ColumnLayout {
                        id: bypassCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 22
                        anchors.rightMargin: 22
                        anchors.topMargin: 4
                        spacing: 14

                        // Card 1: Status + Master Switch + Override
                        UiControls.EtCard {
                            Layout.fillWidth: true
                            elevated: true
                            customRadius: 20
                            implicitHeight: bypassStatusCol.implicitHeight + 32

                            ColumnLayout {
                                id: bypassStatusCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 16
                                spacing: 12

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        RowLayout {
                                            spacing: 8

                                            Text {
                                                text: "局域网智能避让"
                                                color: theme.text
                                                font.pixelSize: theme.fontSizeSection
                                                font.weight: Font.Bold
                                            }

                                            UiControls.EtBadge {
                                                text: toolsRoot.bypassStateLabel()
                                                tone: toolsRoot.bypassBadgeTone()
                                                showDot: true
                                                compact: true
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: controller.autoBypassReason
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeSmall
                                            wrapMode: Text.WordWrap
                                        }
                                    }

                                    UiControls.EtSwitch {
                                        id: bypassEnableSw
                                        onToggled: {
                                            toolsRoot.bypassEnabled = checked
                                            toolsRoot.saveBypassSettings()
                                        }
                                        Binding {
                                            target: bypassEnableSw
                                            property: "checked"
                                            value: toolsRoot.bypassEnabled
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 1
                                    color: theme.hairline
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    Text {
                                        text: "策略模式"
                                        color: theme.subtext
                                        font.pixelSize: theme.fontSizeSmall
                                        font.weight: Font.Bold
                                    }

                                    UiControls.EtSegmentedBar {
                                        Layout.fillWidth: true
                                        compact: true
                                        items: toolsRoot.overrideLabels
                                        currentIndex: toolsRoot.currentOverrideIndex
                                        onActivated: (idx) => {
                                            if (idx >= 0 && idx < toolsRoot.overrideValues.length) {
                                                controller.setAutoBypassOverride(toolsRoot.overrideValues[idx])
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Card 2: Probe Targets & Timing
                        UiControls.EtCard {
                            Layout.fillWidth: true
                            elevated: true
                            customRadius: 20
                            implicitHeight: bypassProbeCol.implicitHeight + 32

                            ColumnLayout {
                                id: bypassProbeCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 16
                                spacing: 12

                                Text {
                                    text: "内网锚点探测（每行 host:port）"
                                    color: theme.text
                                    font.pixelSize: theme.fontSizeSection
                                    font.weight: Font.Bold
                                }

                                UiControls.EtTextArea {
                                    id: probeTargetsField
                                    Layout.fillWidth: true
                                    implicitHeight: 94
                                    monospace: true
                                    placeholderText: "192.168.10.252:7890\n192.168.6.100:22"
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    Text {
                                        Layout.fillWidth: true
                                        text: "全部锚点均可达才待机（关闭则任一可达即待机）"
                                        color: theme.text
                                        font.pixelSize: theme.fontSizeBody
                                    }

                                    UiControls.EtSwitch {
                                        id: probeAllSw
                                        onToggled: toolsRoot.bypassProbeAll = checked
                                        Binding {
                                            target: probeAllSw
                                            property: "checked"
                                            value: toolsRoot.bypassProbeAll
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        spacing: 4

                                        Text {
                                            text: "探测超时 (ms)"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                        }

                                        UiControls.EtTextField {
                                            id: timeoutField
                                            Layout.fillWidth: true
                                            placeholderText: "500"
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        spacing: 4

                                        Text {
                                            text: "切换防抖 (ms)"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                        }

                                        UiControls.EtTextField {
                                            id: debounceField
                                            Layout.fillWidth: true
                                            placeholderText: "1500"
                                        }
                                    }
                                }
                            }
                        }

                        // Card 3: Collapsible Physical Interfaces & Trust Rules (Default Collapsed)
                        UiControls.EtCard {
                            Layout.fillWidth: true
                            elevated: true
                            customRadius: 20
                            implicitHeight: bypassAdvCol.implicitHeight + 28

                            ColumnLayout {
                                id: bypassAdvCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 14
                                spacing: 12

                                Item {
                                    Layout.fillWidth: true
                                    implicitHeight: 34

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 4
                                        anchors.rightMargin: 4
                                        spacing: 8

                                        EtIcon {
                                            name: "router"
                                            size: 16
                                            color: theme.accent
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: "物理网卡与信任规则"
                                            color: theme.text
                                            font.pixelSize: theme.fontSizeSection
                                            font.weight: Font.Bold
                                        }

                                        UiControls.EtBadge {
                                            text: toolsRoot.netInterfaces.length + " 网卡"
                                            tone: "neutral"
                                            compact: true
                                        }

                                        EtIcon {
                                            name: toolsRoot.bypassAdvancedExpanded ? "chevron_down" : "chevron_right"
                                            size: 15
                                            color: theme.subtext
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: toolsRoot.bypassAdvancedExpanded = !toolsRoot.bypassAdvancedExpanded
                                    }
                                }

                                ColumnLayout {
                                    visible: toolsRoot.bypassAdvancedExpanded
                                    Layout.fillWidth: true
                                    spacing: 12

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 1
                                        color: theme.hairline
                                    }

                                    // Live Physical Interfaces
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Text {
                                            Layout.fillWidth: true
                                            text: "当前物理网卡"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeSmall
                                            font.weight: Font.Bold
                                        }

                                        Text {
                                            visible: Boolean(toolsRoot.netInfo.checkedAt)
                                            text: "检测于 " + String(toolsRoot.netInfo.checkedAt || "")
                                            color: theme.faint
                                            font.pixelSize: theme.fontSizeCaption
                                            font.family: "Consolas"
                                        }
                                    }

                                    UiControls.EtCard {
                                        visible: toolsRoot.netInterfaces.length === 0
                                        Layout.fillWidth: true
                                        blockTone: true
                                        customRadius: 12
                                        implicitHeight: 40

                                        Text {
                                            anchors.centerIn: parent
                                            text: "未检测到活动物理网卡"
                                            color: theme.faint
                                            font.pixelSize: theme.fontSizeCaption
                                        }
                                    }

                                    Repeater {
                                        model: toolsRoot.netInterfaces
                                        delegate: UiControls.EtCard {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            blockTone: true
                                            customRadius: 12
                                            implicitHeight: nicRow.implicitHeight + 16

                                            RowLayout {
                                                id: nicRow
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.top: parent.top
                                                anchors.margins: 8
                                                spacing: 8

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 2

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: String(modelData.friendlyName || "物理网卡")
                                                            + (modelData.ssid ? (" · Wi-Fi: " + String(modelData.ssid)) : "")
                                                        color: theme.text
                                                        font.pixelSize: theme.fontSizeSmall
                                                        font.weight: Font.Bold
                                                        elide: Text.ElideRight
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: "IP " + String(modelData.localIpv4 || "-")
                                                            + " · 网关 " + String(modelData.gatewayIpv4 || "-")
                                                            + (modelData.gatewayMac ? (" (" + String(modelData.gatewayMac) + ")") : "")
                                                        color: theme.subtext
                                                        font.pixelSize: theme.fontSizeCaption
                                                        font.family: "Consolas"
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                UiControls.EtButton {
                                                    visible: Boolean(modelData.gatewayMac && String(modelData.gatewayMac).length > 0)
                                                    compact: true
                                                    tonalStyle: true
                                                    pill: true
                                                    text: "+ 信任 MAC"
                                                    onClicked: controller.addTrustedGatewayMac(String(modelData.gatewayMac))
                                                }

                                                UiControls.EtButton {
                                                    visible: Boolean(modelData.ssid && String(modelData.ssid).length > 0)
                                                    compact: true
                                                    tonalStyle: true
                                                    pill: true
                                                    text: "+ 信任 Wi-Fi"
                                                    onClicked: controller.addTrustedSsid(String(modelData.ssid))
                                                }
                                            }
                                        }
                                    }

                                    // Probe Results
                                    ColumnLayout {
                                        visible: toolsRoot.netProbes.length > 0
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Text {
                                            text: "最近锚点探测结果"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeSmall
                                            font.weight: Font.Bold
                                        }

                                        Flow {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Repeater {
                                                model: toolsRoot.netProbes
                                                delegate: UiControls.EtBadge {
                                                    required property var modelData
                                                    readonly property bool ok: Boolean(modelData.reachable)
                                                    text: String(modelData.target || "")
                                                        + (ok ? (" · " + String(modelData.latencyMs || 0) + "ms") : " · 不可达")
                                                    tone: ok ? "success" : "neutral"
                                                    showDot: true
                                                    compact: true
                                                }
                                            }
                                        }
                                    }

                                    // Trust Rules TextAreas
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 12

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.preferredWidth: 1
                                            spacing: 4

                                            Text {
                                                text: "信任网关 MAC（每行一个）"
                                                color: theme.subtext
                                                font.pixelSize: theme.fontSizeCaption
                                            }

                                            UiControls.EtTextArea {
                                                id: trustedMacsField
                                                Layout.fillWidth: true
                                                implicitHeight: 84
                                                monospace: true
                                                placeholderText: "AA:BB:CC:DD:EE:FF"
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.preferredWidth: 1
                                            spacing: 4

                                            Text {
                                                text: "信任 Wi-Fi SSID（每行一个）"
                                                color: theme.subtext
                                                font.pixelSize: theme.fontSizeCaption
                                            }

                                            UiControls.EtTextArea {
                                                id: trustedSsidsField
                                                Layout.fillWidth: true
                                                implicitHeight: 84
                                                monospace: false
                                                placeholderText: "Office-5G"
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // 3. Remote Config Server Subpage (subpage === "remote")
            // -----------------------------------------------------------------
            ScrollView {
                id: remoteScroll
                visible: toolsRoot.subpage === "remote"
                anchors.fill: parent
                contentWidth: availableWidth
                clip: true
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 6 }

                Item {
                    width: remoteScroll.availableWidth
                    implicitHeight: remoteCol.implicitHeight + 24

                    ColumnLayout {
                        id: remoteCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 22
                        anchors.rightMargin: 22
                        anchors.topMargin: 4
                        spacing: 14

                        // Status Card
                        UiControls.EtCard {
                            Layout.fillWidth: true
                            elevated: true
                            customRadius: 20
                            implicitHeight: remoteTopRow.implicitHeight + 32

                            RowLayout {
                                id: remoteTopRow
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 16
                                anchors.rightMargin: 16
                                spacing: 12

                                EtIcon {
                                    name: "server"
                                    size: 20
                                    color: controller.remoteConnected ? theme.delayGood : theme.subtext
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Text {
                                        text: "云端 Config Server 托管"
                                        color: theme.text
                                        font.pixelSize: theme.fontSizeSection
                                        font.weight: Font.Bold
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: controller.remoteConnected
                                            ? "已连接远程配置服务器，实例由云端同步托管"
                                            : "未连接，填写服务器地址后点击保存并连接"
                                        color: theme.subtext
                                        font.pixelSize: theme.fontSizeSmall
                                        elide: Text.ElideRight
                                    }
                                }

                                UiControls.EtBadge {
                                    text: controller.remoteConnected ? "已连接" : "未连接"
                                    tone: controller.remoteConnected ? "success" : "neutral"
                                    showDot: true
                                    compact: true
                                }

                                UiControls.EtButton {
                                    visible: controller.remoteMode
                                    tonalStyle: true
                                    compact: true
                                    pill: true
                                    text: "返回本地组网"
                                    onClicked: controller.setRemoteMode(false)
                                }
                            }
                        }

                        // Validation Error Strip
                        Rectangle {
                            visible: toolsRoot.remoteErrorText.length > 0
                            Layout.fillWidth: true
                            implicitHeight: remoteErrTxt.implicitHeight + 18
                            radius: theme.rounded ? 12 : 0
                            color: theme.withAlpha(theme.danger, theme.dark ? 0.22 : 0.12)

                            Text {
                                id: remoteErrTxt
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                text: toolsRoot.remoteErrorText
                                color: theme.danger
                                font.pixelSize: theme.fontSizeSmall
                                wrapMode: Text.WordWrap
                            }
                        }

                        // Connection Form Card
                        UiControls.EtCard {
                            Layout.fillWidth: true
                            elevated: true
                            customRadius: 20
                            implicitHeight: remoteFormCol.implicitHeight + 32

                            ColumnLayout {
                                id: remoteFormCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 16
                                spacing: 14

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            Layout.fillWidth: true
                                            text: "配置服务器地址"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeSmall
                                            font.weight: Font.Bold
                                        }

                                        UiControls.EtButton {
                                            compact: true
                                            subtleStyle: true
                                            pill: true
                                            text: "填入官方模板"
                                            onClicked: {
                                                serverUrlField.text = "udp://config-server.easytier.cn:22020/"
                                                serverUrlField.forceActiveFocus()
                                            }
                                        }
                                    }

                                    UiControls.EtTextField {
                                        id: serverUrlField
                                        Layout.fillWidth: true
                                        placeholderText: "udp://config-server.easytier.cn:22020/username"
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        spacing: 6

                                        Text {
                                            text: "本机主机名"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeSmall
                                            font.weight: Font.Bold
                                        }

                                        UiControls.EtTextField {
                                            id: remoteHostField
                                            Layout.fillWidth: true
                                            placeholderText: "留空自动使用系统主机名"
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        spacing: 6

                                        Text {
                                            text: "机器码 (Machine ID)"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeSmall
                                            font.weight: Font.Bold
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            UiControls.EtTextField {
                                                id: machineIdField
                                                Layout.fillWidth: true
                                                readOnly: true
                                                placeholderText: "自动生成"
                                            }

                                            UiControls.EtIconButton {
                                                iconName: "copy"
                                                tooltipText: "复制机器码"
                                                enabled: machineIdField.text.length > 0
                                                onClicked: controller.copyText(machineIdField.text)
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 1
                                    color: theme.hairline
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    Text {
                                        Layout.fillWidth: true
                                        text: "启用安全模式 (Secure Mode)"
                                        color: theme.text
                                        font.pixelSize: theme.fontSizeBody
                                    }

                                    UiControls.EtSwitch {
                                        id: remoteSecureSw
                                        onToggled: toolsRoot.remoteSecureMode = checked
                                        Binding {
                                            target: remoteSecureSw
                                            property: "checked"
                                            value: toolsRoot.remoteSecureMode
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // 4. Runtime Events Timeline Subpage (subpage === "events")
            // -----------------------------------------------------------------
            Item {
                visible: toolsRoot.subpage === "events"
                anchors.fill: parent
                anchors.leftMargin: 22
                anchors.rightMargin: 22
                anchors.topMargin: 4
                anchors.bottomMargin: 18

                UiControls.EtCard {
                    visible: controller.eventModel.count === 0
                    anchors.fill: parent
                    elevated: true
                    customRadius: 20

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 10

                        EtIcon {
                            Layout.alignment: Qt.AlignHCenter
                            name: "log"
                            size: 28
                            color: theme.faint
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "暂无运行事件"
                            color: theme.subtext
                            font.pixelSize: theme.fontSizeBody
                        }
                    }
                }

                ListView {
                    id: eventListView
                    visible: controller.eventModel.count > 0
                    anchors.fill: parent
                    clip: true
                    reuseItems: true
                    spacing: 8
                    model: controller.eventModel
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 6 }

                    delegate: UiControls.EtCard {
                        id: evCard
                        required property int index
                        required property string timeText
                        required property string rawTime
                        required property string eventType
                        required property string title
                        required property string summary
                        required property string rawJson
                        required property string severity

                        readonly property string evKey: rawTime + "|" + eventType + "|" + String(index)
                        readonly property bool expanded: toolsRoot.expandedEventKey === evKey

                        width: ListView.view ? ListView.view.width - 8 : 300
                        elevated: false
                        customRadius: 16
                        implicitHeight: evCol.implicitHeight + 24

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                toolsRoot.expandedEventKey = evCard.expanded ? "" : evCard.evKey
                            }
                        }

                        ColumnLayout {
                            id: evCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 12
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Rectangle {
                                    Layout.preferredWidth: 8
                                    Layout.preferredHeight: 8
                                    radius: 4
                                    color: toolsRoot.eventSeverityColor(evCard.severity)
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: evCard.title.length > 0 ? evCard.title : evCard.eventType
                                    color: theme.text
                                    font.pixelSize: theme.fontSizeBody
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: evCard.timeText
                                    color: theme.faint
                                    font.pixelSize: theme.fontSizeCaption
                                    font.family: "Consolas"
                                }

                                EtIcon {
                                    name: evCard.expanded ? "chevron_down" : "chevron_right"
                                    size: 14
                                    color: theme.faint
                                }
                            }

                            Text {
                                visible: evCard.summary.length > 0
                                Layout.fillWidth: true
                                text: evCard.summary
                                color: theme.subtext
                                font.pixelSize: theme.fontSizeSmall
                                wrapMode: Text.WordWrap
                            }

                            Rectangle {
                                visible: evCard.expanded && evCard.rawJson.length > 0
                                Layout.fillWidth: true
                                implicitHeight: jsonCol.implicitHeight + 16
                                color: theme.cardSurface
                                radius: theme.rounded ? 10 : 0

                                ColumnLayout {
                                    id: jsonCol
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 8
                                    spacing: 6

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            Layout.fillWidth: true
                                            text: evCard.eventType
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                            font.family: "Consolas"
                                            elide: Text.ElideRight
                                        }

                                        UiControls.EtButton {
                                            compact: true
                                            subtleStyle: true
                                            pill: true
                                            text: "复制 JSON"
                                            onClicked: controller.copyText(evCard.rawJson)
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: evCard.rawJson
                                        color: theme.text
                                        font.pixelSize: theme.fontSizeCaption
                                        font.family: "Consolas"
                                        wrapMode: Text.WrapAnywhere
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
