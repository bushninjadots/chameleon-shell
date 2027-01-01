pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "content"
import "../../services/widgets/WidgetVisuals.js" as WV
import "../../components/PlainWords.js" as Plain

// WidgetVisualPicker — the editor's compact Visual picker for one widget. Browsing sets an in-memory draft on the
// frame's WidgetVisualContext, so the real widget previews it on the real wallpaper with its live data and fill (no
// second face, no extra data subscription). Apply commits once; Escape, focus loss, closing, the frame going away or
// a profile switch discard the draft. "This display" applies the visual to every widget on the output.
FocusScope {
    id: picker
    required property var host            // WidgetFrame
    required property QtObject visualCtx   // the frame's WidgetVisualContext
    property bool open: false
    readonly property string saved: WV.normalize("visual", host.widgetData.visual)
    property string draftVisual: saved
    readonly property int cols: 6
    readonly property int tile: 40

    visible: open
    width: grid.width + 12
    height: col.implicitHeight + 12
    Accessible.role: Accessible.Dialog
    Accessible.name: qsTr("Widget visual picker")

    function show() {
        visualCtx.draft = null
        draftVisual = saved
        open = true
        forceActiveFocus()
    }
    function preview(v) {
        draftVisual = v
        const draft = Object.assign({}, visualCtx.draft || {})
        if (v === saved) delete draft.visual
        else draft.visual = v
        visualCtx.draft = Object.keys(draft).length ? draft : null
    }
    function cycle(field) {
        const choices = WV.ALLOWED[field]
        const draft = Object.assign({}, visualCtx.draft || {})
        const current = WV.normalize(field, visualCtx.effective[field])
        const next = choices[(choices.indexOf(current) + 1) % choices.length]
        if (next === WV.normalize(field, host.widgetData[field])) delete draft[field]
        else draft[field] = next
        visualCtx.draft = Object.keys(draft).length ? draft : null
    }
    function discard() { visualCtx.draft = null; open = false }
    function apply(all) {
        const v = draftVisual
        const patch = visualCtx.draft
        discard()
        if (all) WidgetLayoutService.applyVisualToOutput(host.outputName, "visual", v)
        else if (patch) WidgetLayoutService.update(host.outputName, host.widgetData.id, patch, host.bounds)
    }
    function step(d) {
        const n = WV.VISUALS.length, i = WV.VISUALS.indexOf(draftVisual)
        preview(WV.VISUALS[(Math.max(0, i) + d + n) % n])
    }

    // FocusScope keeps activeFocus while a tile or action has focus.
    onActiveFocusChanged: if (!activeFocus && open) Qt.callLater(() => {
        if (picker && picker.open && !picker.activeFocus) picker.discard()
    })
    onVisibleChanged: if (!visible && open) discard()
    Component.onDestruction: if (visualCtx) visualCtx.draft = null
    Connections {
        target: ContextProfile
        function onCurrentChanged() { if (picker.open) picker.discard() }
    }
    Connections {
        target: WidgetLayoutService
        function onEditModeChanged() { if (!WidgetLayoutService.editMode && picker.open) picker.discard() }
    }

    Keys.onEscapePressed: e => { discard(); e.accepted = true }
    Keys.onReturnPressed: apply(false)
    Keys.onEnterPressed: apply(false)
    Keys.onLeftPressed: step(-1)
    Keys.onRightPressed: step(1)
    Keys.onUpPressed: step(-cols)
    Keys.onDownPressed: step(cols)

    Rectangle {   // editor chrome (edit mode only), not part of the widget
        anchors.fill: parent
        radius: Theme.corner(6)
        color: Theme.surface
        border.width: 1; border.color: Theme.outline
    }
    Column {
        id: col
        x: 6; y: 6
        spacing: 6
        Grid {
            id: grid
            columns: picker.cols
            spacing: 3
            Repeater {
                model: picker.open ? WV.VISUALS : []
                delegate: Item {
                    id: cell
                    required property string modelData
                    readonly property bool chosen: picker.draftVisual === modelData
                    width: picker.tile; height: picker.tile
                    activeFocusOnTab: true
                    onActiveFocusChanged: if (activeFocus) picker.preview(modelData)
                    Keys.onSpacePressed: picker.preview(modelData)
                    Accessible.onPressAction: picker.preview(modelData)
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData
                    Accessible.checked: chosen
                    // a frozen sample: static form only, no motion or effects
                    QtObject {
                        id: sampleCtx
                        readonly property string visual: cell.modelData
                        readonly property bool masks: picker.visualCtx.masks
                        readonly property bool contour: false
                        readonly property color contourColor: Theme.base
                        readonly property real typeScale: picker.visualCtx.typeScale
                        readonly property bool compact: picker.visualCtx.compact
                        readonly property bool motionOn: false
                        readonly property bool effects: false
                    }
                    Rectangle {
                        anchors.fill: parent; radius: Theme.corner(4)
                        color: "transparent"
                        border.width: cell.chosen ? 2 : 1
                        border.color: cell.activeFocus ? Theme.text : cell.chosen ? Theme.signal : Theme.outline
                    }
                    WidgetGlyph {
                        anchors.centerIn: parent
                        visualCtx: sampleCtx
                        text: "12"
                        color: Theme.text
                        pixelSize: Math.round(Theme.sizeXl * sampleCtx.typeScale)
                    }
                    Rectangle {   // the saved visual
                        visible: picker.saved === cell.modelData
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 3 }
                        width: 8; height: 2; radius: 1
                        color: Theme.textSecondary
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: picker.preview(cell.modelData)
                        onClicked: picker.preview(cell.modelData)
                        onDoubleClicked: picker.apply(false)
                    }
                }
            }
        }
        Text {
            width: grid.width
            text: Plain.say(picker.draftVisual.toUpperCase()) + (picker.visualCtx.compact ? qsTr("  ·  Compact at this size") : "")
                + (picker.visualCtx.fallback ? "  ·  " + picker.visualCtx.fallback : "")
            color: Theme.textSecondary
            elide: Text.ElideRight
            font { family: Theme.fontMono; pixelSize: Theme.sizeRead }
        }
        Row {
            spacing: 3
            Repeater {
                model: picker.open ? ["typeScale", "motion", "detail"] : []
                delegate: Rectangle {
                    id: option
                    required property string modelData
                    readonly property string title: modelData === "typeScale" ? qsTr("Type") : Plain.say(modelData.toUpperCase())
                    readonly property string value: WV.normalize(modelData, picker.visualCtx.effective[modelData])
                    width: (grid.width - 6) / 3; height: 30; radius: Theme.corner(4)
                    color: "transparent"
                    border.color: cycleButton.containsMouse ? Theme.signal : Theme.outline
                    Text {
                        anchors.centerIn: parent
                        text: option.title + "\n" + Plain.say(option.value.toUpperCase())
                        horizontalAlignment: Text.AlignHCenter
                        font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead
                        color: Theme.text
                    }
                    WidgetAction {
                        id: cycleButton
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        Accessible.name: option.title + " " + option.value
                        onInvoked: picker.cycle(option.modelData)
                    }
                }
            }
        }
        Row {
            spacing: 4
            Repeater {
                model: [
                    { k: "apply", t: qsTr("Apply") }, { k: "all", t: qsTr("Visual to all") },
                    { k: "reset", t: qsTr("Reset") }, { k: "cancel", t: qsTr("ESC") }
                ]
                delegate: Rectangle {
                    id: btn
                    required property var modelData
                    width: bl.implicitWidth + 12; height: 18; radius: Theme.corner(4)
                    color: "transparent"
                    border.width: 1
                    border.color: btnMa.activeFocus || btnMa.containsMouse ? Theme.signal : Theme.outline
                    Text {
                        id: bl; anchors.centerIn: parent; text: btn.modelData.t
                        color: btn.modelData.k === "apply" ? Theme.text : Theme.textSecondary
                        font { family: Theme.fontMono; pixelSize: Theme.sizeRead; weight: Font.Bold }
                    }
                    MouseArea {
                        id: btnMa
                        anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.Button
                        Accessible.name: btn.modelData.k === "all" ? qsTr("Apply visual to this display") : btn.modelData.t
                        activeFocusOnTab: true
                        Keys.onReturnPressed: activate()
                        Keys.onEnterPressed: activate()
                        Keys.onSpacePressed: activate()
                        Accessible.onPressAction: activate()
                        onClicked: activate()
                        function activate() {
                            const k = btn.modelData.k
                            if (k === "apply") picker.apply(false)
                            else if (k === "all") picker.apply(true)
                            else if (k === "reset") { picker.visualCtx.draft = null; picker.preview("original"); picker.apply(false) }
                            else picker.discard()
                        }
                    }
                }
            }
        }
    }
}
