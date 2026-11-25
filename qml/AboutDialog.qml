import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Popup {
    id: aboutDialog
    modal: true
    focus: true
    padding: 0
    anchors.centerIn: Overlay.overlay
    width: Math.min(480, Overlay.overlay ? Overlay.overlay.width - 36 : 480)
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

        // Title Bar
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 46

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 12

                Text {
                    Layout.fillWidth: true
                    text: "关于 EasyTier 异地组网插件"
                    color: theme.text
                    font.pixelSize: theme.fontSizeSection
                    font.weight: Font.DemiBold
                }

                UiControls.EtCloseButton {
                    onClicked: aboutDialog.close()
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
            Layout.margins: 18
            spacing: 12

            // Brand & Version
            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                Image {
                    source: "qrc:/et/icon.png"
                    Layout.preferredWidth: 48
                    Layout.preferredHeight: 48
                    sourceSize.width: 96
                    sourceSize.height: 96
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3

                    Text {
                        Layout.fillWidth: true
                        text: "EasyTier 异地组网"
                        color: theme.text
                        font.pixelSize: theme.fontSizeTitle
                        font.weight: Font.Bold
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "插件版本 v" + controller.appVersion + "  ·  " + controller.coreVersionText
                        color: theme.accent
                        font.pixelSize: theme.fontSizeSmall
                        font.weight: Font.DemiBold
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "高保真复刻 easytier-gui v2.7.1，原生集成 EasyTier FFI 核心引擎"
                        color: theme.subtext
                        font.pixelSize: theme.fontSizeCaption
                        wrapMode: Text.WordWrap
                    }
                }
            }

            // Runtime & Driver Status Card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: statusGridCol.implicitHeight + 20
                color: theme.cardSurface
                radius: Math.min(theme.cardRadius, 8)
                border.width: 1
                border.color: theme.softBorder

                ColumnLayout {
                    id: statusGridCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text { Layout.fillWidth: true; text: "EasyTier v2.7.1 FFI 核心库"; color: theme.text; font.pixelSize: theme.fontSizeSmall }
                        UiControls.EtBadge {
                            labelText: controller.ffiLoaded ? "已加载就绪" : "未加载"
                            bgColor: controller.ffiLoaded ? theme.successBg : theme.withAlpha(theme.danger, theme.dark ? 0.22 : 0.12)
                            borderColor: controller.ffiLoaded ? theme.successBorder : theme.withAlpha(theme.danger, 0.55)
                            textColor: controller.ffiLoaded ? theme.successText : theme.danger
                            hasBorder: true
                            boldText: true
                        }
                    }

                    Text {
                        visible: !controller.ffiLoaded && controller.ffiErrorText.length > 0
                        Layout.fillWidth: true
                        text: controller.ffiErrorText
                        color: theme.danger
                        font.pixelSize: theme.fontSizeCaption
                        wrapMode: Text.WordWrap
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text { Layout.fillWidth: true; text: "Wintun 驱动 / 系统权限"; color: theme.text; font.pixelSize: theme.fontSizeSmall }
                        UiControls.EtBadge {
                            labelText: controller.isElevated ? "管理员权限（完整功能）" : "标准权限（只读 / 无 TUN）"
                            bgColor: controller.isElevated ? theme.successBg : theme.warningBg
                            borderColor: controller.isElevated ? theme.successBorder : theme.warningBorder
                            textColor: controller.isElevated ? theme.successText : theme.warningText
                            hasBorder: true
                            boldText: true
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text { Layout.fillWidth: true; text: "原生客户端冲突检测"; color: theme.text; font.pixelSize: theme.fontSizeSmall }
                        UiControls.EtBadge {
                            labelText: controller.legacyGuiRunning ? "easytier-gui.exe 运行中" : "无冲突"
                            bgColor: controller.legacyGuiRunning ? theme.warningBg : theme.successBg
                            borderColor: controller.legacyGuiRunning ? theme.warningBorder : theme.successBorder
                            textColor: controller.legacyGuiRunning ? theme.warningText : theme.successText
                            hasBorder: true
                            boldText: true
                        }
                    }
                }
            }

            // Auto-start Saved Networks Setting Card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: autoCol.implicitHeight + 20
                color: theme.cardSurface
                radius: Math.min(theme.cardRadius, 8)
                border.width: 1
                border.color: theme.softBorder

                ColumnLayout {
                    id: autoCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 4

                    UiControls.EtSwitch {
                        id: autoStartSw
                        boldLabel: true
                        text: "启动时自动拉起已保存启用的组网"
                        checked: controller.autoStartSaved
                        onToggled: {
                            const nextVal = autoStartSw.checked
                            autoStartSw.checked = Qt.binding(function() { return controller.autoStartSaved })
                            controller.setAutoStartSaved(nextVal)
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "开启后，Win顺 加载插件时将自动启动上次处于启用状态的本地组网配置。"
                        color: theme.subtext
                        font.pixelSize: theme.fontSizeCaption
                        wrapMode: Text.WordWrap
                    }
                }
            }

            // Data Directory Card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: dirCol.implicitHeight + 20
                color: theme.cardSurface
                radius: Math.min(theme.cardRadius, 8)
                border.width: 1
                border.color: theme.softBorder

                ColumnLayout {
                    id: dirCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 6

                    Text {
                        text: "配置与数据存储目录"
                        color: theme.text
                        font.pixelSize: theme.fontSizeSmall
                        font.weight: Font.DemiBold
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            text: controller.dataDirPath
                            color: theme.subtext
                            font.pixelSize: theme.fontSizeCaption
                            font.family: "Consolas"
                            elide: Text.ElideMiddle
                        }

                        UiControls.EtButton {
                            compact: true
                            text: "复制"
                            onClicked: controller.copyText(controller.dataDirPath)
                        }

                        UiControls.EtButton {
                            compact: true
                            primaryStyle: true
                            text: "打开目录"
                            onClicked: controller.openDataDir()
                        }
                    }
                }
            }

            // Footer
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 2
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: "EasyTier v2.7.1 · Qt Quick 6.12 · Win顺插件"
                    color: theme.faint
                    font.pixelSize: theme.fontSizeCaption
                    elide: Text.ElideRight
                }

                UiControls.EtButton {
                    text: "关闭"
                    onClicked: aboutDialog.close()
                }
            }
        }
    }
}
