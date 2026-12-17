import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    component EtCard: Rectangle {
        id: etCard
        property bool highlighted: false
        property bool tonal: false
        property bool interactive: false
        property bool hovered: false
        property real customRadius: -1

        radius: customRadius >= 0
            ? (theme.rounded ? customRadius : 0)
            : (theme.rounded ? Math.max(theme.cardRadius, 14) : 0)
        color: highlighted
            ? theme.activeCardBg
            : (tonal
                ? theme.tonalContainer
                : (interactive && hovered ? theme.hover : theme.surface))
        border.width: highlighted ? 1.5 : 1
        border.color: highlighted
            ? theme.activeCardBorder
            : (interactive && hovered ? theme.accent : theme.softBorder)

        Behavior on color { ColorAnimation { duration: 110 } }
        Behavior on border.color { ColorAnimation { duration: 110 } }
    }

    component EtButton: Button {
        id: etBtn
        property bool primaryStyle: false
        property bool tonalStyle: false
        property bool dangerStyle: false
        property bool successStyle: false
        property bool subtleStyle: false
        property bool compact: false
        property bool pill: false

        implicitHeight: compact ? 28 : 34
        leftPadding: compact ? 10 : 14
        rightPadding: compact ? 10 : 14
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        opacity: enabled ? 1.0 : 0.48

        contentItem: Text {
            text: etBtn.text
            color: etBtn.primaryStyle
                ? theme.accentText
                : (etBtn.tonalStyle
                    ? theme.accent
                    : (etBtn.successStyle
                        ? theme.successText
                        : (etBtn.dangerStyle ? theme.danger : theme.text)))
            font.pixelSize: etBtn.compact ? theme.fontSizeCaption : theme.fontSizeSmall
            font.weight: (etBtn.primaryStyle || etBtn.tonalStyle || etBtn.successStyle)
                ? Font.DemiBold : Font.Normal
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        background: Rectangle {
            radius: theme.rounded
                ? (etBtn.pill ? height / 2 : (etBtn.primaryStyle || etBtn.tonalStyle
                    ? Math.max(theme.controlRadius, 10)
                    : Math.max(theme.controlRadius, 8)))
                : 0
            color: etBtn.primaryStyle
                ? (etBtn.down ? theme.pressed : (etBtn.hovered ? theme.accent : theme.accentFill))
                : (etBtn.tonalStyle
                    ? (etBtn.down
                        ? theme.withAlpha(theme.accentFill, theme.dark ? 0.35 : 0.24)
                        : (etBtn.hovered
                            ? theme.withAlpha(theme.accentFill, theme.dark ? 0.26 : 0.18)
                            : theme.tonalContainer))
                    : (etBtn.successStyle
                        ? (etBtn.down ? theme.pressed : (etBtn.hovered ? theme.withAlpha(theme.successBg, 0.85) : theme.successBg))
                        : (etBtn.dangerStyle
                            ? (etBtn.down
                                ? theme.withAlpha(theme.danger, 0.24)
                                : (etBtn.hovered ? theme.withAlpha(theme.danger, 0.14) : theme.control))
                            : (etBtn.subtleStyle
                                ? (etBtn.down ? theme.pressed : (etBtn.hovered ? theme.hover : "transparent"))
                                : (etBtn.down ? theme.pressed : (etBtn.hovered ? theme.controlHover : theme.control))))))
            border.width: (etBtn.primaryStyle || etBtn.tonalStyle || etBtn.subtleStyle) ? 0 : 1
            border.color: etBtn.successStyle
                ? theme.successBorder
                : (etBtn.dangerStyle
                    ? (etBtn.hovered ? theme.danger : theme.withAlpha(theme.danger, 0.45))
                    : theme.controlBorder)
            Behavior on color { ColorAnimation { duration: 95 } }
        }
    }

    component EtBadge: Rectangle {
        id: etPill
        property string labelText: ""
        property color bgColor: theme.badgeNeutralBg
        property color borderColor: theme.softBorder
        property color textColor: theme.badgeNeutralText
        property color dotColor: "transparent"
        property bool hasBorder: false
        property bool boldText: false
        property real pillRadius: theme.rounded ? 11 : 0
        property int horizontalPad: 9
        property int maxLabelWidth: 0
        property int badgeHeight: 22

        readonly property bool hasDot: dotColor.a > 0.01
        readonly property int dotBlockWidth: hasDot ? 11 : 0
        readonly property int measuredTextWidth: Math.ceil(pillLbl.implicitWidth) + 2
        readonly property int effectiveLabelWidth: maxLabelWidth > 0
            ? Math.min(measuredTextWidth, maxLabelWidth)
            : measuredTextWidth

        implicitWidth: effectiveLabelWidth + dotBlockWidth + horizontalPad * 2
        implicitHeight: badgeHeight
        radius: pillRadius
        color: bgColor
        border.width: hasBorder ? 1 : 0
        border.color: borderColor

        Row {
            anchors.centerIn: parent
            spacing: 5

            Rectangle {
                visible: etPill.hasDot
                width: 6
                height: 6
                radius: 3
                color: etPill.dotColor
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                id: pillLbl
                width: etPill.maxLabelWidth > 0 ? etPill.effectiveLabelWidth : implicitWidth
                horizontalAlignment: Text.AlignHCenter
                text: etPill.labelText
                color: etPill.textColor
                font.pixelSize: theme.fontSizeCaption
                font.weight: etPill.boldText ? Font.DemiBold : Font.Normal
                elide: etPill.maxLabelWidth > 0 ? Text.ElideRight : Text.ElideNone
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    component EtSwitch: Switch {
        id: etSw
        property bool boldLabel: false
        readonly property int trackWidth: 42
        readonly property int trackHeight: 23

        implicitWidth: leftPadding + rightPadding
            + (etSw.text.length > 0 ? (trackWidth + spacing + switchLbl.implicitWidth) : trackWidth)
        implicitHeight: Math.max(trackHeight + 2, switchLbl.implicitHeight)
        leftPadding: 0
        rightPadding: 0
        spacing: etSw.text.length > 0 ? 8 : 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        opacity: enabled ? 1.0 : 0.48

        indicator: Rectangle {
            width: etSw.trackWidth
            height: etSw.trackHeight
            implicitWidth: etSw.trackWidth
            implicitHeight: etSw.trackHeight
            x: etSw.leftPadding
            y: (etSw.height - height) / 2
            radius: theme.rounded ? (height / 2) : 2
            color: etSw.checked
                ? (etSw.hovered ? theme.accent : theme.accentFill)
                : (etSw.hovered ? theme.controlHover : theme.control)
            border.width: etSw.checked ? 0 : 1.5
            border.color: etSw.hovered ? theme.accent : theme.controlBorder
            Behavior on color { ColorAnimation { duration: 120 } }

            Rectangle {
                readonly property int knobSize: etSw.checked ? 17 : 13
                width: knobSize
                height: knobSize
                y: (parent.height - height) / 2
                x: etSw.checked ? (parent.width - width - 3) : 5
                radius: theme.rounded ? (knobSize / 2) : 1
                color: etSw.checked ? theme.accentText : theme.subtext
                Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: 110 } }
                Behavior on height { NumberAnimation { duration: 110 } }
            }
        }

        contentItem: Text {
            id: switchLbl
            visible: etSw.text.length > 0
            text: etSw.text
            color: theme.text
            font.pixelSize: theme.fontSizeBody
            font.weight: etSw.boldLabel ? Font.DemiBold : Font.Normal
            leftPadding: etSw.text.length > 0 ? (etSw.trackWidth + etSw.spacing) : 0
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        background: Item {}
    }

    component EtSegmentedBar: Rectangle {
        id: segBar
        property var options: []
        property string currentValue: ""
        property bool compact: false
        signal activated(string value)

        implicitHeight: compact ? 32 : 36
        implicitWidth: Math.max(180, segRow.implicitWidth + 8)
        radius: theme.rounded ? (height / 2) : 0
        color: theme.cardSurface
        border.width: 1
        border.color: theme.softBorder
        opacity: enabled ? 1.0 : 0.55

        RowLayout {
            id: segRow
            anchors.fill: parent
            anchors.margins: 3
            spacing: 3

            Repeater {
                model: Array.isArray(segBar.options) ? segBar.options : []
                delegate: Rectangle {
                    id: segItem
                    required property var modelData
                    required property int index

                    readonly property string itemValue: (typeof modelData === "object" && modelData !== null && modelData.value !== undefined)
                        ? String(modelData.value)
                        : String(modelData)
                    readonly property string itemLabel: (typeof modelData === "object" && modelData !== null && modelData.label !== undefined)
                        ? String(modelData.label)
                        : String(modelData)
                    readonly property bool isActive: segBar.currentValue === itemValue

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    implicitWidth: Math.max(60, segText.implicitWidth + 20)
                    radius: theme.rounded ? (height / 2) : 0
                    color: isActive
                        ? theme.accentFill
                        : (segMouse.containsMouse ? theme.hover : "transparent")
                    Behavior on color { ColorAnimation { duration: 110 } }

                    Text {
                        id: segText
                        anchors.centerIn: parent
                        text: segItem.itemLabel
                        color: segItem.isActive ? theme.accentText : theme.subtext
                        font.pixelSize: segBar.compact ? theme.fontSizeCaption : theme.fontSizeSmall
                        font.weight: segItem.isActive ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        id: segMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        enabled: segBar.enabled
                        onClicked: {
                            if (segBar.currentValue !== segItem.itemValue) {
                                segBar.activated(segItem.itemValue)
                            }
                        }
                    }
                }
            }
        }
    }

    component EtScallopedFab: Item {
        id: scallopedFab
        property bool active: false
        property bool busy: false
        property color activeColor: theme.accentFill
        property color idleColor: theme.tonalContainer
        property color activeIconColor: theme.accentText
        property color idleIconColor: theme.accent
        property int lobes: 10
        signal clicked()

        implicitWidth: 64
        implicitHeight: 64
        opacity: enabled ? 1.0 : 0.50

        scale: fabMouse.pressed ? 0.92 : (fabMouse.containsMouse ? 1.05 : 1.0)
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        Canvas {
            id: fabCanvas
            anchors.fill: parent
            antialiasing: true

            readonly property color fillCol: scallopedFab.active
                ? (fabMouse.containsMouse ? theme.accent : scallopedFab.activeColor)
                : (fabMouse.containsMouse
                    ? theme.withAlpha(theme.accentFill, theme.dark ? 0.30 : 0.22)
                    : scallopedFab.idleColor)
            readonly property color iconCol: scallopedFab.active
                ? scallopedFab.activeIconColor
                : scallopedFab.idleIconColor
            readonly property bool isActive: scallopedFab.active
            readonly property bool isBusy: scallopedFab.busy

            onFillColChanged: requestPaint()
            onIconColChanged: requestPaint()
            onIsActiveChanged: requestPaint()
            onIsBusyChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()

            onPaint: {
                if (width <= 4 || height <= 4) return
                const ctx = getContext("2d")
                if (!ctx) return
                ctx.reset()

                const cx = width * 0.5
                const cy = height * 0.5
                const maxR = Math.min(width, height) * 0.48
                const baseR = maxR * 0.89
                const ampR = maxR * 0.085
                const nLobes = Math.max(8, scallopedFab.lobes)

                const samples = 144
                ctx.beginPath()
                for (let i = 0; i <= samples; ++i) {
                    const theta = (i / samples) * Math.PI * 2.0
                    const rad = baseR + ampR * Math.cos(nLobes * theta)
                    const px = cx + rad * Math.cos(theta)
                    const py = cy + rad * Math.sin(theta)
                    if (i === 0) ctx.moveTo(px, py)
                    else ctx.lineTo(px, py)
                }
                ctx.closePath()

                const fc = fillCol
                ctx.fillStyle = "rgba(" + Math.round(fc.r * 255) + "," + Math.round(fc.g * 255) + "," + Math.round(fc.b * 255) + "," + fc.a + ")"
                ctx.fill()

                const ic = iconCol
                const iconCss = "rgba(" + Math.round(ic.r * 255) + "," + Math.round(ic.g * 255) + "," + Math.round(ic.b * 255) + "," + ic.a + ")"
                ctx.fillStyle = iconCss
                ctx.strokeStyle = iconCss

                if (isBusy) {
                    const dotR = Math.max(2.2, maxR * 0.085)
                    const gap = maxR * 0.28
                    for (let d = -1; d <= 1; ++d) {
                        ctx.beginPath()
                        ctx.arc(cx + d * gap, cy, dotR, 0, Math.PI * 2)
                        ctx.fill()
                    }
                } else if (isActive) {
                    const barW = maxR * 0.17
                    const barH = maxR * 0.56
                    const offset = maxR * 0.17
                    ctx.lineWidth = barW
                    ctx.lineCap = "round"
                    ctx.beginPath()
                    ctx.moveTo(cx - offset, cy - barH * 0.42)
                    ctx.lineTo(cx - offset, cy + barH * 0.42)
                    ctx.moveTo(cx + offset, cy - barH * 0.42)
                    ctx.lineTo(cx + offset, cy + barH * 0.42)
                    ctx.stroke()
                } else {
                    const triR = maxR * 0.34
                    const shiftX = maxR * 0.05
                    ctx.beginPath()
                    ctx.moveTo(cx - triR * 0.72 + shiftX, cy - triR * 0.88)
                    ctx.lineTo(cx + triR * 0.95 + shiftX, cy)
                    ctx.lineTo(cx - triR * 0.72 + shiftX, cy + triR * 0.88)
                    ctx.closePath()
                    ctx.lineJoin = "round"
                    ctx.lineWidth = 2.0
                    ctx.stroke()
                    ctx.fill()
                }
            }
        }

        MouseArea {
            id: fabMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            enabled: scallopedFab.enabled && !scallopedFab.busy
            onClicked: scallopedFab.clicked()
        }
    }

    component EtCheckBox: CheckBox {
        id: etCb
        readonly property int boxSize: 16
        implicitWidth: leftPadding + rightPadding
            + (etCb.text.length > 0 ? (boxSize + spacing + etCbLbl.implicitWidth) : boxSize)
        implicitHeight: Math.max(24, etCbLbl.implicitHeight)
        leftPadding: 0
        rightPadding: 0
        spacing: etCb.text.length > 0 ? 7 : 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        opacity: enabled ? 1.0 : 0.50

        indicator: Rectangle {
            width: etCb.boxSize
            height: etCb.boxSize
            implicitWidth: etCb.boxSize
            implicitHeight: etCb.boxSize
            x: etCb.leftPadding
            y: (etCb.height - height) / 2
            radius: theme.rounded ? 4 : 0
            color: etCb.checked
                ? (etCb.hovered ? theme.accent : theme.accentFill)
                : (etCb.hovered ? theme.controlHover : theme.control)
            border.width: etCb.checked ? 0 : 1
            border.color: etCb.hovered ? theme.accent : theme.controlBorder
            Behavior on color { ColorAnimation { duration: 90 } }

            Canvas {
                visible: etCb.checked
                anchors.fill: parent
                property color checkColor: theme.accentText
                onCheckColorChanged: requestPaint()
                onVisibleChanged: if (visible) requestPaint()
                onWidthChanged: if (visible) requestPaint()
                onHeightChanged: if (visible) requestPaint()
                onPaint: {
                    if (width <= 0 || height <= 0) return
                    const ctx = getContext("2d")
                    if (!ctx) return
                    ctx.reset()
                    const c = checkColor
                    ctx.strokeStyle = "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + c.a + ")"
                    ctx.lineWidth = 1.8
                    ctx.lineCap = "round"
                    ctx.lineJoin = "round"
                    ctx.beginPath()
                    ctx.moveTo(4.0, 8.2)
                    ctx.lineTo(6.8, 11.0)
                    ctx.lineTo(12.2, 5.2)
                    ctx.stroke()
                }
            }
        }

        contentItem: Text {
            id: etCbLbl
            visible: etCb.text.length > 0
            text: etCb.text
            color: theme.text
            font.pixelSize: theme.fontSizeSmall
            leftPadding: etCb.text.length > 0 ? (etCb.boxSize + etCb.spacing) : 0
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        background: Item {}
    }

    component EtTextField: TextField {
        id: etTf
        property bool monoFont: false
        implicitHeight: 34
        leftPadding: 11
        rightPadding: 11
        color: theme.text
        placeholderTextColor: theme.faint
        selectedTextColor: theme.accentText
        selectionColor: theme.accentFill
        font.pixelSize: theme.fontSizeBody
        font.family: monoFont ? "Consolas" : Qt.application.font.family
        verticalAlignment: TextInput.AlignVCenter
        opacity: enabled ? 1.0 : 0.60
        background: Rectangle {
            color: etTf.readOnly ? theme.cardSurface : theme.control
            radius: theme.rounded ? Math.max(theme.controlRadius, 8) : 0
            border.width: etTf.activeFocus ? 1.5 : 1
            border.color: etTf.activeFocus ? theme.inputFocused : theme.controlBorder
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
        opacity: enabled ? 1.0 : 0.55

        function labelAt(idx) {
            if (idx < 0) return ""
            if (optionLabels && idx < optionLabels.length) {
                return String(optionLabels[idx])
            }
            if (model && idx < model.length) {
                return String(model[idx])
            }
            return ""
        }

        contentItem: Text {
            text: etCombo.currentIndex >= 0 ? etCombo.labelAt(etCombo.currentIndex) : etCombo.displayText
            color: theme.text
            font.pixelSize: theme.fontSizeSmall
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            leftPadding: 0
            rightPadding: 4
        }

        indicator: Canvas {
            x: etCombo.width - width - 10
            y: (etCombo.height - height) / 2
            width: 10
            height: 6
            property color arrowColor: etCombo.hovered ? theme.text : theme.subtext
            onArrowColorChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                if (width <= 0 || height <= 0) return
                const ctx = getContext("2d")
                if (!ctx) return
                ctx.reset()
                const c = arrowColor
                ctx.strokeStyle = "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + c.a + ")"
                ctx.lineWidth = 1.6
                ctx.lineCap = "round"
                ctx.lineJoin = "round"
                ctx.beginPath()
                ctx.moveTo(1.5, 1.2)
                ctx.lineTo(5.0, 4.8)
                ctx.lineTo(8.5, 1.2)
                ctx.stroke()
            }
        }

        background: Rectangle {
            color: etCombo.hovered ? theme.controlHover : theme.control
            radius: theme.rounded ? Math.max(theme.controlRadius, 8) : 0
            border.width: 1
            border.color: (etCombo.popup && etCombo.popup.visible) ? theme.inputFocused : theme.controlBorder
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
                font.weight: etCombo.currentIndex === index ? Font.DemiBold : Font.Normal
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
            background: Rectangle {
                radius: theme.rounded ? Math.min(theme.controlRadius, 6) : 0
                color: comboDel.highlighted
                    ? theme.accentFill
                    : (comboDel.hovered ? theme.menuHover : "transparent")
            }
        }

        popup: Popup {
            y: etCombo.height + 3
            width: etCombo.width
            implicitHeight: Math.min(comboListView.contentHeight + 8, 240)
            padding: 4
            contentItem: ListView {
                id: comboListView
                clip: true
                implicitHeight: contentHeight
                model: etCombo.popup.visible ? etCombo.delegateModel : null
                currentIndex: etCombo.highlightedIndex
                ScrollIndicator.vertical: ScrollIndicator {}
            }
            background: Rectangle {
                color: theme.menuBackground
                border.width: 1
                border.color: theme.softBorder
                radius: theme.rounded ? Math.max(theme.controlRadius, 10) : 0
            }
        }
    }

    component EtCloseButton: Button {
        id: etCloseBtn
        implicitWidth: 28
        implicitHeight: 28
        padding: 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        contentItem: Canvas {
            property color strokeColor: etCloseBtn.hovered ? "#FFFFFF" : theme.subtext
            onStrokeColorChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                if (width <= 0 || height <= 0) return
                const ctx = getContext("2d")
                if (!ctx) return
                ctx.reset()
                const c = strokeColor
                ctx.strokeStyle = "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + c.a + ")"
                ctx.lineWidth = 1.5
                ctx.lineCap = "round"
                const cx = width / 2
                const cy = height / 2
                const r = 4.2
                ctx.beginPath()
                ctx.moveTo(cx - r, cy - r)
                ctx.lineTo(cx + r, cy + r)
                ctx.moveTo(cx + r, cy - r)
                ctx.lineTo(cx - r, cy + r)
                ctx.stroke()
            }
        }
        background: Rectangle {
            color: etCloseBtn.hovered ? theme.danger : "transparent"
            radius: theme.rounded ? Math.min(theme.controlRadius, 8) : 0
        }
    }

    component EtStringListEditor: ColumnLayout {
        id: etListEd
        property var items: []
        property string placeholderText: ""
        property string addButtonText: "添加"
        property string emptyHint: "暂无条目"
        property var presets: []
        property bool monoItems: true
        signal listEdited(var updatedList)

        spacing: 6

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
            listEdited(next)
        }

        function removeAt(idx) {
            const next = []
            const src = Array.isArray(items) ? items : []
            for (let i = 0; i < src.length; ++i) {
                if (i !== idx) next.push(String(src[i]))
            }
            listEdited(next)
        }

        Rectangle {
            visible: !Array.isArray(etListEd.items) || etListEd.items.length === 0
            Layout.fillWidth: true
            implicitHeight: 34
            color: theme.cardSurface
            radius: theme.rounded ? 10 : 0
            border.width: 1
            border.color: theme.softBorder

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
                    implicitHeight: 34
                    color: theme.cardSurface
                    radius: theme.rounded ? 10 : 0
                    border.width: 1
                    border.color: theme.softBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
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

                        EtButton {
                            compact: true
                            dangerStyle: true
                            text: "删除"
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
                placeholderText: etListEd.placeholderText
                Keys.onReturnPressed: etListEd.addEntry(addField.text)
                Keys.onEnterPressed: etListEd.addEntry(addField.text)
            }

            EtButton {
                tonalStyle: true
                text: etListEd.addButtonText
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
                    pill: true
                    subtleStyle: true
                    text: "+ " + String(modelData)
                    onClicked: etListEd.addEntry(modelData)
                }
            }
        }
    }
}
