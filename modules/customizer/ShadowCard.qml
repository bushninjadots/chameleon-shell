pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../../services/shadow/ShadowLook.js" as SL

// ShadowCard — THEME › SHADOWS: how every shadow looks: under app windows, desktop widgets, the bars and the panels. A widget can still have its own,
// in the widget editor (widgets/WidgetShadowSection.qml).
CustomizerCard {
    id: card
    readonly property bool on: Shadows.windowsOn
    readonly property string look: SL.look(Shadows.cfg.look)
    readonly property string drawn: Shadows.windows ? Shadows.windows.kind : "off"
    title: qsTr("Shadow look")
    searchWords: "window widget bar panel launcher pop-up shadow halo glow soft hard depth border hyprland app size strength drop"
    description: qsTr("One look for app windows, desktop widgets, bars and panels.")
    badge: !on ? qsTr("OFF") : drawn.toUpperCase()

    CustomizerPicker {
        // units-check: allow the look and Hyprland's own switch are one choice
        showLabel: true
        label: qsTr("Look")
        options: [ { v: "auto", t: qsTr("LIKE THE WALLPAPER") }, { v: "soft", t: qsTr("SOFT") }, { v: "halo", t: qsTr("HALO") }, { v: "hard", t: qsTr("HARD") }, { v: "off", t: qsTr("NONE") } ]
        current: card.on ? card.look : "off"
        onChose: v => Shadows.pick(v)
        changed: current !== "auto"
        resetAction: () => Shadows.pick("auto")
    }
    CustomizerNote {
        text: !card.on ? qsTr("Nothing has a shadow.")
            : card.look === "auto" ? (card.drawn === "soft" ? qsTr("Your wallpaper is bright, so the shadow is soft and dark, in its own dark tone. On a dark wallpaper it becomes a glow.")
                : qsTr("Your wallpaper is dark, where a dark shadow would not show, so windows glow in its colour. On a bright one the shadow is soft and dark.")
                    + (Shadows.lamp ? " " + qsTr("Widgets cast a dark one here too, in the light of the mouse.") : ""))
            : card.look === "soft" ? qsTr("Dark, wide and falling down. It hardly shows on a dark wallpaper.")
            : card.look === "halo" ? qsTr("A glow all around, in the wallpaper's colour.") : qsTr("A sharp copy, down and to the right. It shows through see-through windows.")
    }
    RowLayout {
        visible: card.on
        Layout.fillWidth: true; spacing: 16
        CustomizerSlider { Layout.fillWidth: true; label: qsTr("Shadow size"); settingFile: "layout"; settingPath: "shadows.size"; from: SL.LIMITS.size[0]; to: SL.LIMITS.size[1]; step: 0.05
                           value: SL.dial("size", Shadows.cfg.size); onMoved: v => Shadows.set("size", v) }
        CustomizerSlider { Layout.fillWidth: true; label: qsTr("Shadow strength"); settingFile: "layout"; settingPath: "shadows.strength"; from: SL.LIMITS.strength[0]; to: SL.LIMITS.strength[1]; step: 0.05
                           value: SL.dial("strength", Shadows.cfg.strength); onMoved: v => Shadows.set("strength", v) }
        CustomizerSlider { Layout.fillWidth: true; label: qsTr("Shadow drop"); enabled: card.drawn !== "halo" || Shadows.lamp; settingFile: "layout"; settingPath: "shadows.drop"; from: SL.LIMITS.drop[0]; to: SL.LIMITS.drop[1]; step: 0.05
                           value: SL.dial("drop", Shadows.cfg.drop); onMoved: v => Shadows.set("drop", v) }
    }
    TacticalToggle { visible: card.on; settingsRow: true; label: qsTr("App windows: only the focused one"); settingFile: "layout"; settingPath: "shadows.focusedOnly"
                     checked: Shadows.cfg.focusedOnly === true; onToggled: on => Shadows.set("focusedOnly", on) }

    TacticalToggle { visible: card.on; settingsRow: true; label: qsTr("Bars and panels too"); settingFile: "layout"; settingPath: "shadows.panels"
                     checked: Shadows.cfg.panels !== false; onToggled: on => Shadows.set("panels", on) }

    CustomizerMore {
        id: more
        visible: card.on
        text: qsTr("Choose for one app")
        status: SL.skipped(Shadows.cfg).length ? qsTr("%1 WITHOUT").arg(SL.skipped(Shadows.cfg).length) : ""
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
    CustomizerNote { text: qsTr("One widget can look different: DESKTOP › WIDGETS, edit, and select it. Its sliders then work on top of these.") }
}
