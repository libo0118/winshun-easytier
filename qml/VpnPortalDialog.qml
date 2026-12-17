import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Popup {
    id: vpnDialog
    modal: true
    focus: true
    padding: 0
    anchors.centerIn: Overlay.overlay
    width: Math.max(320, Math.min(620, Overlay.overlay ? Overlay.overlay.width - 36 : 620))
    height: Math.max(280, Math.min(540, Overlay.overlay ? Overlay.overlay.height - 36 : 540))
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    Component.onDestruction: controller.setDialogOpen(false)

    property string targetInstanceId: ""
    property bool loading: false
    property var portalData: ({})
    property int selectedClientIdx: 0

    readonly property bool isAvailable: Boolean(portalData && portalData.available)
    readonly property var richClients: (portalData && Array.isArray(portalData.clients)) ? portalData.clients : []
    readonly property var legacyClients: (portalData && Array.isArray(portalData.connectedClients)) ? portalData.connectedClients : []
    readonly property string activeClientConfig: {
        if (richClients.length > 0 && selectedClientIdx >= 0 && selectedClientIdx < richClients.length) {
            const c = richClients[selectedClientIdx]
            if (c && c.clientConfig && String(c.clientConfig).trim().length > 0) {
                return String(c.clientConfig)
            }
        }
        if (portalData && portalData.clientConfig && String(portalData.clientConfig).trim().length > 0) {
            return String(portalData.clientConfig)
        }
        return ""
    }

    function openForInstance(instanceId) {
        targetInstanceId = String(instanceId || "")
        loading = true
        portalData = ({})
        selectedClientIdx = 0
        open()
        if (targetInstanceId.length > 0) {
            controller.fetchVpnPortalInfo(targetInstanceId)
        } else {
            loading = false
        }
    }

    function refreshInfo() {
        if (targetInstanceId.length === 0) return
        loading = true
        controller.fetchVpnPortalInfo(targetInstanceId)
    }

    onOpened: controller.setDialogOpen(true)
    onClosed: {
        loading = false
        controller.setDialogOpen(false)
    }

    Connections {
        target: controller
        function onVpnPortalReady(summary) {
            vpnDialog.portalData = summary || ({})
            vpnDialog.loading = false
            vpnDialog.selectedClientIdx = 0
        }
    }

    Overlay.modal: Rectangle {
        color: theme.withAlpha("#000000", theme.dark ? 0.56 : 0.30)
    }

    background: Rectangle {
        radius: theme.rounded ? 20 : 0
        color: theme.surface
        border.width: 1
        border.color: theme.hairline
    }

    contentItem: ColumnLayout {
        spacing: 0

        // Header Bar
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 54

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 20
                anchors.rightMargin: 14
                spacing: 10

                EtIcon {
                    name: "vpn"
                    size: 18
                    color: theme.accent
                }

                Text {
                    Layout.fillWidth: true
                    text: "WireGuard VPN Portal"
                    color: theme.text
                    font.pixelSize: theme.fontSizeSection
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }

                UiControls.EtIconButton {
                    iconName: "refresh"
                    tooltipText: "刷新"
                    compact: true
                    enabled: !vpnDialog.loading && vpnDialog.targetInstanceId.length > 0
                    onClicked: vpnDialog.refreshInfo()
                }

                UiControls.EtCloseButton {
                    onClicked: vpnDialog.close()
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: theme.hairline
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 18
            spacing: 12

            ScrollView {
                id: vpnScroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                clip: true
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 6 }

                Item {
                    width: vpnScroll.availableWidth
                    implicitHeight: vpnBodyCol.implicitHeight + 4

                    ColumnLayout {
                        id: vpnBodyCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.rightMargin: 6
                        spacing: 12

                        // Loading state
                        UiControls.EtCard {
                            visible: vpnDialog.loading
                            Layout.fillWidth: true
                            blockTone: true
                            customRadius: 16
                            implicitHeight: 72

                            Text {
                                anchors.centerIn: parent
                                text: "正在查询 VPN Portal 状态…"
                                color: theme.subtext
                                font.pixelSize: theme.fontSizeSmall
                            }
                        }

                        // Unavailable / Error state
                        Rectangle {
                            visible: !vpnDialog.loading && !vpnDialog.isAvailable
                            Layout.fillWidth: true
                            implicitHeight: vpnErrRow.implicitHeight + 24
                            color: theme.warningBg
                            radius: theme.rounded ? 16 : 0

                            RowLayout {
                                id: vpnErrRow
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 10

                                EtIcon {
                                    name: "warning"
                                    size: 18
                                    color: theme.warningText
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: (vpnDialog.portalData && vpnDialog.portalData.errorMsg && String(vpnDialog.portalData.errorMsg).length > 0)
                                        ? String(vpnDialog.portalData.errorMsg)
                                        : "当前实例未启用 VPN Portal 或尚未就绪，请在「配置 → 高级组网参数与 Flags」中开启后保存并应用。"
                                    color: theme.warningText
                                    font.pixelSize: theme.fontSizeSmall
                                    wrapMode: Text.WordWrap
                                }
                            }
                        }

                        // Available Details
                        ColumnLayout {
                            visible: !vpnDialog.loading && vpnDialog.isAvailable
                            Layout.fillWidth: true
                            spacing: 12

                            // vpnType & listener tiles
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                UiControls.EtCard {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    blockTone: true
                                    customRadius: 14
                                    implicitHeight: 58

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 2

                                        Text {
                                            text: "VPN 类型"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: (vpnDialog.portalData && vpnDialog.portalData.vpnType)
                                                ? String(vpnDialog.portalData.vpnType)
                                                : "WireGuard"
                                            color: theme.text
                                            font.pixelSize: theme.fontSizeBody
                                            font.weight: Font.Bold
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                UiControls.EtCard {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 2
                                    blockTone: true
                                    customRadius: 14
                                    implicitHeight: 58

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 8

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2

                                            Text {
                                                text: "服务端监听地址"
                                                color: theme.subtext
                                                font.pixelSize: theme.fontSizeCaption
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: (vpnDialog.portalData && vpnDialog.portalData.listener)
                                                    ? String(vpnDialog.portalData.listener)
                                                    : "-"
                                                color: theme.accent
                                                font.pixelSize: theme.fontSizeSmall
                                                font.weight: Font.Bold
                                                font.family: "Consolas"
                                                elide: Text.ElideRight
                                            }
                                        }

                                        UiControls.EtIconButton {
                                            visible: Boolean(vpnDialog.portalData && vpnDialog.portalData.listener && String(vpnDialog.portalData.listener).length > 0)
                                            iconName: "copy"
                                            tooltipText: "复制监听地址"
                                            compact: true
                                            onClicked: controller.copyText(String(vpnDialog.portalData.listener))
                                        }
                                    }
                                }
                            }

                            // Clients list header
                            Text {
                                text: "客户端列表 (" + (vpnDialog.richClients.length > 0 ? vpnDialog.richClients.length : vpnDialog.legacyClients.length) + ")"
                                color: theme.subtext
                                font.pixelSize: theme.fontSizeSmall
                                font.weight: Font.Bold
                            }

                            ColumnLayout {
                                visible: vpnDialog.richClients.length > 0
                                Layout.fillWidth: true
                                spacing: 6

                                Repeater {
                                    model: vpnDialog.richClients
                                    delegate: UiControls.EtCard {
                                        required property var modelData
                                        required property int index
                                        readonly property bool isChosen: vpnDialog.selectedClientIdx === index

                                        Layout.fillWidth: true
                                        blockTone: !isChosen
                                        selected: isChosen
                                        customRadius: 14
                                        implicitHeight: clientRow.implicitHeight + 16

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: vpnDialog.selectedClientIdx = index
                                        }

                                        RowLayout {
                                            id: clientRow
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
                                                    text: (modelData.name ? String(modelData.name) : ("Client " + (index + 1)))
                                                        + (modelData.virtualIp ? ("  " + String(modelData.virtualIp)) : "")
                                                    color: theme.text
                                                    font.pixelSize: theme.fontSizeSmall
                                                    font.weight: Font.Bold
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    visible: Boolean((modelData.endpoint && String(modelData.endpoint).length > 0)
                                                        || (modelData.error && String(modelData.error).length > 0))
                                                    Layout.fillWidth: true
                                                    text: (modelData.error && String(modelData.error).length > 0)
                                                        ? ("错误: " + String(modelData.error))
                                                        : ("对端: " + String(modelData.endpoint || ""))
                                                    color: (modelData.error && String(modelData.error).length > 0) ? theme.danger : theme.subtext
                                                    font.pixelSize: theme.fontSizeCaption
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            UiControls.EtBadge {
                                                visible: Boolean(modelData.state && String(modelData.state).length > 0)
                                                text: String(modelData.state || "")
                                                tone: "accent"
                                                compact: true
                                            }
                                        }
                                    }
                                }
                            }

                            Flow {
                                visible: vpnDialog.richClients.length === 0 && vpnDialog.legacyClients.length > 0
                                Layout.fillWidth: true
                                spacing: 6

                                Repeater {
                                    model: vpnDialog.legacyClients
                                    delegate: UiControls.EtBadge {
                                        required property var modelData
                                        text: String(modelData)
                                        tone: "accent"
                                        compact: true
                                    }
                                }
                            }

                            UiControls.EtCard {
                                visible: vpnDialog.richClients.length === 0 && vpnDialog.legacyClients.length === 0
                                Layout.fillWidth: true
                                blockTone: true
                                customRadius: 14
                                implicitHeight: 42

                                Text {
                                    anchors.centerIn: parent
                                    text: "暂无客户端信息"
                                    color: theme.faint
                                    font.pixelSize: theme.fontSizeCaption
                                }
                            }

                            // WireGuard clientConfig block
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: 2
                                spacing: 8

                                Text {
                                    Layout.fillWidth: true
                                    text: "WireGuard 客户端配置"
                                    color: theme.subtext
                                    font.pixelSize: theme.fontSizeSmall
                                    font.weight: Font.Bold
                                }

                                UiControls.EtButton {
                                    compact: true
                                    primaryStyle: true
                                    pill: true
                                    text: "复制配置"
                                    enabled: vpnDialog.activeClientConfig.length > 0
                                    onClicked: controller.copyText(vpnDialog.activeClientConfig)
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: Math.max(120, wgConfigEdit.implicitHeight + 22)
                                color: theme.cardSurface
                                radius: theme.rounded ? 14 : 0

                                TextEdit {
                                    id: wgConfigEdit
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 12
                                    readOnly: true
                                    selectByMouse: true
                                    wrapMode: TextEdit.WrapAnywhere
                                    text: vpnDialog.activeClientConfig.length > 0
                                        ? vpnDialog.activeClientConfig
                                        : "# 当前未返回 WireGuard 客户端配置文本"
                                    color: vpnDialog.activeClientConfig.length > 0 ? theme.text : theme.faint
                                    selectedTextColor: theme.accentText
                                    selectionColor: theme.accentFill
                                    font.family: "Consolas"
                                    font.pixelSize: theme.fontSizeCaption
                                }
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Item { Layout.fillWidth: true }

                UiControls.EtButton {
                    text: "关闭"
                    pill: true
                    onClicked: vpnDialog.close()
                }
            }
        }
    }
}
