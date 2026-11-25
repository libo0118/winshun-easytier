import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: remoteRoot

    property bool loadingRemote: false
    property bool secureModeVal: true
    property string errorText: ""

    function syncFromController() {
        loadingRemote = true
        const cfg = controller.remoteConfig || {}
        serverUrlField.text = cfg.serverUrl ? String(cfg.serverUrl) : ""
        remoteHostField.text = cfg.hostname ? String(cfg.hostname) : ""
        machineIdField.text = cfg.machineId ? String(cfg.machineId) : ""
        secureModeVal = cfg.secureMode !== undefined ? Boolean(cfg.secureMode) : true
        errorText = ""
        loadingRemote = false
    }

    function connectRemote() {
        const url = serverUrlField.text.trim()
        if (url.length === 0) {
            errorText = "请输入配置服务器地址（例如 udp://config-server.easytier.cn:22020/username）。"
            serverUrlField.forceActiveFocus()
            return
        }
        errorText = ""
        controller.saveAndStartRemoteServer({
            enabled: true,
            serverUrl: url,
            hostname: remoteHostField.text.trim(),
            machineId: machineIdField.text.trim(),
            secureMode: secureModeVal
        })
    }

    Component.onCompleted: syncFromController()

    Connections {
        target: controller
        function onRemoteStateChanged() {
            remoteRoot.syncFromController()
        }
    }

    ScrollView {
        id: remoteScroll
        anchors.fill: parent
        contentWidth: availableWidth
        clip: true
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 6 }

        Item {
            width: remoteScroll.availableWidth
            implicitHeight: remoteCol.implicitHeight + 8

            ColumnLayout {
                id: remoteCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.rightMargin: 8
                spacing: 12

                // Top Status Card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: remoteHeaderRow.implicitHeight + 24
                    color: theme.surface
                    radius: theme.cardRadius
                    border.width: 1
                    border.color: controller.remoteConnected ? theme.successBorder : theme.softBorder

                    RowLayout {
                        id: remoteHeaderRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 10
                            Layout.preferredHeight: 10
                            Layout.alignment: Qt.AlignVCenter
                            radius: theme.rounded ? 5 : 0
                            color: controller.remoteConnected ? "#10B981" : theme.faint
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: "远程配置服务器 (Config Server)"
                                color: theme.text
                                font.pixelSize: theme.fontSizeTitle
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: controller.remoteConnected
                                    ? "已与远程配置服务器建立连接，本机实例由云端实时同步托管"
                                    : "未连接到远程配置服务器，填写地址后点击下方按钮建立连接"
                                color: theme.subtext
                                font.pixelSize: theme.fontSizeSmall
                                elide: Text.ElideRight
                            }
                        }

                        UiControls.EtBadge {
                            labelText: controller.remoteConnected ? "已连接" : "未连接"
                            bgColor: controller.remoteConnected ? theme.successBg : theme.badgeNeutralBg
                            borderColor: controller.remoteConnected ? theme.successBorder : theme.softBorder
                            textColor: controller.remoteConnected ? theme.successText : theme.badgeNeutralText
                            hasBorder: true
                            boldText: true
                        }

                        UiControls.EtButton {
                            compact: true
                            text: "返回本地组网"
                            onClicked: controller.setRemoteMode(false)
                        }
                    }
                }

                // Remote Config Form Card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: remoteFormCol.implicitHeight + 24
                    color: theme.surface
                    radius: theme.cardRadius
                    border.width: 1
                    border.color: theme.softBorder

                    ColumnLayout {
                        id: remoteFormCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 14
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Text {
                                text: "配置服务器地址 (Config Server URL)"
                                color: theme.text
                                font.pixelSize: theme.fontSizeSmall
                                font.weight: Font.DemiBold
                            }

                            UiControls.EtTextField {
                                id: serverUrlField
                                Layout.fillWidth: true
                                monoFont: true
                                placeholderText: "udp://config-server.easytier.cn:22020/你的用户名"
                                onTextEdited: remoteRoot.errorText = ""
                                Keys.onReturnPressed: remoteRoot.connectRemote()
                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: 6

                                UiControls.EtButton {
                                    compact: true
                                    text: "填入官方模板"
                                    onClicked: {
                                        serverUrlField.text = "udp://config-server.easytier.cn:22020/"
                                        serverUrlField.forceActiveFocus()
                                        remoteRoot.errorText = ""
                                    }
                                }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: 12
                            rowSpacing: 8

                            ColumnLayout {
                                Layout.fillWidth: true; Layout.preferredWidth: 1
                                spacing: 4
                                Text {
                                    text: "上报主机名 (Hostname)"
                                    color: theme.text
                                    font.pixelSize: theme.fontSizeSmall
                                    font.weight: Font.DemiBold
                                }
                                UiControls.EtTextField {
                                    id: remoteHostField
                                    Layout.fillWidth: true
                                    placeholderText: "留空则使用本机默认主机名"
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true; Layout.preferredWidth: 1
                                spacing: 4
                                Text {
                                    text: "本机标识 (Machine ID)"
                                    color: theme.text
                                    font.pixelSize: theme.fontSizeSmall
                                    font.weight: Font.DemiBold
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    UiControls.EtTextField {
                                        id: machineIdField
                                        Layout.fillWidth: true
                                        readOnly: true
                                        monoFont: true
                                        placeholderText: "自动生成 UUID"
                                    }

                                    UiControls.EtButton {
                                        text: "复制"
                                        enabled: machineIdField.text.trim().length > 0
                                        onClicked: controller.copyText(machineIdField.text.trim())
                                    }
                                }
                            }
                        }

                        UiControls.EtSwitch {
                            id: secureModeSw
                            text: "启用安全模式 (Secure Mode，推荐使用，要求配置服务器下发安全凭据)"
                            checked: remoteRoot.secureModeVal
                            onToggled: {
                                const v = secureModeSw.checked
                                secureModeSw.checked = Qt.binding(function() { return remoteRoot.secureModeVal })
                                remoteRoot.secureModeVal = v
                            }
                        }

                        Text {
                            visible: remoteRoot.errorText.length > 0
                            Layout.fillWidth: true
                            text: remoteRoot.errorText
                            color: theme.danger
                            font.pixelSize: theme.fontSizeSmall
                            wrapMode: Text.WordWrap
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            UiControls.EtButton {
                                primaryStyle: true
                                text: controller.remoteConnected ? "保存并重连" : "连接配置服务器"
                                enabled: !controller.busy && controller.ffiLoaded
                                onClicked: remoteRoot.connectRemote()
                            }

                            UiControls.EtButton {
                                dangerStyle: true
                                text: "断开连接"
                                enabled: !controller.busy && (controller.remoteConnected || Boolean((controller.remoteConfig || {}).enabled))
                                onClicked: controller.stopRemoteServer()
                            }

                            Item { Layout.fillWidth: true }
                        }
                    }
                }

                // Relationship Explanation Card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: noteCol.implicitHeight + 24
                    color: theme.cardSurface
                    radius: theme.cardRadius
                    border.width: 1
                    border.color: theme.softBorder

                    ColumnLayout {
                        id: noteCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 12
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            text: "远程配置模式与本地组网配置的关系说明"
                            color: theme.text
                            font.pixelSize: theme.fontSizeBody
                            font.weight: Font.DemiBold
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "• 启用远程配置模式后，本机将连接 EasyTier Web Console 或自建 Config Server，按云端下发的配置自动启停与热更新组网实例。"
                            color: theme.subtext
                            font.pixelSize: theme.fontSizeSmall
                            wrapMode: Text.WordWrap
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "• 本地保存的多网络配置（networks.json）会完整保留，不会被远程托管覆盖或删除；随时可断开远程连接并切回「本地组网」模式。"
                            color: theme.subtext
                            font.pixelSize: theme.fontSizeSmall
                            wrapMode: Text.WordWrap
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "• Machine ID 与原版 easytier-gui 兼容（优先复用既有 machine_id），请在 Web 控制台中通过该 ID 识别并管理当前设备。"
                            color: theme.subtext
                            font.pixelSize: theme.fontSizeSmall
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }
        }
    }
}
