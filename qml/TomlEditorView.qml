import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: tomlRoot

    signal switchToConfigRequested()

    property bool rawModeEnabled: false
    property bool loadingToml: false
    property bool validOk: true
    property string validationText: ""
    property bool dirty: false

    function cloneMap(src) {
        const out = {}
        if (!src) return out
        const keys = Object.keys(src)
        for (let i = 0; i < keys.length; ++i) {
            out[keys[i]] = src[keys[i]]
        }
        return out
    }

    function syncFromProfile() {
        loadingToml = true
        const p = controller.selectedProfile || {}
        rawModeEnabled = Boolean(p.rawTomlMode)
        if (rawModeEnabled && p.rawToml && String(p.rawToml).trim().length > 0) {
            tomlArea.text = String(p.rawToml)
        } else {
            tomlArea.text = controller.generateTomlPreview(p)
        }
        dirty = false
        loadingToml = false
        runValidation()
    }

    function runValidation() {
        const txt = tomlArea.text
        if (txt.trim().length === 0) {
            validOk = false
            validationText = "TOML 内容为空"
            return false
        }
        const res = controller.validateToml(txt)
        validOk = Boolean(res && res.ok)
        validationText = validOk
            ? "TOML 语法与 EasyTier v2.7.1 校验通过"
            : ("校验失败：" + (res && res.error ? String(res.error) : "无效的 TOML 配置"))
        return validOk
    }

    function regenerateFromForm() {
        const p = cloneMap(controller.selectedProfile)
        p.rawTomlMode = false
        p.rawToml = ""
        loadingToml = true
        tomlArea.text = controller.generateTomlPreview(p)
        loadingToml = false
        dirty = true
        runValidation()
    }

    function applyToForm() {
        if (!runValidation()) return
        const res = controller.parseTomlToProfileMap(tomlArea.text)
        if (!res || !res.ok || !res.profile) {
            validOk = false
            validationText = "解析到表单失败：" + (res && res.error ? String(res.error) : "TOML 格式不兼容")
            return
        }
        const cur = controller.selectedProfile || {}
        const merged = cloneMap(res.profile)
        if (cur.instanceId) merged.instanceId = cur.instanceId
        merged.desiredEnabled = Boolean(cur.desiredEnabled)
        merged.rawToml = tomlArea.text
        if (controller.saveNetworkProfile(merged, false)) {
            dirty = false
            rawModeEnabled = Boolean(merged.rawTomlMode)
            validationText = merged.rawTomlMode
                ? "已解析并保留无法映射的高级 TOML 字段"
                : "已成功应用到表单配置"
            switchToConfigRequested()
        }
    }

    function saveToml(restartIfRunning) {
        if (!runValidation()) return
        const cur = controller.selectedProfile || {}
        let payload = null
        if (rawModeEnabled) {
            payload = cloneMap(cur)
            payload.rawTomlMode = true
            payload.rawToml = tomlArea.text
        } else {
            const parsed = controller.parseTomlToProfileMap(tomlArea.text)
            if (parsed && parsed.ok && parsed.profile) {
                payload = cloneMap(parsed.profile)
                if (cur.instanceId) payload.instanceId = cur.instanceId
                payload.desiredEnabled = Boolean(cur.desiredEnabled)
                payload.rawToml = tomlArea.text
            } else {
                payload = cloneMap(cur)
                payload.rawTomlMode = true
                payload.rawToml = tomlArea.text
            }
        }
        if (controller.saveNetworkProfile(payload, restartIfRunning)) {
            dirty = false
            rawModeEnabled = Boolean(payload.rawTomlMode)
            validationOk = true
            validationText = restartIfRunning ? "TOML 已保存并应用" : "TOML 已保存"
        }
    }

    function suggestedExportName() {
        const p = controller.selectedProfile || {}
        const name = (p.instanceName && String(p.instanceName).trim().length > 0)
            ? String(p.instanceName).trim()
            : "easytier"
        return name + ".toml"
    }

    Timer {
        id: liveValidateTimer
        interval: 420
        repeat: false
        onTriggered: tomlRoot.runValidation()
    }

    Component.onCompleted: syncFromProfile()

    onVisibleChanged: {
        if (visible && !dirty) {
            syncFromProfile()
        }
    }

    Connections {
        target: controller
        function onSelectionChanged() {
            tomlRoot.syncFromProfile()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // Top Control Bar Card
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: tomlToolCol.implicitHeight + 20
            color: theme.surface
            radius: theme.cardRadius
            border.width: 1
            border.color: theme.softBorder

            ColumnLayout {
                id: tomlToolCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    UiControls.EtSwitch {
                        id: rawModeSw
                        boldLabel: true
                        text: "以原始 TOML 模式运行"
                        checked: tomlRoot.rawModeEnabled
                        onToggled: {
                            const v = rawModeSw.checked
                            rawModeSw.checked = Qt.binding(function() { return tomlRoot.rawModeEnabled })
                            tomlRoot.rawModeEnabled = v
                            tomlRoot.dirty = true
                        }
                    }

                    Item { Layout.fillWidth: true }

                    UiControls.EtBadge {
                        visible: tomlRoot.dirty
                        labelText: "未保存"
                        bgColor: theme.warningBg
                        borderColor: theme.warningBorder
                        textColor: theme.warningText
                        hasBorder: true
                        boldText: true
                    }

                    UiControls.EtBadge {
                        labelText: tomlRoot.validOk ? "校验通过" : "校验失败"
                        bgColor: tomlRoot.validOk
                            ? theme.successBg
                            : theme.withAlpha(theme.danger, theme.dark ? 0.22 : 0.12)
                        borderColor: tomlRoot.validOk
                            ? theme.successBorder
                            : theme.withAlpha(theme.danger, 0.55)
                        textColor: tomlRoot.validOk ? theme.successText : theme.danger
                        hasBorder: true
                        boldText: true
                    }
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 6

                    UiControls.EtButton {
                        compact: true
                        text: "从表单重新生成"
                        enabled: !controller.busy
                        onClicked: tomlRoot.regenerateFromForm()
                    }
                    UiControls.EtButton {
                        compact: true
                        text: "应用到表单"
                        enabled: !controller.busy && tomlArea.text.trim().length > 0
                        onClicked: tomlRoot.applyToForm()
                    }
                    UiControls.EtButton {
                        compact: true
                        text: "实时校验"
                        enabled: !controller.busy
                        onClicked: tomlRoot.runValidation()
                    }
                    UiControls.EtButton {
                        compact: true
                        text: "导入文件"
                        enabled: !controller.busy
                        onClicked: controller.importTomlFile()
                    }
                    UiControls.EtButton {
                        compact: true
                        text: "导出文件"
                        enabled: !controller.busy && tomlArea.text.trim().length > 0
                        onClicked: controller.exportTomlFile(tomlArea.text, tomlRoot.suggestedExportName())
                    }
                    UiControls.EtButton {
                        compact: true
                        text: "复制"
                        enabled: tomlArea.text.length > 0
                        onClicked: controller.copyText(tomlArea.text)
                    }
                }
            }
        }

        // Monospace Multiline TOML Editor
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: theme.control
            radius: theme.cardRadius
            border.width: 1
            border.color: tomlArea.activeFocus ? theme.inputFocused : theme.controlBorder

            ScrollView {
                id: tomlScroll
                anchors.fill: parent
                anchors.margins: 2
                clip: true
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 6 }

                TextArea {
                    id: tomlArea
                    padding: 10
                    color: theme.text
                    placeholderText: "# 在此编辑或粘贴 EasyTier v2.7.1 TOML 配置..."
                    placeholderTextColor: theme.faint
                    selectedTextColor: theme.accentText
                    selectionColor: theme.accentFill
                    font.family: "Consolas"
                    font.pixelSize: theme.fontSizeSmall
                    wrapMode: TextEdit.Wrap
                    selectByMouse: true
                    tabStopDistance: 24
                    background: Item {}
                    onTextChanged: {
                        if (!tomlRoot.loadingToml) {
                            tomlRoot.dirty = true
                            liveValidateTimer.restart()
                        }
                    }
                }
            }
        }

        // Bottom Save Bar
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: tomlBottomRow.implicitHeight + 16
            color: theme.surface
            radius: theme.cardRadius
            border.width: 1
            border.color: theme.softBorder

            RowLayout {
                id: tomlBottomRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: tomlRoot.validationText
                    color: tomlRoot.validOk ? theme.successText : theme.danger
                    font.pixelSize: theme.fontSizeCaption
                    wrapMode: Text.WordWrap
                }

                UiControls.EtButton {
                    text: "保存 TOML"
                    enabled: !controller.busy && controller.selectedInstanceId.length > 0
                    onClicked: tomlRoot.saveToml(false)
                }

                UiControls.EtButton {
                    primaryStyle: true
                    text: "保存并应用"
                    enabled: !controller.busy && controller.selectedInstanceId.length > 0
                    onClicked: tomlRoot.saveToml(true)
                }
            }
        }
    }
}
