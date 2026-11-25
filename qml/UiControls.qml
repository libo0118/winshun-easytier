import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    component EtButton: Button {
        id: etBtn
        property bool primaryStyle: false
        property bool dangerStyle: false
        property bool successStyle: false
        property bool subtleStyle: false
        property bool compact: false

        implicitHeight: compact ? 26 : 32
        leftPadding: compact ? 9 : 13
        rightPadding: compact ? 9 : 13
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        opacity: enabled ? 1.0 : 0.48

        contentItem: Text {
            text: etBtn.text
            color: etBtn.primaryStyle
                ? theme.accentText
                : (etBtn.successStyle
                    ? theme.successText
                    : (etBtn.dangerStyle ? theme.danger : theme.text))
            font.pixelSize: etBtn.compact ? theme.fontSizeCaption : theme.fontSizeSmall
            font.weight: (etBtn.primaryStyle || etBtn.successStyle) ? Font.DemiBold : Font.Normal
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        background: Rectangle {
            radius: theme.controlRadius
            color: etBtn.primaryStyle
                ? (etBtn.down ? theme.pressed : (etBtn.hovered ? theme.accent : theme.accentFill))
                : (etBtn.successStyle
                    ? (etBtn.down ? theme.pressed : (etBtn.hovered ? theme.withAlpha(theme.successBg, 0.85) : theme.successBg))
                    : (etBtn.dangerStyle
                        ? (etBtn.down
                            ? theme.withAlpha(theme.danger, 0.24)
                            : (etBtn.hovered ? theme.withAlpha(theme.danger, 0.14) : theme.control))
                        : (etBtn.subtleStyle
                            ? (etBtn.down ? theme.pressed : (etBtn.hovered ? theme.hover : "transparent"))
                            : (etBtn.down ? theme.pressed : (etBtn.hovered ? theme.controlHover : theme.control)))))
            border.width: (etBtn.primaryStyle || etBtn.subtleStyle) ? 0 : 1
            border.color: etBtn.successStyle
                ? theme.successBorder
                : (etBtn.dangerStyle
                    ? (etBtn.hovered ? theme.danger : theme.withAlpha(theme.danger, 0.45))
                    : theme.controlBorder)
            Behavior on color { ColorAnimation { duration: 90 } }
        }
    }

    component EtBadge: Rectangle {
        id: etPill
        property string labelText: ""
        property color bgColor: theme.badgeNeutralBg
        property color borderColor: theme.softBorder
        property color textColor: theme.badgeNeutralText
        property bool hasBorder: false
        property bool boldText: false
        property real pillRadius: theme.rounded ? 10 : 0
        property int horizontalPad: 8
        property int maxLabelWidth: 0
        property int badgeHeight: 22

        readonly property int measuredTextWidth: Math.ceil(pillLbl.implicitWidth) + 2
        readonly property int effectiveLabelWidth: maxLabelWidth > 0
            ? Math.min(measuredTextWidth, maxLabelWidth)
            : measuredTextWidth

        implicitWidth: effectiveLabelWidth + horizontalPad * 2
        implicitHeight: badgeHeight
        radius: pillRadius
        color: bgColor
        border.width: hasBorder ? 1 : 0
        border.color: borderColor

        Text {
            id: pillLbl
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: etPill.horizontalPad
            anchors.rightMargin: etPill.horizontalPad
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            text: etPill.labelText
            color: etPill.textColor
            font.pixelSize: theme.fontSizeCaption
            font.weight: etPill.boldText ? Font.DemiBold : Font.Normal
            elide: etPill.maxLabelWidth > 0 ? Text.ElideRight : Text.ElideNone
        }
    }

    component EtSwitch: Switch {
        id: etSw
        property bool boldLabel: false
        readonly property int trackWidth: 36
        readonly property int trackHeight: 20

        implicitWidth: leftPadding + rightPadding
            + (etSw.text.length > 0 ? Math.max(trackWidth, switchLbl.implicitWidth) : trackWidth)
        implicitHeight: Math.max(24, switchLbl.implicitHeight)
        leftPadding: 0
        rightPadding: 0
        spacing: etSw.text.length > 0 ? 8 : 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        opacity: enabled ? 1.0 : 0.50

        indicator: Rectangle {
            width: etSw.trackWidth
            height: etSw.trackHeight
            implicitWidth: etSw.trackWidth
            implicitHeight: etSw.trackHeight
            x: etSw.leftPadding
            y: (etSw.height - height) / 2
            radius: theme.rounded ? 10 : 2
            color: etSw.checked
                ? (etSw.hovered ? theme.accent : theme.accentFill)
                : (etSw.hovered ? theme.controlHover : theme.control)
            border.width: etSw.checked ? 0 : 1
            border.color: etSw.hovered ? theme.accent : theme.controlBorder
            Behavior on color { ColorAnimation { duration: 90 } }

            Rectangle {
                width: 14
                height: 14
                y: 3
                x: etSw.checked ? parent.width - width - 3 : 3
                radius: theme.rounded ? 7 : 1
                color: etSw.checked ? theme.accentText : theme.subtext
                Behavior on x { NumberAnimation { duration: 110 } }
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

    component EtCheckBox: CheckBox {
        id: etCb
        readonly property int boxSize: 16
        implicitWidth: leftPadding + rightPadding
            + (etCb.text.length > 0 ? Math.max(boxSize, etCbLbl.implicitWidth) : boxSize)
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
            radius: Math.min(theme.controlRadius, 4)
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
        implicitHeight: 32
        leftPadding: 10
        rightPadding: 10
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
            radius: theme.controlRadius
            border.width: 1
            border.color: etTf.activeFocus ? theme.inputFocused : theme.controlBorder
        }
    }

    component EtComboBox: ComboBox {
        id: etCombo
        property var optionLabels: []
        implicitHeight: 32
        implicitWidth: 160
        leftPadding: 10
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
            x: etCombo.width - width - 9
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
                ctx.lineWidth = 1.5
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
            radius: theme.controlRadius
            border.width: 1
            border.color: (etCombo.popup && etCombo.popup.visible) ? theme.inputFocused : theme.controlBorder
        }

        delegate: ItemDelegate {
            id: comboDel
            width: ListView.view ? ListView.view.width : etCombo.width
            implicitHeight: 30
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
                radius: Math.min(theme.controlRadius, 4)
                color: comboDel.highlighted
                    ? theme.accentFill
                    : (comboDel.hovered ? theme.menuHover : "transparent")
            }
        }

        popup: Popup {
            y: etCombo.height + 2
            width: etCombo.width
            implicitHeight: Math.min(comboListView.contentHeight + 8, 220)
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
                radius: theme.controlRadius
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
                ctx.lineWidth = 1.4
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
            radius: Math.min(theme.controlRadius, 6)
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
            implicitHeight: 32
            color: theme.cardSurface
            radius: theme.controlRadius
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
                    implicitHeight: 32
                    color: theme.cardSurface
                    radius: theme.controlRadius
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
                    text: "+ " + String(modelData)
                    onClicked: etListEd.addEntry(modelData)
                }
            }
        }
    }
}
