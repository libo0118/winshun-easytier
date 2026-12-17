import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Shapes

Item {
    id: overviewRoot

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
    readonly property string versionText: rt.version && String(rt.version).length > 0 ? String(rt.version) : controller.coreVersionText
    readonly property string txText: rt.totalTxText && String(rt.totalTxText).length > 0 ? String(rt.totalTxText) : "0 B"
    readonly property string rxText: rt.totalRxText && String(rt.totalRxText).length > 0 ? String(rt.totalRxText) : "0 B"
    readonly property var listenersList: Array.isArray(rt.listeners) ? rt.listeners : []
    readonly property var proxyCidrsList: Array.isArray(rt.proxyCidrs) ? rt.proxyCidrs : []

    readonly property string currentInstanceTitle: {
        if (prof && prof.instanceName && String(prof.instanceName).length > 0) return String(prof.instanceName)
        if (prof && prof.networkName && String(prof.networkName).length > 0) return String(prof.networkName)
        return "概览"
    }

    readonly property int p2pCount: {
        const _rt = controller.selectedRuntime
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

    readonly property string cookie12Svg: "M 97.50 50.00 C 97.50 51.89 94.69 53.97 93.13 55.68 C 91.57 57.38 88.64 58.40 88.15 60.22 C 87.66 62.05 89.69 64.39 90.19 66.65 C 90.69 68.90 92.08 72.11 91.14 73.75 C 90.19 75.39 86.71 75.78 84.51 76.48 C 82.31 77.18 79.27 76.59 77.93 77.93 C 76.59 79.27 77.18 82.31 76.48 84.51 C 75.78 86.71 75.39 90.19 73.75 91.14 C 72.11 92.08 68.90 90.69 66.65 90.19 C 64.39 89.69 62.05 87.66 60.22 88.15 C 58.40 88.64 57.38 91.57 55.68 93.13 C 53.97 94.69 51.89 97.50 50.00 97.50 C 48.11 97.50 46.03 94.69 44.32 93.13 C 42.62 91.57 41.60 88.64 39.78 88.15 C 37.95 87.66 35.61 89.69 33.35 90.19 C 31.10 90.69 27.89 92.08 26.25 91.14 C 24.61 90.19 24.22 86.71 23.52 84.51 C 22.82 82.31 23.41 79.27 22.07 77.93 C 20.73 76.59 17.69 77.18 15.49 76.48 C 13.29 75.78 9.81 75.39 8.86 73.75 C 7.92 72.11 9.31 68.90 9.81 66.65 C 10.31 64.39 12.34 62.05 11.85 60.22 C 11.36 58.40 8.43 57.38 6.87 55.68 C 5.31 53.97 2.50 51.89 2.50 50.00 C 2.50 48.11 5.31 46.03 6.87 44.32 C 8.43 42.62 11.36 41.60 11.85 39.78 C 12.34 37.95 10.31 35.61 9.81 33.35 C 9.31 31.10 7.92 27.89 8.86 26.25 C 9.81 24.61 13.29 24.22 15.49 23.52 C 17.69 22.82 20.73 23.41 22.07 22.07 C 23.41 20.73 22.82 17.69 23.52 15.49 C 24.22 13.29 24.61 9.81 26.25 8.86 C 27.89 7.92 31.10 9.31 33.35 9.81 C 35.61 10.31 37.95 12.34 39.78 11.85 C 41.60 11.36 42.62 8.43 44.32 6.87 C 46.03 5.31 48.11 2.50 50.00 2.50 C 51.89 2.50 53.97 5.31 55.68 6.87 C 57.38 8.43 58.40 11.36 60.22 11.85 C 62.05 12.34 64.39 10.31 66.65 9.81 C 68.90 9.31 72.11 7.92 73.75 8.86 C 75.39 9.81 75.78 13.29 76.48 15.49 C 77.18 17.69 76.59 20.73 77.93 22.07 C 79.27 23.41 82.31 22.82 84.51 23.52 C 86.71 24.22 90.19 24.61 91.14 26.25 C 92.08 27.89 90.69 31.10 90.19 33.35 C 89.69 35.61 87.66 37.95 88.15 39.78 C 88.64 41.60 91.57 42.62 93.13 44.32 C 94.69 46.03 97.50 48.11 97.50 50.00 Z"

    function handleEscape() {
        if (instancePopup.visible) { instancePopup.close(); return }
        if (liveStatusPopup.visible) { liveStatusPopup.close(); return }
    }

    function autoBypassLabel() {
        const st = controller.autoBypassState
        if (st === "standby") return "自动待机"
        if (st === "active") return "自动运行"
        if (st === "forced_on") return "强制开启"
        if (st === "forced_off") return "强制待机"
        if (st === "no_network") return "等待网络"
        if (st === "probing") return "探测中"
        return "避让未开"
    }

    function autoBypassOverrideIndex() {
        if (controller.autoBypassOverride === "force_on") return 1
        if (controller.autoBypassOverride === "force_off") return 2
        return 0
    }

    function liveStatusDotColor() {
        if (!controller.ffiLoaded || errMsg.length > 0) return theme.delayBad
        if (controller.autoBypassStandby) return theme.accent
        if (isRunning || controller.autoBypassState === "active") return theme.delayGood
        if (controller.legacyGuiRunning || !controller.isElevated) return theme.delayWarn
        return theme.faint
    }

    function alertBannerText() {
        if (!controller.ffiLoaded) return "核心 FFI 未加载：" + (controller.ffiErrorText || "缺少 easytier_ffi.dll")
        if (errMsg.length > 0) return "运行错误：" + errMsg
        if (controller.legacyGuiRunning) return "检测到旧版 easytier-gui.exe 运行中，可能引发端口冲突"
        if (!controller.isElevated) return "标准权限运行：创建 Wintun 虚拟网卡需管理员权限（无 TUN 模式仍可用）"
        return ""
    }

    readonly property bool hasAlert: alertBannerText().length > 0
    readonly property bool isAlertDanger: !controller.ffiLoaded || errMsg.length > 0

    function routeShort(isSelf, routeType) {
        if (isSelf) return "本机"
        const s = String(routeType || "").toLowerCase()
        if (s.indexOf("p2p") >= 0 || s.indexOf("直连") >= 0 || s.indexOf("direct") >= 0) return "P2P"
        if (s.indexOf("relay") >= 0 || s.indexOf("中继") >= 0 || s.indexOf("中转") >= 0) return "中继"
        return String(routeType || "-")
    }

    function routeColor(isSelf, routeType) {
        if (isSelf) return theme.accent
        const s = String(routeType || "").toLowerCase()
        if (s.indexOf("p2p") >= 0 || s.indexOf("直连") >= 0 || s.indexOf("direct") >= 0) return theme.delayGood
        if (s.indexOf("relay") >= 0 || s.indexOf("中继") >= 0 || s.indexOf("中转") >= 0) return theme.delayWarn
        return theme.subtext
    }

    function latencyColor(ms) {
        if (ms < 0) return theme.faint
        if (ms <= 60) return theme.delayGood
        if (ms <= 150) return theme.delayWarn
        return theme.delayBad
    }

    function severityDot(sev) {
        const s = String(sev || "").toLowerCase()
        if (s === "error" || s === "danger") return theme.delayBad
        if (s === "warning" || s === "warn") return theme.delayWarn
        if (s === "success") return theme.delayGood
        return theme.accent
    }

    readonly property int gap: 12
    readonly property int padH: 22
    readonly property int gridW: Math.max(600, Math.floor(overviewRoot.width - padH * 2))
    readonly property int colW: Math.floor((gridW - gap * 3) / 4)
    readonly property int span2W: colW * 2 + gap
    readonly property int r3LeftW: Math.floor((gridW - gap) * 0.60)
    readonly property int r3RightW: gridW - gap - r3LeftW

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // =====================================================================
        // 58px Header: Clickable Instance Switcher + LiveStatus Pill + Refresh
        // =====================================================================
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 58

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: overviewRoot.padH
                anchors.rightMargin: overviewRoot.padH
                spacing: 10

                // Clickable Instance Dropdown Title
                Rectangle {
                    id: instTitleBtn
                    implicitWidth: instTitleRow.implicitWidth + 14
                    implicitHeight: 36
                    radius: theme.rounded ? 10 : 0
                    color: instTitleMouse.containsMouse || instancePopup.visible ? theme.hover : "transparent"
                    Behavior on color { ColorAnimation { duration: 90 } }

                    Row {
                        id: instTitleRow
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: overviewRoot.currentInstanceTitle
                            color: theme.text
                            font.pixelSize: theme.fontSizeTitle
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        EtIcon {
                            name: "chevron_down"
                            size: 16
                            color: theme.subtext
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: instTitleMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (instancePopup.visible) instancePopup.close()
                            else instancePopup.open()
                        }
                    }
                }

                UiControls.EtBadge {
                    visible: controller.totalCount > 1
                    text: controller.runningCount + "/" + controller.totalCount
                    tone: controller.runningCount > 0 ? "accent" : "neutral"
                    compact: true
                }

                Item { Layout.fillWidth: true }

                // LiveStatus Smart Auto-Bypass Pill
                Rectangle {
                    id: liveStatusBtn
                    implicitWidth: liveStatusRow.implicitWidth + 20
                    implicitHeight: 34
                    radius: theme.rounded ? 17 : 0
                    color: liveStatusMouse.containsMouse || liveStatusPopup.visible
                        ? theme.insetSurface : theme.surface
                    Behavior on color { ColorAnimation { duration: 90 } }

                    Row {
                        id: liveStatusRow
                        anchors.centerIn: parent
                        spacing: 7

                        Rectangle {
                            width: 7
                            height: 7
                            radius: 3.5
                            color: overviewRoot.liveStatusDotColor()
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: overviewRoot.autoBypassLabel()
                            color: theme.text
                            font.pixelSize: theme.fontSizeSmall
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        EtIcon {
                            name: "chevron_down"
                            size: 14
                            color: theme.subtext
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: liveStatusMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (liveStatusPopup.visible) liveStatusPopup.close()
                            else liveStatusPopup.open()
                        }
                    }
                }

                UiControls.EtIconButton {
                    iconName: "refresh"
                    iconColor: theme.subtext
                    tonal: true
                    tooltipText: "刷新状态 (F5)"
                    enabled: !controller.busy
                    onClicked: controller.refreshNow()
                }
            }
        }

        // =====================================================================
        // Conditional 32px Light Alert Bar (0px when healthy!)
        // =====================================================================
        Item {
            visible: overviewRoot.hasAlert
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? 40 : 0

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: overviewRoot.padH
                anchors.rightMargin: overviewRoot.padH
                anchors.verticalCenter: parent.verticalCenter
                height: 32
                radius: theme.rounded ? 12 : 0
                color: overviewRoot.isAlertDanger
                    ? theme.withAlpha(theme.delayBad, theme.dark ? 0.16 : 0.10)
                    : theme.withAlpha(theme.delayWarn, theme.dark ? 0.16 : 0.12)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 8
                    spacing: 8

                    EtIcon {
                        name: "warning"
                        size: 15
                        color: overviewRoot.isAlertDanger ? theme.delayBad : theme.delayWarn
                    }

                    Text {
                        Layout.fillWidth: true
                        text: overviewRoot.alertBannerText()
                        color: overviewRoot.isAlertDanger ? theme.delayBad : theme.delayWarn
                        font.pixelSize: theme.fontSizeCaption
                        elide: Text.ElideRight
                    }

                    UiControls.EtButton {
                        visible: controller.legacyGuiRunning
                        compact: true
                        subtleStyle: true
                        implicitHeight: 24
                        text: "重检"
                        onClicked: controller.checkLegacyGuiConflict()
                    }
                }
            }
        }

        // =====================================================================
        // 4-Column FlClash Bento Grid
        // =====================================================================
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: overviewRoot.padH
            Layout.rightMargin: overviewRoot.padH
            Layout.bottomMargin: 18
            spacing: overviewRoot.gap

            // -----------------------------------------------------------------
            // Row 1 (156px): Hero Mesh Card (2) + TX Sparkline (1) + RX (1)
            // -----------------------------------------------------------------
            Row {
                Layout.fillWidth: true
                height: 156
                spacing: overviewRoot.gap

                // Hero Card (2 cols)
                UiControls.EtCard {
                    width: overviewRoot.span2W
                    height: 156
                    elevated: true
                    customRadius: 24

                    Item {
                        anchors.fill: parent
                        clip: true

                        Shape {
                            width: 100
                            height: 100
                            x: parent.width - 150
                            y: -48
                            preferredRendererType: controller.hardwareAccelerated ? Shape.CurveRenderer : Shape.GeometryRenderer
                            transform: Scale { xScale: 2.2; yScale: 2.2 }

                            ShapePath {
                                strokeColor: "transparent"
                                strokeWidth: 0
                                fillColor: theme.withAlpha(theme.accent, theme.dark ? 0.12 : 0.08)
                                PathSvg { path: overviewRoot.cookie12Svg }
                            }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 20
                        anchors.topMargin: 16
                        anchors.bottomMargin: 16
                        spacing: 14

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                EtIcon { name: "shield"; size: 16; color: theme.subtext }

                                Text {
                                    text: "组网"
                                    color: theme.subtext
                                    font.pixelSize: theme.fontSizeSmall
                                    font.weight: Font.Bold
                                }

                                UiControls.EtBadge {
                                    text: overviewRoot.isRunning
                                        ? "运行中"
                                        : (controller.autoBypassStandby ? "自动待机" : "已停止")
                                    tone: overviewRoot.isRunning
                                        ? "success"
                                        : (controller.autoBypassStandby ? "accent" : "neutral")
                                    showDot: true
                                }

                                Text {
                                    visible: overviewRoot.natTypeText !== "-" || overviewRoot.devName.length > 0
                                    text: (overviewRoot.natTypeText !== "-" ? overviewRoot.natTypeText : "")
                                        + (overviewRoot.natTypeText !== "-" && overviewRoot.devName.length > 0 ? " · " : "")
                                        + overviewRoot.devName
                                    color: theme.faint
                                    font.pixelSize: theme.fontSizeCaption
                                    elide: Text.ElideRight
                                }
                            }

                            // Hero Virtual IPv4 (click to copy)
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: 2
                                spacing: 8

                                Text {
                                    text: overviewRoot.vIpv4.length > 0
                                        ? overviewRoot.vIpv4
                                        : (overviewRoot.isRunning ? "等待分配 IPv4…" : "未连接")
                                    color: theme.text
                                    font.pixelSize: theme.fontSizeHero
                                    font.weight: Font.Bold
                                    font.family: overviewRoot.vIpv4.length > 0 ? "Consolas" : Qt.application.font.family
                                    elide: Text.ElideRight

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: overviewRoot.vIpv4.length > 0
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: controller.copyText(overviewRoot.vIpv4)
                                    }
                                }

                                UiControls.EtIconButton {
                                    visible: overviewRoot.vIpv4.length > 0
                                    iconName: "copy"
                                    iconSize: 14
                                    compact: true
                                    iconColor: theme.subtext
                                    tooltipText: "复制虚拟 IP"
                                    onClicked: controller.copyText(overviewRoot.vIpv4)
                                }

                                Item { Layout.fillWidth: true }
                            }

                            Item { Layout.fillHeight: true }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 24

                                ColumnLayout {
                                    spacing: 2
                                    Text { text: "主机名"; color: theme.faint; font.pixelSize: theme.fontSizeCaption }
                                    Text {
                                        text: overviewRoot.hostName
                                        color: theme.text
                                        font.pixelSize: theme.fontSizeSmall
                                        font.weight: Font.Bold
                                        elide: Text.ElideRight
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text { text: "Peer ID / 内核"; color: theme.faint; font.pixelSize: theme.fontSizeCaption }
                                    Text {
                                        Layout.fillWidth: true
                                        text: (Number(overviewRoot.rt.myPeerId || 0) > 0 ? ("#" + overviewRoot.rt.myPeerId + " · ") : "")
                                            + overviewRoot.versionText
                                        color: theme.subtext
                                        font.pixelSize: theme.fontSizeCaption
                                        font.family: "Consolas"
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }

                        UiControls.EtScallopedFab {
                            Layout.alignment: Qt.AlignVCenter
                            implicitWidth: 80
                            implicitHeight: 80
                            running: overviewRoot.isRunning
                            busy: controller.busy
                            enabled: controller.ffiLoaded && controller.selectedInstanceId.length > 0
                            onClicked: controller.toggleNetwork(controller.selectedInstanceId, !overviewRoot.isRunning)
                        }
                    }
                }

                // TX Upload Sparkline Card (1 col)
                UiControls.EtCard {
                    width: overviewRoot.colW
                    height: 156
                    elevated: true
                    customRadius: 24

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        anchors.topMargin: 14
                        anchors.bottomMargin: 10
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            EtIcon { name: "up"; size: 15; color: theme.chartUpload }
                            Text { text: "上行"; color: theme.subtext; font.pixelSize: theme.fontSizeSmall; font.weight: Font.Bold }
                            Item { Layout.fillWidth: true }
                            Text { text: "TX"; color: theme.faint; font.pixelSize: theme.fontSizeCaption }
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            text: controller.txRateText || "0 B/s"
                            color: theme.text
                            font.pixelSize: 20
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "总计 " + overviewRoot.txText
                            color: theme.faint
                            font.pixelSize: theme.fontSizeCaption
                            elide: Text.ElideRight
                        }

                        Item { Layout.fillHeight: true }

                        UiControls.EtSparkline {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            samples: controller.txHistory
                            lineColor: theme.chartUpload
                            fillColor: theme.chartUpload
                        }
                    }
                }

                // RX Download Sparkline Card (1 col)
                UiControls.EtCard {
                    width: overviewRoot.colW
                    height: 156
                    elevated: true
                    customRadius: 24

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        anchors.topMargin: 14
                        anchors.bottomMargin: 10
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            EtIcon { name: "down"; size: 15; color: theme.chartDownload }
                            Text { text: "下行"; color: theme.subtext; font.pixelSize: theme.fontSizeSmall; font.weight: Font.Bold }
                            Item { Layout.fillWidth: true }
                            Text { text: "RX"; color: theme.faint; font.pixelSize: theme.fontSizeCaption }
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            text: controller.rxRateText || "0 B/s"
                            color: theme.text
                            font.pixelSize: 20
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "总计 " + overviewRoot.rxText
                            color: theme.faint
                            font.pixelSize: theme.fontSizeCaption
                            elide: Text.ElideRight
                        }

                        Item { Layout.fillHeight: true }

                        UiControls.EtSparkline {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            samples: controller.rxHistory
                            lineColor: theme.chartDownload
                            fillColor: theme.chartDownload
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // Row 2 (124px): 4 Equal Bento Info Cards
            // -----------------------------------------------------------------
            Row {
                Layout.fillWidth: true
                height: 124
                spacing: overviewRoot.gap

                // Card 1: Online Peers & P2P
                UiControls.EtCard {
                    width: overviewRoot.colW
                    height: 124
                    elevated: true
                    interactive: true
                    hovered: peerTileMouse.containsMouse
                    customRadius: 24

                    MouseArea {
                        id: peerTileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: controller.openPage(1)
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 15
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            EtIcon { name: "peers"; size: 15; color: theme.subtext }
                            Text { Layout.fillWidth: true; text: "在线节点"; color: theme.subtext; font.pixelSize: theme.fontSizeSmall; font.weight: Font.Bold }
                            UiControls.EtBadge {
                                text: "P2P " + overviewRoot.p2pCount
                                tone: overviewRoot.p2pCount > 0 ? "success" : "neutral"
                                compact: true
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Text {
                            text: controller.peerModel.totalCount + " 台"
                            color: theme.text
                            font.pixelSize: 22
                            font.weight: Font.Bold
                        }

                        Text {
                            Layout.fillWidth: true
                            text: overviewRoot.isRunning ? "点击查看节点与延迟" : "启动后自动发现对等端"
                            color: theme.faint
                            font.pixelSize: theme.fontSizeCaption
                            elide: Text.ElideRight
                        }
                    }
                }

                // Card 2: Subnet Proxy CIDRs
                UiControls.EtCard {
                    width: overviewRoot.colW
                    height: 124
                    elevated: true
                    customRadius: 24

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 15
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            EtIcon { name: "subnet"; size: 15; color: theme.subtext }
                            Text { Layout.fillWidth: true; text: "子网代理"; color: theme.subtext; font.pixelSize: theme.fontSizeSmall; font.weight: Font.Bold }
                            UiControls.EtBadge {
                                text: String(overviewRoot.proxyCidrsList.length)
                                tone: overviewRoot.proxyCidrsList.length > 0 ? "accent" : "neutral"
                                compact: true
                            }
                        }

                        Text {
                            visible: overviewRoot.proxyCidrsList.length === 0
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            verticalAlignment: Text.AlignVCenter
                            text: "未配置子网导出"
                            color: theme.faint
                            font.pixelSize: theme.fontSizeCaption
                        }

                        Flow {
                            visible: overviewRoot.proxyCidrsList.length > 0
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 4
                            clip: true

                            Repeater {
                                model: overviewRoot.proxyCidrsList
                                delegate: UiControls.EtBadge {
                                    required property var modelData
                                    text: String(modelData)
                                    tone: "accent"
                                    compact: true
                                    maxLabelWidth: 140
                                }
                            }
                        }
                    }
                }

                // Card 3: Listeners
                UiControls.EtCard {
                    width: overviewRoot.colW
                    height: 124
                    elevated: true
                    customRadius: 24

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 15
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            EtIcon { name: "port"; size: 15; color: theme.subtext }
                            Text { Layout.fillWidth: true; text: "监听端口"; color: theme.subtext; font.pixelSize: theme.fontSizeSmall; font.weight: Font.Bold }
                            UiControls.EtBadge {
                                text: String(overviewRoot.listenersList.length)
                                compact: true
                            }
                        }

                        Text {
                            visible: overviewRoot.listenersList.length === 0
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            verticalAlignment: Text.AlignVCenter
                            text: "无活跃监听"
                            color: theme.faint
                            font.pixelSize: theme.fontSizeCaption
                        }

                        Flow {
                            visible: overviewRoot.listenersList.length > 0
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 4
                            clip: true

                            Repeater {
                                model: overviewRoot.listenersList
                                delegate: UiControls.EtBadge {
                                    required property var modelData
                                    text: String(modelData)
                                    compact: true
                                    maxLabelWidth: 150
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

                // Card 4: VPN Portal & Quick Restart
                UiControls.EtCard {
                    width: overviewRoot.colW
                    height: 124
                    elevated: true
                    customRadius: 24

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 15
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            EtIcon { name: "vpn"; size: 15; color: theme.subtext }
                            Text { Layout.fillWidth: true; text: "VPN Portal"; color: theme.subtext; font.pixelSize: theme.fontSizeSmall; font.weight: Font.Bold }
                        }

                        Item { Layout.fillHeight: true }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            UiControls.EtButton {
                                Layout.fillWidth: true
                                compact: true
                                tonalStyle: true
                                text: "WireGuard"
                                enabled: overviewRoot.isRunning && controller.selectedInstanceId.length > 0
                                onClicked: mainWindow.openVpnPortal(controller.selectedInstanceId)
                            }

                            UiControls.EtButton {
                                compact: true
                                text: "重启"
                                enabled: overviewRoot.isRunning && !controller.busy && controller.ffiLoaded
                                onClicked: controller.restartNetwork(controller.selectedInstanceId)
                            }
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // Row 3 (Expanded, 3 : 2): Mini Peers Table + Recent Events
            // -----------------------------------------------------------------
            Row {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 196
                spacing: overviewRoot.gap

                // Left (60%): Mini Peer Table
                UiControls.EtCard {
                    width: overviewRoot.r3LeftW
                    height: parent.height
                    elevated: true
                    customRadius: 24

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 14
                        anchors.topMargin: 14
                        anchors.bottomMargin: 14
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            EtIcon { name: "peers"; size: 16; color: theme.subtext }
                            Text { text: "对等节点"; color: theme.text; font.pixelSize: theme.fontSizeSection; font.weight: Font.Bold }
                            UiControls.EtBadge { text: String(controller.peerModel.totalCount); compact: true }
                            Item { Layout.fillWidth: true }
                            UiControls.EtIconButton {
                                iconName: "chevron_right"
                                iconSize: 15
                                compact: true
                                iconColor: theme.subtext
                                tooltipText: "全部节点"
                                onClicked: controller.openPage(1)
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 8
                            Layout.rightMargin: 8
                            spacing: 8
                            Text { Layout.preferredWidth: 112; text: "虚拟 IP"; color: theme.faint; font.pixelSize: theme.fontSizeCaption }
                            Text { Layout.fillWidth: true; text: "主机名"; color: theme.faint; font.pixelSize: theme.fontSizeCaption }
                            Text { Layout.preferredWidth: 52; text: "连接"; color: theme.faint; font.pixelSize: theme.fontSizeCaption }
                            Text { Layout.preferredWidth: 64; horizontalAlignment: Text.AlignRight; text: "延迟"; color: theme.faint; font.pixelSize: theme.fontSizeCaption }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Text {
                                visible: controller.peerModel.count === 0
                                anchors.centerIn: parent
                                text: overviewRoot.isRunning ? "等待对等节点连接…" : "实例未运行"
                                color: theme.faint
                                font.pixelSize: theme.fontSizeSmall
                            }

                            ListView {
                                anchors.fill: parent
                                clip: true
                                reuseItems: true
                                model: controller.peerModel
                                spacing: 2

                                delegate: Rectangle {
                                    required property int index
                                    required property string ipv4
                                    required property string hostname
                                    required property var peerId
                                    required property string routeType
                                    required property string latencyText
                                    required property double latencyMs
                                    required property bool isSelf
                                    required property bool isPublicServer

                                    width: ListView.view ? ListView.view.width : 0
                                    height: 32
                                    radius: theme.rounded ? 10 : 0
                                    color: index % 2 === 1 ? theme.cardSurface : "transparent"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        Text {
                                            Layout.preferredWidth: 112
                                            text: ipv4.length > 0 ? ipv4 : (isPublicServer ? "公共节点" : "-")
                                            color: isSelf ? theme.accent : theme.text
                                            font.pixelSize: theme.fontSizeCaption
                                            font.weight: isSelf ? Font.Bold : Font.Normal
                                            font.family: ipv4.length > 0 ? "Consolas" : Qt.application.font.family
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: hostname.length > 0 ? hostname : ("Peer #" + peerId)
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            Layout.preferredWidth: 52
                                            text: overviewRoot.routeShort(isSelf, routeType)
                                            color: overviewRoot.routeColor(isSelf, routeType)
                                            font.pixelSize: theme.fontSizeCaption
                                            font.weight: Font.Bold
                                        }
                                        Text {
                                            Layout.preferredWidth: 64
                                            horizontalAlignment: Text.AlignRight
                                            text: latencyText.length > 0 ? latencyText : "-"
                                            color: overviewRoot.latencyColor(latencyMs)
                                            font.pixelSize: theme.fontSizeCaption
                                            font.weight: latencyMs >= 0 ? Font.Bold : Font.Normal
                                            font.family: "Consolas"
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: controller.openPage(1)
                                    }
                                }
                            }
                        }
                    }
                }

                // Right (40%): Recent Events
                UiControls.EtCard {
                    width: overviewRoot.r3RightW
                    height: parent.height
                    elevated: true
                    customRadius: 24

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 14
                        anchors.topMargin: 14
                        anchors.bottomMargin: 14
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            EtIcon { name: "log"; size: 16; color: theme.subtext }
                            Text { text: "近期事件"; color: theme.text; font.pixelSize: theme.fontSizeSection; font.weight: Font.Bold }
                            UiControls.EtBadge { text: String(controller.eventModel.count); compact: true }
                            Item { Layout.fillWidth: true }
                            UiControls.EtIconButton {
                                iconName: "chevron_right"
                                iconSize: 15
                                compact: true
                                iconColor: theme.subtext
                                tooltipText: "全部事件"
                                onClicked: controller.openPage(3, "events")
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Text {
                                visible: controller.eventModel.count === 0
                                anchors.centerIn: parent
                                text: "暂无运行事件"
                                color: theme.faint
                                font.pixelSize: theme.fontSizeSmall
                            }

                            ListView {
                                anchors.fill: parent
                                clip: true
                                reuseItems: true
                                model: controller.eventModel
                                spacing: 6

                                delegate: Rectangle {
                                    required property string severity
                                    required property string title
                                    required property string eventType
                                    required property string timeText

                                    width: ListView.view ? ListView.view.width : 0
                                    height: 36
                                    radius: theme.rounded ? 12 : 0
                                    color: evMouse.containsMouse ? theme.insetSurface : theme.cardSurface
                                    Behavior on color { ColorAnimation { duration: 90 } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 8

                                        Rectangle {
                                            Layout.preferredWidth: 7
                                            Layout.preferredHeight: 7
                                            radius: 3.5
                                            color: overviewRoot.severityDot(severity)
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: title.length > 0 ? title : eventType
                                            color: theme.text
                                            font.pixelSize: theme.fontSizeCaption
                                            font.weight: Font.Bold
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            text: timeText.length > 0 ? timeText : ""
                                            color: theme.faint
                                            font.pixelSize: theme.fontSizeCaption
                                            font.family: "Consolas"
                                        }
                                    }

                                    MouseArea {
                                        id: evMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: controller.openPage(3, "events")
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // Instance Switcher & Batch Actions Dropdown Popup
    // =========================================================================
    Popup {
        id: instancePopup
        x: 22
        y: 52
        width: 272
        padding: 6
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: UiControls.EtCard {
            elevated: true
            customRadius: 16
            color: theme.surface
        }

        contentItem: ColumnLayout {
            spacing: 4

            ListView {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(220, Math.max(40, controller.networkModel.count * 40))
                clip: true
                model: controller.networkModel
                spacing: 2

                delegate: Rectangle {
                    width: ListView.view ? ListView.view.width : 256
                    height: 38
                    radius: theme.rounded ? 10 : 0
                    color: instItemMouse.containsMouse ? theme.hover : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 7
                            Layout.preferredHeight: 7
                            radius: 3.5
                            color: model.running ? theme.delayGood : (model.hasError ? theme.delayBad : theme.faint)
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                Layout.fillWidth: true
                                text: model.instanceName.length > 0 ? model.instanceName : (model.networkName || "未命名网络")
                                color: model.isSelected ? theme.accent : theme.text
                                font.pixelSize: theme.fontSizeSmall
                                font.weight: model.isSelected ? Font.Bold : Font.Normal
                                elide: Text.ElideRight
                            }
                            Text {
                                visible: model.virtualIp.length > 0
                                Layout.fillWidth: true
                                text: model.virtualIp
                                color: theme.faint
                                font.pixelSize: theme.fontSizeCaption
                                font.family: "Consolas"
                                elide: Text.ElideRight
                            }
                        }

                        EtIcon {
                            visible: Boolean(model.isSelected)
                            name: "check"
                            size: 15
                            color: theme.accent
                        }
                    }

                    MouseArea {
                        id: instItemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            controller.selectNetwork(model.instanceId)
                            instancePopup.close()
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: theme.hairline }

            RowLayout {
                Layout.fillWidth: true
                Layout.margins: 4
                spacing: 6

                UiControls.EtButton {
                    Layout.fillWidth: true
                    compact: true
                    tonalStyle: true
                    iconName: "plus"
                    text: "新建"
                    enabled: !controller.busy
                    onClicked: {
                        instancePopup.close()
                        controller.createNetwork()
                        controller.openPage(2)
                    }
                }

                UiControls.EtButton {
                    Layout.fillWidth: true
                    compact: true
                    text: "导入"
                    enabled: !controller.busy
                    onClicked: {
                        instancePopup.close()
                        controller.importTomlFile()
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                Layout.rightMargin: 4
                Layout.bottomMargin: 2
                spacing: 6

                UiControls.EtButton {
                    Layout.fillWidth: true
                    compact: true
                    subtleStyle: true
                    text: "全部启动"
                    enabled: !controller.busy && controller.ffiLoaded && controller.totalCount > 0
                    onClicked: {
                        instancePopup.close()
                        controller.startAllNetworks()
                    }
                }

                UiControls.EtButton {
                    Layout.fillWidth: true
                    compact: true
                    subtleStyle: true
                    text: "全部停止"
                    enabled: !controller.busy && controller.runningCount > 0
                    onClicked: {
                        instancePopup.close()
                        controller.stopAllNetworks()
                    }
                }
            }
        }
    }

    // =========================================================================
    // LiveStatus Smart Auto-Bypass Floating Card (308px)
    // =========================================================================
    Popup {
        id: liveStatusPopup
        x: Math.max(12, Math.floor(overviewRoot.width - width - 22))
        y: 54
        width: 308
        padding: 16
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: UiControls.EtCard {
            elevated: true
            customRadius: 20
            color: theme.surface
        }

        contentItem: ColumnLayout {
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 8
                    Layout.preferredHeight: 8
                    radius: 4
                    color: overviewRoot.liveStatusDotColor()
                }

                Text {
                    Layout.fillWidth: true
                    text: "智能避让 · " + overviewRoot.autoBypassLabel()
                    color: theme.text
                    font.pixelSize: theme.fontSizeSection
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }

                UiControls.EtIconButton {
                    iconName: "refresh"
                    iconSize: 15
                    compact: true
                    tonal: true
                    iconColor: theme.subtext
                    tooltipText: "立即探测"
                    enabled: !controller.busy && !controller.autoBypassProbing
                    onClicked: controller.triggerAutoBypassCheckNow(true)
                }
            }

            Text {
                Layout.fillWidth: true
                text: controller.autoBypassReason || "按物理网卡探测结果自动切换运行与待机"
                color: theme.subtext
                font.pixelSize: theme.fontSizeSmall
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                elide: Text.ElideRight
            }

            UiControls.EtSegmentedBar {
                Layout.fillWidth: true
                compact: true
                enabled: !controller.busy
                model: ["自动", "强制开启", "强制待机"]
                currentIndex: overviewRoot.autoBypassOverrideIndex()
                onActivated: (idx) => {
                    if (idx === 1) controller.setAutoBypassOverride("force_on")
                    else if (idx === 2) controller.setAutoBypassOverride("force_off")
                    else controller.setAutoBypassOverride("auto")
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                UiControls.EtButton {
                    compact: true
                    tonalStyle: true
                    text: "避让设置"
                    onClicked: {
                        liveStatusPopup.close()
                        controller.openPage(3, "bypass")
                    }
                }
            }
        }
    }
}
