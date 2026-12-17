import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: statusRoot

    signal openVpnPortalRequested(string instanceId)
    signal openConfigRequested()
    signal openAutoBypassRequested()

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

    readonly property int p2pCount: {
        let p2p = 0
        const n = controller.peerModel.count
        for (let i = 0; i < n; ++i) {
            const p = controller.peerModel.get(i)
            if (p && !p.isSelf) {
                const s = String(p.routeType || "").toLowerCase()
                if (s.indexOf("p2p") >= 0 || s.indexOf("直连") >= 0 || s.indexOf("direct") >= 0) {
                    p2p += 1
                }
            }
        }
        return p2p
    }

    function heroStatusLabel() {
        if (statusRoot.isRunning) return "运行中"
        if (controller.autoBypassStandby) return "自动待机"
        return "已停止"
    }

    function autoBypassLabel() {
        const st = controller.autoBypassState
        if (st === "standby") return "自动待机"
        if (st === "active") return "自动运行"
        if (st === "forced_on") return "强制开启"
        if (st === "forced_off") return "强制待机"
        if (st === "no_network") return "等待网络"
        if (st === "probing") return "探测中"
        return "未启用"
    }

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
            implicitHeight: statusCol.implicitHeight + 12

            ColumnLayout {
                id: statusCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.rightMargin: 8
                spacing: 12

                readonly property real gap: 12
                readonly property real unitW: Math.max(150, (width - gap * 3) / 4)
                readonly property real span2W: unitW * 2 + gap

                // =============================================================
                // Row 1: Hero Mesh Card (2) + TX Traffic Card (1) + RX Card (1)
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: statusCol.gap

                    // Hero Card (2 cols)
                    UiControls.EtCard {
                        Layout.preferredWidth: statusCol.span2W
                        Layout.fillWidth: true
                        Layout.preferredHeight: 168
                        clip: true
                        border.width: statusRoot.isRunning ? 1.5 : 1
                        border.color: statusRoot.isRunning ? theme.activeCardBorder : theme.softBorder

                        // Expressive Organic Cloud Blob Background
                        Canvas {
                            anchors.fill: parent
                            antialiasing: true
                            property color blobCol: theme.tonalBlob
                            property bool runningState: statusRoot.isRunning
                            onBlobColChanged: requestPaint()
                            onRunningStateChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            Component.onCompleted: requestPaint()

                            onPaint: {
                                if (width <= 4 || height <= 4) return
                                const ctx = getContext("2d")
                                if (!ctx) return
                                ctx.reset()
                                const c = blobCol
                                const r = Math.round(c.r * 255)
                                const g = Math.round(c.g * 255)
                                const b = Math.round(c.b * 255)
                                const a = Math.max(0.18, c.a)

                                ctx.beginPath()
                                ctx.moveTo(width * 0.56, 0)
                                ctx.bezierCurveTo(
                                    width * 0.52, height * 0.36,
                                    width * 0.66, height * 0.42,
                                    width * 0.60, height * 0.74
                                )
                                ctx.bezierCurveTo(
                                    width * 0.56, height * 0.90,
                                    width * 0.68, height,
                                    width * 0.78, height
                                )
                                ctx.lineTo(width, height)
                                ctx.lineTo(width, 0)
                                ctx.closePath()
                                ctx.fillStyle = "rgba(" + r + "," + g + "," + b + "," + a + ")"
                                ctx.fill()

                                ctx.beginPath()
                                ctx.arc(width * 0.88, height * 0.22, Math.min(width, height) * 0.30, 0, Math.PI * 2)
                                ctx.fillStyle = "rgba(" + r + "," + g + "," + b + "," + (a * 0.55) + ")"
                                ctx.fill()
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 14

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 7

                                // Top status & NAT/Adapter badges
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    UiControls.EtBadge {
                                        labelText: statusRoot.heroStatusLabel()
                                        hasBorder: true
                                        boldText: true
                                        dotColor: statusRoot.isRunning
                                            ? "#10B981"
                                            : (controller.autoBypassStandby ? theme.accent : theme.faint)
                                        bgColor: statusRoot.isRunning
                                            ? theme.successBg
                                            : (controller.autoBypassStandby ? theme.infoBg : theme.badgeNeutralBg)
                                        borderColor: statusRoot.isRunning
                                            ? theme.successBorder
                                            : (controller.autoBypassStandby ? theme.infoBorder : theme.softBorder)
                                        textColor: statusRoot.isRunning
                                            ? theme.successText
                                            : (controller.autoBypassStandby ? theme.infoText : theme.badgeNeutralText)
                                    }

                                    UiControls.EtBadge {
                                        visible: statusRoot.natTypeText !== "-"
                                        labelText: statusRoot.natTypeText
                                        bgColor: theme.tonalContainer
                                        textColor: theme.accent
                                        boldText: true
                                    }

                                    UiControls.EtBadge {
                                        visible: statusRoot.devName.length > 0 || Boolean(statusRoot.prof.noTun)
                                        labelText: statusRoot.devName.length > 0 ? statusRoot.devName : "无 TUN"
                                        bgColor: theme.cardSurface
                                        borderColor: theme.softBorder
                                        textColor: theme.subtext
                                        hasBorder: true
                                    }
                                }

                                // Hero Virtual IPv4 + Copy
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: statusRoot.vIpv4.length > 0
                                            ? statusRoot.vIpv4
                                            : (statusRoot.isRunning ? "等待分配 IPv4…" : "虚拟 IP 未分配")
                                        color: statusRoot.vIpv4.length > 0 ? theme.text : theme.subtext
                                        font.pixelSize: theme.fontSizeHero
                                        font.weight: Font.Bold
                                        font.family: statusRoot.vIpv4.length > 0 ? "Consolas" : Qt.application.font.family
                                        elide: Text.ElideRight
                                    }

                                    UiControls.EtButton {
                                        visible: statusRoot.vIpv4.length > 0
                                        compact: true
                                        tonalStyle: true
                                        pill: true
                                        implicitHeight: 22
                                        leftPadding: 8
                                        rightPadding: 8
                                        text: "复制"
                                        onClicked: controller.copyText(statusRoot.vIpv4)
                                    }

                                    Item { Layout.fillWidth: true }
                                }

                                Item { Layout.fillHeight: true }

                                // Bottom Metadata & Quick Actions
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    ColumnLayout {
                                        spacing: 1
                                        Text { text: "主机名"; color: theme.faint; font.pixelSize: theme.fontSizeCaption }
                                        Text {
                                            text: statusRoot.hostName
                                            color: theme.text
                                            font.pixelSize: theme.fontSizeSmall
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 24; color: theme.softBorder }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Text { text: "Peer ID / 内核"; color: theme.faint; font.pixelSize: theme.fontSizeCaption }
                                        Text {
                                            Layout.fillWidth: true
                                            text: (Number(statusRoot.rt.myPeerId || 0) > 0 ? ("#" + statusRoot.rt.myPeerId + " · ") : "")
                                                + statusRoot.versionText
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                            font.family: "Consolas"
                                            elide: Text.ElideRight
                                        }
                                    }

                                    UiControls.EtButton {
                                        visible: statusRoot.isRunning
                                        compact: true
                                        subtleStyle: true
                                        text: "重启"
                                        enabled: !controller.busy && controller.ffiLoaded && controller.selectedInstanceId.length > 0
                                        onClicked: controller.restartNetwork(controller.selectedInstanceId)
                                    }

                                    UiControls.EtButton {
                                        compact: true
                                        tonalStyle: true
                                        text: "VPN Portal"
                                        enabled: statusRoot.isRunning && controller.selectedInstanceId.length > 0
                                        onClicked: statusRoot.openVpnPortalRequested(controller.selectedInstanceId)
                                    }
                                }
                            }

                            // Signature FlClash Scalloped Play/Pause FAB
                            UiControls.EtScallopedFab {
                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: 68
                                implicitHeight: 68
                                active: statusRoot.isRunning
                                busy: controller.busy
                                enabled: controller.ffiLoaded && controller.selectedInstanceId.length > 0
                                onClicked: controller.toggleNetwork(controller.selectedInstanceId, !statusRoot.isRunning)
                            }
                        }
                    }

                    // TX Upload Card (1 col)
                    UiControls.EtCard {
                        Layout.preferredWidth: statusCol.unitW
                        Layout.fillWidth: true
                        Layout.preferredHeight: 168

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "↑ 上行累计"
                                    color: theme.chartUpload
                                    font.pixelSize: theme.fontSizeSmall
                                    font.weight: Font.DemiBold
                                }
                                Item { Layout.fillWidth: true }
                                UiControls.EtBadge {
                                    labelText: "TX"
                                    badgeHeight: 19
                                    horizontalPad: 7
                                    boldText: true
                                    bgColor: theme.withAlpha(theme.chartUpload, theme.dark ? 0.22 : 0.14)
                                    textColor: theme.chartUpload
                                }
                            }

                            Item { Layout.fillHeight: true }

                            Text {
                                Layout.fillWidth: true
                                text: statusRoot.txText
                                color: theme.text
                                font.pixelSize: 22
                                font.weight: Font.Bold
                                font.family: "Consolas"
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 4
                                radius: 2
                                color: theme.withAlpha(theme.chartUpload, theme.dark ? 0.24 : 0.18)
                                Rectangle {
                                    width: statusRoot.isRunning ? parent.width * 0.65 : parent.width * 0.15
                                    height: parent.height
                                    radius: 2
                                    color: theme.chartUpload
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "本组网实例累计发送流量"
                                color: theme.faint
                                font.pixelSize: theme.fontSizeCaption
                                elide: Text.ElideRight
                            }
                        }
                    }

                    // RX Download Card (1 col)
                    UiControls.EtCard {
                        Layout.preferredWidth: statusCol.unitW
                        Layout.fillWidth: true
                        Layout.preferredHeight: 168

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "↓ 下行累计"
                                    color: theme.chartDownload
                                    font.pixelSize: theme.fontSizeSmall
                                    font.weight: Font.DemiBold
                                }
                                Item { Layout.fillWidth: true }
                                UiControls.EtBadge {
                                    labelText: "RX"
                                    badgeHeight: 19
                                    horizontalPad: 7
                                    boldText: true
                                    bgColor: theme.withAlpha(theme.chartDownload, theme.dark ? 0.22 : 0.14)
                                    textColor: theme.chartDownload
                                }
                            }

                            Item { Layout.fillHeight: true }

                            Text {
                                Layout.fillWidth: true
                                text: statusRoot.rxText
                                color: theme.text
                                font.pixelSize: 22
                                font.weight: Font.Bold
                                font.family: "Consolas"
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 4
                                radius: 2
                                color: theme.withAlpha(theme.chartDownload, theme.dark ? 0.24 : 0.18)
                                Rectangle {
                                    width: statusRoot.isRunning ? parent.width * 0.72 : parent.width * 0.15
                                    height: parent.height
                                    radius: 2
                                    color: theme.chartDownload
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "本组网实例累计接收流量"
                                color: theme.faint
                                font.pixelSize: theme.fontSizeCaption
                                elide: Text.ElideRight
                            }
                        }
                    }
                }

                // Runtime Error Banner (if any)
                UiControls.EtCard {
                    visible: statusRoot.errMsg.length > 0
                    Layout.fillWidth: true
                    implicitHeight: rtErrTxt.implicitHeight + 16
                    customRadius: 11
                    color: theme.withAlpha(theme.danger, theme.dark ? 0.18 : 0.10)
                    border.color: theme.withAlpha(theme.danger, 0.50)

                    Text {
                        id: rtErrTxt
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12; anchors.rightMargin: 12
                        text: "运行错误：" + statusRoot.errMsg
                        color: theme.danger
                        font.pixelSize: theme.fontSizeSmall
                        wrapMode: Text.WordWrap
                    }
                }

                // =============================================================
                // Row 2: 4 Equal Bento Info Cards (1 : 1 : 1 : 1)
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: statusCol.gap

                    // Card 1: Peers & P2P Direct Stats
                    UiControls.EtCard {
                        Layout.preferredWidth: statusCol.unitW
                        Layout.fillWidth: true
                        Layout.preferredHeight: 118

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 13
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Text { Layout.fillWidth: true; text: "对等节点"; color: theme.subtext; font.pixelSize: theme.fontSizeSmall; font.weight: Font.DemiBold }
                                UiControls.EtBadge {
                                    labelText: "P2P " + statusRoot.p2pCount
                                    badgeHeight: 19
                                    horizontalPad: 7
                                    boldText: true
                                    bgColor: statusRoot.p2pCount > 0 ? theme.successBg : theme.badgeNeutralBg
                                    textColor: statusRoot.p2pCount > 0 ? theme.successText : theme.badgeNeutralText
                                }
                            }

                            Text {
                                text: controller.peerModel.totalCount + " 个在线"
                                color: theme.text
                                font.pixelSize: 19
                                font.weight: Font.Bold
                            }

                            Item { Layout.fillHeight: true }

                            Text {
                                Layout.fillWidth: true
                                text: statusRoot.isRunning ? "含本机与已发现的远端节点" : "启动组网后自动发现节点"
                                color: theme.faint
                                font.pixelSize: theme.fontSizeCaption
                                elide: Text.ElideRight
                            }
                        }
                    }

                    // Card 2: Routed Proxy CIDRs
                    UiControls.EtCard {
                        Layout.preferredWidth: statusCol.unitW
                        Layout.fillWidth: true
                        Layout.preferredHeight: 118

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 13
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Text { Layout.fillWidth: true; text: "子网代理网段"; color: theme.subtext; font.pixelSize: theme.fontSizeSmall; font.weight: Font.DemiBold }
                                UiControls.EtBadge {
                                    labelText: String(statusRoot.proxyCidrsList.length)
                                    badgeHeight: 19
                                    horizontalPad: 6
                                    bgColor: theme.infoBg
                                    textColor: theme.infoText
                                    boldText: true
                                }
                            }

                            Text {
                                visible: statusRoot.proxyCidrsList.length === 0
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                verticalAlignment: Text.AlignVCenter
                                text: "未配置本机子网导出"
                                color: theme.faint
                                font.pixelSize: theme.fontSizeCaption
                            }

                            Flow {
                                visible: statusRoot.proxyCidrsList.length > 0
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 4
                                clip: true

                                Repeater {
                                    model: statusRoot.proxyCidrsList
                                    delegate: UiControls.EtBadge {
                                        required property var modelData
                                        labelText: String(modelData)
                                        badgeHeight: 20
                                        horizontalPad: 6
                                        maxLabelWidth: 140
                                        bgColor: theme.infoBg
                                        borderColor: theme.infoBorder
                                        textColor: theme.infoText
                                        hasBorder: true
                                    }
                                }
                            }
                        }
                    }

                    // Card 3: Listeners
                    UiControls.EtCard {
                        Layout.preferredWidth: statusCol.unitW
                        Layout.fillWidth: true
                        Layout.preferredHeight: 118

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 13
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Text { Layout.fillWidth: true; text: "监听端口"; color: theme.subtext; font.pixelSize: theme.fontSizeSmall; font.weight: Font.DemiBold }
                                UiControls.EtBadge {
                                    labelText: String(statusRoot.listenersList.length)
                                    badgeHeight: 19
                                    horizontalPad: 6
                                    bgColor: theme.tonalContainer
                                    textColor: theme.accent
                                    boldText: true
                                }
                            }

                            Text {
                                visible: statusRoot.listenersList.length === 0
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                verticalAlignment: Text.AlignVCenter
                                text: "无活跃监听端口"
                                color: theme.faint
                                font.pixelSize: theme.fontSizeCaption
                            }

                            Flow {
                                visible: statusRoot.listenersList.length > 0
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 4
                                clip: true

                                Repeater {
                                    model: statusRoot.listenersList
                                    delegate: UiControls.EtBadge {
                                        required property var modelData
                                        labelText: String(modelData)
                                        badgeHeight: 20
                                        horizontalPad: 6
                                        maxLabelWidth: 150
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
                            }
                        }
                    }

                    // Card 4: Smart Auto-Bypass Quick Card
                    UiControls.EtCard {
                        Layout.preferredWidth: statusCol.unitW
                        Layout.fillWidth: true
                        Layout.preferredHeight: 118
                        tonal: true
                        interactive: true
                        hovered: bypassQuickMouse.containsMouse

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 13
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Text { Layout.fillWidth: true; text: "智能避让"; color: theme.subtext; font.pixelSize: theme.fontSizeSmall; font.weight: Font.DemiBold }
                                Text { text: "配置 →"; color: theme.accent; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold }
                            }

                            UiControls.EtBadge {
                                labelText: statusRoot.autoBypassLabel()
                                boldText: true
                                hasBorder: true
                                bgColor: controller.autoBypassStandby
                                    ? theme.infoBg
                                    : (controller.autoBypassState === "active" || controller.autoBypassState === "forced_on"
                                        ? theme.successBg : theme.badgeNeutralBg)
                                borderColor: controller.autoBypassStandby
                                    ? theme.infoBorder
                                    : (controller.autoBypassState === "active" || controller.autoBypassState === "forced_on"
                                        ? theme.successBorder : theme.softBorder)
                                textColor: controller.autoBypassStandby
                                    ? theme.infoText
                                    : (controller.autoBypassState === "active" || controller.autoBypassState === "forced_on"
                                        ? theme.successText : theme.badgeNeutralText)
                            }

                            Text {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                text: controller.autoBypassReason || "点击进入物理网卡智能避让配置"
                                color: theme.subtext
                                font.pixelSize: theme.fontSizeCaption
                                elide: Text.ElideRight
                                maximumLineCount: 2
                                wrapMode: Text.WordWrap
                            }
                        }

                        MouseArea {
                            id: bypassQuickMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: statusRoot.openAutoBypassRequested()
                        }
                    }
                }

                // =============================================================
                // Row 3: Online Peers Table Card
                // =============================================================
                UiControls.EtCard {
                    Layout.fillWidth: true
                    implicitHeight: peerCardCol.implicitHeight + 28

                    ColumnLayout {
                        id: peerCardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 14
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "在线对等节点"
                                color: theme.text
                                font.pixelSize: theme.fontSizeSection
                                font.weight: Font.Bold
                            }

                            UiControls.EtBadge {
                                labelText: peerRepeater.count + " 个"
                                horizontalPad: 7
                                badgeHeight: 20
                                bgColor: theme.tonalContainer
                                textColor: theme.accent
                                boldText: true
                            }

                            Item { Layout.fillWidth: true }

                            UiControls.EtTextField {
                                id: peerFilterField
                                Layout.preferredWidth: 230
                                implicitHeight: 30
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
                            radius: theme.rounded ? 9 : 0
                            border.width: 1
                            border.color: theme.softBorder

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 6

                                Text { Layout.preferredWidth: 112; Layout.minimumWidth: 92; text: "虚拟 IP"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold }
                                Text { Layout.fillWidth: true; Layout.minimumWidth: 86; text: "主机名 / 版本"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold }
                                Text { Layout.preferredWidth: 64; Layout.minimumWidth: 56; text: "连接方式"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold }
                                Text { Layout.preferredWidth: 50; Layout.minimumWidth: 42; text: "协议"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold }
                                Text { Layout.preferredWidth: 58; Layout.minimumWidth: 46; text: "延迟"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold }
                                Text { Layout.preferredWidth: 46; Layout.minimumWidth: 38; text: "丢包"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold }
                                Text { Layout.preferredWidth: 86; Layout.minimumWidth: 72; text: "上行 / 下行"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold }
                                Text { Layout.preferredWidth: 72; Layout.minimumWidth: 58; text: "NAT 类型"; color: theme.subtext; font.pixelSize: theme.fontSizeCaption; font.weight: Font.DemiBold }
                            }
                        }

                        Rectangle {
                            visible: peerRepeater.count === 0
                            Layout.fillWidth: true
                            implicitHeight: 54
                            color: theme.cardSurface
                            radius: theme.rounded ? 10 : 0
                            border.width: 1
                            border.color: theme.softBorder

                            Text {
                                anchors.centerIn: parent
                                text: statusRoot.isRunning
                                    ? (peerFilterField.text.trim().length > 0 ? "无匹配条件的在线节点" : "暂无其他在线节点，正在等待对等端连接...")
                                    : "当前网络未启动，点击上方花瓣启停按钮启动组网"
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
                                    radius: theme.rounded ? 10 : 0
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
                                                color: theme.chartUpload
                                                font.pixelSize: theme.fontSizeCaption
                                                font.family: "Consolas"
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: "↓ " + (model.rxText.length > 0 ? model.rxText : "0 B")
                                                color: theme.chartDownload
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

                // =============================================================
                // Row 4: Collapsible Event Log Timeline Card
                // =============================================================
                UiControls.EtCard {
                    Layout.fillWidth: true
                    implicitHeight: eventCardCol.implicitHeight + 28

                    ColumnLayout {
                        id: eventCardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 14
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "实时组网事件流"
                                color: theme.text
                                font.pixelSize: theme.fontSizeSection
                                font.weight: Font.Bold
                            }

                            UiControls.EtBadge {
                                labelText: eventRepeater.count + " 条"
                                horizontalPad: 7
                                badgeHeight: 20
                                bgColor: theme.tonalContainer
                                textColor: theme.accent
                                boldText: true
                            }

                            Item { Layout.fillWidth: true }

                            UiControls.EtButton {
                                compact: true
                                subtleStyle: true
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
                                radius: theme.rounded ? 10 : 0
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
                                    radius: theme.rounded ? 10 : 0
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
                                                subtleStyle: true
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
                                            radius: theme.rounded ? 8 : 0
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
