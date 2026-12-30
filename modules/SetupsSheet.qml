pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.components
import qs.services
import qs.modules.inkfx
import qs.modules.bento
import "../components/KeyNav.js" as KeyNav

// Super+U. Workspace launches and profile changes are independent actions.
AdaptiveContainer {
    id: root
    required property var setups
    required property string status
    readonly property var pairs: ({ code: "coding", gaming: "gaming", study: "focus", chill: "music" })
    readonly property var summaries: ({
        coding: qsTr("Keep track changes out of the way"),
        gaming: qsTr("Quiet alerts and less motion"),
        focus: qsTr("Quiet alerts and workspace pop-ups"),
        music: qsTr("Keep the song in the notch"),
        battery: qsTr("Less motion, no lyrics in the notch"),
        presentation: qsTr("Hide every pop-up while you share your screen"),
        auto: qsTr("Follow your apps, the battery and the music"),
        off: qsTr("Return to your saved settings")
    })
    readonly property var modes: {
        const ordered = []
        for (const setup of setups) {
            const mode = pairs[setup.id]
            if (ContextProfile.choices.includes(mode) && !ordered.includes(mode)) ordered.push(mode)
        }
        return ordered.concat(ContextProfile.choices.filter(m => !ordered.includes(m)))
    }
    readonly property var entries: profiles ? modes.map(m => ({
        id: m, name: m === "off" ? qsTr("Off") : m.charAt(0).toUpperCase() + m.slice(1),
        desc: summaries[m] || ContextProfile.hints[m]
    })) : setups
    property int workspaceIndex: 0
    property string profileId: ContextProfile.selection
    property bool profiles: false
    readonly property int cursor: profiles ? modes.indexOf(profileId) : workspaceIndex
    signal launch(int index)
    signal choose(string mode)
    signal saveSessionRequested()
    signal removeRequested(string id)
    property string notice: ""        // what saving, restoring or removing said last
    property string armed: ""         // the saved session a second Del (or click) removes
    function askRemove() {
        const s = profiles ? null : setups[workspaceIndex]
        if (!s || !s.userSaved) return
        if (armed === s.id) { armed = ""; removeRequested(s.id) } else armed = s.id
    }
    signal dismiss()
    implicitWidth: 424
    implicitHeight: body.implicitHeight + 20
    // smoked glass: near-opaque base so text never depends on the wallpaper; the edge comes from the ink (not the
    // surface ramp) so it reads on bright light schemes and deep dark ones alike
    readonly property color edge: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
    barId: "top"
    fillMode: "solid"; fillColor: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.94, Theme.glassFloor))
    borderMode: "hairline"; strokeColor: edge
    radius: Theme.corner(8); chamfer: Math.min(inh("chamferSize", 0), 8)
    Rectangle {   // glass sheen along the top edge
        x: Math.max(root.radius, root.chamfer); y: 1; width: root.width - x * 2; height: 1
        visible: !ShellState.lineless; color: Theme.glassSheenTop
    }

    function reset() {
        profiles = false; workspaceIndex = 0
        profileId = ContextProfile.selection
        list.positionViewAtBeginning()
    }
    function switchPage(toProfiles) {
        if (profiles === toProfiles) return
        if (toProfiles) {
            const pair = pairs[setups[workspaceIndex]?.id]
            profileId = modes.includes(pair) ? pair : ContextProfile.selection
        } else {
            const match = setups.findIndex(s => pairs[s.id] === profileId)
            if (match >= 0) workspaceIndex = match
        }
        profiles = toProfiles
    }
    function point(i) {
        if (profiles) profileId = modes[i]
        else workspaceIndex = i
    }
    function step(delta) {
        const next = KeyNav.nextIndex(cursor, delta, entries.length, true)
        if (next >= 0) point(next)
    }
    function accept() {
        if (!entries[cursor]) return
        if (profiles) choose(profileId)
        else launch(workspaceIndex)
    }
    onCursorChanged: { armed = ""; list.reveal() }
    onSetupsChanged: if (workspaceIndex >= setups.length) workspaceIndex = 0
    Keys.onPressed: e => {
        if (e.key === Qt.Key_P) { switchPage(!profiles); e.accepted = true; return }
        if (e.key === Qt.Key_Left) { switchPage(false); e.accepted = true; return }
        if (e.key === Qt.Key_Right) { switchPage(true); e.accepted = true; return }
        if (e.key === Qt.Key_Delete) { askRemove(); e.accepted = true; return }
        if (e.key === Qt.Key_Tab) { step(1); e.accepted = true; return }
        if (e.key === Qt.Key_Backtab) { step(-1); e.accepted = true; return }
        const act = KeyNav.action(e.key, e.modifiers, { inTextInput: false })
        if (act.kind === "move") step(act.delta)
        else if (act.kind === "accept") accept()
        else if (act.kind === "dismiss") dismiss()
        else if (act.kind === "number" && act.index < Math.min(9, entries.length)) { point(act.index); accept() }
        else return
        e.accepted = true
    }

    BentoInkBackdrop {
        anchors.fill: parent
        anchors.margins: 1
        clip: true
        shown: root.visible
        showAmbientOrb: false
        cornerRadius: root.radius
        silkOpacity: 0.28
        useExternalPointer: true
        extMousePos: ptrInk.pointerPos
        extMouseStrength: ptrInk.pointerStrength
    }
    PointerInkLayer { id: ptrInk; anchors.fill: parent; z: 55; active: root.visible }

    Column {
        id: body
        x: 12; y: 10
        width: root.width - 24
        spacing: 8

        Item {
            width: parent.width; height: 54
            Shape {
                x: 8; y: 9; width: 36; height: 36
                visible: GraphicsInfo.api === GraphicsInfo.Software
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"; strokeColor: Theme.prismPrimary; strokeWidth: 2
                    capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: 18; centerY: 18; radiusX: 16; radiusY: 16; startAngle: 30; sweepAngle: 295 }
                }
                ShapePath {
                    fillColor: "transparent"; strokeColor: Theme.textSecondary; strokeWidth: 1
                    PathAngleArc { centerX: 18; centerY: 18; radiusX: 12; radiusY: 12; startAngle: 90; sweepAngle: 185 }
                }
            }
            InkOrb { cx: 26; cy: 27; orbR: 18; time: 2 }
            Column {
                x: 56; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                ChamLabel { text: qsTr("Setups"); font.pixelSize: Theme.sizeXl }
                ChamLabel { text: ContextProfile.selection === "off" ? qsTr("Open your apps where you left them") : qsTr("Mode: %1").arg(ContextProfile.current + (ContextProfile.automatic ? qsTr(", chosen by itself") : "")); font.pixelSize: Theme.sizeRead; font.weight: Font.Normal; font.letterSpacing: 0; color: Theme.textSecondary }
            }
            ChamLabel {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                width: 28; height: 28; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: "×"; font.pixelSize: Theme.sizeXl; color: closeMouse.containsMouse ? Theme.signal : Theme.textSecondary
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Close setups")
                Accessible.onPressAction: root.dismiss()
                MouseArea { id: closeMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.dismiss() }
            }
        }
        RowLayout {
            width: parent.width; spacing: 0
            Repeater {
                model: [qsTr("Open apps"), qsTr("Modes")]
                delegate: Rectangle {
                    id: tab
                    required property int index
                    required property string modelData
                    readonly property bool active: root.profiles === (index === 1)
                    Layout.fillWidth: true
                    implicitHeight: 32
                    color: active ? Theme.surface : tabMouse.containsMouse ? Theme.elevated : Theme.base
                    Accessible.role: Accessible.PageTab; Accessible.name: modelData
                    Accessible.selected: active
                    Accessible.onPressAction: root.switchPage(index === 1)
                    ChamLabel {
                        anchors.centerIn: parent
                        text: tab.modelData
                        font.pixelSize: Theme.sizeMd
                        color: tab.active ? Theme.text : Theme.textSecondary
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom; width: parent.width
                        height: tab.active ? 2 : 1; color: tab.active ? Theme.signal : root.edge
                    }
                    MouseArea {
                        id: tabMouse
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.switchPage(tab.index === 1)
                    }
                }
            }
        }
        ChamLabel {
            visible: !root.entries.length
            width: parent.width; wrapMode: Text.Wrap; font.pixelSize: Theme.sizeText; font.weight: Font.Normal; font.letterSpacing: 0
            text: root.status
            color: text.startsWith("[!]") ? Theme.warning : Theme.textSecondary
        }
        ListView {
            id: list
            width: parent.width; height: Math.min(7, count) * 44
            visible: count > 0
            clip: true
            model: root.entries
            currentIndex: -1
            function reveal() { if (root.cursor >= 0 && root.cursor < count) positionViewAtIndex(root.cursor, ListView.Contain) }
            onCountChanged: Qt.callLater(reveal)
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: row
                required property int index
                required property var modelData
                readonly property bool picked: index === root.cursor
                readonly property bool applied: root.profiles && modelData.id === ContextProfile.selection
                readonly property string title: String(modelData.name || modelData.id)
                width: list.width; height: 44
                radius: Theme.corner(4)
                color: "transparent"
                Rectangle {   // ink bleed from the focus rail, left to right
                    anchors.fill: parent; radius: parent.radius
                    opacity: row.picked ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.22) }
                        GradientStop { position: 0.5; color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.06) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }
                Accessible.role: Accessible.Button
                Accessible.name: (root.profiles ? qsTr("Apply %1") : qsTr("Launch %1")).arg(title)
                Accessible.description: root.profiles ? ContextProfile.hints[modelData.id] || "" : modelData.desc || ""
                Accessible.selected: picked
                Accessible.onPressAction: { root.point(index); root.accept() }
                Rectangle { visible: row.picked; width: 2; height: 28; y: 8; radius: 1; color: Theme.signal }
                ChamLabel {
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    text: String(row.index + 1).padStart(2, "0")
                    color: row.picked ? Theme.signal : Theme.textSecondary
                }
                Column {
                    x: 42; width: row.width - 54 - tag.width; anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    ChamLabel { width: parent.width; text: row.title; font.pixelSize: Theme.sizeLg; elide: Text.ElideRight }
                    ChamLabel {
                        width: parent.width; text: row.modelData.desc || ""; visible: !!text
                        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.weight: Font.Normal; elide: Text.ElideRight
                    }
                }
                ChamLabel {
                    id: tag
                    anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                    readonly property string adaptBadge: root.profiles ? ContextProfile.profileTag(row.modelData.id) : ""
                    text: root.profiles ? (row.applied ? qsTr("Active") : adaptBadge)
                        : row.modelData.userSaved ? (root.armed === row.modelData.id ? qsTr("[!] Remove?") : row.picked ? "×" : qsTr("Saved"))
                        : (row.modelData.modes || []).filter(m => m !== "game" || row.modelData.id !== "gaming").join(" + ")
                    width: Math.min(164, implicitWidth); elide: Text.ElideRight
                    color: row.applied ? Theme.nominal : !root.profiles && root.armed && root.armed === row.modelData.id ? Theme.warning : Theme.textSecondary
                }
                MouseArea {
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onPositionChanged: root.point(row.index)
                    onClicked: { root.point(row.index); root.accept() }
                }
                MouseArea {
                    visible: !root.profiles && row.modelData.userSaved === true
                    anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                    width: tag.width + 20; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onEntered: root.point(row.index); onClicked: root.askRemove()
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Remove %1").arg(row.title)
                    Accessible.onPressAction: { root.point(row.index); root.askRemove() }
                }
            }
        }
        Column {
            id: preview
            readonly property var setup: root.setups[root.workspaceIndex] || ({})
            readonly property var groups: setup.groups || []
            visible: !root.profiles && root.setups.length > 0 && root.setups.length < 6 && groups.length > 0
            width: parent.width
            height: Math.max(0, (7 - root.setups.length) * 44 - body.spacing)
            spacing: 4
            ChamLabel {
                height: 24; verticalAlignment: Text.AlignVCenter
                text: qsTr("Windows in it")
                font.pixelSize: Theme.sizeRead; color: Theme.textSecondary
            }
            Repeater {
                model: preview.groups.slice(0, Math.max(0, Math.floor((preview.height - 35) / 26)))
                delegate: Item {
                    id: group
                    required property int index
                    required property var modelData
                    width: preview.width; height: 21
                    ChamLabel {
                        anchors.verticalCenter: parent.verticalCenter
                        text: group.modelData.special ? qsTr("Scratchpad") : group.index === 0 ? qsTr("Main") : qsTr("Next +%1").arg(group.index)
                        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
                    }
                    ChamLabel {
                        x: 104; width: parent.width - x
                        anchors.verticalCenter: parent.verticalCenter
                        text: (group.modelData.apps || []).map(app => app.name).join("   ·   ")
                        elide: Text.ElideRight; font.pixelSize: Theme.sizeRead
                    }
                }
            }
        }
        SetupsProfileBar {
            visible: root.profiles
            width: parent.width
            profileId: root.profileId
            edge: root.edge
        }
        ChamLabel {
            visible: !!root.notice && !root.profiles; width: parent.width; elide: Text.ElideRight
            text: root.notice; color: text.startsWith("[!]") ? Theme.warning : Theme.textSecondary
        }
        Rectangle { width: parent.width; height: 1; color: root.edge }
        RowLayout {
            width: parent.width; spacing: 8
            KeyHints {
                Layout.fillWidth: true
                hints: (!root.profiles && root.setups[root.workspaceIndex]?.userSaved ? [{ k: "Del", t: qsTr("remove") }] : [{ k: "↑↓", t: qsTr("choose") }]).concat([{ k: "←→", t: qsTr("switch") },
                    { k: "⏎", t: root.profiles ? qsTr("apply") : qsTr("launch") }, { k: "Esc", t: qsTr("close") }])
            }
            Rectangle {
                visible: !root.profiles
                Layout.preferredWidth: saveLbl.implicitWidth + 16
                Layout.preferredHeight: 28
                radius: Theme.corner(6)
                color: saveMouse.containsMouse ? Theme.elevated : Theme.surface
                border.width: 1; border.color: saveMouse.containsMouse ? Theme.signal : Theme.outlineOf(Theme.text, 0.16)
                Accessible.role: Accessible.Button; Accessible.name: qsTr("Save the windows on this workspace as a setup")
                Accessible.onPressAction: root.saveSessionRequested()
                ChamLabel { id: saveLbl; anchors.centerIn: parent; text: qsTr("Save these windows"); font.pixelSize: Theme.sizeRead; color: Theme.text }
                MouseArea { id: saveMouse; anchors.fill: parent; anchors.margins: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.saveSessionRequested() }
            }
        }
    }
}
