import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Popup {
    id: vpnDialog
    modal: true
    focus: true
    padding: 0
    anchors.centerIn: Overlay.overlay
    width: Math.min(620, Overlay.overlay ? Overlay.overlay.width - 36 : 620)
    height: Math.min(540, Overlay.overlay ? Overlay.overlay.height - 36 : 540)
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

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

        // Title Bar
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 46

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 12
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: "WireGuard VPN Portal 信息"
                    color: theme.text
                    font.pixelSize: theme.fontSizeSection
                    font.weight: Font.DemiBold
                }

                UiControls.EtButton {
                    compact: true
                    text: "刷新"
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
                color: theme.softBorder
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 16
            spacing: 10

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
                        anchors.rightMargin: 8
                        spacing: 10

                        // Loading state
                        Rectangle {
                            visible: vpnDialog.loading
                            Layout.fillWidth: true
                            implicitHeight: 72
                            color: theme.cardSurface
                            radius: theme.controlRadius
                            border.width: 1
                            border.color: theme.softBorder

                            Text {
                                anchors.centerIn: parent
                                text: "正在查询 VPN Portal 运行态信息..."
                                color: theme.subtext
                                font.pixelSize: theme.fontSizeSmall
                            }
                        }

                        // Unavailable / Error state
                        Rectangle {
                            visible: !vpnDialog.loading && !vpnDialog.isAvailable
                            Layout.fillWidth: true
                            implicitHeight: vpnErrTxt.implicitHeight + 28
                            color: theme.warningBg
                            radius: theme.controlRadius
                            border.width: 1
                            border.color: theme.warningBorder

                            Text {
                                id: vpnErrTxt
                                anchors.left: parent.left; anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 12; anchors.rightMargin: 12
                                text: (vpnDialog.portalData && vpnDialog.portalData.errorMsg && String(vpnDialog.portalData.errorMsg).length > 0)
                                    ? String(vpnDialog.portalData.errorMsg)
                                    : "当前实例未启用 VPN Portal 服务或尚未就绪。请在「网络配置 → 高级配置」中启用 WireGuard VPN Portal 后保存并重启。"
                                color: theme.warningText
                                font.pixelSize: theme.fontSizeSmall
                                wrapMode: Text.WordWrap
                            }
                        }

                        // Available Details
                        ColumnLayout {
                            visible: !vpnDialog.loading && vpnDialog.isAvailable
                            Layout.fillWidth: true
                            spacing: 10

                            // vpnType & listener tiles
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredWidth: 1
                                    implicitHeight: 54
                                    color: theme.cardSurface
                                    radius: theme.controlRadius
                                    border.width: 1
                                    border.color: theme.softBorder

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        spacing: 2
                                        Text { text: "VPN 类型"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
                                        Text {
                                            Layout.fillWidth: true
                                            text: (vpnDialog.portalData && vpnDialog.portalData.vpnType)
                                                ? String(vpnDialog.portalData.vpnType)
                                                : "WireGuard"
                                            color: theme.text
                                            font.pixelSize: theme.fontSizeBody
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredWidth: 2
                                    implicitHeight: 54
                                    color: theme.cardSurface
                                    radius: theme.controlRadius
                                    border.width: 1
                                    border.color: theme.softBorder

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        spacing: 8

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2
                                            Text { text: "服务端监听地址 (listener)"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption }
                                            Text {
                                                Layout.fillWidth: true
                                                text: (vpnDialog.portalData && vpnDialog.portalData.listener)
                                                    ? String(vpnDialog.portalData.listener)
                                                    : "-"
                                                color: theme.accent
                                                font.pixelSize: theme.fontSizeSmall
                                                font.weight: Font.DemiBold
                                                font.family: "Consolas"
                                                elide: Text.ElideRight
                                            }
                                        }

                                        UiControls.EtButton {
                                            visible: Boolean(vpnDialog.portalData && vpnDialog.portalData.listener && String(vpnDialog.portalData.listener).length > 0)
                                            compact: true
                                            text: "复制"
                                            onClicked: controller.copyText(String(vpnDialog.portalData.listener))
                                        }
                                    }
                                }
                            }

                            // Clients list
                            Text {
                                text: "客户端列表 (" + (vpnDialog.richClients.length > 0 ? vpnDialog.richClients.length : vpnDialog.legacyClients.length) + ")"
                                color: theme.text
                                font.pixelSize: theme.fontSizeSmall
                                font.weight: Font.DemiBold
                            }

                            ColumnLayout {
                                visible: vpnDialog.richClients.length > 0
                                Layout.fillWidth: true
                                spacing: 4

                                Repeater {
                                    model: vpnDialog.richClients
                                    delegate: Rectangle {
                                        required property var modelData
                                        required property int index
                                        readonly property bool isChosen: vpnDialog.selectedClientIdx === index
                                        Layout.fillWidth: true
                                        implicitHeight: clientRow.implicitHeight + 12
                                        color: isChosen ? theme.activeCardBg : theme.cardSurface
                                        radius: theme.controlRadius
                                        border.width: isChosen ? 1.5 : 1
                                        border.color: isChosen ? theme.activeCardBorder : theme.softBorder

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: vpnDialog.selectedClientIdx = index
                                        }

                                        RowLayout {
                                            id: clientRow
                                            anchors.left: parent.left; anchors.right: parent.right
                                            anchors.top: parent.top
                                            anchors.margins: 6
                                            spacing: 8

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 2
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: (modelData.name ? String(modelData.name) : ("Client " + (index + 1)))
                                                        + (modelData.virtualIp ? ("  (" + String(modelData.virtualIp) + ")") : "")
                                                    color: theme.text
                                                    font.pixelSize: theme.fontSizeSmall
                                                    font.weight: Font.DemiBold
                                                    elide: Text.ElideRight
                                                }
                                                Text {
                                                    visible: Boolean((modelData.endpoint && String(modelData.endpoint).length > 0)
                                                        || (modelData.error && String(modelData.error).length > 0))
                                                    Layout.fillWidth: true
                                                    text: (modelData.error && String(modelData.error).length > 0)
                                                        ? ("错误: " + String(modelData.error))
                                                        : ("对端: " + String(modelData.endpoint || ""))
                                                    color: (modelData.error && String(modelData.error).length > 0) ? theme.danger : theme.faint
                                                    font.pixelSize: theme.fontSizeCaption
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            UiControls.EtBadge {
                                                visible: Boolean(modelData.state && String(modelData.state).length > 0)
                                                labelText: String(modelData.state || "")
                                                bgColor: theme.infoBg
                                                borderColor: theme.infoBorder
                                                textColor: theme.infoText
                                                hasBorder: true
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
                                        labelText: String(modelData)
                                        maxLabelWidth: 260
                                        bgColor: theme.infoBg
                                        borderColor: theme.infoBorder
                                        textColor: theme.infoText
                                        hasBorder: true
                                    }
                                }
                            }

                            Rectangle {
                                visible: vpnDialog.richClients.length === 0 && vpnDialog.legacyClients.length === 0
                                Layout.fillWidth: true
                                implicitHeight: 36
                                color: theme.cardSurface
                                radius: theme.controlRadius
                                border.width: 1
                                border.color: theme.softBorder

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
                                Layout.topMargin: 4
                                spacing: 8

                                Text {
                                    Layout.fillWidth: true
                                    text: "WireGuard 客户端配置 (clientConfig)"
                                    color: theme.text
                                    font.pixelSize: theme.fontSizeSmall
                                    font.weight: Font.DemiBold
                                }

                                UiControls.EtButton {
                                    compact: true
                                    primaryStyle: true
                                    text: "一键复制配置"
                                    enabled: vpnDialog.activeClientConfig.length > 0
                                    onClicked: controller.copyText(vpnDialog.activeClientConfig)
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: Math.max(120, wgConfigEdit.implicitHeight + 20)
                                color: theme.page
                                radius: theme.controlRadius
                                border.width: 1
                                border.color: theme.softBorder

                                TextEdit {
                                    id: wgConfigEdit
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 10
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

                Text {
                    Layout.fillWidth: true
                    text: "可将上方配置直接导入手机或电脑端 WireGuard 客户端接入本虚拟网。"
                    color: theme.faint
                    font.pixelSize: theme.fontSizeCaption
                    elide: Text.ElideRight
                }

                UiControls.EtButton {
                    text: "关闭"
                    onClicked: vpnDialog.close()
                }
            }
        }
    }
}
