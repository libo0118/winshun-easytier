import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ApplicationWindow {
    id: root
    visible: false
    width: 1080
    height: 720
    minimumWidth: 880
    minimumHeight: 600
    color: theme.page
    title: "EasyTier 异地组网"

    palette.window: theme.surface
    palette.windowText: theme.text
    palette.base: theme.control
    palette.text: theme.text
    palette.button: theme.control
    palette.buttonText: theme.text
    palette.highlight: theme.accentFill
    palette.highlightedText: theme.accentText

    property int activeTab: 0
    property string pendingDeleteId: ""
    property string pendingDeleteName: ""

    readonly property var currentProfile: controller.selectedProfile || ({})
    readonly property var currentRuntime: controller.selectedRuntime || ({})
    readonly property bool currentRunning: Boolean(currentRuntime.running)
    readonly property string currentInstanceName: {
        const p = currentProfile
        if (p && p.instanceName && String(p.instanceName).length > 0) {
            return String(p.instanceName)
        }
        if (p && p.networkName && String(p.networkName).length > 0) {
            return String(p.networkName)
        }
        return "未选择网络"
    }

    function autoBypassShortLabel() {
        const st = controller.autoBypassState
        if (st === "standby") return "自动待机"
        if (st === "active") return "自动运行"
        if (st === "forced_on") return "强制开启"
        if (st === "forced_off") return "强制待机"
        if (st === "no_network") return "等待网络"
        if (st === "probing") return "探测中"
        return "未启用"
    }

    onClosing: (close) => {
        if (!controller.standaloneMode && !controller.shuttingDown) {
            close.accepted = false
            controller.hideWindow()
        }
    }

    Shortcut {
        sequence: "F5"
        enabled: root.visible && !controller.busy && !controller.dialogOpen
        onActivated: controller.refreshNow()
    }

    Connections {
        target: controller
        function onOpenConfigTabRequested() {
            if (controller.remoteMode) {
                controller.setRemoteMode(false)
            }
            if (controller.autoBypassMode) {
                controller.setAutoBypassMode(false)
            }
            root.activeTab = 1
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // =====================================================================
        // Left Sidebar (236px, FlClash Material 3 Expressive Style)
        // =====================================================================
        Rectangle {
            id: sidebar
            Layout.preferredWidth: 236
            Layout.minimumWidth: 236
            Layout.maximumWidth: 236
            Layout.fillHeight: true
            color: theme.sidebarBackground

            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 16
                anchors.bottomMargin: 12
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                // Brand Header
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 2
                        Layout.rightMargin: 2
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            radius: theme.rounded ? 11 : 0
                            color: theme.tonalContainer

                            Image {
                                anchors.centerIn: parent
                                width: 24
                                height: 24
                                source: "qrc:/et/icon.png"
                                sourceSize.width: 48
                                sourceSize.height: 48
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: "EasyTier"
                                color: theme.text
                                font.pixelSize: theme.fontSizeTitle
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "v" + controller.appVersion + " · " + controller.coreVersionText
                                color: theme.subtext
                                font.pixelSize: theme.fontSizeCaption
                                elide: Text.ElideRight
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        UiControls.EtBadge {
                            labelText: controller.isElevated ? "管理员" : "标准权限"
                            badgeHeight: 20
                            horizontalPad: 7
                            bgColor: controller.isElevated ? theme.successBg : theme.warningBg
                            borderColor: controller.isElevated ? theme.successBorder : theme.warningBorder
                            textColor: controller.isElevated ? theme.successText : theme.warningText
                            hasBorder: true
                            boldText: true
                        }

                        UiControls.EtBadge {
                            labelText: controller.ffiLoaded ? "FFI 就绪" : "FFI 缺失"
                            badgeHeight: 20
                            horizontalPad: 7
                            bgColor: controller.ffiLoaded
                                ? theme.infoBg
                                : theme.withAlpha(theme.danger, theme.dark ? 0.22 : 0.12)
                            borderColor: controller.ffiLoaded
                                ? theme.infoBorder
                                : theme.withAlpha(theme.danger, 0.55)
                            textColor: controller.ffiLoaded ? theme.infoText : theme.danger
                            hasBorder: true
                            boldText: true
                        }

                        Item { Layout.fillWidth: true }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: theme.softBorder
                }

                // Network Instances Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: controller.remoteMode ? "远程托管实例" : "组网实例"
                        color: theme.subtext
                        font.pixelSize: theme.fontSizeCaption
                        font.weight: Font.DemiBold
                    }

                    UiControls.EtBadge {
                        labelText: controller.runningCount + "/" + controller.totalCount
                        horizontalPad: 6
                        badgeHeight: 18
                        bgColor: theme.tonalContainer
                        textColor: theme.accent
                        boldText: true
                    }

                    Item { Layout.fillWidth: true }

                    UiControls.EtButton {
                        visible: !controller.remoteMode
                        compact: true
                        primaryStyle: true
                        pill: true
                        implicitHeight: 24
                        leftPadding: 9
                        rightPadding: 9
                        text: "+ 新建"
                        enabled: !controller.busy
                        onClicked: {
                            controller.setAutoBypassMode(false)
                            controller.createNetwork()
                            root.activeTab = 1
                        }
                    }
                }

                // Compact Network Instance Cards
                ScrollView {
                    id: sidebarListScroll
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: availableWidth
                    clip: true
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 5 }

                    Item {
                        width: sidebarListScroll.availableWidth
                        implicitHeight: netListCol.implicitHeight + 4

                        ColumnLayout {
                            id: netListCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.rightMargin: 4
                            spacing: 6

                            UiControls.EtCard {
                                visible: controller.totalCount === 0
                                Layout.fillWidth: true
                                implicitHeight: 62
                                customRadius: 11
                                color: theme.cardSurface

                                Text {
                                    anchors.centerIn: parent
                                    width: parent.width - 16
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.WordWrap
                                    text: controller.remoteMode
                                        ? "连接配置服务器后将显示托管网络"
                                        : "点击上方“+ 新建”添加组网配置"
                                    color: theme.faint
                                    font.pixelSize: theme.fontSizeCaption
                                }
                            }

                            Repeater {
                                model: controller.networkModel
                                delegate: UiControls.EtCard {
                                    id: netCard
                                    Layout.fillWidth: true
                                    implicitHeight: cardInnerCol.implicitHeight + 16
                                    customRadius: 11
                                    highlighted: Boolean(model.isSelected)
                                    interactive: true
                                    hovered: cardMouse.containsMouse
                                    border.color: model.isSelected
                                        ? theme.activeCardBorder
                                        : (model.hasError ? theme.withAlpha(theme.danger, 0.55) : (cardMouse.containsMouse ? theme.accent : theme.softBorder))

                                    MouseArea {
                                        id: cardMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            controller.selectNetwork(model.instanceId)
                                            if (controller.autoBypassMode) {
                                                controller.setAutoBypassMode(false)
                                            }
                                            if (controller.remoteMode && !model.isRemoteManaged) {
                                                controller.setRemoteMode(false)
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        id: cardInnerCol
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: 8
                                        spacing: 4

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Rectangle {
                                                Layout.preferredWidth: 7
                                                Layout.preferredHeight: 7
                                                Layout.alignment: Qt.AlignVCenter
                                                radius: theme.rounded ? 3.5 : 0
                                                color: model.running
                                                    ? "#10B981"
                                                    : (model.hasError ? theme.danger : theme.faint)
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                Layout.alignment: Qt.AlignVCenter
                                                text: model.instanceName.length > 0
                                                    ? model.instanceName
                                                    : (model.networkName.length > 0 ? model.networkName : "未命名网络")
                                                color: model.isSelected ? theme.accent : theme.text
                                                font.pixelSize: theme.fontSizeSmall
                                                font.weight: model.isSelected ? Font.Bold : Font.DemiBold
                                                elide: Text.ElideRight
                                            }

                                            UiControls.EtSwitch {
                                                id: netSwitch
                                                Layout.alignment: Qt.AlignVCenter
                                                enabled: !controller.busy && controller.ffiLoaded && !model.isRemoteManaged
                                                onToggled: controller.toggleNetwork(model.instanceId, checked)
                                                Binding {
                                                    target: netSwitch
                                                    property: "checked"
                                                    value: model.running
                                                }
                                            }
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Text {
                                                Layout.fillWidth: true
                                                text: model.virtualIp.length > 0
                                                    ? model.virtualIp
                                                    : (model.networkName.length > 0 ? model.networkName : "未连接")
                                                color: model.virtualIp.length > 0 ? theme.accent : theme.subtext
                                                font.pixelSize: theme.fontSizeCaption
                                                font.family: model.virtualIp.length > 0 ? "Consolas" : Qt.application.font.family
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                text: model.running
                                                    ? (model.peerCount + " 节点")
                                                    : (model.hasError ? "异常" : "已停止")
                                                color: model.running
                                                    ? theme.successText
                                                    : (model.hasError ? theme.danger : theme.faint)
                                                font.pixelSize: theme.fontSizeCaption
                                                font.weight: model.running ? Font.Medium : Font.Normal
                                            }
                                        }

                                        Flow {
                                            visible: model.rawTomlMode || model.isRemoteManaged
                                            Layout.fillWidth: true
                                            spacing: 4

                                            UiControls.EtBadge {
                                                visible: model.rawTomlMode
                                                labelText: "TOML"
                                                badgeHeight: 17
                                                horizontalPad: 5
                                                bgColor: theme.infoBg
                                                borderColor: theme.infoBorder
                                                textColor: theme.infoText
                                                hasBorder: true
                                            }

                                            UiControls.EtBadge {
                                                visible: model.isRemoteManaged
                                                labelText: "远程托管"
                                                badgeHeight: 17
                                                horizontalPad: 5
                                                bgColor: theme.warningBg
                                                borderColor: theme.warningBorder
                                                textColor: theme.warningText
                                                hasBorder: true
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Batch Start / Stop
                RowLayout {
                    visible: !controller.remoteMode
                    Layout.fillWidth: true
                    spacing: 6

                    UiControls.EtButton {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        compact: true
                        tonalStyle: true
                        text: "全部启动"
                        enabled: !controller.busy && controller.ffiLoaded && controller.totalCount > 0
                        onClicked: controller.startAllNetworks()
                    }

                    UiControls.EtButton {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        compact: true
                        text: "全部停止"
                        enabled: !controller.busy && controller.runningCount > 0
                        onClicked: controller.stopAllNetworks()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: theme.softBorder
                }

                // Bottom Mode Navigation Capsules (Local / Remote / Auto-Bypass)
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    // Nav 1: Local Mesh
                    Rectangle {
                        id: navLocalBtn
                        readonly property bool active: !controller.remoteMode && !controller.autoBypassMode
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: theme.rounded ? 11 : 0
                        color: active ? theme.navActiveBg : (navLocalMouse.containsMouse ? theme.hover : "transparent")
                        Behavior on color { ColorAnimation { duration: 100 } }

                        Rectangle {
                            visible: navLocalBtn.active
                            width: 3; height: 16; radius: 1.5
                            color: theme.accentFill
                            anchors.left: parent.left; anchors.leftMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 13; anchors.rightMargin: 10
                            spacing: 8
                            Text {
                                Layout.fillWidth: true
                                text: "本地组网"
                                color: navLocalBtn.active ? theme.accent : theme.text
                                font.pixelSize: theme.fontSizeSmall
                                font.weight: navLocalBtn.active ? Font.DemiBold : Font.Normal
                            }
                            UiControls.EtBadge {
                                labelText: String(controller.runningCount)
                                badgeHeight: 18
                                horizontalPad: 6
                                bgColor: navLocalBtn.active ? theme.accentFill : theme.badgeNeutralBg
                                textColor: navLocalBtn.active ? theme.accentText : theme.badgeNeutralText
                            }
                        }

                        MouseArea {
                            id: navLocalMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                controller.setAutoBypassMode(false)
                                controller.setRemoteMode(false)
                            }
                        }
                    }

                    // Nav 2: Remote Config Server
                    Rectangle {
                        id: navRemoteBtn
                        readonly property bool active: controller.remoteMode && !controller.autoBypassMode
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: theme.rounded ? 11 : 0
                        color: active ? theme.navActiveBg : (navRemoteMouse.containsMouse ? theme.hover : "transparent")
                        Behavior on color { ColorAnimation { duration: 100 } }

                        Rectangle {
                            visible: navRemoteBtn.active
                            width: 3; height: 16; radius: 1.5
                            color: theme.accentFill
                            anchors.left: parent.left; anchors.leftMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 13; anchors.rightMargin: 10
                            spacing: 8
                            Text {
                                Layout.fillWidth: true
                                text: "远程配置"
                                color: navRemoteBtn.active ? theme.accent : theme.text
                                font.pixelSize: theme.fontSizeSmall
                                font.weight: navRemoteBtn.active ? Font.DemiBold : Font.Normal
                            }
                            Rectangle {
                                visible: controller.remoteConnected
                                width: 7; height: 7; radius: 3.5
                                color: "#10B981"
                            }
                        }

                        MouseArea {
                            id: navRemoteMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                controller.setAutoBypassMode(false)
                                controller.setRemoteMode(true)
                            }
                        }
                    }

                    // Nav 3: Smart LAN Auto-Bypass
                    Rectangle {
                        id: navBypassBtn
                        readonly property bool active: controller.autoBypassMode
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: theme.rounded ? 11 : 0
                        color: active ? theme.navActiveBg : (navBypassMouse.containsMouse ? theme.hover : "transparent")
                        Behavior on color { ColorAnimation { duration: 100 } }

                        Rectangle {
                            visible: navBypassBtn.active
                            width: 3; height: 16; radius: 1.5
                            color: theme.accentFill
                            anchors.left: parent.left; anchors.leftMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 13; anchors.rightMargin: 8
                            spacing: 6
                            Text {
                                Layout.fillWidth: true
                                text: "智能避让"
                                color: navBypassBtn.active ? theme.accent : theme.text
                                font.pixelSize: theme.fontSizeSmall
                                font.weight: navBypassBtn.active ? Font.DemiBold : Font.Normal
                            }
                            UiControls.EtBadge {
                                labelText: root.autoBypassShortLabel()
                                badgeHeight: 18
                                horizontalPad: 6
                                bgColor: controller.autoBypassStandby
                                    ? theme.infoBg
                                    : (controller.autoBypassState === "active" || controller.autoBypassState === "forced_on"
                                        ? theme.successBg : theme.badgeNeutralBg)
                                textColor: controller.autoBypassStandby
                                    ? theme.infoText
                                    : (controller.autoBypassState === "active" || controller.autoBypassState === "forced_on"
                                        ? theme.successText : theme.badgeNeutralText)
                            }
                        }

                        MouseArea {
                            id: navBypassMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: controller.setAutoBypassMode(true)
                        }
                    }
                }

                // Bottom Utility Actions
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    UiControls.EtButton {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        compact: true
                        subtleStyle: true
                        text: "导入 TOML"
                        enabled: !controller.busy
                        onClicked: controller.importTomlFile()
                    }

                    UiControls.EtButton {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        compact: true
                        subtleStyle: true
                        text: "关于"
                        onClicked: aboutDialog.open()
                    }
                }
            }
        }

        // Sidebar right hairline
        Rectangle {
            Layout.preferredWidth: 1
            Layout.fillHeight: true
            color: theme.softBorder
        }

        // =====================================================================
        // Right Main Content Area
        // =====================================================================
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Top Header Bar (FlClash style)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 60
                color: theme.page

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    spacing: 10

                    ColumnLayout {
                        spacing: 1
                        Text {
                            text: controller.autoBypassMode
                                ? "智能内网避让"
                                : (controller.remoteMode ? "远程配置服务器" : root.currentInstanceName)
                            color: theme.text
                            font.pixelSize: 18
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }
                        Text {
                            text: controller.autoBypassMode
                                ? "物理网卡探测与自动待机引擎"
                                : (controller.remoteMode
                                    ? "云端 Config Server 实时同步托管"
                                    : (root.currentProfile.networkName ? ("虚拟网络 · " + String(root.currentProfile.networkName)) : "EasyTier 异地组网"))
                            color: theme.subtext
                            font.pixelSize: theme.fontSizeCaption
                            elide: Text.ElideRight
                        }
                    }

                    // Local Mode Segmented Tab Bar
                    UiControls.EtSegmentedBar {
                        visible: !controller.remoteMode && !controller.autoBypassMode
                        Layout.preferredWidth: 276
                        Layout.leftMargin: 10
                        compact: true
                        currentValue: String(root.activeTab)
                        options: [
                            { value: "0", label: "仪表盘状态" },
                            { value: "1", label: "配置向导" },
                            { value: "2", label: "TOML 编辑" }
                        ]
                        onActivated: (val) => { root.activeTab = parseInt(val, 10) }
                    }

                    Item { Layout.fillWidth: true }

                    UiControls.EtBadge {
                        visible: !controller.remoteMode && !controller.autoBypassMode && Boolean(root.currentProfile.rawTomlMode)
                        labelText: "原始 TOML"
                        bgColor: theme.infoBg
                        borderColor: theme.infoBorder
                        textColor: theme.infoText
                        hasBorder: true
                        boldText: true
                    }

                    UiControls.EtButton {
                        visible: !controller.remoteMode && !controller.autoBypassMode
                        compact: true
                        subtleStyle: true
                        text: "复制副本"
                        enabled: !controller.busy && controller.selectedInstanceId.length > 0
                        onClicked: controller.duplicateNetwork(controller.selectedInstanceId)
                    }

                    UiControls.EtButton {
                        visible: !controller.remoteMode && !controller.autoBypassMode
                        compact: true
                        dangerStyle: true
                        text: "删除"
                        enabled: !controller.busy && controller.selectedInstanceId.length > 0 && controller.totalCount > 1
                        onClicked: {
                            root.pendingDeleteId = controller.selectedInstanceId
                            root.pendingDeleteName = root.currentInstanceName
                            deleteConfirmPopup.open()
                        }
                    }

                    UiControls.EtButton {
                        compact: true
                        tonalStyle: true
                        pill: true
                        text: controller.busy ? "同步中…" : "刷新"
                        enabled: !controller.busy
                        onClicked: controller.refreshNow()
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: theme.softBorder
            }

            // Top Warning / Info Banners Container
            ColumnLayout {
                visible: !controller.ffiLoaded || !controller.isElevated || controller.legacyGuiRunning || controller.autoBypassStandby
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                Layout.topMargin: 10
                spacing: 6

                // FFI missing banner
                UiControls.EtCard {
                    visible: !controller.ffiLoaded
                    Layout.fillWidth: true
                    implicitHeight: ffiWarnTxt.implicitHeight + 16
                    customRadius: 11
                    color: theme.withAlpha(theme.danger, theme.dark ? 0.20 : 0.10)
                    border.color: theme.withAlpha(theme.danger, 0.55)

                    Text {
                        id: ffiWarnTxt
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12; anchors.rightMargin: 12
                        text: "FFI 核心库未加载：" + (controller.ffiErrorText.length > 0
                            ? controller.ffiErrorText
                            : "缺少 easytier_ffi.dll，组网启停与校验功能已禁用。")
                        color: theme.danger
                        font.pixelSize: theme.fontSizeSmall
                        wrapMode: Text.WordWrap
                    }
                }

                // Non-admin read-only hint banner
                UiControls.EtCard {
                    visible: !controller.isElevated
                    Layout.fillWidth: true
                    implicitHeight: privWarnTxt.implicitHeight + 16
                    customRadius: 11
                    color: theme.warningBg
                    border.color: theme.warningBorder

                    Text {
                        id: privWarnTxt
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12; anchors.rightMargin: 12
                        text: "当前以标准权限运行：创建 Wintun 虚拟网卡需要管理员权限；非管理员下仅支持编辑配置、查看状态或启用无 TUN (no_tun) 模式。"
                        color: theme.warningText
                        font.pixelSize: theme.fontSizeSmall
                        wrapMode: Text.WordWrap
                    }
                }

                // Legacy easytier-gui.exe conflict banner
                UiControls.EtCard {
                    visible: controller.legacyGuiRunning
                    Layout.fillWidth: true
                    implicitHeight: legacyRow.implicitHeight + 16
                    customRadius: 11
                    color: theme.warningBg
                    border.color: theme.warningBorder

                    RowLayout {
                        id: legacyRow
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12; anchors.rightMargin: 10
                        spacing: 10

                        Text {
                            Layout.fillWidth: true
                            text: "检测到原生 easytier-gui.exe 正在同时运行，可能引发端口 (11010/11011) 或虚拟网卡冲突，建议先退出其中一个客户端。"
                            color: theme.warningText
                            font.pixelSize: theme.fontSizeSmall
                            wrapMode: Text.WordWrap
                        }

                        UiControls.EtButton {
                            compact: true
                            text: "重新检测"
                            onClicked: controller.checkLegacyGuiConflict()
                        }
                    }
                }

                // Smart LAN Standby Info Banner
                UiControls.EtCard {
                    visible: controller.autoBypassStandby
                    Layout.fillWidth: true
                    implicitHeight: standbyRow.implicitHeight + 16
                    customRadius: 11
                    color: theme.infoBg
                    border.color: theme.infoBorder

                    RowLayout {
                        id: standbyRow
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12; anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            text: controller.autoBypassReason
                            color: theme.infoText
                            font.pixelSize: theme.fontSizeSmall
                            wrapMode: Text.WordWrap
                        }

                        UiControls.EtButton {
                            compact: true
                            text: "临时强制开启"
                            enabled: !controller.busy
                            onClicked: controller.setAutoBypassOverride("force_on")
                        }

                        UiControls.EtButton {
                            compact: true
                            text: "立即重检"
                            enabled: !controller.busy && !controller.autoBypassProbing
                            onClicked: controller.triggerAutoBypassCheckNow(true)
                        }
                    }
                }
            }

            // Main Content Stack
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                StatusView {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    anchors.topMargin: 12
                    anchors.bottomMargin: 8
                    visible: !controller.remoteMode && !controller.autoBypassMode && root.activeTab === 0
                    onOpenVpnPortalRequested: (instId) => vpnPortalDialog.openForInstance(instId)
                    onOpenConfigRequested: root.activeTab = 1
                    onOpenAutoBypassRequested: controller.setAutoBypassMode(true)
                }

                ConfigView {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    anchors.topMargin: 12
                    anchors.bottomMargin: 8
                    visible: !controller.remoteMode && !controller.autoBypassMode && root.activeTab === 1
                    onSwitchToTomlRequested: root.activeTab = 2
                }

                TomlEditorView {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    anchors.topMargin: 12
                    anchors.bottomMargin: 8
                    visible: !controller.remoteMode && !controller.autoBypassMode && root.activeTab === 2
                    onSwitchToConfigRequested: root.activeTab = 1
                }

                RemoteServerView {
                    anchors.fill: parent
                    anchors.margins: 16
                    visible: controller.remoteMode && !controller.autoBypassMode
                }

                AutoBypassView {
                    anchors.fill: parent
                    anchors.margins: 16
                    visible: controller.autoBypassMode
                }
            }

            // Bottom Status Bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                color: theme.surface

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: 1
                    color: theme.softBorder
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 7
                        Layout.preferredHeight: 7
                        radius: theme.rounded ? 3.5 : 0
                        color: controller.statusError
                            ? theme.danger
                            : (controller.runningCount > 0 || controller.remoteConnected ? "#10B981" : theme.faint)
                    }

                    Text {
                        Layout.fillWidth: true
                        text: controller.statusMessage.length > 0 ? controller.statusMessage : "就绪"
                        color: controller.statusError ? theme.danger : theme.subtext
                        font.pixelSize: theme.fontSizeCaption
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        visible: controller.busy
                        Layout.preferredWidth: 96
                        Layout.preferredHeight: 5
                        radius: theme.rounded ? 2.5 : 0
                        color: theme.cardSurface
                        clip: true

                        Rectangle {
                            width: 38
                            height: parent.height
                            radius: parent.radius
                            color: theme.accent
                            NumberAnimation on x {
                                running: root.visible && controller.busy
                                from: -38
                                to: 96
                                duration: 900
                                loops: Animation.Infinite
                            }
                        }
                    }

                    Text {
                        text: controller.remoteMode
                            ? (controller.remoteConnected ? "远程已连接" : "远程未连接")
                            : ("运行中 " + controller.runningCount + " / " + controller.totalCount)
                        color: theme.faint
                        font.pixelSize: theme.fontSizeCaption
                    }
                }
            }
        }
    }

    VpnPortalDialog {
        id: vpnPortalDialog
    }

    AboutDialog {
        id: aboutDialog
    }

    Popup {
        id: deleteConfirmPopup
        modal: true
        focus: true
        padding: 0
        anchors.centerIn: Overlay.overlay
        width: Math.max(300, Math.min(400, Overlay.overlay ? Overlay.overlay.width - 36 : 400))
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        onOpened: controller.setDialogOpen(true)
        onClosed: controller.setDialogOpen(false)

        Overlay.modal: Rectangle {
            color: theme.withAlpha("#000000", theme.dark ? 0.52 : 0.28)
        }

        background: UiControls.EtCard {
            color: theme.surface
            border.color: theme.windowEdge
        }

        contentItem: ColumnLayout {
            spacing: 0

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 46

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 10

                    Text {
                        Layout.fillWidth: true
                        text: "确认删除网络配置"
                        color: theme.text
                        font.pixelSize: theme.fontSizeSection
                        font.weight: Font.DemiBold
                    }

                    UiControls.EtCloseButton {
                        onClicked: deleteConfirmPopup.close()
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: theme.softBorder
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.margins: 16
                spacing: 12

                Text {
                    Layout.fillWidth: true
                    text: "确定要删除网络「" + root.pendingDeleteName + "」吗？若该实例正在运行，将先停止后再移除本地配置。"
                    color: theme.subtext
                    font.pixelSize: theme.fontSizeSmall
                    wrapMode: Text.WordWrap
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Item { Layout.fillWidth: true }

                    UiControls.EtButton {
                        text: "取消"
                        onClicked: deleteConfirmPopup.close()
                    }

                    UiControls.EtButton {
                        dangerStyle: true
                        text: "确认删除"
                        onClicked: {
                            const id = root.pendingDeleteId
                            deleteConfirmPopup.close()
                            if (id.length > 0) {
                                controller.deleteNetwork(id)
                            }
                        }
                    }
                }
            }
        }
    }
}
