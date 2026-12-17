import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ApplicationWindow {
    id: root
    visible: false
    width: 1040
    height: 700
    minimumWidth: 860
    minimumHeight: 580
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

        // Left Sidebar (248px)
        Rectangle {
            id: sidebar
            Layout.preferredWidth: 248
            Layout.minimumWidth: 248
            Layout.maximumWidth: 248
            Layout.fillHeight: true
            color: theme.sidebarBackground

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                // Brand + Badges
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Image {
                            source: "qrc:/et/icon.png"
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 30
                            sourceSize.width: 60
                            sourceSize.height: 60
                            fillMode: Image.PreserveAspectFit
                            smooth: true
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
                                text: controller.coreVersionText
                                color: theme.subtext
                                font.pixelSize: theme.fontSizeCaption
                                elide: Text.ElideRight
                            }
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: 6

                        UiControls.EtBadge {
                            labelText: controller.isElevated ? "管理员权限" : "标准权限"
                            bgColor: controller.isElevated ? theme.successBg : theme.warningBg
                            borderColor: controller.isElevated ? theme.successBorder : theme.warningBorder
                            textColor: controller.isElevated ? theme.successText : theme.warningText
                            hasBorder: true
                            boldText: true
                        }

                        UiControls.EtBadge {
                            labelText: controller.ffiLoaded ? "FFI 就绪" : "FFI 缺失"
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
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: theme.softBorder
                }

                // Network list header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: controller.remoteMode ? "远程托管实例" : "网络列表"
                        color: theme.subtext
                        font.pixelSize: theme.fontSizeSmall
                        font.weight: Font.DemiBold
                    }

                    UiControls.EtBadge {
                        labelText: controller.runningCount + "/" + controller.totalCount
                        horizontalPad: 6
                        badgeHeight: 18
                    }

                    Item { Layout.fillWidth: true }

                    UiControls.EtButton {
                        visible: !controller.remoteMode
                        compact: true
                        primaryStyle: true
                        text: "+ 新建"
                        enabled: !controller.busy
                        onClicked: {
                            controller.createNetwork()
                            root.activeTab = 1
                        }
                    }
                }

                // Multi-network card list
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

                            Rectangle {
                                visible: controller.totalCount === 0
                                Layout.fillWidth: true
                                implicitHeight: 62
                                color: theme.cardSurface
                                radius: Math.min(theme.cardRadius, 8)
                                border.width: 1
                                border.color: theme.softBorder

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
                                delegate: Rectangle {
                                    id: netCard
                                    Layout.fillWidth: true
                                    implicitHeight: cardInnerCol.implicitHeight + 16
                                    color: model.isSelected
                                        ? theme.activeCardBg
                                        : (cardMouse.containsMouse ? theme.hover : theme.surface)
                                    radius: Math.min(theme.cardRadius, 8)
                                    border.width: model.isSelected ? 1.5 : 1
                                    border.color: model.isSelected
                                        ? theme.activeCardBorder
                                        : (model.hasError ? theme.withAlpha(theme.danger, 0.55) : theme.softBorder)

                                    MouseArea {
                                        id: cardMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            controller.selectNetwork(model.instanceId)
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
                                                Layout.preferredWidth: 8
                                                Layout.preferredHeight: 8
                                                Layout.alignment: Qt.AlignVCenter
                                                radius: theme.rounded ? 4 : 0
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
                                                color: theme.text
                                                font.pixelSize: theme.fontSizeSmall
                                                font.weight: model.isSelected ? Font.Bold : Font.DemiBold
                                                elide: Text.ElideRight
                                            }

                                            UiControls.EtSwitch {
                                                id: netSwitch
                                                Layout.preferredWidth: 36
                                                Layout.minimumWidth: 36
                                                Layout.alignment: Qt.AlignVCenter
                                                checked: model.running
                                                enabled: !controller.busy && controller.ffiLoaded && !model.isRemoteManaged
                                                onToggled: {
                                                    const nextState = netSwitch.checked
                                                    netSwitch.checked = Qt.binding(function() { return model.running })
                                                    controller.toggleNetwork(model.instanceId, nextState)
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

                // Local vs Remote Mode Toggle
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 32
                    color: theme.cardSurface
                    radius: theme.controlRadius
                    border.width: 1
                    border.color: theme.softBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 3

                        UiControls.EtButton {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            compact: true
                            primaryStyle: !controller.remoteMode && !controller.autoBypassMode
                            subtleStyle: controller.remoteMode || controller.autoBypassMode
                            text: "本地组网"
                            onClicked: {
                                controller.setAutoBypassMode(false)
                                controller.setRemoteMode(false)
                            }
                        }

                        UiControls.EtButton {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            compact: true
                            primaryStyle: controller.remoteMode && !controller.autoBypassMode
                            subtleStyle: !controller.remoteMode || controller.autoBypassMode
                            text: controller.remoteConnected ? "远程配置 ●" : "远程配置"
                            onClicked: controller.setRemoteMode(true)
                        }
                    }
                }

                // Smart LAN Auto-Bypass Button
                UiControls.EtButton {
                    Layout.fillWidth: true
                    compact: true
                    primaryStyle: controller.autoBypassMode
                    text: {
                        const st = controller.autoBypassState
                        if (st === "standby") return "智能避让 · 自动待机"
                        if (st === "active") return "智能避让 · 自动运行"
                        if (st === "forced_on") return "智能避让 · 强制开启"
                        if (st === "forced_off") return "智能避让 · 强制待机"
                        if (st === "no_network") return "智能避让 · 等待网络"
                        if (st === "probing") return "智能避让 · 探测中"
                        return "智能避让 · 未启用"
                    }
                    onClicked: controller.setAutoBypassMode(true)
                }

                // Bottom Utility Actions
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    UiControls.EtButton {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        compact: true
                        text: "导入 TOML"
                        enabled: !controller.busy
                        onClicked: controller.importTomlFile()
                    }

                    UiControls.EtButton {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        compact: true
                        text: "关于"
                        onClicked: aboutDialog.open()
                    }
                }
            }
        }

        // Sidebar right border
        Rectangle {
            Layout.preferredWidth: 1
            Layout.fillHeight: true
            color: theme.softBorder
        }

        // Right Main Content Area
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Top Warning Banners Container
            ColumnLayout {
                visible: !controller.ffiLoaded || !controller.isElevated || controller.legacyGuiRunning || controller.autoBypassStandby
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                Layout.topMargin: 12
                spacing: 6

                // FFI missing banner
                Rectangle {
                    visible: !controller.ffiLoaded
                    Layout.fillWidth: true
                    implicitHeight: ffiWarnTxt.implicitHeight + 14
                    color: theme.withAlpha(theme.danger, theme.dark ? 0.20 : 0.10)
                    radius: theme.controlRadius
                    border.width: 1
                    border.color: theme.withAlpha(theme.danger, 0.55)

                    Text {
                        id: ffiWarnTxt
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        text: "FFI 核心库未加载：" + (controller.ffiErrorText.length > 0
                            ? controller.ffiErrorText
                            : "缺少 easytier_ffi.dll，组网启停与校验功能已禁用。")
                        color: theme.danger
                        font.pixelSize: theme.fontSizeSmall
                        wrapMode: Text.WordWrap
                    }
                }

                // Non-admin read-only hint banner
                Rectangle {
                    visible: !controller.isElevated
                    Layout.fillWidth: true
                    implicitHeight: privWarnTxt.implicitHeight + 14
                    color: theme.warningBg
                    radius: theme.controlRadius
                    border.width: 1
                    border.color: theme.warningBorder

                    Text {
                        id: privWarnTxt
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        text: "当前以标准权限运行：创建 Wintun 虚拟网卡需要管理员权限；非管理员下仅支持编辑配置、查看状态或启用无 TUN (no_tun) 模式。"
                        color: theme.warningText
                        font.pixelSize: theme.fontSizeSmall
                        wrapMode: Text.WordWrap
                    }
                }

                // Legacy easytier-gui.exe conflict banner
                Rectangle {
                    visible: controller.legacyGuiRunning
                    Layout.fillWidth: true
                    implicitHeight: legacyRow.implicitHeight + 14
                    color: theme.warningBg
                    radius: theme.controlRadius
                    border.width: 1
                    border.color: theme.warningBorder

                    RowLayout {
                        id: legacyRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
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
                Rectangle {
                    visible: controller.autoBypassStandby
                    Layout.fillWidth: true
                    implicitHeight: standbyRow.implicitHeight + 14
                    color: theme.infoBg
                    radius: theme.controlRadius
                    border.width: 1
                    border.color: theme.infoBorder

                    RowLayout {
                        id: standbyRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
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

            // Local Mode Header & 3-Segment Tab Bar
            ColumnLayout {
                visible: !controller.remoteMode && !controller.autoBypassMode
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                Layout.topMargin: 12
                Layout.bottomMargin: 8
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        Layout.fillWidth: true
                        text: root.currentInstanceName
                        color: theme.text
                        font.pixelSize: theme.fontSizeTitle
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }

                    UiControls.EtBadge {
                        labelText: root.currentRunning ? "运行中" : "已停止"
                        bgColor: root.currentRunning ? theme.successBg : theme.badgeNeutralBg
                        borderColor: root.currentRunning ? theme.successBorder : theme.softBorder
                        textColor: root.currentRunning ? theme.successText : theme.badgeNeutralText
                        hasBorder: true
                        boldText: true
                    }

                    UiControls.EtButton {
                        compact: true
                        text: "复制副本"
                        enabled: !controller.busy && controller.selectedInstanceId.length > 0
                        onClicked: controller.duplicateNetwork(controller.selectedInstanceId)
                    }

                    UiControls.EtButton {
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
                        text: "刷新"
                        enabled: !controller.busy
                        onClicked: controller.refreshNow()
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        implicitWidth: tabBtnRow.implicitWidth + 6
                        implicitHeight: 34
                        color: theme.cardSurface
                        radius: theme.controlRadius
                        border.width: 1
                        border.color: theme.softBorder

                        RowLayout {
                            id: tabBtnRow
                            anchors.fill: parent
                            anchors.margins: 3
                            spacing: 3

                            UiControls.EtButton {
                                compact: true
                                Layout.fillHeight: true
                                primaryStyle: root.activeTab === 0
                                subtleStyle: root.activeTab !== 0
                                text: "运行状态"
                                onClicked: root.activeTab = 0
                            }

                            UiControls.EtButton {
                                compact: true
                                Layout.fillHeight: true
                                primaryStyle: root.activeTab === 1
                                subtleStyle: root.activeTab !== 1
                                text: "网络配置"
                                onClicked: root.activeTab = 1
                            }

                            UiControls.EtButton {
                                compact: true
                                Layout.fillHeight: true
                                primaryStyle: root.activeTab === 2
                                subtleStyle: root.activeTab !== 2
                                text: "TOML 源码"
                                onClicked: root.activeTab = 2
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    UiControls.EtBadge {
                        visible: Boolean(root.currentProfile.rawTomlMode)
                        labelText: "原始 TOML 模式"
                        bgColor: theme.infoBg
                        borderColor: theme.infoBorder
                        textColor: theme.infoText
                        hasBorder: true
                        boldText: true
                    }

                    UiControls.EtBadge {
                        visible: Boolean(root.currentProfile.networkName && String(root.currentProfile.networkName).length > 0)
                        labelText: "网络: " + String(root.currentProfile.networkName || "")
                        maxLabelWidth: 180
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
                    anchors.bottomMargin: 10
                    visible: !controller.remoteMode && !controller.autoBypassMode && root.activeTab === 0
                    onOpenVpnPortalRequested: (instId) => vpnPortalDialog.openForInstance(instId)
                    onOpenConfigRequested: root.activeTab = 1
                }

                ConfigView {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    anchors.bottomMargin: 10
                    visible: !controller.remoteMode && !controller.autoBypassMode && root.activeTab === 1
                    onSwitchToTomlRequested: root.activeTab = 2
                }

                TomlEditorView {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    anchors.bottomMargin: 10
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
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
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
        width: Math.min(390, Overlay.overlay ? Overlay.overlay.width - 36 : 390)
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        onOpened: controller.setDialogOpen(true)
        onClosed: controller.setDialogOpen(false)

        Overlay.modal: Rectangle {
            color: theme.withAlpha("#000000", theme.dark ? 0.52 : 0.28)
        }

        background: Rectangle {
            color: theme.surface
            radius: theme.cardRadius
            border.width: 1
            border.color: theme.windowEdge
        }

        contentItem: ColumnLayout {
            spacing: 0

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 44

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
