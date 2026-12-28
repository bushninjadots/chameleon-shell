pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../../services/widgets/VisShapeFields.js" as VF
import qs.components
import qs.modules.customizer.pen
import "../../services/widgets/WidgetVisuals.js" as WV

// DesktopWidgetsCard — DESKTOP › WIDGETS: coding/auto toggles, edit mode, clock and visualiser layouts, the
// display-wide widget Visual, surface, tone and layout presets for the focused monitor.
CustomizerCard {
    id: desktopCard
    readonly property var widgets: WidgetLayoutService.widgetsFor(WidgetLayoutService.focusedOutput)
    function shared(field, fallback, type) {
        const list = type ? widgets.filter(w => w.type === type) : widgets
        const values = list.map(w => field === "visual" ? WV.normalize(field, w[field]) : (w[field] || fallback))
        return values.every(v => v === values[0]) ? (values[0] || "") : "mixed"
    }
    // the visualiser widgets' shape on this display (visCount / visCaps / visWeight / visLean / visBend), as a string
    readonly property var visWidgets: widgets.filter(w => w && w.type === "visualizer")
    readonly property bool visHero: visWidgets.length > 0 && visWidgets.every(w => !VF.supportsAny(w.style))
    readonly property bool visHelix: visWidgets.some(w => w.style === "helix")
    function visShared(field, fallback) {
        const values = visWidgets.map(w => w[field] === undefined || w[field] === null ? fallback : String(w[field]))
        return values.length && values.every(v => v === values[0]) ? values[0] : "mixed"
    }
    function setVis(field, v, numeric) {
        WidgetLayoutService.setFocusedVisShape(field, v === "" ? undefined : numeric ? Number(v) : v === "on" ? true : v === "off" ? false : v)
    }
    title: "Desktop widgets"
    badge: WidgetLayoutService.widgetsFor(WidgetLayoutService.focusedOutput).length > 0
        ? (WidgetLayoutService.widgetsFor(WidgetLayoutService.focusedOutput).length + " ON")
        : "OFF"
    searchWords: "frame place grow out make room windows agents heartbeat heart monitor herdr matugen tone edit widgets clock layout lyrics words song karaoke continue playing games cover your week hours played history artists songs plays most played stats count wiki artist band wikipedia members records biography front page news newspaper headlines paper cham"
    description: "Clocks, a visualiser, live lyrics, your last game, your week, your songs, an artist wiki, the front page of your news and live cards on your wallpaper. These settings apply to every widget on this display; turn on editing to move or resize one."
    TacticalToggle {
        settingsRow: true
        // units-check: allow transient edit-mode toggle
        label: qsTr("Move and resize widgets")
        checked: WidgetLayoutService.editMode
        onToggled: on => WidgetLayoutService.editMode = on
    }
    WidgetPlaceSection { widgets: desktopCard.widgets }
    CustomizerPicker {
        showLabel: true
        // units-check: allow per-monitor desktop widget array helper
        // Apply visual to this display: patches the visual of every widget on the focused output; layouts, sizes,
        // fill, tone and data stay; an empty display stays empty
        label: qsTr("Widget drawing style") + (current === "mixed" ? qsTr(" · MIXED") : "")
        options: WV.VISUALS.map(v => ({ v: v, t: v.toUpperCase() }))
        current: desktopCard.shared("visual", "original")
        onChose: v => WidgetLayoutService.applyVisualToOutput(WidgetLayoutService.focusedOutput, "visual", v)
    }
    CustomizerPicker {
        showLabel: true
        // units-check: allow per-monitor desktop widget array helper
        label: qsTr("Widget surface") + (current === "mixed" ? qsTr(" · MIXED") : "")
        options: [
            { v: "tinted", t: "WALLPAPER TINT" }, { v: "glass", t: "GLASS" },
            { v: "solid", t: "SOLID" }, { v: "frameless", t: "NONE" }
        ]
        current: desktopCard.shared("fill", "tinted")
        onChose: v => WidgetLayoutService.setFocusedFill(v)
    }
    CustomizerPicker {
        showLabel: true
        // units-check: allow per-monitor desktop widget array helper
        label: qsTr("Widget colours") + (current === "mixed" ? qsTr(" · MIXED") : "")
        options: [ { v: "prism", t: "WALLPAPER" }, { v: "signal", t: "ACCENT" }, { v: "mono", t: "MONO" } ]
        current: desktopCard.shared("tone", "prism")
        onChose: v => WidgetLayoutService.setFocusedTone(v)
    }
    CustomizerPicker {
        showLabel: true
        // units-check: allow per-monitor desktop widget array helper
        label: qsTr("Clock layout") + (current === "mixed" ? qsTr(" · MIXED") : "")
        options: [
            { v: "orb", t: "ORB" }, { v: "editorial", t: "POSTER" },
            { v: "analog", t: "ANALOG" }, { v: "split", t: "SPLIT" },
            { v: "dotmatrix", t: "DOTS" }, { v: "vertical", t: "PILLAR" },
            { v: "liquid", t: "LIQUID" }
        ]
        current: desktopCard.shared("style", "orb", "clock")
        onChose: v => WidgetLayoutService.setFocusedClockStyle(v)
    }
    CustomizerPicker {
        showLabel: true
        // units-check: allow per-monitor desktop widget array helper
        label: qsTr("Visualiser style") + (current === "mixed" ? qsTr(" · MIXED") : "")
        options: [
            { v: "radial", t: "HALO" }, { v: "horizon", t: "HORIZON" },
            { v: "strands", t: "STRANDS" }, { v: "waves", t: "WAVES" },
            { v: "bars", t: "BARS" }, { v: "mirror", t: "MIRROR" },
            { v: "led", t: "LED" }, { v: "spikes", t: "SPIKES" },
            { v: "dots", t: "DOTS" }, { v: "scope", t: "SCOPE" },
            { v: "liquid", t: "LIQUID" }, { v: "helix", t: "HELIX" }
        ]
        current: desktopCard.shared("style", "horizon", "visualizer")
        onChose: v => WidgetLayoutService.setFocusedVisStyle(v)
    }
    CustomizerPicker {
        showLabel: true
        // units-check: allow per-monitor desktop widget array helper
        label: desktopCard.widgets.some(w => w && w.type === "lyrics") ? qsTr("Lyrics layout") + (current === "mixed" ? qsTr(" · MIXED") : "")
            : qsTr("Live lyrics (pick one to add them)")
        options: [ { v: "sheet", t: "SONG SHEET" }, { v: "line", t: "ONE LINE" }, { v: "poster", t: "POSTER" } ]
        current: desktopCard.shared("style", "sheet", "lyrics")
        onChose: v => WidgetLayoutService.setFocusedLyricsStyle(v)
    }
    CustomizerPicker {
        showLabel: true
        // units-check: allow per-monitor desktop widget array helper
        label: desktopCard.widgets.some(w => w && w.type === "games") ? qsTr("Continue playing layout") + (current === "mixed" ? qsTr(" · MIXED") : "")
            : qsTr("Continue playing (pick one to add your last game)")
        options: [ { v: "cover", t: "COVER" }, { v: "picture", t: "PICTURE" }, { v: "strip", t: "STRIP" } ]
        current: desktopCard.shared("style", "cover", "games")
        onChose: v => WidgetLayoutService.setFocusedGamesStyle(v)
    }
    CustomizerPicker {
        showLabel: true
        // units-check: allow per-monitor desktop widget array helper
        label: desktopCard.widgets.some(w => w && w.type === "week") ? qsTr("Your week layout") + (current === "mixed" ? qsTr(" · MIXED") : "")
            : qsTr("Your week (pick one to add your games and music)")
        options: [ { v: "days", t: "DAYS" }, { v: "cover", t: "MOST PLAYED" }, { v: "strip", t: "STRIP" } ]
        current: desktopCard.shared("style", "days", "week")
        onChose: v => WidgetLayoutService.setFocusedWeekStyle(v)
    }
    CustomizerPicker {
        showLabel: true
        // units-check: allow per-monitor desktop widget array helper
        label: desktopCard.widgets.some(w => w && w.type === "songs") ? qsTr("Your songs layout") + (current === "mixed" ? qsTr(" · MIXED") : "")
            : qsTr("Your songs (pick one to count what you play)")
        options: [ { v: "top", t: "MOST PLAYED" }, { v: "song", t: "THIS SONG" }, { v: "strip", t: "STRIP" } ]
        current: desktopCard.shared("style", "top", "songs")
        onChose: v => WidgetLayoutService.setFocusedSongsStyle(v)
    }
    CustomizerPicker {
        showLabel: true
        // units-check: allow per-monitor desktop widget array helper
        label: desktopCard.widgets.some(w => w && w.type === "herdr") ? qsTr("Agents layout") + (current === "mixed" ? qsTr(" · MIXED") : "")
            : qsTr("Agents (pick one to add your coding agents)")
        options: [ { v: "list", t: "LIST" }, { v: "heart", t: "HEARTBEATS" } ]
        current: desktopCard.shared("style", "list", "herdr")
        onChose: v => WidgetLayoutService.setFocusedHerdrStyle(v)
    }
    CustomizerPicker {
        showLabel: true
        // units-check: allow per-monitor desktop widget array helper
        label: desktopCard.widgets.some(w => w && w.type === "wiki") ? qsTr("Artist wiki layout") + (current === "mixed" ? qsTr(" · MIXED") : "")
            : qsTr("Artist wiki (pick one to read about who is playing)")
        options: [ { v: "page", t: "PAGE" }, { v: "short", t: "SHORT" }, { v: "records", t: "RECORDS" } ]
        current: desktopCard.shared("style", "page", "wiki")
        onChose: v => WidgetLayoutService.setFocusedWikiStyle(v)
    }
    CustomizerPicker {
        showLabel: true
        // units-check: allow per-monitor desktop widget array helper
        label: desktopCard.widgets.some(w => w && w.type === "paper") ? qsTr("Front page layout") + (current === "mixed" ? qsTr(" · MIXED") : "")
            : qsTr("Front page (pick one to print your news)")
        options: [ { v: "page", t: "PAGE" }, { v: "column", t: "COLUMN" }, { v: "strip", t: "STRIP" } ]
        current: desktopCard.shared("style", "page", "paper")
        onChose: v => WidgetLayoutService.setFocusedPaperStyle(v)
    }
    CustomizerMore {
        text: qsTr("Visualiser shape")
        visible: desktopCard.visWidgets.length > 0
        CustomizerLabel {
            visible: desktopCard.visHero
            Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
            text: desktopCard.visHelix ? qsTr("HELIX has no bars to shape. Its own options are here; pick another visualiser style to use the greyed-out ones.")
                : qsTr("LIQUID is one poured surface with no bars to shape: pick another visualiser style to use the options below.")
        }
        CustomizerPicker {
            showLabel: true
            // units-check: allow per-monitor desktop widget array helper
            visible: desktopCard.visHelix
            label: qsTr("Helix angle") + (current === "mixed" ? qsTr(" · MIXED") : "")
            options: [ { v: "auto", t: "AUTO" }, { v: "up", t: "UPRIGHT" }, { v: "tilt", t: "TILTED" }, { v: "across", t: "ACROSS" } ]
            current: desktopCard.visShared("helixAngle", "auto")
            onChose: v => desktopCard.setVis("helixAngle", v === "auto" ? "" : v, false)
        }
        CustomizerPicker {
            showLabel: true
            // units-check: allow per-monitor desktop widget array helper
            visible: desktopCard.visHelix
            label: qsTr("Helix colours") + (current === "mixed" ? qsTr(" · MIXED") : "")
            options: [ { v: "four", t: "FOUR INKS" }, { v: "theme", t: "THEME" } ]
            current: desktopCard.visShared("helixInks", "four")
            onChose: v => desktopCard.setVis("helixInks", v === "four" ? "" : v, false)
        }
        VisShapeSlider { key: "helixReact"; label: qsTr("Helix reaction"); visWidgets: desktopCard.visWidgets; visible: desktopCard.visHelix }
        VisShapeSlider { key: "helixTurn"; label: qsTr("Helix turning speed"); visWidgets: desktopCard.visWidgets; visible: desktopCard.visHelix }
        VisShapeSlider { key: "visCount"; label: qsTr("Visualiser bars"); visWidgets: desktopCard.visWidgets }
        VisShapeSlider { key: "visWeight"; label: qsTr("Visualiser thickness"); visWidgets: desktopCard.visWidgets }
        VisShapeSlider { key: "visLean"; label: qsTr("Visualiser lean"); visWidgets: desktopCard.visWidgets }
        VisShapeSlider { key: "visBend"; label: qsTr("Visualiser bend"); visWidgets: desktopCard.visWidgets }
        CustomizerPicker {
            showLabel: true
            // units-check: allow per-monitor desktop widget array helper
            visible: desktopCard.visWidgets.length > 0
            label: qsTr("Visualiser width")
            options: [ { v: "compact", t: "CUSTOM" }, { v: "full", t: "FULL" } ]
            current: {
                const b = WidgetLayoutService.focusedBounds
                return desktopCard.visWidgets.every(w => b && Math.abs((w.w || 0) - b.w) <= 16) ? "full" : "compact"
            }
            onChose: v => WidgetLayoutService.setFocusedVisFullWidth(v === "full")
        }
        CustomizerPicker {
            showLabel: true
            // units-check: allow per-monitor desktop widget array helper
            visible: desktopCard.visWidgets.length > 0
            enabled: desktopCard.visWidgets.some(w => VF.supports(w.style, "visCaps"))
            label: qsTr("Visualiser peak caps") + (current === "mixed" ? qsTr(" · MIXED") : "")
            options: [ { v: "", t: "STYLE" }, { v: "on", t: "ON" }, { v: "off", t: "OFF" } ]
            current: { const c = desktopCard.visShared("visCaps", ""); return c === "true" ? "on" : c === "false" ? "off" : c }
            onChose: v => desktopCard.setVis("visCaps", v, false)
        }
    }
    CustomizerPicker {
        showLabel: true
        // units-check: allow per-monitor desktop widget array helper
        label: qsTr("Ready layouts (these replace your widgets)")
        options: [
            { v: "minimal", t: "MINIMAL" }, { v: "creator", t: "CREATOR" },
            { v: "cockpit", t: "COCKPIT" }, { v: "coding", t: "CODING" }, { v: "clear", t: "REMOVE ALL" }
        ]
        current: ""
        onChose: v => v === "clear" ? WidgetLayoutService.clearFocused() : WidgetLayoutService.applyFocusedPreset(v)
    }
}
