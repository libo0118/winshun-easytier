import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: peersRoot

    property bool searchOpen: false
    property int routeFilterIndex: 0 // 0=全部, 1=P2P, 2=中继
    property int selectedPeerIndex: 0
    property var filteredPeersCache: []

    readonly property bool usingCustomFilter: routeFilterIndex > 0
    readonly property var currentProfile: controller.selectedProfile || ({})
    readonly property string titleInstanceName: {
        if (currentProfile && currentProfile.instanceName && String(currentProfile.instanceName).length > 0) {
            return String(currentProfile.instanceName)
        }
        return "节点"
    }

    readonly property int displayedCount: usingCustomFilter
        ? filteredPeersCache.length
        : controller.peerModel.count

    readonly property var selectedPeer: {
        const _rt = controller.selectedRuntime
        if (displayedCount <= 0) return null
        const idx = Math.max(0, Math.min(selectedPeerIndex, displayedCount - 1))
        if (usingCustomFilter) return filteredPeersCache[idx] || null
        return controller.peerModel.get(idx) || null
    }

    function focusSearch() {
        searchOpen = true
        searchField.forceActiveFocus()
    }

    function closeSearch() {
        searchOpen = false
        searchField.text = ""
        controller.peerModel.setFilterText("")
    }

    function toggleSearch() {
        if (searchOpen) closeSearch()
        else focusSearch()
    }

    function handleEscape() {
        if (instancePopup.visible) { instancePopup.close(); return }
        if (searchOpen) { closeSearch() }
    }

    function routeKind(isSelf, routeType) {
        if (isSelf) return "self"
        const s = String(routeType || "").toLowerCase()
        if (s.indexOf("p2p") >= 0 || s.indexOf("直连") >= 0 || s.indexOf("direct") >= 0) return "p2p"
        if (s.indexOf("relay") >= 0 || s.indexOf("中继") >= 0 || s.indexOf("中转") >= 0) return "relay"
        return "other"
    }

    function routeShortLabel(isSelf, routeType) {
        if (isSelf) return "本机"
        const k = routeKind(isSelf, routeType)
        if (k === "p2p") return "P2P"
        if (k === "relay") return "中继"
        const s = String(routeType || "").trim()
        return s.length > 0 ? s : "-"
    }

    function routeTone(isSelf, routeType) {
        const k = routeKind(isSelf, routeType)
        if (k === "self") return "accent"
        if (k === "p2p") return "success"
        if (k === "relay") return "warning"
        return "neutral"
    }

    function routeColor(isSelf, routeType) {
        const k = routeKind(isSelf, routeType)
        if (k === "self") return theme.accent
        if (k === "p2p") return theme.delayGood
        if (k === "relay") return theme.delayWarn
        return theme.subtext
    }

    function latencyColor(ms) {
        if (ms < 0) return theme.faint
        if (ms <= 60) return theme.delayGood
        if (ms <= 150) return theme.delayWarn
        return theme.delayBad
    }

    function rebuildFilteredPeers() {
        if (!usingCustomFilter) {
            filteredPeersCache = []
            return
        }
        const n = controller.peerModel.count
        const out = []
        for (let i = 0; i < n; ++i) {
            const p = controller.peerModel.get(i)
            if (!p) continue
            const k = routeKind(Boolean(p.isSelf), p.routeType)
            if (routeFilterIndex === 1 && k !== "p2p") continue
            if (routeFilterIndex === 2 && k !== "relay") continue
            out.push(p)
        }
        filteredPeersCache = out
        if (selectedPeerIndex >= out.length) {
            selectedPeerIndex = 0
        }
    }

    onRouteFilterIndexChanged: rebuildFilteredPeers()

    Connections {
        target: controller
        function onRuntimeChanged() {
            if (peersRoot.usingCustomFilter) {
                peersRoot.rebuildFilteredPeers()
            }
        }
    }

    Connections {
        target: controller.peerModel
        function onCountChanged() {
            if (peersRoot.usingCustomFilter) {
                peersRoot.rebuildFilteredPeers()
            } else if (peersRoot.selectedPeerIndex >= controller.peerModel.count) {
                peersRoot.selectedPeerIndex = 0
            }
        }
    }

    Component.onDestruction: {
        controller.peerModel.setFilterText("")
    }

    readonly property int padH: 22
    readonly property int gap: 12
    readonly property int bodyW: Math.max(560, Math.floor(peersRoot.width - padH * 2))
    readonly property int leftW: Math.floor((bodyW - gap) * 0.62)
    readonly property int rightW: bodyW - gap - leftW

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // =====================================================================
        // 58px Clean Header Bar
        // =====================================================================
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 58

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: peersRoot.padH
                anchors.rightMargin: peersRoot.padH
                spacing: 10

                Rectangle {
                    id: instBtn
                    implicitWidth: instBtnRow.implicitWidth + 14
                    implicitHeight: 36
                    radius: theme.rounded ? 10 : 0
                    color: instBtnMouse.containsMouse || instancePopup.visible ? theme.hover : "transparent"

                    Row {
                        id: instBtnRow
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: peersRoot.titleInstanceName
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
                        id: instBtnMouse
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
                    text: peersRoot.displayedCount + " 台"
                    tone: peersRoot.displayedCount > 0 ? "accent" : "neutral"
                    compact: true
                }

                Item { Layout.fillWidth: true }

                UiControls.EtTextField {
                    id: searchField
                    visible: peersRoot.searchOpen
                    Layout.preferredWidth: 220
                    implicitHeight: 34
                    placeholderText: "筛选 IP / 主机名 / 协议…"
                    onTextChanged: {
                        controller.peerModel.setFilterText(text)
                        if (peersRoot.usingCustomFilter) peersRoot.rebuildFilteredPeers()
                    }
                    Keys.onEscapePressed: peersRoot.closeSearch()
                }

                UiControls.EtSegmentedBar {
                    compact: true
                    Layout.preferredWidth: 186
                    model: ["全部", "P2P", "中继"]
                    currentIndex: peersRoot.routeFilterIndex
                    onActivated: (idx) => { peersRoot.routeFilterIndex = idx }
                }

                UiControls.EtIconPillGroup {
                    UiControls.EtIconButton {
                        iconName: "search"
                        iconSize: 16
                        compact: true
                        iconColor: theme.text
                        active: peersRoot.searchOpen
                        tooltipText: "搜索节点 (Ctrl+F)"
                        onClicked: peersRoot.toggleSearch()
                    }

                    UiControls.EtIconButton {
                        iconName: "refresh"
                        iconSize: 16
                        compact: true
                        iconColor: theme.text
                        tooltipText: "刷新节点 (F5)"
                        enabled: !controller.busy
                        onClicked: controller.refreshNow()
                    }
                }
            }
        }

        // =====================================================================
        // 62% / 38% Split Workspace: Virtualized Peer List + Detail Card
        // =====================================================================
        Row {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: peersRoot.padH
            Layout.rightMargin: peersRoot.padH
            Layout.bottomMargin: 18
            spacing: peersRoot.gap

            // Left 62%: Virtualized Peer List
            UiControls.EtCard {
                width: peersRoot.leftW
                height: parent.height
                elevated: true
                customRadius: 24

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 10
                        Layout.rightMargin: 10
                        spacing: 8

                        Text { Layout.fillWidth: true; text: "节点 / 虚拟 IP"; color: theme.faint; font.pixelSize: theme.fontSizeCaption }
                        Text { Layout.preferredWidth: 56; text: "连接"; color: theme.faint; font.pixelSize: theme.fontSizeCaption }
                        Text { Layout.preferredWidth: 54; text: "协议"; color: theme.faint; font.pixelSize: theme.fontSizeCaption }
                        Text { Layout.preferredWidth: 68; horizontalAlignment: Text.AlignRight; text: "延迟"; color: theme.faint; font.pixelSize: theme.fontSizeCaption }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ColumnLayout {
                            visible: peersRoot.displayedCount === 0
                            anchors.centerIn: parent
                            width: Math.max(200, parent.width - 36)
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: peersRoot.usingCustomFilter || searchField.text.trim().length > 0
                                    ? "无匹配节点"
                                    : "暂无在线对等节点"
                                color: theme.text
                                font.pixelSize: theme.fontSizeSection
                                font.weight: Font.Bold
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: "启动组网实例后将自动显示本机及远端对等节点"
                                color: theme.faint
                                font.pixelSize: theme.fontSizeSmall
                                wrapMode: Text.WordWrap
                            }
                        }

                        ListView {
                            id: peerListView
                            visible: peersRoot.displayedCount > 0
                            anchors.fill: parent
                            clip: true
                            reuseItems: true
                            spacing: 4
                            model: peersRoot.usingCustomFilter ? peersRoot.filteredPeersCache : controller.peerModel
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 6 }

                            delegate: Rectangle {
                                id: peerRowCard
                                width: ListView.view ? Math.max(0, ListView.view.width - 6) : 320
                                height: 52
                                radius: theme.rounded ? 14 : 0

                                readonly property var _row: peersRoot.usingCustomFilter
                                    ? (typeof modelData !== "undefined" && modelData ? modelData : null)
                                    : (typeof model !== "undefined" && model ? model : null)
                                readonly property bool rSelf: _row ? Boolean(_row.isSelf) : false
                                readonly property bool rPublic: _row ? Boolean(_row.isPublicServer) : false
                                readonly property string rHost: _row && _row.hostname ? String(_row.hostname) : (_row && _row.peerId !== undefined ? ("Peer #" + _row.peerId) : "-")
                                readonly property string rIp: _row && _row.ipv4 ? String(_row.ipv4) : (rPublic ? "公共中继" : "-")
                                readonly property string rType: _row && _row.routeType ? String(_row.routeType) : ""
                                readonly property string rProto: _row && _row.tunnelProto ? String(_row.tunnelProto).toUpperCase() : "-"
                                readonly property int rLatMs: _row && _row.latencyMs !== undefined ? Number(_row.latencyMs) : -1
                                readonly property string rLatTxt: _row && _row.latencyText ? String(_row.latencyText) : "-"
                                readonly property bool isSel: peersRoot.selectedPeerIndex === index

                                color: isSel
                                    ? theme.accentSoft
                                    : (rowMouse.containsMouse ? theme.insetSurface : (index % 2 === 1 ? theme.cardSurface : "transparent"))
                                border.width: isSel ? 1.5 : 0
                                border.color: isSel ? theme.accent : "transparent"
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
                                        color: peersRoot.routeColor(peerRowCard.rSelf, peerRowCard.rType)
                                    }

                                    // 1. Hostname + IPv4
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            Layout.fillWidth: true
                                            text: peerRowCard.rHost
                                            color: theme.text
                                            font.pixelSize: theme.fontSizeBody
                                            font.weight: peerRowCard.isSel || peerRowCard.rSelf ? Font.Bold : Font.Normal
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: peerRowCard.rIp
                                            color: theme.subtext
                                            font.pixelSize: theme.fontSizeCaption
                                            font.family: "Consolas"
                                            elide: Text.ElideRight
                                        }
                                    }

                                    // 2. Route Type
                                    Text {
                                        Layout.preferredWidth: 56
                                        text: peersRoot.routeShortLabel(peerRowCard.rSelf, peerRowCard.rType)
                                        color: peersRoot.routeColor(peerRowCard.rSelf, peerRowCard.rType)
                                        font.pixelSize: theme.fontSizeCaption
                                        font.weight: Font.Bold
                                    }

                                    // 3. Tunnel Protocol
                                    Text {
                                        Layout.preferredWidth: 54
                                        text: peerRowCard.rProto
                                        color: theme.subtext
                                        font.pixelSize: theme.fontSizeCaption
                                        font.family: "Consolas"
                                        elide: Text.ElideRight
                                    }

                                    // 4. Latency
                                    Text {
                                        Layout.preferredWidth: 68
                                        horizontalAlignment: Text.AlignRight
                                        text: peerRowCard.rLatTxt
                                        color: peersRoot.latencyColor(peerRowCard.rLatMs)
                                        font.pixelSize: theme.fontSizeSmall
                                        font.weight: peerRowCard.rLatMs >= 0 ? Font.Bold : Font.Normal
                                        font.family: "Consolas"
                                    }
                                }

                                MouseArea {
                                    id: rowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: peersRoot.selectedPeerIndex = index
                                }
                            }
                        }
                    }
                }
            }

            // Right 38%: Persistent Selected Peer Detail Card
            UiControls.EtCard {
                width: peersRoot.rightW
                height: parent.height
                elevated: true
                customRadius: 24

                Item {
                    anchors.fill: parent
                    anchors.margins: 18

                    ColumnLayout {
                        visible: !peersRoot.selectedPeer
                        anchors.centerIn: parent
                        spacing: 8

                        EtIcon {
                            Layout.alignment: Qt.AlignHCenter
                            name: "laptop"
                            size: 28
                            color: theme.faint
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "选择左侧节点查看详情"
                            color: theme.faint
                            font.pixelSize: theme.fontSizeSmall
                        }
                    }

                    ScrollView {
                        visible: Boolean(peersRoot.selectedPeer)
                        anchors.fill: parent
                        contentWidth: availableWidth
                        clip: true
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 5 }

                        ColumnLayout {
                            width: parent.width
                            spacing: 14
                            readonly property var p: peersRoot.selectedPeer || ({})

                            // Header
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        Layout.fillWidth: true
                                        text: p.hostname ? String(p.hostname) : ("Peer #" + (p.peerId || ""))
                                        color: theme.text
                                        font.pixelSize: 18
                                        font.weight: Font.Bold
                                        elide: Text.ElideRight
                                    }

                                    UiControls.EtBadge {
                                        text: peersRoot.routeShortLabel(Boolean(p.isSelf), p.routeType)
                                        tone: peersRoot.routeTone(Boolean(p.isSelf), p.routeType)
                                        showDot: true
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: p.version ? String(p.version) : "-"
                                    color: theme.faint
                                    font.pixelSize: theme.fontSizeCaption
                                    font.family: "Consolas"
                                    elide: Text.ElideRight
                                }
                            }

                            // Virtual IP Block with Copy
                            UiControls.EtCard {
                                Layout.fillWidth: true
                                implicitHeight: 58
                                blockTone: true
                                customRadius: 16

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text { text: "虚拟 IPv4"; color: theme.faint; font.pixelSize: theme.fontSizeCaption }
                                        Text {
                                            Layout.fillWidth: true
                                            text: p.ipv4 ? String(p.ipv4) : (p.isPublicServer ? "公共中继服务器" : "-")
                                            color: theme.text
                                            font.pixelSize: 16
                                            font.weight: Font.Bold
                                            font.family: "Consolas"
                                            elide: Text.ElideRight
                                        }
                                    }

                                    UiControls.EtIconButton {
                                        visible: Boolean(p.ipv4 && String(p.ipv4).length > 0)
                                        iconName: "copy"
                                        iconSize: 15
                                        tonal: true
                                        iconColor: theme.accent
                                        tooltipText: "复制 IP"
                                        onClicked: controller.copyText(String(p.ipv4))
                                    }
                                }
                            }

                            // Key-Value Metric Grid
                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 10
                                rowSpacing: 10

                                Repeater {
                                    model: [
                                        { k: "NAT 类型", v: p.natType ? String(p.natType) : "-" },
                                        { k: "传输协议", v: p.tunnelProto ? String(p.tunnelProto).toUpperCase() : "-" },
                                        { k: "实时延迟", v: p.latencyText ? String(p.latencyText) : "-" },
                                        { k: "丢包率", v: p.lossRateText ? String(p.lossRateText) : "-" },
                                        { k: "累计上行", v: p.txText ? String(p.txText) : "0 B" },
                                        { k: "累计下行", v: p.rxText ? String(p.rxText) : "0 B" },
                                        { k: "Peer ID", v: p.peerId !== undefined ? String(p.peerId) : "-" },
                                        { k: "路由跳数", v: p.cost !== undefined ? String(p.cost) : "-" }
                                    ]
                                    delegate: UiControls.EtCard {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        implicitHeight: 52
                                        blockTone: true
                                        customRadius: 14

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 10
                                            anchors.topMargin: 8
                                            anchors.bottomMargin: 8
                                            spacing: 2

                                            Text {
                                                text: modelData.k
                                                color: theme.faint
                                                font.pixelSize: theme.fontSizeCaption
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.v
                                                color: theme.text
                                                font.pixelSize: theme.fontSizeSmall
                                                font.weight: Font.Bold
                                                font.family: "Consolas"
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }
                                }
                            }

                            // Subnet Routes exported by this peer
                            ColumnLayout {
                                visible: Array.isArray(p.proxyCidrs) && p.proxyCidrs.length > 0
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: "导出子网路由"
                                    color: theme.subtext
                                    font.pixelSize: theme.fontSizeSmall
                                    font.weight: Font.Bold
                                }

                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Repeater {
                                        model: Array.isArray(p.proxyCidrs) ? p.proxyCidrs : []
                                        delegate: UiControls.EtBadge {
                                            required property var modelData
                                            text: String(modelData)
                                            tone: "accent"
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
                    }
                }
            }
        }
    }

    // Instance Switcher Popup
    Popup {
        id: instancePopup
        x: 22
        y: 52
        width: 248
        padding: 6
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: UiControls.EtCard {
            elevated: true
            customRadius: 16
            color: theme.surface
        }

        contentItem: ListView {
            implicitHeight: Math.min(240, Math.max(40, controller.networkModel.count * 38))
            clip: true
            model: controller.networkModel
            spacing: 2

            delegate: Rectangle {
                width: ListView.view ? ListView.view.width : 232
                height: 36
                radius: theme.rounded ? 10 : 0
                color: pInstMouse.containsMouse ? theme.hover : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 7
                        Layout.preferredHeight: 7
                        radius: 3.5
                        color: model.running ? theme.delayGood : theme.faint
                    }

                    Text {
                        Layout.fillWidth: true
                        text: model.instanceName.length > 0 ? model.instanceName : (model.networkName || "未命名网络")
                        color: model.isSelected ? theme.accent : theme.text
                        font.pixelSize: theme.fontSizeSmall
                        font.weight: model.isSelected ? Font.Bold : Font.Normal
                        elide: Text.ElideRight
                    }

                    EtIcon {
                        visible: Boolean(model.isSelected)
                        name: "check"
                        size: 15
                        color: theme.accent
                    }
                }

                MouseArea {
                    id: pInstMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        controller.selectNetwork(model.instanceId)
                        peersRoot.selectedPeerIndex = 0
                        instancePopup.close()
                    }
                }
            }
        }
    }
}
