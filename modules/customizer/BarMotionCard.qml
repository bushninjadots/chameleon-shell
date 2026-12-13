pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../bar/BarGeometry.js" as BarGeometry

ColumnLayout {
    id: root
    required property var tab
    Layout.fillWidth: true
    spacing: 16
    readonly property bool hasNotches: {
        const b = root.tab.motionBar(), isBot = root.tab.motionBarId === "bottom"
        return isBot ? (b.mode === "notched") : (b.shape === "notch" || b.attach === "center-flush")
    }
    function selectBar(id) {
        if (tab.motionBarId === id) return
        Ui.previewBarReveal = false
        Ui.previewNotch = false
        tab.motionBarId = id
    }

    CustomizerCard {
        id: revCard
        title: "Auto-hide"
        advanced: true
        description: "Choose what stays visible, then set what reveals the other sections. Linger is how long they stay open after you leave."
        badge: ((root.tab.motionBar().reveal || {}).mode || "all").toUpperCase()
        open: false
        readonly property var rev: root.tab.motionBar().reveal || ({})
        readonly property var revEvents: Array.isArray(rev.peekOnEvents) ? rev.peekOnEvents : []
        readonly property var barModKeys: {
            const b = root.tab.motionBar(), out = []
            for (const s of ["left", "center", "right"]) for (const k of (b[s] || [])) if (out.indexOf(k) < 0) out.push(k)
            return out
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerChoice { text: "TOP BAR"; active: root.tab.motionBarId === "top"; onPicked: root.selectBar("top") }
            CustomizerChoice { text: "BOT BAR"; active: root.tab.motionBarId === "bottom"; onPicked: root.selectBar("bottom") }
            CustomizerChoice { text: Ui.previewBarReveal ? "● PREVIEWING" : "PREVIEW"; active: Ui.previewBarReveal; enabled: (revCard.rev.mode || "all") !== "all"; onPicked: { Ui.previewRevealBarId = root.tab.motionBarId; Ui.previewBarReveal = !Ui.previewBarReveal } }
        }
        CustomizerLabel { text: "VISIBLE AT REST"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            label: qsTr("Visible at rest")
            options: [ { v: "all", t: "ALL" }, { v: "center", t: "CENTER" }, { v: "left", t: "LEFT" }, { v: "right", t: "RIGHT" },
                       { v: "center-left", t: "C+L" }, { v: "center-right", t: "C+R" }, { v: "edges", t: "EDGES" } ]
            current: revCard.rev.mode || "all"
            onChose: v => root.tab.setMotionBar("reveal", "mode", v)
        }
        CustomizerLabel { visible: (revCard.rev.mode || "all") !== "all"; text: "REVEAL TRIGGER & SLIDE ORIGIN"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            label: qsTr("Reveal trigger")
            visible: (revCard.rev.mode || "all") !== "all"
            options: [ { v: "pinned", t: "HOVER PINNED" }, { v: "module", t: "HOVER MODULE" }, { v: "edge", t: "SCREEN EDGE" } ]
            current: revCard.rev.trigger || "pinned"
            onChose: v => root.tab.setMotionBar("reveal", "trigger", v)
        }
        Flow {
            visible: (revCard.rev.mode || "all") !== "all" && (revCard.rev.trigger || "pinned") === "module"
            Layout.fillWidth: true; spacing: 3
            Repeater {
                model: revCard.barModKeys
                CustomizerChoice {
                    required property string modelData
                    Layout.fillWidth: false; implicitWidth: Math.max(46, text.length * 6 + 12); implicitHeight: 24
                    text: root.tab.modLabel(modelData)
                    active: (root.tab.motionBar().reveal || {}).triggerModule === modelData
                    onPicked: root.tab.setMotionBar("reveal", "triggerModule", modelData)
                }
            }
        }
        CustomizerPicker {
            label: qsTr("Slide origin")
            visible: (revCard.rev.mode || "all") !== "all"
            options: [ { v: "center", t: "FROM CENTER" }, { v: "edge", t: "FROM SIDES" }, { v: "slide-y", t: "TOP / BOT" } ]
            current: revCard.rev.origin || "center"
            onChose: v => root.tab.setMotionBar("reveal", "origin", v)
        }
        property bool showTiming: false
        Rectangle { visible: (revCard.rev.mode || "all") !== "all"; Layout.fillWidth: true; height: 1; color: Theme.hairline }
        Item {
            visible: (revCard.rev.mode || "all") !== "all"; Layout.fillWidth: true; height: 22
            RowLayout {
                anchors.fill: parent; spacing: 6
                CustomizerLabel { text: revCard.showTiming ? "▾" : "▸"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                CustomizerLabel { text: qsTr("DELAY TIMING"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Toggle delay timing"); onClicked: revCard.showTiming = !revCard.showTiming }
        }
        ColumnLayout {
            visible: (revCard.rev.mode || "all") !== "all" && revCard.showTiming
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "Open delay"; from: 0; to: 800; step: 20; unit: "ms"; displayScale: 1
                               value: revCard.rev.openDelayMs !== undefined ? Number(revCard.rev.openDelayMs) : 60
                               onMoved: v => root.tab.setMotionBar("reveal", "openDelayMs", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "Close delay"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                               value: revCard.rev.closeDelayMs !== undefined ? Number(revCard.rev.closeDelayMs) : 650
                               onMoved: v => root.tab.setMotionBar("reveal", "closeDelayMs", v) }
        }
        RowLayout {
            visible: (revCard.rev.mode || "all") !== "all"
            Layout.fillWidth: true; spacing: 4
            TacticalToggle { settingsRow: true; label: "Mid-click pin"; checked: revCard.rev.clickPin !== false
                             onToggled: on => root.tab.setMotionBar("reveal", "clickPin", on) }
            Repeater {
                model: [ { v: "notifications", t: "NOTIF" }, { v: "volume", t: "VOL" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "WS" } ]
                CustomizerChoice {
                    required property var modelData
                    text: modelData.t; implicitHeight: 24
                    active: revCard.revEvents.indexOf(modelData.v) >= 0
                    onPicked: root.tab.toggleMotionEvent("reveal", modelData.v)
                }
            }
        }
    }

    CustomizerCard {
        id: nmCard
        title: "Notch motion"
        advanced: true
        visible: Ui.settingsAdvanced && root.hasNotches
        description: "Choose a notch shape or attachment first. Depth and width control how far a bay expands; peek events open it temporarily."
        badge: { const b = (root.tab.motionBar().notchMotion || {}).behavior || "static"
                 return ({ static: "ALWAYS", "fold-in": "FOLD-IN", extend: "EXTEND", "fold-away": "FOLD-AWAY" })[b] || b.toUpperCase() }
        open: false
        readonly property var nm: root.tab.motionBar().notchMotion || ({})
        readonly property var nmEvents: Array.isArray(nm.peekOnEvents) ? nm.peekOnEvents : []
        readonly property var nmMods: Array.isArray(nm.modules) ? nm.modules : []
        readonly property string edgeMode: ShellState.frameModeOf(root.tab.motionBarId)
        readonly property var bar: root.tab.motionBar()
        readonly property var metrics: BarGeometry.metrics(bar, root.tab.motionBarId === "bottom", {}, ShellState.barInFrame(root.tab.motionBarId))
        readonly property bool canMorph: metrics.active && !metrics.ruler && edgeMode !== "tabs"
            && (metrics.shape === "notch" || metrics.attach === "center-flush"
                || ["left", "center", "right"].some(section => (bar[section] || []).some(key =>
                    (ShellState.layout.moduleOverrides?.[root.tab.motionBarId + "." + section + "." + key] || {}).attach === "notch")))

        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerChoice { text: "TOP BAR"; active: root.tab.motionBarId === "top"; onPicked: root.selectBar("top") }
            CustomizerChoice { text: "BOT BAR"; active: root.tab.motionBarId === "bottom"; onPicked: root.selectBar("bottom") }
            CustomizerChoice { text: Ui.previewNotch ? "● PREVIEWING" : "PREVIEW"; active: Ui.previewNotch; enabled: nmCard.canMorph && (nmCard.nm.behavior || "static") !== "static"; onPicked: { Ui.previewNotchBarId = root.tab.motionBarId; Ui.previewNotch = !Ui.previewNotch } }
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: nmCard.canMorph ? "Notch behavior" : nmCard.edgeMode === "tabs"
                ? "Tabs extend through bezel settings in the module inspector. Choose Floating or Fused for notch morphing."
                : "Enable the bar and choose a Notch shape or Center Notch edge placement to preview this motion."
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
        }
        CustomizerPicker {
            label: qsTr("Notch behaviour")
            options: [ { v: "static", t: "ALWAYS" }, { v: "fold-in", t: "FOLD-IN" }, { v: "extend", t: "EXTEND" }, { v: "fold-away", t: "FOLD-AWAY" } ]
            current: nmCard.nm.behavior || "static"
            onChose: v => root.tab.setMotionBar("notchMotion", "behavior", v)
        }
        CustomizerPicker {
            label: qsTr("Notch trigger")
            visible: (nmCard.nm.behavior || "static") !== "static"
            options: [ { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }, { v: "hover+click", t: "HOV+PIN" }, { v: "event", t: "EVENTS" } ]
            current: nmCard.nm.trigger || "hover+click"
            onChose: v => root.tab.setMotionBar("notchMotion", "trigger", v)
        }
        property bool showNotchTiming: false
        Rectangle { visible: (nmCard.nm.behavior || "static") !== "static"; Layout.fillWidth: true; height: 1; color: Theme.hairline }
        Item {
            visible: (nmCard.nm.behavior || "static") !== "static"; Layout.fillWidth: true; height: 22
            RowLayout {
                anchors.fill: parent; spacing: 6
                CustomizerLabel { text: nmCard.showNotchTiming ? "▾" : "▸"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                CustomizerLabel { text: qsTr("SIZE & DELAY TIMING"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Toggle notch timing"); onClicked: nmCard.showNotchTiming = !nmCard.showNotchTiming }
        }
        ColumnLayout {
            visible: (nmCard.nm.behavior || "static") !== "static" && nmCard.showNotchTiming
            Layout.fillWidth: true; spacing: 8
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                CustomizerSlider { Layout.fillWidth: true; label: "Extended depth"; from: 8; to: 48; step: 2; unit: "px"; displayScale: 1
                                   value: nmCard.nm.extendDepth !== undefined ? Number(nmCard.nm.extendDepth) : 22
                                   onMoved: v => root.tab.setMotionBar("notchMotion", "extendDepth", v) }
                CustomizerSlider { Layout.fillWidth: true; label: "Extended width"; from: 0; to: 260; step: 10; unit: "px"; displayScale: 1
                                   value: nmCard.nm.extendWidth !== undefined ? Number(nmCard.nm.extendWidth) : 140
                                   onMoved: v => root.tab.setMotionBar("notchMotion", "extendWidth", v) }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                CustomizerSlider { Layout.fillWidth: true; label: "Open delay"; from: 0; to: 600; step: 20; unit: "ms"; displayScale: 1
                                   value: nmCard.nm.openDelayMs !== undefined ? Number(nmCard.nm.openDelayMs) : 60
                                   onMoved: v => root.tab.setMotionBar("notchMotion", "openDelayMs", v) }
                CustomizerSlider { Layout.fillWidth: true; label: "Close delay"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                                   value: nmCard.nm.closeDelayMs !== undefined ? Number(nmCard.nm.closeDelayMs) : 650
                                   onMoved: v => root.tab.setMotionBar("notchMotion", "closeDelayMs", v) }
                CustomizerSlider { Layout.fillWidth: true; label: "Event hold time"; from: 1000; to: 8000; step: 200; unit: "ms"; displayScale: 1
                                   value: nmCard.nm.peekHoldMs !== undefined ? Number(nmCard.nm.peekHoldMs) : 3000
                                   onMoved: v => root.tab.setMotionBar("notchMotion", "peekHoldMs", v) }
            }
        }
        RowLayout {
            visible: (nmCard.nm.behavior || "static") !== "static"
            Layout.fillWidth: true; spacing: 3
            CustomizerLabel { text: "SHOW ON"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            Repeater {
                model: [ { v: "notifications", t: "NOTIF" }, { v: "volume", t: "VOL" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "WS" } ]
                CustomizerChoice {
                    required property var modelData
                    // Notch text shows these as a small line instead, so the full open is skipped
                    readonly property bool byText: (modelData.v === "notifications" && (nmCard.nm.ticker || {}).notifications !== false)
                        || (modelData.v === "music" && (nmCard.nm.ticker || {}).music !== false)
                    text: byText ? modelData.t + " → TEXT" : modelData.t; implicitHeight: 24
                    interactive: !byText
                    hint: byText ? "Shown as a line by Notch text below. Turn it off there to open the notch fully." : ""
                    active: !byText && nmCard.nmEvents.indexOf(modelData.v) >= 0
                    onPicked: root.tab.toggleMotionEvent("notchMotion", modelData.v)
                }
            }
        }
        CustomizerLabel { text: "NOTCH BAY MODULES (CLICK TO MOVE IN/OUT)"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        Flow {
            Layout.fillWidth: true; spacing: 3
            Repeater {
                model: root.tab.allModKeys
                CustomizerChoice {
                    required property string modelData
                    Layout.fillWidth: false; implicitWidth: Math.max(48, text.length * 6 + 12); implicitHeight: 24
                    text: root.tab.modLabel(modelData)
                    active: nmCard.nmMods.indexOf(modelData) >= 0
                    onPicked: ShellState.toggleNotchModule(root.tab.motionBarId, modelData, true)
                }
            }
        }
    }
    CustomizerCard {
        id: textCard
        title: "Notch text"
        visible: root.hasNotches
        description: "A small line in the first notch for new notifications, song changes and lyrics. The notch grows a few pixels instead of opening."
        readonly property var tk: (root.tab.motionBar().notchMotion || {}).ticker || ({})
        readonly property var shows: [tk.notifications !== false ? "NOTIF" : "", tk.music !== false ? "SONG" : "", tk.lyrics === true ? "LYRICS" : ""].filter(s => s)
        badge: shows.length ? shows.join(" · ") : "OFF"
        open: false
        function setTk(key, v) { root.tab.setMotionBar("notchMotion", "ticker." + key, v) }

        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerChoice { text: "TOP BAR"; active: root.tab.motionBarId === "top"; onPicked: root.selectBar("top") }
            CustomizerChoice { text: "BOT BAR"; active: root.tab.motionBarId === "bottom"; onPicked: root.selectBar("bottom") }
        }
        CustomizerLabel {
            visible: !nmCard.canMorph
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: "This bar has no notch. Choose a Notch shape or Center Notch placement to use notch text."
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
        }
        CustomizerLabel { text: "SHOW"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        RowLayout {
            Layout.fillWidth: true; spacing: 3
            enabled: nmCard.canMorph
            CustomizerChoice { text: "NOTIFICATIONS"; implicitHeight: 24; hint: "New notifications as one line. Click it to open the drawer."
                               active: textCard.tk.notifications !== false; onPicked: textCard.setTk("notifications", !active) }
            CustomizerChoice { text: "SONG CHANGE"; implicitHeight: 24; hint: "Artist and title when the song changes"
                               active: textCard.tk.music !== false; onPicked: textCard.setTk("music", !active) }
            CustomizerChoice { text: "LYRICS"; implicitHeight: 24; hint: "The current synced lyric line while music plays (looked up online at LRCLIB)"
                               active: textCard.tk.lyrics === true; onPicked: textCard.setTk("lyrics", !active) }
        }
        CustomizerLabel { text: "TEXT STYLE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            label: qsTr("Notch text style")
            enabled: nmCard.canMorph
            options: [ { v: "fade", t: "FADE" }, { v: "type", t: "TYPEWRITER" }, { v: "roll", t: "TELEPROMPTER" } ]
            current: ["fade", "type", "roll"].indexOf(textCard.tk.style) >= 0 ? textCard.tk.style : "fade"
            onChose: v => textCard.setTk("style", v)
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: (textCard.tk.style === "type" ? "Typewriter: each line is typed out with a caret, in under a second."
                 : textCard.tk.style === "roll" ? "Teleprompter: each new line rolls up and pushes the last one out. Best with lyrics."
                 : "Fade: the line appears whole.")
                + (Theme.reducedMotion ? " Reduced motion is on, so lines appear whole." : "")
                + " Lines stay for the event hold time (Notch motion › Advanced); lyrics stay while lines keep coming."
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
        }
    }
}
