pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../../services/shadow/ShadowLook.js" as SL

// ShadowCard — THEME › SHADOWS: how the shadows look. Click a part of the small desktop, then its look and its sliders; around the
// parts is the one for all. A single widget can still have its own, in the widget editor (widgets/WidgetShadowSection.qml).
CustomizerCard {
    id: card
    property string part: ""             // one of ShadowLook.PARTS; "" is everything
    readonly property var own: Shadows.own(part)
    readonly property string path: part ? "shadows.parts." + part + "." : "shadows."
    readonly property string look: SL.look(own.look)
    // what is drawn there now: "auto" of a part is the look for all
    readonly property string real: part === "windows" && !Shadows.windowsOn ? "off" : part ? Shadows.parts[part].look : SL.look(Shadows.cfg.look)
    readonly property bool on: real !== "off"
    readonly property string drawn: on ? SL.kind(real, Shadows.wallLuma) : "off"
    readonly property bool some: part !== "" && Object.keys(own).length > 0
    readonly property var names: ({ "": qsTr("Everything"), bar: qsTr("Bar"), popups: qsTr("Bar pop-ups"), control: qsTr("Control center"), launcher: qsTr("Launcher"), notes: qsTr("Notifications"),
        windows: qsTr("App windows"), widgets: qsTr("Widgets"), words: qsTr("Words on the wallpaper"), panels: qsTr("Other panels"), dock: qsTr("App dock") })
    title: qsTr("Shadow look")
    searchWords: "window widget words text bar panel launcher control center notification dock pop-up shadow halo glow soft hard depth border hyprland app size strength drop sideways part own"
    description: qsTr("Click any part of the little desktop, then change its shadow. Click the wallpaper for everything at once.")
    badge: names[part]

    ShadowMap { Layout.fillWidth: true; part: card.part; onChose: part => card.part = part }

    CustomizerPicker {
        // units-check: allow the look and Hyprland's own switch are one choice
        showLabel: true
        label: card.part ? qsTr("Look: %1").arg(card.names[card.part].toLowerCase()) : qsTr("Look: everything")
        options: [ { v: "auto", t: card.part ? qsTr("Same as everything") : qsTr("Like the wallpaper") }, { v: "soft", t: qsTr("Soft") }, { v: "halo", t: qsTr("Halo") }, { v: "hard", t: qsTr("Hard") }, { v: "off", t: qsTr("None") } ]
        current: card.on || card.part && card.look === "auto" && card.own.look !== undefined ? card.look : card.part && SL.look(Shadows.cfg.look) === "off" && card.look === "auto" ? "auto" : "off"
        onChose: v => Shadows.setPart(card.part, "look", v)
        changed: current !== "auto"
        resetAction: () => Shadows.setPart(card.part, "look", "auto")
    }
    CustomizerNote {
        text: !card.on ? (card.part ? qsTr("This part has no shadow.") : qsTr("Nothing has a shadow, except a part with a look of its own."))
            : card.real === "auto" && card.part === "words" ? qsTr("A soft shade in the shape of the letters, so that they stay easy to read.")
            : card.real === "auto" ? (card.drawn === "soft" ? qsTr("Your wallpaper is bright, so the shadow is soft and dark, in its own dark tone. On a dark wallpaper it becomes a glow.")
                : qsTr("Your wallpaper is dark, where a dark shadow would not show, so it is a glow in the wallpaper's colour. On a bright one the shadow is soft and dark.")
                    + (Shadows.lamp && (!card.part || card.part === "widgets") ? " " + qsTr("Widgets cast a dark one here too, in the light of the mouse.") : ""))
            : card.real === "soft" ? qsTr("Dark, wide and falling down. It hardly shows on a dark wallpaper.")
            : card.real === "halo" ? qsTr("A glow all around, in the wallpaper's colour.") : qsTr("A sharp copy, down and to the right. It shows through see-through windows.")
    }
    component Dial: CustomizerSlider {
        id: dial
        required property string name       // size | strength | drop | side
        Layout.fillWidth: true
        settingFile: "layout"; settingPath: card.path + name
        from: SL.LIMITS[name][0]; to: SL.LIMITS[name][1]; step: 0.05
        value: SL.dial(name, card.own[name])
        onMoved: v => Shadows.setPart(card.part, dial.name, v)
    }
    GridLayout {
        visible: card.on
        Layout.fillWidth: true; columns: 2; uniformCellWidths: true; columnSpacing: 16; rowSpacing: 8
        Dial { name: "size"; label: qsTr("Shadow size") }
        Dial { name: "strength"; label: qsTr("Shadow strength") }
        Dial { name: "drop"; label: qsTr("Shadow drop") }
        Dial { name: "side"; label: qsTr("Shadow sideways") }
    }
    CustomizerNote { visible: card.part !== "" && card.on; text: qsTr("100% is the same as everything. Sideways: left is below 0, right is above.") }
    CustomizerChoice { visible: card.some; text: qsTr("Same as everything again"); onPicked: Shadows.clearPart(card.part) }
    TacticalToggle { visible: card.on && (!card.part || card.part === "windows"); settingsRow: true; label: qsTr("App windows: only the focused one"); settingFile: "layout"; settingPath: "shadows.focusedOnly"
                     checked: Shadows.cfg.focusedOnly === true; onToggled: on => Shadows.set("focusedOnly", on) }

    CustomizerMore {
        id: more
        visible: card.on && (!card.part || card.part === "windows")
        text: qsTr("Choose for one app")
        status: SL.skipped(Shadows.cfg).length ? qsTr("%1 without").arg(SL.skipped(Shadows.cfg).length) : ""
        WindowFeedHold { when: card.visible && more.open }

        // the apps with a window open, and the ones that have none
        readonly property var known: {
            const seen = {}
            for (const c of Hypr.clients || []) if (c?.class) seen[c.class] = true
            for (const c of SL.skipped(Shadows.cfg)) seen[c] = true
            return Object.keys(seen).map(c => ({ v: c, t: AppCatalog.labelForEntry(AppCatalog.entryForClass(c), c) })).sort((a, b) => a.t.localeCompare(b.t))
        }
        CustomizerNote { visible: more.known.length === 0; text: qsTr("Open the app first, then choose it here.") }
        GridLayout {
            Layout.fillWidth: true; columns: 2; uniformCellWidths: true; rowSpacing: 4; columnSpacing: 16
            Repeater {
                model: more.known
                TacticalToggle {
                    required property var modelData
                    settingsRow: true; resetOffered: false
                    label: modelData.t
                    checked: !Shadows.skips(modelData.v)
                    onToggled: on => Shadows.setApp(modelData.v, on)
                }
            }
        }
    }
    CustomizerNote { visible: !card.part || card.part === "widgets" || card.part === "words"; text: qsTr("One widget can look different: Desktop › Widgets, edit, and select it. Its sliders then work on top of these.") }
}
