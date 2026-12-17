import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ApplicationWindow {
    id: mainWindow
    visible: false
    width: 1080
    height: 720
    minimumWidth: 880
    minimumHeight: 580
    color: theme.page
    title: "EasyTier"

    palette.window: theme.surface
    palette.windowText: theme.text
    palette.base: theme.surface
    palette.text: theme.text
    palette.button: theme.cardSurface
    palette.buttonText: theme.text
    palette.highlight: theme.accentFill
    palette.highlightedText: theme.accentText

    property bool sidebarCollapsed: false
    property bool toastVisible: false
    property string toastText: ""
    property bool toastIsError: false

    property string pendingDeleteId: ""
    property string pendingDeleteName: ""
    property string pendingVpnInstanceId: ""
    property var pendingVpnSummary: null

    readonly property var navItems: [
        { title: "概览", icon: "overview", fillIcon: "overview_fill" },
        { title: "节点", icon: "peers", fillIcon: "peers_fill" },
        { title: "配置", icon: "config", fillIcon: "config_fill" },
        { title: "工具", icon: "tools", fillIcon: "tools_fill" }
    ]

    function pageSourceForTab(tabIdx) {
        switch (tabIdx) {
        case 1: return "qrc:/et/qml/PeersView.qml"
        case 2: return "qrc:/et/qml/ConfigView.qml"
        case 3: return "qrc:/et/qml/ToolsView.qml"
        default: return "qrc:/et/qml/OverviewView.qml"
        }
    }

    function requestDeleteInstance(instanceId, instanceName) {
        pendingDeleteId = String(instanceId || "")
        pendingDeleteName = String(instanceName || "未命名网络")
        if (pendingDeleteId.length > 0) {
            deleteConfirmPopup.open()
        }
    }

    function openVpnPortal(instanceId) {
        const targetId = String(instanceId || controller.selectedInstanceId || "")
        pendingVpnInstanceId = targetId
        pendingVpnSummary = null
        if (!vpnPortalLoader.active) {
            vpnPortalLoader.active = true
        } else if (vpnPortalLoader.item && typeof vpnPortalLoader.item.openForInstance === "function") {
            vpnPortalLoader.item.openForInstance(targetId)
        }
    }

    onClosing: (close) => {
        if (!controller.standaloneMode && !controller.shuttingDown) {
            close.accepted = false
            controller.hideWindow()
        }
    }

    Timer {
        id: toastTimer
        interval: 3000
        repeat: false
        onTriggered: mainWindow.toastVisible = false
    }

    Connections {
        target: controller
        function onStatusChanged() {
            const msg = String(controller.statusMessage || "").trim()
            if (msg.length === 0 || msg === "就绪") {
                return
            }
            mainWindow.toastText = msg
            mainWindow.toastIsError = Boolean(controller.statusError)
            mainWindow.toastVisible = true
            toastTimer.restart()
        }
        function onOpenConfigTabRequested() {
            controller.openPage(2)
        }
        function onActiveTabChanged() {
            if (controller.dialogOpen && !deleteConfirmPopup.visible && !(vpnPortalLoader.item && vpnPortalLoader.item.visible)) {
                controller.setDialogOpen(false)
            }
        }
        function onVpnPortalReady(summary) {
            if (!vpnPortalLoader.active) {
                mainWindow.pendingVpnInstanceId = String(controller.selectedInstanceId || "")
                mainWindow.pendingVpnSummary = summary || ({})
                vpnPortalLoader.active = true
            }
        }
    }

    Shortcut {
        sequence: "F5"
        enabled: mainWindow.visible && !controller.busy && !controller.dialogOpen
        onActivated: controller.refreshNow()
    }

    Shortcut {
        sequence: "Ctrl+F"
        enabled: mainWindow.visible && !controller.dialogOpen
        onActivated: {
            if (pageLoader.item && typeof pageLoader.item.focusSearch === "function") {
                pageLoader.item.focusSearch()
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: mainWindow.visible
        onActivated: {
            if (mainWindow.toastVisible) mainWindow.toastVisible = false
            if (deleteConfirmPopup.visible) { deleteConfirmPopup.close(); return }
            if (pageLoader.item && typeof pageLoader.item.handleEscape === "function") {
                pageLoader.item.handleEscape()
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // =====================================================================
        // Left Collapsible 4-Tab Rail (168px expanded / 52px collapsed)
        // =====================================================================
        Rectangle {
            id: sidebar
            readonly property int targetWidth: mainWindow.sidebarCollapsed ? 52 : 168
            Layout.preferredWidth: targetWidth
            Layout.minimumWidth: targetWidth
            Layout.maximumWidth: targetWidth
            Layout.fillHeight: true
            color: theme.sidebarBackground

            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 16
                anchors.bottomMargin: 14
                anchors.leftMargin: mainWindow.sidebarCollapsed ? 6 : 10
                anchors.rightMargin: mainWindow.sidebarCollapsed ? 6 : 10
                spacing: 4

                Repeater {
                    model: mainWindow.navItems
                    delegate: Rectangle {
                        id: navBtn
                        required property var modelData
                        required property int index
                        readonly property bool selected: controller.activeTab === index

                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        radius: theme.rounded ? 10 : 0
                        color: selected
                            ? theme.hover
                            : (navMouse.containsMouse ? theme.hover : "transparent")
                        Behavior on color { ColorAnimation { duration: 90 } }

                        Rectangle {
                            visible: navBtn.selected
                            width: 3
                            height: 18
                            radius: 1.5
                            color: theme.accent
                            anchors.left: parent.left
                            anchors.leftMargin: 3
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: mainWindow.sidebarCollapsed ? 0 : 12
                            anchors.rightMargin: mainWindow.sidebarCollapsed ? 0 : 10
                            spacing: 10

                            Item {
                                Layout.fillWidth: mainWindow.sidebarCollapsed
                                Layout.preferredWidth: mainWindow.sidebarCollapsed ? 40 : 20
                                Layout.preferredHeight: 20

                                EtIcon {
                                    anchors.centerIn: parent
                                    name: navBtn.selected ? navBtn.modelData.fillIcon : navBtn.modelData.icon
                                    size: 18
                                    color: navBtn.selected ? theme.accent : theme.subtext
                                }
                            }

                            Text {
                                visible: !mainWindow.sidebarCollapsed
                                Layout.fillWidth: true
                                text: navBtn.modelData.title
                                color: navBtn.selected ? theme.text : theme.subtext
                                font.pixelSize: theme.fontSizeBody
                                font.weight: navBtn.selected ? Font.Bold : Font.Normal
                                elide: Text.ElideRight
                            }
                        }

                        ToolTip.visible: mainWindow.sidebarCollapsed && navMouse.containsMouse
                        ToolTip.text: navBtn.modelData.title
                        ToolTip.delay: 350

                        MouseArea {
                            id: navMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: controller.openPage(navBtn.index)
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: mainWindow.sidebarCollapsed ? 3 : 4

                    UiControls.EtIconButton {
                        iconName: "collapse"
                        iconSize: 17
                        buttonSize: 34
                        iconColor: theme.subtext
                        tooltipText: mainWindow.sidebarCollapsed ? "展开侧栏" : "收起侧栏"
                        onClicked: mainWindow.sidebarCollapsed = !mainWindow.sidebarCollapsed
                    }

                    Item {
                        visible: !mainWindow.sidebarCollapsed
                        Layout.fillWidth: true
                    }
                }
            }
        }

        // Single 1px hairline divider
        Rectangle {
            Layout.preferredWidth: 1
            Layout.fillHeight: true
            color: theme.hairline
        }

        // =====================================================================
        // Right Main Workspace (Single-Page On-Demand Loader)
        // =====================================================================
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            Loader {
                id: pageLoader
                anchors.fill: parent
                source: mainWindow.pageSourceForTab(controller.activeTab)
            }

            // Bottom-Center Transient Toast Pill (auto-dismisses after 3s)
            UiControls.EtCard {
                id: toastCard
                visible: mainWindow.toastVisible && mainWindow.toastText.length > 0
                elevated: true
                customRadius: 18
                color: mainWindow.toastIsError ? theme.delayBad : theme.surface
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 18
                width: Math.min(Math.max(160, toastRow.implicitWidth + 28), Math.max(220, parent.width - 48))
                height: 36

                RowLayout {
                    id: toastRow
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, toastCard.width - 24)
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 6
                        Layout.preferredHeight: 6
                        radius: 3
                        color: mainWindow.toastIsError ? "#FFFFFF" : theme.delayGood
                    }

                    Text {
                        Layout.fillWidth: true
                        text: mainWindow.toastText
                        color: mainWindow.toastIsError ? "#FFFFFF" : theme.text
                        font.pixelSize: theme.fontSizeSmall
                        font.weight: Font.Normal
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mainWindow.toastVisible = false
                }
            }
        }
    }

    // =========================================================================
    // On-Demand VpnPortalDialog Loader (Zero Startup RAM Overhead)
    // =========================================================================
    Loader {
        id: vpnPortalLoader
        active: false
        source: "qrc:/et/qml/VpnPortalDialog.qml"

        onLoaded: {
            if (!item) return
            if (mainWindow.pendingVpnSummary !== null) {
                item.targetInstanceId = mainWindow.pendingVpnInstanceId
                item.portalData = mainWindow.pendingVpnSummary
                item.loading = false
                item.open()
                mainWindow.pendingVpnSummary = null
            } else if (typeof item.openForInstance === "function") {
                item.openForInstance(mainWindow.pendingVpnInstanceId)
            }
        }

        Connections {
            target: vpnPortalLoader.item
            ignoreUnknownSignals: true
            function onClosed() {
                Qt.callLater(function() {
                    if (!vpnPortalLoader.item || !vpnPortalLoader.item.visible) {
                        vpnPortalLoader.active = false
                    }
                })
            }
        }
    }

    // =========================================================================
    // Instance Delete Confirmation Popup
    // =========================================================================
    Popup {
        id: deleteConfirmPopup
        modal: true
        focus: true
        padding: 20
        anchors.centerIn: Overlay.overlay
        width: Math.max(320, Math.min(400, Overlay.overlay ? Overlay.overlay.width - 48 : 400))
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        onOpened: controller.setDialogOpen(true)
        onClosed: controller.setDialogOpen(false)

        Overlay.modal: Rectangle {
            color: theme.withAlpha("#000000", theme.dark ? 0.50 : 0.25)
        }

        background: UiControls.EtCard {
            elevated: true
            customRadius: 20
            color: theme.surface
        }

        contentItem: ColumnLayout {
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: "确认删除网络"
                    color: theme.text
                    font.pixelSize: theme.fontSizeSection
                    font.weight: Font.Bold
                }

                UiControls.EtCloseButton {
                    onClicked: deleteConfirmPopup.close()
                }
            }

            Text {
                Layout.fillWidth: true
                text: "确定删除「" + mainWindow.pendingDeleteName + "」？若正在运行将先停止再移除配置。"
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
                    text: "删除"
                    onClicked: {
                        const targetId = mainWindow.pendingDeleteId
                        deleteConfirmPopup.close()
                        if (targetId.length > 0) {
                            controller.deleteNetwork(targetId)
                        }
                    }
                }
            }
        }
    }
}
