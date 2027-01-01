pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../bar/PrismMath.js" as PM

// PrismCard — BAR › NOTCH & PILL (chameleon-66b): the centre of the top bar as a rolling prism island (PrismStrip).
// On/off and layout go through ctx.risky (10 s auto-revert); faces, modules, feel and timing write bars.<id>.prism.*.
// Layout: inline = the prism takes the centre of the current shape; solo = islands shape, left/right hidden;
// wings = islands shape, left/right sections float beside it. Leaving solo/wings restores the shape it replaced.
CustomizerCard {
    id: card
    required property var ctx
    readonly property var pcfg: ctx.bar().prism || ({})
    readonly property bool on: pcfg.enabled === true
    readonly property string layoutMode: pcfg.layout || "inline"
    readonly property string shape: ctx.bar().shape || "islands"
    readonly property bool shapeHolds: layoutMode !== "inline" || ["islands", "frameless", "cutout"].indexOf(shape) >= 0
    // which prism the face editor shows: the centre, or a wing (layout "wings"), synced with ◈ clicks on the bar
    property string side: Ui.prismEditSide || "center"
    Connections {
        target: Ui
        function onPrismEditSideChanged() { if (Ui.prismEditSide) card.side = Ui.prismEditSide }
    }
    readonly property var allReactEvents: [ "music", "workspace", "volume", "notifications", "battery", "net", "updates" ]
    readonly property var reactLabels: ({ music: "MUSIC", workspace: "WORKSPACE", volume: "VOLUME", notifications: "NOTIFICATIONS", battery: "BATTERY", net: "NETWORK", updates: "UPDATES" })
    readonly property var activeEvents: Array.isArray(pcfg.reactEvents) ? pcfg.reactEvents : allReactEvents
    function toggleEvent(ev) {
        const cur = card.activeEvents.slice()
        const i = cur.indexOf(ev)
        if (i >= 0) cur.splice(i, 1); else cur.push(ev)
        card.setP("reactEvents", cur)
    }
    function wingCount(w) {
        const wings = PM.wingsFor(pcfg, ctx.bar().left || [], ctx.bar().right || [], PM.cornerKeys(ShellState.layout.corners))
        return w === "center" ? PM.centerFaces(pcfg).length : (wings[w] || []).length
    }
    function applyPreset(name) {
        const p = ShellState.clone(pcfg)
        if (name === "minimal") {
            p.faces = [ { name: "NOW", keys: ["clock", "bento"] }, { name: "MEDIA", keys: ["player"] } ]
            p.home = 0; p.showTag = false; p.pipStyle = "dots"; p.pipPos = "side"; p.pad = 14
        } else if (name === "cockpit") {
            p.faces = [
                { name: "NOW",    keys: ["clock", "weather", "bento"] },
                { name: "MEDIA",  keys: ["player", "visualizer", "lofi"] },
                { name: "SYS",    keys: ["drives", "displays", "kblayout", "settings"] },
                { name: "ALERTS", keys: ["notifications", "updates", "herdr"] }
            ]
            p.home = 0; p.showTag = true; p.pipStyle = "bars"; p.pipPos = "bottom"; p.pad = 16
        } else {
            p.faces = ShellState.clone(PM.DEFAULT_FACES)
            p.wings = { left: { faces: ShellState.clone(PM.WING_TEMPLATES.left), home: 0 }, right: { faces: ShellState.clone(PM.WING_TEMPLATES.right), home: 0 } }
            p.home = 0; p.showTag = true; p.pipStyle = "dots"; p.pipPos = "side"; p.pad = 16
        }
        p.showPips = true; p.sheen = true
        card.ctx.risky(qsTr("Ready prism"), () => card.error = ShellState.set("layout", "bars." + card.ctx.barId + ".prism", p) || "")   // every face at once
    }
    // last rejected write ("" = ok), shown by PrismFaceEditor; setFacesHome keeps it so errors are not dropped
    property string error: ""
    readonly property string sideNow: layoutMode === "wings" ? side : "center"
    readonly property var sideCfg: sideNow === "center" ? pcfg : ((pcfg.wings && pcfg.wings[sideNow]) || ({}))
    readonly property var faces: ShellState.clone(sideNow === "center" ? PM.centerFaces(pcfg)
                                                  : PM.wingsFor(pcfg, ctx.bar().left || [], ctx.bar().right || [], PM.cornerKeys(ShellState.layout.corners))[sideNow])
    readonly property int home: Math.max(0, Math.min(faces.length - 1, Number(sideCfg.home) || 0))

    title: "Prism"
    description: "The centre of the top bar becomes a prism. Scroll or drag it to roll between faces; each face holds the modules you choose."
    badge: !on ? "Off" : (layoutMode === "solo" ? "Prism only" : layoutMode === "wings" ? "Prism + wings" : "In bar") + " · " + faces.length + " faces"

    function setP(key, v) { ShellState.set("layout", "bars." + ctx.barId + ".prism." + key, v) }
    // faces and the home face in one write: home follows its face through reorders and deletes
    function setFacesHome(arr, h) {
        const p = ShellState.clone(pcfg)
        const hh = Math.max(0, Math.min(arr.length - 1, h))
        if (sideNow === "center") { p.faces = arr; p.home = hh }
        else { p.wings = p.wings || {}; p.wings[sideNow] = { faces: arr, home: hh } }
        card.error = ShellState.set("layout", "bars." + ctx.barId + ".prism", p) || ""
    }
    function setFaces(arr) { setFacesHome(arr, home) }
    // solo / wings need the islands shape: remember the shape they replace and give it back on IN MY BAR or OFF,
    // unless the user picked another shape since (then their pick stays)
    function seatShape(mode) {
        if (mode !== "inline" && shape !== "islands" && shape !== "frameless") {
            setP("prevShape", shape)
            ctx.setBar("shape", "islands")
        }
    }
    function restoreShape() {
        if (!pcfg.prevShape) return
        if (shape === "islands") ctx.setBar("shape", pcfg.prevShape)
        setP("prevShape", undefined)
    }
    function setLayout(mode) {
        ctx.risky("Prism layout " + mode.toUpperCase(), () => {
            if (mode === "inline") restoreShape(); else seatShape(mode)
            setP("layout", mode)
        })
    }

    TacticalToggle {
        settingsRow: true
        label: qsTr("Prism centre")
        checked: card.on
        onToggled: v => card.ctx.risky(v ? "Prism bar on" : "Prism bar off", () => {
            if (v) card.seatShape(card.layoutMode); else card.restoreShape()
            card.setP("enabled", v)
        })
        // the switch owns enabled + the seat shape it borrowed: reset = the same off path
        resetOffered: card.on
        resetAction: () => card.ctx.risky("Prism bar off", () => { card.restoreShape(); card.setP("enabled", false) })
    }

    ColumnLayout {
        visible: card.on
        Layout.fillWidth: true
        spacing: 6

        CustomizerLabel { text: qsTr("Ready prisms (these replace your faces)"); color: Theme.textSecondary; font.pixelSize: Theme.sizeText }
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            CustomizerChoice { Layout.fillWidth: true; text: qsTr("Minimal"); hint: qsTr("2 quiet faces, no labels, side dots"); onPicked: card.applyPreset("minimal") }
            CustomizerChoice { Layout.fillWidth: true; text: qsTr("Daily"); hint: qsTr("3 faces for every day, the default"); onPicked: card.applyPreset("daily") }
            CustomizerChoice { Layout.fillWidth: true; text: qsTr("Cockpit"); hint: qsTr("4 dense faces with labels & bottom bars"); onPicked: card.applyPreset("cockpit") }
        }
        CustomizerPicker {
            showLabel: true
            label: qsTr("Prism layout")
            // units-check: allow setLayout writes layout and bar shape as one 10 s trial
            options: [ { v: "inline", t: "IN MY BAR" }, { v: "solo", t: "PRISM ONLY" }, { v: "wings", t: "PRISM + WINGS" } ]
            current: card.layoutMode
            onChose: v => card.setLayout(v)
        }
        CustomizerLabel {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: card.shapeHolds ? Theme.textSecondary : Theme.warning
            text: !card.shapeHolds ? qsTr("[!] The %1 shape has no centre island for the prism. Choose Cutout, Islands or Frameless, or a prism layout.").arg(card.shape.toUpperCase())
                : card.layoutMode === "solo" ? qsTr("The prism floats on its own; your left and right modules are hidden until you switch back.")
                : card.layoutMode === "wings" ? qsTr("Your left and right sides become small prisms with faces of their own. Pick one below to edit it.")
                : qsTr("The prism takes the centre of your bar.")
        }

        // clickable 3-island mini bar preview (replaces the plain wing text picker)
        Rectangle {
            visible: card.layoutMode === "wings"
            Layout.fillWidth: true
            implicitHeight: 34
            radius: Theme.corner(6)
            color: Theme.base
            border.width: 1
            border.color: Theme.outline
            RowLayout {
                anchors.fill: parent
                anchors.margins: 4
                spacing: 6
                Repeater {
                    model: [ { v: "left", t: "LEFT WING" }, { v: "center", t: "CENTRE" }, { v: "right", t: "RIGHT WING" } ]
                    Rectangle {
                        id: isl
                        required property var modelData
                        readonly property bool sel: card.sideNow === isl.modelData.v
                        readonly property int cnt: card.wingCount(isl.modelData.v)
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: height / 2
                        color: isl.sel ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14) : islMa.containsMouse ? Theme.elevated : Theme.surface
                        border.width: 1
                        border.color: isl.sel ? Theme.signal : Theme.outline
                        Accessible.role: Accessible.Button
                        Accessible.name: isl.modelData.t + ", " + isl.cnt + " faces"
                        Accessible.onPressAction: { card.side = isl.modelData.v; Ui.prismEditSide = isl.modelData.v }
                        Text {
                            anchors.centerIn: parent
                            text: isl.modelData.t + " · " + isl.cnt
                            color: isl.sel ? Theme.text : Theme.textSecondary
                            font.family: Theme.font
                            font.pixelSize: Theme.sizeRead
                            font.weight: isl.sel ? Font.Bold : Font.Medium
                        }
                        MouseArea {
                            id: islMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { card.side = isl.modelData.v; Ui.prismEditSide = isl.modelData.v }
                        }
                    }
                }
            }
        }
        CustomizerChoice {
            visible: card.layoutMode === "wings" && card.sideNow !== "center" && Boolean(card.pcfg.wings && card.pcfg.wings[card.sideNow])
            text: qsTr("↺ Reset %1 wing to auto").arg(card.sideNow.toUpperCase())
            hint: qsTr("Drop custom faces on this wing and return to the smart template")
            onPicked: {
                const p = ShellState.clone(card.pcfg)
                if (p.wings) delete p.wings[card.sideNow]
                if (p.wings && Object.keys(p.wings).length === 0) delete p.wings
                card.error = ShellState.set("layout", "bars." + card.ctx.barId + ".prism", p) || ""
            }
        }
        CustomizerLabel {
            text: (card.sideNow === "center" ? qsTr("Faces") : card.sideNow === "left" ? qsTr("Faces of the left wing") : qsTr("Faces of the right wing")) + qsTr(" (★ is the one it returns to)")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeText
        }
        Repeater {
            model: card.faces.length
            PrismFaceEditor {
                required property int index
                card: card
                faceIndex: index
                face: card.faces[index]
            }
        }
        CustomizerLabel { text: qsTr("Add a ready face"); color: Theme.textSecondary; font.pixelSize: Theme.sizeText }
        Flow {
            Layout.fillWidth: true
            spacing: 3
            Repeater {
                model: PM.FACE_TEMPLATES
                CustomizerChoice {
                    required property var modelData
                    width: implicitWidth; implicitWidth: Math.max(62, captionWidth + 14); Layout.fillWidth: false
                    enabled: card.faces.length < 6
                    text: "+ " + modelData.name
                    hint: qsTr("Add a %1 face: %2").arg(modelData.name).arg(modelData.keys.join(", ").toUpperCase())
                    onPicked: {
                        const f = ShellState.clone(card.faces)
                        f.push({ name: modelData.name, keys: modelData.keys.slice() })
                        card.setFacesHome(f, card.home)
                    }
                }
            }
        }
        CustomizerChoice {
            text: qsTr("+ Empty face")
            enabled: card.faces.length < 6
            hint: card.faces.length < 6 ? qsTr("Add an empty face (up to 6)") : qsTr("A prism takes at most 6 faces")
            onPicked: {
                const f = ShellState.clone(card.faces)
                f.push({ name: "FACE " + (f.length + 1), keys: [] })
                card.setFacesHome(f, card.home)
            }
        }

        CustomizerMore {
            text: qsTr("Turning and labels")
            CustomizerPicker {
                showLabel: true
                label: qsTr("How it turns")
                options: [ { v: "snappy", t: "SNAPPY" }, { v: "dial", t: "DIAL" }, { v: "heavy", t: "HEAVY" }, { v: "wobbly", t: "WOBBLY" } ]
                current: card.pcfg.feel || "snappy"
                onChose: v => card.setP("feel", v)
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                CustomizerSlider {
                    Layout.fillWidth: true; label: qsTr("Returns to ★ after"); from: 0; to: 20; step: 1; unit: " s"; displayScale: 1
                    value: card.pcfg.homeDelay !== undefined ? Number(card.pcfg.homeDelay) : 6
                    onMoved: v => card.setP("homeDelay", v)
                }
                CustomizerSlider {
                    Layout.fillWidth: true; label: qsTr("Tilt under the pointer"); from: 0; to: 15; step: 1; unit: "°"; displayScale: 1
                    value: card.pcfg.tilt !== undefined ? Number(card.pcfg.tilt) : 6
                    onMoved: v => card.setP("tilt", v)
                }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                TacticalToggle { settingsRow: true; label: qsTr("Face labels"); checked: card.pcfg.showTag !== false; onToggled: v => card.setP("showTag", v) }
                TacticalToggle { settingsRow: true; label: qsTr("Face markers"); checked: card.pcfg.showPips !== false; onToggled: v => card.setP("showPips", v) }
                TacticalToggle { settingsRow: true; label: qsTr("Shine on the faces"); checked: card.pcfg.sheen !== false; onToggled: v => card.setP("sheen", v) }
            }
            RowLayout {
                visible: card.pcfg.showPips !== false; Layout.fillWidth: true; spacing: 6
                CustomizerPicker { Layout.fillWidth: true; Layout.preferredWidth: 240; showLabel: true; label: qsTr("Marker style"); options: [ { v: "bars", t: "BARS" }, { v: "dots", t: "DOTS" }, { v: "fraction", t: "1/3" }, { v: "ticks", t: "TICKS" } ]; current: card.pcfg.pipStyle || "bars"; onChose: v => card.setP("pipStyle", v) }
                CustomizerPicker { Layout.fillWidth: true; Layout.preferredWidth: 120; showLabel: true; label: qsTr("Marker place"); options: [ { v: "bottom", t: "BOTTOM" }, { v: "side", t: "SIDE" } ]; current: card.pcfg.pipPos || "bottom"; onChose: v => card.setP("pipPos", v) }
            }
            CustomizerSlider {
                Layout.fillWidth: true; label: qsTr("Space at the ends"); from: 8; to: 28; step: 1; unit: " px"; displayScale: 1
                value: card.pcfg.pad !== undefined ? Number(card.pcfg.pad) : 14
                onMoved: v => card.setP("pad", Math.round(v))
            }
            CustomizerSlider {
                visible: card.ctx.bar().attach === "flush"
                Layout.fillWidth: true; label: qsTr("Slant of the ends"); from: 0; to: 40; step: 1; unit: " px"; displayScale: 1
                value: Number(card.pcfg.slant) || 0
                onMoved: v => card.setP("slant", Math.round(v))
            }
        }
        CustomizerMore {
            text: qsTr("Events")
            status: card.pcfg.react !== false ? qsTr("On") : qsTr("Off")
            TacticalToggle {
                settingsRow: true
                label: qsTr("Show events (music, workspace, alerts…)")
                checked: card.pcfg.react !== false
                onToggled: v => card.setP("react", v)
            }
            CustomizerPicker {
                visible: card.pcfg.react !== false
                showLabel: true
                label: qsTr("On an event")
                options: [ { v: "flash", t: "SHOW IT BRIEFLY" }, { v: "roll", t: "TURN TO ITS FACE" } ]
                current: card.pcfg.eventAction || "flash"
                onChose: v => card.setP("eventAction", v)
            }
            Flow {
                visible: card.pcfg.react !== false
                Layout.fillWidth: true
                spacing: 3
                Repeater {
                    model: card.allReactEvents
                    CustomizerChoice {
                        required property string modelData
                        width: implicitWidth; implicitWidth: captionWidth + 14; Layout.fillWidth: false
                        text: card.reactLabels[modelData] || modelData.toUpperCase()
                        active: card.activeEvents.indexOf(modelData) >= 0
                        hint: qsTr("Show %1 events").arg(String(card.reactLabels[modelData] || modelData).toLowerCase())
                        onPicked: card.toggleEvent(modelData)
                    }
                }
            }
            CustomizerSlider {
                Layout.fillWidth: true; label: qsTr("Event stays for"); enabled: card.pcfg.react !== false && card.pcfg.eventAction !== "roll"; from: 1; to: 10; step: 0.5; unit: " s"; displayScale: 1
                value: card.pcfg.flashSec !== undefined ? Number(card.pcfg.flashSec) : 3.5
                onMoved: v => card.setP("flashSec", Math.round(v * 2) / 2)
            }
        }
        CustomizerLabel {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: Theme.textSecondary
            font.pixelSize: Theme.sizeRead
            text: qsTr("On the bar: scroll or drag to turn it, middle-click to keep a face, ↑ ↓ and Home on the keyboard.")
        }
    }
}
