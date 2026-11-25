import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: statusRoot

    signal openVpnPortalRequested(string instanceId)
    signal openConfigRequested()

    property bool eventsExpanded: true

    readonly property var rt: controller.selectedRuntime || ({})
    readonly property var prof: controller.selectedProfile || ({})
    readonly property bool isRunning: Boolean(rt.running)
    readonly property string errMsg: rt.errorMsg ? String(rt.errorMsg) : ""
    readonly property string vIpv4: rt.virtualIpv4 ? String(rt.virtualIpv4) : ""
    readonly property string devName: rt.devName ? String(rt.devName) : ""
    readonly property string hostName: {
        if (rt.hostname && String(rt.hostname).length > 0) return String(rt.hostname)
        if (prof.hostname && String(prof.hostname).length > 0) return String(prof.hostname)
        return "-"
    }
    readonly property string natTypeText: rt.natType && String(rt.natType).length > 0 ? String(rt.natType) : "-"
    readonly property string versionText: rt.version && String(rt.version).length > 0 ? String(rt.version) : "-"
    readonly property string txText: rt.totalTxText && String(rt.totalTxText).length > 0 ? String(rt.totalTxText) : "0 B"
    readonly property string rxText: rt.totalRxText && String(rt.totalRxText).length > 0 ? String(rt.totalRxText) : "0 B"
    readonly property var listenersList: Array.isArray(rt.listeners) ? rt.listeners : []
    readonly property var proxyCidrsList: Array.isArray(rt.proxyCidrs) ? rt.proxyCidrs : []

    function routeKind(isSelf, routeType) {
        if (isSelf) return "self"
        const s = String(routeType || "").toLowerCase()
        if (s.indexOf("p2p") >= 0 || s.indexOf("直连") >= 0 || s.indexOf("direct") >= 0) return "p2p"
        if (s.indexOf("relay") >= 0 || s.indexOf("中继") >= 0) return "relay"
        return "other"
    }

    function routeLabel(isSelf, routeType) {
        if (isSelf) return "本机"
        const s = String(routeType || "").trim()
        return s.length > 0 ? s : "-"
    }

    function severityColor(sev) {
        const s = String(sev || "").toLowerCase()
        if (s === "error" || s === "danger") return theme.danger
        if (s === "warning" || s === "warn") return theme.warningText
        if (s === "success") return "#10B981"
        return theme.accent
    }

    ScrollView {
        id: statusScroll
        anchors.fill: parent
        contentWidth: availableWidth
        clip: true
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 6 }

        Item {
            width: statusScroll.availableWidth
            implicitHeight: statusCol.implicitHeight + 8

            ColumnLayout {
                id: statusCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.rightMargin: 8
                spacing: 12

                // Card 1: Local Node Summary
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: heroCol.implicitHeight + 24
                    color: theme.surface
                    radius: theme.cardRadius
                    border.width: 1
                    border.color: statusRoot.isRunning ? theme.activeCardBorder : theme.softBorder

                    ColumnLayout {
                        id: heroCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 12
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                Layout.preferredWidth: 10
                                Layout.preferredHeight: 10
                                Layout.alignment: Qt.AlignVCenter
                                radius: theme.rounded ? 5 : 0
                                color: statusRoot.isRunning
                                    ? "#10B981"
                                    : (statusRoot.errMsg.length > 0 ? theme.danger : theme.faint)
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: statusRoot.isRunning
                                        ? ("运行中" + (statusRoot.devName.length > 0 ? (" · 网卡 " + statusRoot.devName) : ""))
                                        : "实例未运行"
                                    color: theme.text
                                    font.pixelSize: theme.fontSizeSection
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    visible: Number(statusRoot.rt.myPeerId || 0) > 0
                                    Layout.fillWidth: true
                                    text: "Peer ID: " + String(statusRoot.rt.myPeerId || "")
                                    color: theme.faint
                                    font.pixelSize: theme.fontSizeCaption
                                    font.family: "Consolas"
                                    elide: Text.ElideRight
                                }
                            }

                            UiControls.EtButton {
                                compact: true
                                text: "VPN Portal"
                                enabled: statusRoot.isRunning && controller.selectedInstanceId.length > 0
                                onClicked: statusRoot.openVpnPortalRequested(controller.selectedInstanceId)
                            }

                            UiControls.EtButton {
                                visible: !statusRoot.isRunning
                                compact: true
                                primaryStyle: true
                                text: "启动网络"
                                enabled: !controller.busy && controller.ffiLoaded && controller.selectedInstanceId.length > 0
                                onClicked: controller.toggleNetwork(controller.selectedInstanceId, true)
                            }

                            UiControls.EtButton {
                                visible: statusRoot.isRunning
                                compact: true
                                text: "重启"
                                enabled: !controller.busy && controller.ffiLoaded && controller.selectedInstanceId.length > 0
                                onClicked: controller.restartNetwork(controller.selectedInstanceId)
                            }

                            UiControls.EtButton {
                                visible: statusRoot.isRunning
                                compact: true
                                dangerStyle: true
                                text: "停止"
                                enabled: !controller.busy && controller.selectedInstanceId.length > 0
                                onClicked: controller.toggleNetwork(controller.selectedInstanceId, false)
                            }
                        }

                        // Error banner
                        Rectangle {
                            visible: statusRoot.errMsg.length > 0
                            Layout.fillWidth: true
                            implicitHeight: rtErrTxt.implicitHeight + 12
                            color: theme.withAlpha(theme.danger, theme.dark ? 0.18 : 0.10)
                            radius: theme.controlRadius
                            border.width: 1
                            border.color: theme.withAlpha(theme.danger, 0.50)

                            Text {
                                id: rtErrTxt
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                text: "运行错误：" + statusRoot.errMsg
                                color: theme.danger
                                font.pixelSize: theme.fontSizeSmall
                                wrapMode: Text.WordWrap
                            }
                        }

                        // 4 Metric Tiles
                        GridLayout {
                            Layout.fillWidth: true
                            columns: statusRoot.width >= 720 ? 4 : 2
                            columnSpacing: 8
                            rowSpacing: 8

                            // Tile 1: Virtual IPv4
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                implicitHeight: 62
                                color: theme.cardSurface
                                radius: Math.min(theme.cardRadius, 8)
                                border.width: 1
                                border.color: theme.softBorder

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 9
                                    spacing: 3

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 4

                                        Text {
                                            Layout.fillWidth: true
                                            text: "虚拟 IPv4"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                        }

                                        UiControls.EtButton {
                                            visible: statusRoot.vIpv4.length > 0
                                            compact: true
                                            implicitHeight: 20
                                            leftPadding: 6
                                            rightPadding: 6
                                            text: "复制"
                                            onClicked: controller.copyText(statusRoot.vIpv4)
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: statusRoot.vIpv4.length > 0
                                            ? statusRoot.vIpv4
                                            : (statusRoot.isRunning ? "等待分配..." : "未分配")
                                        color: statusRoot.vIpv4.length > 0 ? theme.accent : theme.faint
                                        font.pixelSize: theme.fontSizeBody
                                        font.weight: Font.Bold
                                        font.family: statusRoot.vIpv4.length > 0 ? "Consolas" : Qt.application.font.family
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            // Tile 2: Hostname & Version
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                implicitHeight: 62
                                color: theme.cardSurface
                                radius: Math.min(theme.cardRadius, 8)
                                border.width: 1
                                border.color: theme.softBorder

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 9
                                    spacing: 3

                                    Text {
                                        Layout.fillWidth: true
                                        text: "主机名 / 内核版本"
                                        color: theme.subtext
                                        font.pixelSize: theme.fontSizeCaption
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: statusRoot.hostName
                                        color: theme.text
                                        font.pixelSize: theme.fontSizeBody
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: statusRoot.versionText
                                        color: theme.faint
                                        font.pixelSize: theme.fontSizeCaption
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            // Tile 3: NAT Type & Virtual Adapter
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                implicitHeight: 62
                                color: theme.cardSurface
                                radius: Math.min(theme.cardRadius, 8)
                                border.width: 1
                                border.color: theme.softBorder

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 9
                                    spacing: 3

                                    Text {
                                        Layout.fillWidth: true
                                        text: "NAT 类型 / 虚拟网卡"
                                        color: theme.subtext
                                        font.pixelSize: theme.fontSizeCaption
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: statusRoot.natTypeText
                                        color: theme.text
                                        font.pixelSize: theme.fontSizeBody
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: statusRoot.devName.length > 0
                                            ? statusRoot.devName
                                            : (Boolean(statusRoot.prof.noTun) ? "无 TUN 模式" : "-")
                                        color: theme.faint
                                        font.pixelSize: theme.fontSizeCaption
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            // Tile 4: Total Traffic Tx / Rx
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                implicitHeight: 62
                                color: theme.cardSurface
                                radius: Math.min(theme.cardRadius, 8)
                                border.width: 1
                                border.color: theme.softBorder

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 9
                                    spacing: 3

                                    Text {
                                        Layout.fillWidth: true
                                        text: "总流量（上行 / 下行）"
                                        color: theme.subtext
                                        font.pixelSize: theme.fontSizeCaption
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: "↑ " + statusRoot.txText
                                        color: theme.text
                                        font.pixelSize: theme.fontSizeSmall
                                        font.weight: Font.DemiBold
                                        font.family: "Consolas"
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: "↓ " + statusRoot.rxText
                                        color: theme.accent
                                        font.pixelSize: theme.fontSizeSmall
                                        font.weight: Font.DemiBold
                                        font.family: "Consolas"
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }

                        // Listeners & Proxy CIDRs
                        Flow {
                            visible: statusRoot.listenersList.length > 0 || statusRoot.proxyCidrsList.length > 0
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                visible: statusRoot.listenersList.length > 0
                                height: 22
                                verticalAlignment: Text.AlignVCenter
                                text: "监听地址:"
                                color: theme.subtext
                                font.pixelSize: theme.fontSizeCaption
                            }

                            Repeater {
                                model: statusRoot.listenersList
                                delegate: UiControls.EtBadge {
                                    required property var modelData
                                    labelText: String(modelData)
                                    maxLabelWidth: 260
                                    bgColor: theme.cardSurface
                                    borderColor: theme.softBorder
                                    textColor: theme.text
                                    hasBorder: true

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: controller.copyText(String(modelData))
                                    }
                                }
                            }

                            Text {
                                visible: statusRoot.proxyCidrsList.length > 0
                                height: 22
                                verticalAlignment: Text.AlignVCenter
                                text: "子网代理:"
                                color: theme.subtext
                                font.pixelSize: theme.fontSizeCaption
                            }

                            Repeater {
                                model: statusRoot.proxyCidrsList
                                delegate: UiControls.EtBadge {
                                    required property var modelData
                                    labelText: String(modelData)
                                    maxLabelWidth: 220
                                    bgColor: theme.infoBg
                                    borderColor: theme.infoBorder
                                    textColor: theme.infoText
                                    hasBorder: true
                                }
                            }
                        }
                    }
                }

                // Card 2: Online Peers Detail Table
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: peerCardCol.implicitHeight + 24
                    color: theme.surface
                    radius: theme.cardRadius
                    border.width: 1
                    border.color: theme.softBorder

                    ColumnLayout {
                        id: peerCardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "在线对等节点"
                                color: theme.text
                                font.pixelSize: theme.fontSizeSection
                                font.weight: Font.DemiBold
                            }

                            UiControls.EtBadge {
                                labelText: peerRepeater.count + " 个"
                                horizontalPad: 7
                                badgeHeight: 20
                            }

                            Item { Layout.fillWidth: true }

                            UiControls.EtTextField {
                                id: peerFilterField
                                Layout.preferredWidth: 230
                                implicitHeight: 28
                                font.pixelSize: theme.fontSizeSmall
                                placeholderText: "筛选 IP / 主机名 / 协议 / NAT..."
                                onTextChanged: controller.peerModel.setFilterText(text)
                            }
                        }

                        // Table Header
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 30
                            color: theme.cardSurface
                            radius: theme.controlRadius
                            border.width: 1
                            border.color: theme.softBorder

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 6

                                Text {
                                    Layout.preferredWidth: 112; Layout.minimumWidth: 92
                                    text: "虚拟 IP"
                                    color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold
                                }
                                Text {
                                    Layout.fillWidth: true; Layout.minimumWidth: 86
                                    text: "主机名 / 版本"
                                    color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold
                                }
                                Text {
                                    Layout.preferredWidth: 64; Layout.minimumWidth: 56
                                    text: "连接方式"
                                    color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold
                                }
                                Text {
                                    Layout.preferredWidth: 50; Layout.minimumWidth: 42
                                    text: "协议"
                                    color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold
                                }
                                Text {
                                    Layout.preferredWidth: 58; Layout.minimumWidth: 46
                                    text: "延迟"
                                    color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold
                                }
                                Text {
                                    Layout.preferredWidth: 46; Layout.minimumWidth: 38
                                    text: "丢包"
                                    color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold
                                }
                                Text {
                                    Layout.preferredWidth: 86; Layout.minimumWidth: 72
                                    text: "上行 / 下行"
                                    color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold
                                }
                                Text {
                                    Layout.preferredWidth: 72; Layout.minimumWidth: 58
                                    text: "NAT 类型"
                                    color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold
                                }
                            }
                        }

                        Rectangle {
                            visible: peerRepeater.count === 0
                            Layout.fillWidth: true
                            implicitHeight: 54
                            color: theme.cardSurface
                            radius: theme.controlRadius
                            border.width: 1
                            border.color: theme.softBorder

                            Text {
                                anchors.centerIn: parent
                                text: statusRoot.isRunning
                                    ? (peerFilterField.text.trim().length > 0 ? "无匹配条件的在线节点" : "暂无其他在线节点，正在等待对等端连接...")
                                    : "当前网络未启动，点击上方“启动网络”查看在线节点"
                                color: theme.faint
                                font.pixelSize: theme.fontSizeSmall
                            }
                        }

                        ColumnLayout {
                            visible: peerRepeater.count > 0
                            Layout.fillWidth: true
                            spacing: 4

                            Repeater {
                                id: peerRepeater
                                model: controller.peerModel
                                delegate: Rectangle {
                                    id: peerRowBox
                                    readonly property string rKind: statusRoot.routeKind(model.isSelf, model.routeType)
                                    Layout.fillWidth: true
                                    implicitHeight: peerRowLayout.implicitHeight + 14
                                    color: model.isSelf
                                        ? theme.activeCardBg
                                        : (index % 2 === 1 ? theme.cardSurface : theme.surface)
                                    radius: theme.controlRadius
                                    border.width: 1
                                    border.color: model.isSelf ? theme.activeCardBorder : theme.softBorder

                                    RowLayout {
                                        id: peerRowLayout
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        anchors.topMargin: 7
                                        spacing: 6

                                        // Col 1: Virtual IP (+ proxy CIDR caption)
                                        ColumnLayout {
                                            Layout.preferredWidth: 112; Layout.minimumWidth: 92
                                            Layout.alignment: Qt.AlignVCenter
                                            spacing: 1

                                            Text {
                                                Layout.fillWidth: true
                                                text: model.ipv4.length > 0 ? model.ipv4 : (model.isPublicServer ? "公共服务器" : "-")
                                                color: model.ipv4.length > 0 ? theme.accent : theme.subtext
                                                font.pixelSize: theme.fontSizeSmall
                                                font.weight: model.isSelf ? Font.Bold : Font.Medium
                                                font.family: model.ipv4.length > 0 ? "Consolas" : Qt.application.font.family
                                                elide: Text.ElideRight

                                                MouseArea {
                                                    anchors.fill: parent
                                                    enabled: model.ipv4.length > 0
                                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                    onClicked: controller.copyText(model.ipv4)
                                                }
                                            }

                                            Text {
                                                visible: model.proxyCidrsText.length > 0
                                                Layout.fillWidth: true
                                                text: "代理: " + model.proxyCidrsText
                                                color: theme.faint
                                                font.pixelSize: theme.fontSizeCaption
                                                elide: Text.ElideRight
                                            }
                                        }

                                        // Col 2: Hostname & Version
                                        ColumnLayout {
                                            Layout.fillWidth: true; Layout.minimumWidth: 86
                                            Layout.alignment: Qt.AlignVCenter
                                            spacing: 1

                                            Text {
                                                Layout.fillWidth: true
                                                text: model.hostname.length > 0 ? model.hostname : ("Peer #" + model.peerId)
                                                color: theme.text
                                                font.pixelSize: theme.fontSizeSmall
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: model.version.length > 0 ? model.version : "-"
                                                color: theme.faint
                                                font.pixelSize: theme.fontSizeCaption
                                                elide: Text.ElideRight
                                            }
                                        }

                                        // Col 3: Connection Route Badge
                                        Item {
                                            Layout.preferredWidth: 64; Layout.minimumWidth: 56
                                            Layout.alignment: Qt.AlignVCenter
                                            implicitHeight: routeBadge.implicitHeight

                                            UiControls.EtBadge {
                                                id: routeBadge
                                                anchors.left: parent.left
                                                anchors.verticalCenter: parent.verticalCenter
                                                maxLabelWidth: 54
                                                horizontalPad: 6
                                                badgeHeight: 20
                                                labelText: statusRoot.routeLabel(model.isSelf, model.routeType)
                                                bgColor: peerRowBox.rKind === "p2p"
                                                    ? theme.successBg
                                                    : (peerRowBox.rKind === "relay"
                                                        ? theme.warningBg
                                                        : (peerRowBox.rKind === "self" ? theme.infoBg : theme.badgeNeutralBg))
                                                borderColor: peerRowBox.rKind === "p2p"
                                                    ? theme.successBorder
                                                    : (peerRowBox.rKind === "relay"
                                                        ? theme.warningBorder
                                                        : (peerRowBox.rKind === "self" ? theme.infoBorder : theme.softBorder))
                                                textColor: peerRowBox.rKind === "p2p"
                                                    ? theme.successText
                                                    : (peerRowBox.rKind === "relay"
                                                        ? theme.warningText
                                                        : (peerRowBox.rKind === "self" ? theme.infoText : theme.badgeNeutralText))
                                                hasBorder: true
                                                boldText: true
                                            }
                                        }

                                        // Col 4: Tunnel Protocol
                                        Text {
                                            Layout.preferredWidth: 50; Layout.minimumWidth: 42
                                            Layout.alignment: Qt.AlignVCenter
                                            text: model.tunnelProto.length > 0 ? model.tunnelProto.toUpperCase() : "-"
                                            color: theme.text
                                            font.pixelSize: theme.fontSizeCaption
                                            font.family: "Consolas"
                                            elide: Text.ElideRight
                                        }

                                        // Col 5: Latency
                                        Text {
                                            Layout.preferredWidth: 58; Layout.minimumWidth: 46
                                            Layout.alignment: Qt.AlignVCenter
                                            text: model.latencyText.length > 0 ? model.latencyText : "-"
                                            color: model.latencyMs < 0
                                                ? theme.faint
                                                : (model.latencyMs <= 60
                                                    ? theme.successText
                                                    : (model.latencyMs <= 150 ? theme.warningText : theme.danger))
                                            font.pixelSize: theme.fontSizeCaption
                                            font.weight: model.latencyMs >= 0 ? Font.DemiBold : Font.Normal
                                            font.family: "Consolas"
                                            elide: Text.ElideRight
                                        }

                                        // Col 6: Loss Rate
                                        Text {
                                            Layout.preferredWidth: 46; Layout.minimumWidth: 38
                                            Layout.alignment: Qt.AlignVCenter
                                            text: model.lossRateText.length > 0 ? model.lossRateText : "-"
                                            color: model.lossRate > 0.05 ? theme.danger : theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                            font.family: "Consolas"
                                            elide: Text.ElideRight
                                        }

                                        // Col 7: Tx / Rx
                                        ColumnLayout {
                                            Layout.preferredWidth: 86; Layout.minimumWidth: 72
                                            Layout.alignment: Qt.AlignVCenter
                                            spacing: 1

                                            Text {
                                                Layout.fillWidth: true
                                                text: "↑ " + (model.txText.length > 0 ? model.txText : "0 B")
                                                color: theme.subtext
                                                font.pixelSize: theme.fontSizeCaption
                                                font.family: "Consolas"
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: "↓ " + (model.rxText.length > 0 ? model.rxText : "0 B")
                                                color: theme.accent
                                                font.pixelSize: theme.fontSizeCaption
                                                font.family: "Consolas"
                                                elide: Text.ElideRight
                                            }
                                        }

                                        // Col 8: NAT Type
                                        Text {
                                            Layout.preferredWidth: 72; Layout.minimumWidth: 58
                                            Layout.alignment: Qt.AlignVCenter
                                            text: model.natType.length > 0 ? model.natType : "-"
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Card 3: Event Log Timeline
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: eventCardCol.implicitHeight + 24
                    color: theme.surface
                    radius: theme.cardRadius
                    border.width: 1
                    border.color: theme.softBorder

                    ColumnLayout {
                        id: eventCardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "事件日志时间轴"
                                color: theme.text
                                font.pixelSize: theme.fontSizeSection
                                font.weight: Font.DemiBold
                            }

                            UiControls.EtBadge {
                                labelText: eventRepeater.count + " 条"
                                horizontalPad: 7
                                badgeHeight: 20
                            }

                            Item { Layout.fillWidth: true }

                            UiControls.EtButton {
                                compact: true
                                text: statusRoot.eventsExpanded ? "收起 ▴" : "展开 ▾"
                                onClicked: statusRoot.eventsExpanded = !statusRoot.eventsExpanded
                            }
                        }

                        ColumnLayout {
                            visible: statusRoot.eventsExpanded
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                visible: eventRepeater.count === 0
                                Layout.fillWidth: true
                                implicitHeight: 46
                                color: theme.cardSurface
                                radius: theme.controlRadius
                                border.width: 1
                                border.color: theme.softBorder

                                Text {
                                    anchors.centerIn: parent
                                    text: "暂无运行事件日志"
                                    color: theme.faint
                                    font.pixelSize: theme.fontSizeSmall
                                }
                            }

                            Repeater {
                                id: eventRepeater
                                model: controller.eventModel
                                delegate: Rectangle {
                                    id: evBox
                                    property bool jsonExpanded: false
                                    Layout.fillWidth: true
                                    implicitHeight: evCol.implicitHeight + 14
                                    color: theme.cardSurface
                                    radius: theme.controlRadius
                                    border.width: 1
                                    border.color: theme.softBorder

                                    ColumnLayout {
                                        id: evCol
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: 7
                                        spacing: 6

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 8

                                            Rectangle {
                                                Layout.preferredWidth: 8
                                                Layout.preferredHeight: 8
                                                Layout.alignment: Qt.AlignVCenter
                                                radius: theme.rounded ? 4 : 0
                                                color: statusRoot.severityColor(model.severity)
                                            }

                                            Text {
                                                Layout.preferredWidth: 74
                                                Layout.alignment: Qt.AlignVCenter
                                                text: model.timeText.length > 0 ? model.timeText : "--:--:--"
                                                color: theme.faint
                                                font.pixelSize: theme.fontSizeCaption
                                                font.family: "Consolas"
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                Layout.alignment: Qt.AlignVCenter
                                                text: model.title.length > 0 ? model.title : model.eventType
                                                color: theme.text
                                                font.pixelSize: theme.fontSizeSmall
                                                font.weight: Font.DemiBold
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                Layout.alignment: Qt.AlignVCenter
                                                text: model.summary
                                                color: theme.subtext
                                                font.pixelSize: theme.fontSizeSmall
                                                elide: evBox.jsonExpanded ? Text.ElideNone : Text.ElideRight
                                                wrapMode: evBox.jsonExpanded ? Text.WordWrap : Text.NoWrap
                                            }

                                            UiControls.EtButton {
                                                visible: model.rawJson.length > 0
                                                compact: true
                                                implicitHeight: 22
                                                text: evBox.jsonExpanded ? "隐藏 JSON" : "JSON ▾"
                                                onClicked: evBox.jsonExpanded = !evBox.jsonExpanded
                                            }
                                        }

                                        Rectangle {
                                            visible: evBox.jsonExpanded && model.rawJson.length > 0
                                            Layout.fillWidth: true
                                            implicitHeight: evJsonCol.implicitHeight + 12
                                            color: theme.page
                                            radius: Math.min(theme.controlRadius, 6)
                                            border.width: 1
                                            border.color: theme.softBorder

                                            ColumnLayout {
                                                id: evJsonCol
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.top: parent.top
                                                anchors.margins: 6
                                                spacing: 4

                                                RowLayout {
                                                    Layout.fillWidth: true

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: "原始事件 JSON (" + model.eventType + ")"
                                                        color: theme.faint
                                                        font.pixelSize: theme.fontSizeCaption
                                                    }

                                                    UiControls.EtButton {
                                                        compact: true
                                                        implicitHeight: 20
                                                        text: "复制"
                                                        onClicked: controller.copyText(model.rawJson)
                                                    }
                                                }

                                                TextEdit {
                                                    Layout.fillWidth: true
                                                    readOnly: true
                                                    selectByMouse: true
                                                    wrapMode: TextEdit.WrapAnywhere
                                                    text: model.rawJson
                                                    color: theme.subtext
                                                    selectedTextColor: theme.accentText
                                                    selectionColor: theme.accentFill
                                                    font.pixelSize: theme.fontSizeCaption
                                                    font.family: "Consolas"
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
        }
    }
}
