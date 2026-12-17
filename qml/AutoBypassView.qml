import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: bypassRoot

    property bool enabledVal: false
    property bool probeAllVal: true
    property string errorText: ""

    function syncFromController() {
        const cfg = controller.autoBypassSettings || ({})
        enabledVal = Boolean(cfg.enabled)
        probeAllVal = cfg.probeAllAnchors !== undefined ? Boolean(cfg.probeAllAnchors) : true
        probeTargetsField.text = String(cfg.probeTargetsText || "")
        trustedMacsField.text = String(cfg.trustedGatewayMacsText || "")
        trustedSsidsField.text = String(cfg.trustedSsidsText || "")
        timeoutField.text = String(cfg.probeTimeoutMs !== undefined ? cfg.probeTimeoutMs : 500)
        debounceField.text = String(cfg.debounceMs !== undefined ? cfg.debounceMs : 1500)
        errorText = ""
    }

    function saveSettings() {
        const timeoutNum = parseInt(timeoutField.text.trim(), 10)
        const debounceNum = parseInt(debounceField.text.trim(), 10)
        errorText = ""
        controller.saveAutoBypassSettings({
            enabled: enabledVal,
            probeAllAnchors: probeAllVal,
            probeTimeoutMs: isNaN(timeoutNum) ? 500 : timeoutNum,
            debounceMs: isNaN(debounceNum) ? 1500 : debounceNum,
            probeTargetsText: probeTargetsField.text,
            trustedGatewayMacsText: trustedMacsField.text,
            trustedSsidsText: trustedSsidsField.text
        })
    }

    function stateLabelText() {
        const st = controller.autoBypassState
        if (st === "standby") return "自动待机"
        if (st === "active") return "自动运行"
        if (st === "forced_on") return "强制开启"
        if (st === "forced_off") return "强制待机"
        if (st === "no_network") return "等待网络"
        if (st === "probing") return "探测中"
        return "未启用"
    }

    Component.onCompleted: syncFromController()

    Connections {
        target: controller
        function onAutoBypassChanged() {
            if (!probeTargetsField.activeFocus && !trustedMacsField.activeFocus
                && !trustedSsidsField.activeFocus && !timeoutField.activeFocus && !debounceField.activeFocus) {
                bypassRoot.syncFromController()
            }
        }
    }

    ScrollView {
        id: bypassScroll
        anchors.fill: parent
        contentWidth: availableWidth
        clip: true
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 6 }

        Item {
            width: bypassScroll.availableWidth
            implicitHeight: bypassCol.implicitHeight + 12

            ColumnLayout {
                id: bypassCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.rightMargin: 8
                spacing: 12

                // 1. Status & Manual Override Bento Card
                UiControls.EtCard {
                    Layout.fillWidth: true
                    implicitHeight: statusCardCol.implicitHeight + 28
                    border.color: controller.autoBypassStandby ? theme.infoBorder
                        : (controller.autoBypassState === "active" || controller.autoBypassState === "forced_on"
                            ? theme.successBorder : theme.softBorder)

                    ColumnLayout {
                        id: statusCardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 14
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: "局域网智能避让（按需自动启停）"
                                    color: theme.text
                                    font.pixelSize: theme.fontSizeSection
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: controller.autoBypassReason
                                    color: theme.subtext
                                    font.pixelSize: theme.fontSizeSmall
                                    wrapMode: Text.WordWrap
                                }
                            }

                            UiControls.EtBadge {
                                labelText: bypassRoot.stateLabelText()
                                dotColor: controller.autoBypassStandby
                                    ? theme.accent
                                    : ((controller.autoBypassState === "active" || controller.autoBypassState === "forced_on")
                                        ? "#10B981" : theme.faint)
                                bgColor: controller.autoBypassStandby ? theme.infoBg
                                    : ((controller.autoBypassState === "active" || controller.autoBypassState === "forced_on")
                                        ? theme.successBg : theme.badgeNeutralBg)
                                borderColor: controller.autoBypassStandby ? theme.infoBorder
                                    : ((controller.autoBypassState === "active" || controller.autoBypassState === "forced_on")
                                        ? theme.successBorder : theme.softBorder)
                                textColor: controller.autoBypassStandby ? theme.infoText
                                    : ((controller.autoBypassState === "active" || controller.autoBypassState === "forced_on")
                                        ? theme.successText : theme.badgeNeutralText)
                                hasBorder: true
                                boldText: true
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            UiControls.EtSegmentedBar {
                                Layout.preferredWidth: 340
                                compact: true
                                enabled: !controller.busy
                                currentValue: controller.autoBypassOverride || "auto"
                                options: [
                                    { value: "auto", label: "自动模式" },
                                    { value: "force_on", label: "临时强制开启" },
                                    { value: "force_off", label: "临时强制待机" }
                                ]
                                onActivated: (val) => controller.setAutoBypassOverride(val)
                            }

                            Item { Layout.fillWidth: true }

                            UiControls.EtButton {
                                tonalStyle: true
                                compact: true
                                pill: true
                                text: controller.autoBypassProbing ? "探测中…" : "立即探测"
                                enabled: !controller.busy && !controller.autoBypassProbing
                                onClicked: controller.triggerAutoBypassCheckNow(true)
                            }
                        }
                    }
                }

                // 2. Configuration Bento Card
                UiControls.EtCard {
                    Layout.fillWidth: true
                    implicitHeight: formCol.implicitHeight + 28

                    ColumnLayout {
                        id: formCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 14
                        spacing: 12

                        UiControls.EtSwitch {
                            id: enableBypassSw
                            boldLabel: true
                            text: "启用局域网智能避让（在公司/家里由上游网关接管时自动待机，切到车间/外网自动连接）"
                            onToggled: bypassRoot.enabledVal = checked
                            Binding { target: enableBypassSw; property: "checked"; value: bypassRoot.enabledVal }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Text {
                                text: "内网自动发现锚点（IPv4:端口，逗号分隔；强制走物理网卡绕过 Wintun 探测）"
                                color: theme.text
                                font.pixelSize: theme.fontSizeSmall
                                font.weight: Font.DemiBold
                            }

                            UiControls.EtTextField {
                                id: probeTargetsField
                                Layout.fillWidth: true
                                monoFont: true
                                placeholderText: "例如：10.66.66.201:22, 10.88.88.102:443"
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "推荐填公司侧与家里侧各 1 个常开内网端口，确保只有上游网关真正打通全网时才进入待机。"
                                color: theme.faint
                                font.pixelSize: theme.fontSizeCaption
                                wrapMode: Text.WordWrap
                            }
                        }

                        UiControls.EtSwitch {
                            id: probeAllSw
                            text: "需全部锚点均可达才进入待机（关闭则任意 1 个锚点可达即待机）"
                            onToggled: bypassRoot.probeAllVal = checked
                            Binding { target: probeAllSw; property: "checked"; value: bypassRoot.probeAllVal }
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
                                    text: "信任网关 MAC（可选，0ms 快路径，有线/无线通用）"
                                    color: theme.text
                                    font.pixelSize: theme.fontSizeSmall
                                    font.weight: Font.DemiBold
                                }
                                UiControls.EtTextField {
                                    id: trustedMacsField
                                    Layout.fillWidth: true
                                    monoFont: true
                                    placeholderText: "例如：cc:d8:43:c7:5d:8d, bc:24:11:25:0a:cb"
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true; Layout.preferredWidth: 1
                                spacing: 4
                                Text {
                                    text: "信任 Wi-Fi SSID（可选，注意勿与手机热点同名）"
                                    color: theme.text
                                    font.pixelSize: theme.fontSizeSmall
                                    font.weight: Font.DemiBold
                                }
                                UiControls.EtTextField {
                                    id: trustedSsidsField
                                    Layout.fillWidth: true
                                    placeholderText: "留空则完全依赖物理网卡自动发现"
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true; Layout.preferredWidth: 1
                                spacing: 4
                                Text {
                                    text: "单次探测超时 (ms, 200-3000)"
                                    color: theme.text
                                    font.pixelSize: theme.fontSizeSmall
                                    font.weight: Font.DemiBold
                                }
                                UiControls.EtTextField {
                                    id: timeoutField
                                    Layout.fillWidth: true
                                    monoFont: true
                                    placeholderText: "500"
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true; Layout.preferredWidth: 1
                                spacing: 4
                                Text {
                                    text: "网络切换防抖延迟 (ms, 500-10000)"
                                    color: theme.text
                                    font.pixelSize: theme.fontSizeSmall
                                    font.weight: Font.DemiBold
                                }
                                UiControls.EtTextField {
                                    id: debounceField
                                    Layout.fillWidth: true
                                    monoFont: true
                                    placeholderText: "1500"
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            UiControls.EtButton {
                                primaryStyle: true
                                text: "保存并立即检测"
                                enabled: !controller.busy
                                onClicked: bypassRoot.saveSettings()
                            }

                            Item { Layout.fillWidth: true }
                        }
                    }
                }

                // 3. Live Detected Physical Network & Probe Results Card
                UiControls.EtCard {
                    Layout.fillWidth: true
                    implicitHeight: envCol.implicitHeight + 28

                    ColumnLayout {
                        id: envCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 14
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                Layout.fillWidth: true
                                text: "当前物理网卡与锚点探测结果"
                                color: theme.text
                                font.pixelSize: theme.fontSizeSection
                                font.weight: Font.Bold
                            }

                            Text {
                                text: (controller.detectedNetworkInfo && controller.detectedNetworkInfo.checkedAt)
                                    ? ("最近检测 " + controller.detectedNetworkInfo.checkedAt)
                                    : "尚未检测"
                                color: theme.faint
                                font.pixelSize: theme.fontSizeCaption
                            }
                        }

                        Repeater {
                            model: (controller.detectedNetworkInfo && controller.detectedNetworkInfo.interfaces)
                                ? controller.detectedNetworkInfo.interfaces : []
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: ifaceRow.implicitHeight + 14
                                color: theme.cardSurface
                                radius: theme.rounded ? 10 : 0
                                border.width: 1
                                border.color: theme.softBorder

                                RowLayout {
                                    id: ifaceRow
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.margins: 8
                                    spacing: 8

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Text {
                                            Layout.fillWidth: true
                                            text: String(modelData.friendlyName || "")
                                                + (modelData.ssid && String(modelData.ssid).length > 0 ? (" · Wi-Fi: " + String(modelData.ssid)) : "")
                                            color: theme.text
                                            font.pixelSize: theme.fontSizeSmall
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: "本机 " + String(modelData.localIpv4 || "-")
                                                + " · 网关 " + String(modelData.gatewayIpv4 || "-")
                                                + (modelData.gatewayMac && String(modelData.gatewayMac).length > 0 ? (" (" + String(modelData.gatewayMac) + ")") : "")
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
                                        text: "+ 信任网关"
                                        onClicked: controller.addTrustedGatewayMac(String(modelData.gatewayMac))
                                    }

                                    UiControls.EtButton {
                                        visible: Boolean(modelData.ssid && String(modelData.ssid).length > 0)
                                        compact: true
                                        text: "+ 信任 Wi-Fi"
                                        onClicked: controller.addTrustedSsid(String(modelData.ssid))
                                    }
                                }
                            }
                        }

                        Flow {
                            visible: Boolean(controller.detectedNetworkInfo && controller.detectedNetworkInfo.probeResults
                                && controller.detectedNetworkInfo.probeResults.length > 0)
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: (controller.detectedNetworkInfo && controller.detectedNetworkInfo.probeResults)
                                    ? controller.detectedNetworkInfo.probeResults : []
                                delegate: UiControls.EtBadge {
                                    required property var modelData
                                    labelText: String(modelData.target || "") + (modelData.reachable
                                        ? (" ✓ " + modelData.latencyMs + "ms")
                                        : " ✕ 不可达")
                                    bgColor: modelData.reachable ? theme.successBg : theme.badgeNeutralBg
                                    borderColor: modelData.reachable ? theme.successBorder : theme.softBorder
                                    textColor: modelData.reachable ? theme.successText : theme.badgeNeutralText
                                    hasBorder: true
                                    boldText: Boolean(modelData.reachable)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
