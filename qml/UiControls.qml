import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Shapes

Item {
    component EtCard: Rectangle {
        id: etCard
        property bool elevated: false
        property bool blockTone: false
        property bool tonal: false
        property bool selected: false
        property bool highlighted: false
        property bool interactive: false
        property bool hovered: false
        property real customRadius: -1

        readonly property bool isSelectedVisual: selected || highlighted

        radius: customRadius >= 0
            ? (theme.rounded ? customRadius : 0)
            : (theme.rounded ? 20 : 0)
        color: (blockTone || tonal)
            ? theme.cardSurface
            : (interactive && hovered ? theme.cardSurface : theme.surface)
        border.width: isSelectedVisual ? 1.5 : 0
        border.color: isSelectedVisual ? theme.accent : "transparent"

        Behavior on color { ColorAnimation { duration: 100 } }

        Rectangle {
            z: -1
            visible: etCard.elevated && !etCard.clip
            x: 0
            y: 1
            width: parent.width
            height: parent.height
            radius: parent.radius
            color: theme.cardShadow
        }
    }

    component EtButton: Button {
        id: etBtn
        property bool primaryStyle: false
        property bool tonalStyle: false
        property bool dangerStyle: false
        property bool successStyle: false
        property bool subtleStyle: false
        property bool compact: false
        property bool pill: true
        property string iconName: ""

        implicitHeight: compact ? 30 : 34
        leftPadding: compact ? 12 : 16
        rightPadding: compact ? 12 : 16
        hoverEnabled: true
        focusPolicy: Qt.NoFocus

        readonly property color rawTextColor: primaryStyle
            ? theme.accentText
            : (tonalStyle
                ? theme.accent
                : (successStyle
                    ? theme.delayGood
                    : (dangerStyle ? theme.delayBad : theme.text)))
        readonly property color effectiveTextColor: enabled
            ? rawTextColor
            : theme.withAlpha(rawTextColor, 0.42)

        contentItem: Row {
            spacing: etBtn.iconName.length > 0 && etBtn.text.length > 0 ? 6 : 0
            anchors.centerIn: parent

            EtIcon {
                visible: etBtn.iconName.length > 0
                name: etBtn.iconName
                size: etBtn.compact ? 14 : 16
                color: etBtn.effectiveTextColor
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                visible: etBtn.text.length > 0
                text: etBtn.text
                color: etBtn.effectiveTextColor
                font.pixelSize: etBtn.compact ? theme.fontSizeCaption : theme.fontSizeSmall
                font.weight: (etBtn.primaryStyle || etBtn.tonalStyle || etBtn.successStyle) ? Font.Bold : Font.Normal
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        background: Rectangle {
            radius: theme.rounded
                ? (etBtn.pill ? Math.floor(height / 2) : 12)
                : 0
            color: !etBtn.enabled
                ? (etBtn.subtleStyle ? "transparent" : theme.withAlpha(theme.insetSurface, 0.55))
                : (etBtn.primaryStyle
                    ? (etBtn.down ? theme.pressed : (etBtn.hovered ? theme.withAlpha(theme.accentFill, 0.90) : theme.accentFill))
                    : (etBtn.tonalStyle
                        ? (etBtn.down ? theme.withAlpha(theme.accent, 0.24) : (etBtn.hovered ? theme.withAlpha(theme.accent, 0.18) : theme.accentSoft))
                        : (etBtn.successStyle
                            ? (etBtn.down ? theme.withAlpha(theme.delayGood, 0.24) : (etBtn.hovered ? theme.withAlpha(theme.delayGood, 0.18) : theme.withAlpha(theme.delayGood, 0.12)))
                            : (etBtn.dangerStyle
                                ? (etBtn.down ? theme.withAlpha(theme.delayBad, 0.24) : (etBtn.hovered ? theme.withAlpha(theme.delayBad, 0.16) : theme.withAlpha(theme.delayBad, 0.10)))
                                : (etBtn.subtleStyle
                                    ? (etBtn.down ? theme.insetSurface : (etBtn.hovered ? theme.hover : "transparent"))
                                    : (etBtn.down ? theme.insetSurface : (etBtn.hovered ? theme.insetSurface : theme.cardSurface)))))))
            border.width: 0
            Behavior on color { ColorAnimation { duration: 90 } }
        }
    }

    component EtIconButton: Button {
        id: etIconBtn
        property string iconName: ""
        property int iconSize: 16
        property color iconColor: theme.text
        property string tooltipText: ""
        property string tooltip: ""
        property bool active: false
        property bool compact: false
        property bool tonal: false
        property bool dangerStyle: false
        property int buttonSize: compact ? 28 : 34

        readonly property string effectiveTooltip: tooltipText.length > 0 ? tooltipText : tooltip

        implicitWidth: buttonSize
        implicitHeight: buttonSize
        padding: 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus

        ToolTip.visible: hovered && effectiveTooltip.length > 0
        ToolTip.text: effectiveTooltip
        ToolTip.delay: 450

        readonly property color rawColor: dangerStyle
            ? theme.delayBad
            : (active ? theme.accent : iconColor)

        contentItem: Item {
            EtIcon {
                anchors.centerIn: parent
                name: etIconBtn.iconName
                size: etIconBtn.iconSize
                color: etIconBtn.enabled ? etIconBtn.rawColor : theme.withAlpha(etIconBtn.rawColor, 0.38)
            }
        }

        background: Rectangle {
            radius: theme.rounded ? Math.floor(height / 2) : 0
            color: !etIconBtn.enabled
                ? (etIconBtn.tonal ? theme.withAlpha(theme.cardSurface, 0.5) : "transparent")
                : (etIconBtn.dangerStyle
                    ? (etIconBtn.hovered ? theme.withAlpha(theme.delayBad, 0.16) : "transparent")
                    : (etIconBtn.active
                        ? theme.accentSoft
                        : (etIconBtn.tonal
                            ? (etIconBtn.down ? theme.insetSurface : (etIconBtn.hovered ? theme.insetSurface : theme.surface))
                            : (etIconBtn.down ? theme.insetSurface : (etIconBtn.hovered ? theme.hover : "transparent")))))
            border.width: 0
            Behavior on color { ColorAnimation { duration: 90 } }
        }
    }

    component EtIconPillGroup: Rectangle {
        id: pillGroup
        default property alias items: pillRow.data
        implicitWidth: pillRow.implicitWidth + 6
        implicitHeight: 34
        radius: theme.rounded ? 17 : 0
        color: theme.surface
        border.width: 0

        RowLayout {
            id: pillRow
            anchors.fill: parent
            anchors.leftMargin: 3
            anchors.rightMargin: 3
            spacing: 2
        }
    }

    component EtBadge: Rectangle {
        id: etPill
        property string tone: "neutral"
        property string text: ""
        property string labelText: ""
        property bool showDot: false
        property bool compact: false
        property bool boldText: false
        property int maxLabelWidth: 0
        property color customBg: "transparent"
        property color customText: "transparent"
        property color customDot: "transparent"

        readonly property string effectiveText: text.length > 0 ? text : labelText
        readonly property color resolvedBg: {
            if (customBg.a > 0.01) return customBg
            if (tone === "accent") return theme.accentSoft
            if (tone === "success") return theme.withAlpha(theme.delayGood, theme.dark ? 0.20 : 0.13)
            if (tone === "warning") return theme.withAlpha(theme.delayWarn, theme.dark ? 0.20 : 0.14)
            if (tone === "danger") return theme.withAlpha(theme.delayBad, theme.dark ? 0.20 : 0.13)
            if (tone === "info") return theme.accentSoft
            return theme.cardSurface
        }
        readonly property color resolvedText: {
            if (customText.a > 0.01) return customText
            if (tone === "accent" || tone === "info") return theme.accent
            if (tone === "success") return theme.delayGood
            if (tone === "warning") return theme.delayWarn
            if (tone === "danger") return theme.delayBad
            return theme.subtext
        }
        readonly property color resolvedDot: customDot.a > 0.01 ? customDot : resolvedText

        readonly property int hPad: compact ? 7 : 9
        readonly property int dotSpace: showDot ? 11 : 0
        readonly property int measuredW: Math.ceil(pillLbl.implicitWidth) + 2
        readonly property int effectiveLabelW: maxLabelWidth > 0 ? Math.min(measuredW, maxLabelWidth) : measuredW

        implicitWidth: effectiveLabelW + dotSpace + hPad * 2
        implicitHeight: compact ? 20 : 22
        radius: theme.rounded ? Math.floor(implicitHeight / 2) : 0
        color: resolvedBg
        border.width: 0

        Row {
            anchors.centerIn: parent
            spacing: 5

            Rectangle {
                visible: etPill.showDot
                width: 6
                height: 6
                radius: 3
                color: etPill.resolvedDot
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                id: pillLbl
                width: etPill.maxLabelWidth > 0 ? etPill.effectiveLabelW : implicitWidth
                horizontalAlignment: Text.AlignHCenter
                text: etPill.effectiveText
                color: etPill.resolvedText
                font.pixelSize: theme.fontSizeCaption
                font.weight: (etPill.boldText || etPill.tone !== "neutral") ? Font.Bold : Font.Normal
                elide: etPill.maxLabelWidth > 0 ? Text.ElideRight : Text.ElideNone
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    component EtSwitch: Switch {
        id: etSw
        property bool boldLabel: false
        readonly property int trackWidth: 44
        readonly property int trackHeight: 26

        implicitWidth: leftPadding + rightPadding
            + (etSw.text.length > 0 ? (trackWidth + spacing + switchLbl.implicitWidth) : trackWidth)
        implicitHeight: Math.max(trackHeight, switchLbl.implicitHeight)
        leftPadding: 0
        rightPadding: 0
        spacing: etSw.text.length > 0 ? 10 : 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus

        indicator: Rectangle {
            width: etSw.trackWidth
            height: etSw.trackHeight
            implicitWidth: etSw.trackWidth
            implicitHeight: etSw.trackHeight
            x: etSw.leftPadding
            y: Math.floor((etSw.height - height) / 2)
            radius: theme.rounded ? Math.floor(height / 2) : 2
            color: !etSw.enabled
                ? theme.withAlpha(etSw.checked ? theme.accentFill : theme.insetSurface, 0.45)
                : (etSw.checked ? theme.accentFill : theme.insetSurface)
            border.width: 0
            Behavior on color { ColorAnimation { duration: 120 } }

            Rectangle {
                width: 20
                height: 20
                y: 3
                x: etSw.checked ? (parent.width - width - 3) : 3
                radius: theme.rounded ? 10 : 1
                color: "#FFFFFF"
                Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            }
        }

        contentItem: Text {
            id: switchLbl
            visible: etSw.text.length > 0
            text: etSw.text
            color: etSw.enabled ? theme.text : theme.withAlpha(theme.text, 0.45)
            font.pixelSize: theme.fontSizeBody
            font.weight: etSw.boldLabel ? Font.Bold : Font.Normal
            leftPadding: etSw.text.length > 0 ? (etSw.trackWidth + etSw.spacing) : 0
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        background: Item {}
    }

    component EtCheckBox: CheckBox {
        id: etCb
        readonly property int boxSize: 18
        implicitWidth: leftPadding + rightPadding
            + (etCb.text.length > 0 ? (boxSize + spacing + etCbLbl.implicitWidth) : boxSize)
        implicitHeight: Math.max(24, etCbLbl.implicitHeight)
        leftPadding: 0
        rightPadding: 0
        spacing: etCb.text.length > 0 ? 8 : 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus

        indicator: Rectangle {
            width: etCb.boxSize
            height: etCb.boxSize
            implicitWidth: etCb.boxSize
            implicitHeight: etCb.boxSize
            x: etCb.leftPadding
            y: Math.floor((etCb.height - height) / 2)
            radius: theme.rounded ? 5 : 0
            color: etCb.checked
                ? (etCb.enabled ? theme.accentFill : theme.withAlpha(theme.accentFill, 0.45))
                : (etCb.hovered && etCb.enabled ? theme.insetSurface : theme.cardSurface)
            border.width: etCb.checked ? 0 : 1
            border.color: etCb.hovered ? theme.accent : theme.hairline
            Behavior on color { ColorAnimation { duration: 90 } }

            EtIcon {
                visible: etCb.checked
                anchors.centerIn: parent
                name: "check"
                size: 13
                strokeWidth: 2.2
                color: theme.accentText
            }
        }

        contentItem: Text {
            id: etCbLbl
            visible: etCb.text.length > 0
            text: etCb.text
            color: etCb.enabled ? theme.text : theme.withAlpha(theme.text, 0.45)
            font.pixelSize: theme.fontSizeSmall
            font.weight: Font.Normal
            leftPadding: etCb.text.length > 0 ? (etCb.boxSize + etCb.spacing) : 0
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        background: Item {}
    }

    component EtTextField: TextField {
        id: etTf
        property bool monoFont: false
        property bool monospace: false
        implicitHeight: 34
        leftPadding: 11
        rightPadding: 11
        color: enabled ? theme.text : theme.withAlpha(theme.text, 0.48)
        placeholderTextColor: theme.faint
        selectedTextColor: theme.accentText
        selectionColor: theme.accentFill
        font.pixelSize: theme.fontSizeSmall
        font.weight: Font.Normal
        font.family: (monoFont || monospace) ? "Consolas" : Qt.application.font.family
        verticalAlignment: TextInput.AlignVCenter
        background: Rectangle {
            color: etTf.readOnly ? theme.cardSurface : theme.surface
            radius: theme.rounded ? 10 : 0
            border.width: etTf.activeFocus ? 1.5 : 1
            border.color: etTf.activeFocus ? theme.accent : theme.hairline
        }
    }

    component EtTextArea: ScrollView {
        id: etTaWrap
        property alias text: etTa.text
        property alias placeholderText: etTa.placeholderText
        property alias readOnly: etTa.readOnly
        property bool monospace: false
        property bool monoFont: false
        property bool fieldActiveFocus: etTa.activeFocus

        implicitHeight: 110
        contentWidth: availableWidth
        clip: true
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 6 }

        background: Rectangle {
            color: etTa.readOnly ? theme.cardSurface : theme.surface
            radius: theme.rounded ? 12 : 0
            border.width: etTa.activeFocus ? 1.5 : 1
            border.color: etTa.activeFocus ? theme.accent : theme.hairline
        }

        TextArea {
            id: etTa
            color: theme.text
            placeholderTextColor: theme.faint
            selectedTextColor: theme.accentText
            selectionColor: theme.accentFill
            font.pixelSize: theme.fontSizeSmall
            font.weight: Font.Normal
            font.family: (etTaWrap.monospace || etTaWrap.monoFont) ? "Consolas" : Qt.application.font.family
            wrapMode: TextEdit.Wrap
            padding: 10
            background: Item {}
        }
    }

    component EtComboBox: ComboBox {
        id: etCombo
        property var optionLabels: []
        implicitHeight: 34
        implicitWidth: 160
        leftPadding: 11
        rightPadding: 28
        hoverEnabled: true
        focusPolicy: Qt.NoFocus

        function labelAt(idx) {
            if (idx < 0) return ""
            if (optionLabels && idx < optionLabels.length) return String(optionLabels[idx])
            if (model && idx < model.length) return String(model[idx])
            return ""
        }

        contentItem: Text {
            text: etCombo.currentIndex >= 0 ? etCombo.labelAt(etCombo.currentIndex) : etCombo.displayText
            color: etCombo.enabled ? theme.text : theme.withAlpha(theme.text, 0.45)
            font.pixelSize: theme.fontSizeSmall
            font.weight: Font.Normal
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            leftPadding: 0
            rightPadding: 4
        }

        indicator: EtIcon {
            x: etCombo.width - width - 9
            y: Math.floor((etCombo.height - height) / 2)
            name: "chevron_down"
            size: 14
            color: etCombo.hovered ? theme.text : theme.subtext
        }

        background: Rectangle {
            color: etCombo.hovered && etCombo.enabled ? theme.cardSurface : theme.surface
            radius: theme.rounded ? 10 : 0
            border.width: 1
            border.color: (etCombo.popup && etCombo.popup.visible) ? theme.accent : theme.hairline
        }

        delegate: ItemDelegate {
            id: comboDel
            width: ListView.view ? ListView.view.width : etCombo.width
            implicitHeight: 32
            highlighted: etCombo.highlightedIndex === index
            hoverEnabled: true
            contentItem: Text {
                text: etCombo.labelAt(index)
                color: comboDel.highlighted ? theme.accentText : theme.text
                font.pixelSize: theme.fontSizeSmall
                font.weight: etCombo.currentIndex === index ? Font.Bold : Font.Normal
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
            background: Rectangle {
                radius: theme.rounded ? 8 : 0
                color: comboDel.highlighted
                    ? theme.accentFill
                    : (comboDel.hovered ? theme.hover : "transparent")
            }
        }

        popup: Popup {
            y: etCombo.height + 3
            width: Math.max(120, etCombo.width)
            implicitHeight: Math.max(40, Math.min(comboListView.contentHeight + 8, 240))
            padding: 4
            contentItem: ListView {
                id: comboListView
                clip: true
                implicitHeight: contentHeight
                model: etCombo.popup.visible ? etCombo.delegateModel : null
                currentIndex: etCombo.highlightedIndex
                ScrollIndicator.vertical: ScrollIndicator {}
            }
            background: EtCard {
                elevated: true
                customRadius: 12
                color: theme.surface
            }
        }
    }

    component EtCloseButton: EtIconButton {
        iconName: "close"
        iconSize: 15
        buttonSize: 28
        dangerStyle: true
        tooltipText: "关闭"
    }

    component EtSegmentedBar: Rectangle {
        id: segBar
        property var model: []
        property var items: []
        property int currentIndex: 0
        property bool compact: false
        signal activated(int index)

        readonly property var effectiveItems: (Array.isArray(model) && model.length > 0)
            ? model
            : (Array.isArray(items) ? items : [])

        implicitHeight: compact ? 32 : 38
        implicitWidth: Math.max(160, segRow.implicitWidth + 8)
        radius: theme.rounded ? Math.floor(height / 2) : 0
        color: theme.cardSurface
        border.width: 0

        RowLayout {
            id: segRow
            anchors.fill: parent
            anchors.margins: 3
            spacing: 3

            Repeater {
                model: segBar.effectiveItems
                delegate: Rectangle {
                    id: segItem
                    required property var modelData
                    required property int index

                    readonly property string itemLabel: (typeof modelData === "object" && modelData !== null && modelData.label !== undefined)
                        ? String(modelData.label) : String(modelData)
                    readonly property bool isActive: segBar.currentIndex === index

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    implicitWidth: Math.max(48, segLbl.implicitWidth + 20)
                    radius: theme.rounded ? Math.floor(height / 2) : 0
                    color: isActive
                        ? (segBar.enabled ? theme.accentFill : theme.withAlpha(theme.accentFill, 0.5))
                        : (segMouse.containsMouse && segBar.enabled ? theme.hover : "transparent")
                    Behavior on color { ColorAnimation { duration: 100 } }

                    Text {
                        id: segLbl
                        anchors.centerIn: parent
                        text: segItem.itemLabel
                        color: segItem.isActive
                            ? theme.accentText
                            : (segBar.enabled ? theme.subtext : theme.withAlpha(theme.subtext, 0.45))
                        font.pixelSize: segBar.compact ? theme.fontSizeCaption : theme.fontSizeSmall
                        font.weight: segItem.isActive ? Font.Bold : Font.Normal
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        id: segMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: segBar.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        enabled: segBar.enabled
                        onClicked: {
                            if (segBar.currentIndex !== segItem.index) {
                                segBar.activated(segItem.index)
                            }
                        }
                    }
                }
            }
        }
    }

    component EtSparkline: Item {
        id: sparkRoot
        property var samples: []
        property color lineColor: theme.chartDownload
        property color fillColor: theme.chartDownload
        property real lineWidth: 2.0

        implicitHeight: 50
        clip: true

        function buildPaths(w, h, vals) {
            if (w <= 4 || h <= 4) return { stroke: "", fill: "" }
            const src = Array.isArray(vals) ? vals : []
            const pts = []
            let maxVal = 0
            for (let i = 0; i < src.length; ++i) {
                const v = Number(src[i])
                const safe = (isFinite(v) && v > 0) ? v : 0
                if (safe > maxVal) maxVal = safe
                pts.push(safe)
            }
            const padTop = 5
            const padBottom = 3
            const usableH = Math.max(4, h - padTop - padBottom)
            const baseY = h - padBottom

            const coords = []
            if (pts.length < 2) {
                const y0 = baseY - (maxVal > 0 ? usableH * 0.45 : 1.5)
                coords.push({ x: 0, y: y0 })
                coords.push({ x: w, y: y0 })
            } else {
                const scaleMax = maxVal > 0 ? maxVal * 1.12 : 1.0
                for (let i = 0; i < pts.length; ++i) {
                    const x = (i / (pts.length - 1)) * w
                    const ratio = maxVal > 0 ? (pts[i] / scaleMax) : 0.03
                    const y = baseY - ratio * usableH
                    coords.push({ x: x, y: y })
                }
            }

            let d = "M " + coords[0].x.toFixed(1) + " " + coords[0].y.toFixed(1)
            for (let i = 0; i < coords.length - 1; ++i) {
                const p0 = coords[i]
                const p1 = coords[i + 1]
                const mx = ((p0.x + p1.x) * 0.5).toFixed(1)
                const my = ((p0.y + p1.y) * 0.5).toFixed(1)
                if (i === 0) d += " L " + mx + " " + my
                else d += " Q " + p0.x.toFixed(1) + " " + p0.y.toFixed(1) + " " + mx + " " + my
            }
            const last = coords[coords.length - 1]
            d += " L " + last.x.toFixed(1) + " " + last.y.toFixed(1)
            const fillD = d + " L " + w.toFixed(1) + " " + h.toFixed(1) + " L 0 " + h.toFixed(1) + " Z"
            return { stroke: d, fill: fillD }
        }

        readonly property var computedPaths: buildPaths(width, height, samples)

        Shape {
            anchors.fill: parent
            preferredRendererType: controller.hardwareAccelerated ? Shape.CurveRenderer : Shape.GeometryRenderer

            ShapePath {
                strokeColor: "transparent"
                strokeWidth: 0
                fillGradient: LinearGradient {
                    x1: 0; y1: 0
                    x2: 0; y2: Math.max(1, sparkRoot.height)
                    GradientStop { position: 0.0; color: theme.withAlpha(sparkRoot.fillColor, theme.dark ? 0.30 : 0.22) }
                    GradientStop { position: 1.0; color: theme.withAlpha(sparkRoot.fillColor, 0.0) }
                }
                PathSvg { path: sparkRoot.computedPaths.fill }
            }

            ShapePath {
                strokeColor: sparkRoot.lineColor
                strokeWidth: sparkRoot.lineWidth
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: sparkRoot.computedPaths.stroke }
            }
        }
    }

    component EtScallopedFab: Item {
        id: scallopedFab
        property bool running: false
        property bool busy: false
        signal clicked()

        implicitWidth: 80
        implicitHeight: 80

        readonly property string cookie9Svg: "M 97.40 50.00 C 97.40 52.49 94.20 55.27 92.35 57.47 C 90.49 59.67 87.12 60.86 86.27 63.20 C 85.42 65.54 87.23 68.62 87.24 71.50 C 87.25 74.38 87.91 78.56 86.31 80.47 C 84.71 82.37 80.47 82.45 77.64 82.94 C 74.80 83.43 71.46 82.18 69.30 83.43 C 67.14 84.67 66.55 88.20 64.71 90.41 C 62.86 92.62 60.68 96.25 58.23 96.68 C 55.78 97.11 52.49 94.44 50.00 93.00 C 47.51 91.56 45.75 88.45 43.30 88.01 C 40.85 87.58 38.13 89.90 35.29 90.41 C 32.46 90.91 28.46 92.29 26.30 91.05 C 24.14 89.81 23.34 85.65 22.36 82.94 C 21.38 80.23 22.03 76.72 20.43 74.81 C 18.83 72.90 15.26 72.93 12.76 71.50 C 10.27 70.07 6.31 68.55 5.46 66.21 C 4.61 63.87 6.66 60.17 7.65 57.47 C 8.64 54.76 11.40 52.49 11.40 50.00 C 11.40 47.51 8.64 45.24 7.65 42.53 C 6.66 39.83 4.61 36.13 5.46 33.79 C 6.31 31.45 10.27 29.93 12.76 28.50 C 15.26 27.07 18.83 27.10 20.43 25.19 C 22.03 23.28 21.38 19.77 22.36 17.06 C 23.34 14.35 24.14 10.19 26.30 8.95 C 28.46 7.71 32.46 9.09 35.29 9.59 C 38.13 10.10 40.85 12.42 43.30 11.99 C 45.75 11.55 47.51 8.44 50.00 7.00 C 52.49 5.56 55.78 2.89 58.23 3.32 C 60.68 3.75 62.86 7.38 64.71 9.59 C 66.55 11.80 67.14 15.33 69.30 16.57 C 71.46 17.82 74.80 16.57 77.64 17.06 C 80.47 17.55 84.71 17.63 86.31 19.53 C 87.91 21.44 87.25 25.62 87.24 28.50 C 87.23 31.38 85.42 34.46 86.27 36.80 C 87.12 39.14 90.49 40.33 92.35 42.53 C 94.20 44.73 97.40 47.51 97.40 50.00 Z"

        readonly property color fillCol: !enabled
            ? theme.withAlpha(running ? theme.accentFill : theme.accentSoft, 0.5)
            : (running
                ? (fabMouse.containsMouse ? theme.withAlpha(theme.accentFill, 0.90) : theme.accentFill)
                : (fabMouse.containsMouse ? theme.withAlpha(theme.accent, 0.24) : theme.accentSoft))
        readonly property color iconCol: running ? theme.accentText : theme.accent

        Shape {
            width: 100
            height: 100
            preferredRendererType: controller.hardwareAccelerated ? Shape.CurveRenderer : Shape.GeometryRenderer
            transform: Scale {
                xScale: scallopedFab.width / 100.0
                yScale: scallopedFab.height / 100.0
            }

            ShapePath {
                strokeColor: "transparent"
                strokeWidth: 0
                fillColor: scallopedFab.fillCol
                Behavior on fillColor { ColorAnimation { duration: 120 } }
                PathSvg { path: scallopedFab.cookie9Svg }
            }
        }

        EtIcon {
            anchors.centerIn: parent
            name: scallopedFab.busy ? "more" : (scallopedFab.running ? "pause" : "play")
            filled: true
            size: Math.round(Math.min(scallopedFab.width, scallopedFab.height) * 0.34)
            color: scallopedFab.iconCol
        }

        MouseArea {
            id: fabMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: scallopedFab.enabled && !scallopedFab.busy ? Qt.PointingHandCursor : Qt.ArrowCursor
            enabled: scallopedFab.enabled && !scallopedFab.busy
            onClicked: scallopedFab.clicked()
        }
    }

    component EtStringListEditor: ColumnLayout {
        id: etListEd
        property string title: ""
        property var items: []
        property string placeholder: ""
        property string placeholderText: ""
        property string addLabel: "添加"
        property string addButtonText: ""
        property string emptyHint: "暂无条目"
        property var presets: []
        property bool monoItems: true
        signal listEdited(var updatedList)

        readonly property string effectivePlaceholder: placeholder.length > 0 ? placeholder : placeholderText
        readonly property string effectiveAddLabel: addButtonText.length > 0 ? addButtonText : addLabel

        spacing: 6

        function emitChange(next) {
            listEdited(next)
        }

        function addEntry(rawText) {
            const val = String(rawText || "").trim()
            if (val.length === 0) return
            const next = []
            const src = Array.isArray(items) ? items : []
            for (let i = 0; i < src.length; ++i) {
                const s = String(src[i])
                if (s === val) {
                    addField.text = ""
                    return
                }
                next.push(s)
            }
            next.push(val)
            addField.text = ""
            emitChange(next)
        }

        function removeAt(idx) {
            const next = []
            const src = Array.isArray(items) ? items : []
            for (let i = 0; i < src.length; ++i) {
                if (i !== idx) next.push(String(src[i]))
            }
            emitChange(next)
        }

        Text {
            visible: etListEd.title.length > 0
            text: etListEd.title
            color: theme.subtext
            font.pixelSize: theme.fontSizeSmall
            font.weight: Font.Bold
        }

        Rectangle {
            visible: !Array.isArray(etListEd.items) || etListEd.items.length === 0
            Layout.fillWidth: true
            implicitHeight: 34
            color: theme.cardSurface
            radius: theme.rounded ? 10 : 0
            border.width: 0

            Text {
                anchors.centerIn: parent
                text: etListEd.emptyHint
                color: theme.faint
                font.pixelSize: theme.fontSizeCaption
            }
        }

        ColumnLayout {
            visible: Array.isArray(etListEd.items) && etListEd.items.length > 0
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: Array.isArray(etListEd.items) ? etListEd.items : []
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    implicitHeight: 36
                    color: theme.cardSurface
                    radius: theme.rounded ? 10 : 0
                    border.width: 0

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 6
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            text: String(modelData)
                            color: theme.text
                            font.pixelSize: theme.fontSizeSmall
                            font.family: etListEd.monoItems ? "Consolas" : Qt.application.font.family
                            elide: Text.ElideMiddle
                        }

                        EtIconButton {
                            iconName: "trash"
                            iconSize: 14
                            compact: true
                            dangerStyle: true
                            tooltipText: "删除"
                            onClicked: etListEd.removeAt(index)
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            EtTextField {
                id: addField
                Layout.fillWidth: true
                monoFont: etListEd.monoItems
                placeholderText: etListEd.effectivePlaceholder
                Keys.onReturnPressed: etListEd.addEntry(addField.text)
                Keys.onEnterPressed: etListEd.addEntry(addField.text)
            }

            EtButton {
                tonalStyle: true
                text: etListEd.effectiveAddLabel
                enabled: addField.text.trim().length > 0
                onClicked: etListEd.addEntry(addField.text)
            }
        }

        Flow {
            visible: Array.isArray(etListEd.presets) && etListEd.presets.length > 0
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: Array.isArray(etListEd.presets) ? etListEd.presets : []
                delegate: EtButton {
                    required property var modelData
                    compact: true
                    subtleStyle: true
                    text: "+ " + String(modelData)
                    onClicked: etListEd.addEntry(modelData)
                }
            }
        }
    }
}
