pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// NotchTextCard — BAR › NOTCH & PILL: a one-line notch ticker for notifications, songs and lyrics.
CustomizerCard {
    id: textCard
    required property var tab
    Layout.fillWidth: true
    title: "Notch text"
    visible: textCard.tab.motionHasNotches
    description: "A small line in the first notch for new notifications, song changes and lyrics. The notch grows a few pixels instead of opening."
    readonly property var tk: (textCard.tab.motionBar().notchMotion || {}).ticker || ({})
    readonly property var shows: [tk.notifications !== false ? "NOTIFICATIONS" : "", tk.music !== false ? "SONG" : "", tk.lyrics === true ? "LYRICS" : ""].filter(s => s)
    badge: shows.length ? shows.join(" · ") : "OFF"
    open: false
    function setTk(key, v) { textCard.tab.setMotionBar("notchMotion", "ticker." + key, v) }

    RowLayout {
        Layout.fillWidth: true; spacing: 4
        CustomizerChoice { text: "TOP BAR"; active: textCard.tab.motionBarId === "top"; onPicked: textCard.tab.selectMotionBar("top") }
        CustomizerChoice { text: "BOTTOM BAR"; active: textCard.tab.motionBarId === "bottom"; onPicked: textCard.tab.selectMotionBar("bottom") }
    }
    CustomizerLabel {
        visible: !textCard.tab.motionCanMorph
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: "This bar has no notch. Give it the NOTCH shape or the CENTRE NOTCH placement in BAR › LAYOUT."
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
    }
    readonly property bool pillAlerts: ActivityService.enabled && ActivityService.hasEvent("notifications")
    readonly property bool pillSongs: ActivityService.enabled && ActivityService.hasEvent("music")
    CustomizerLabel {
        visible: textCard.pillAlerts || textCard.pillSongs
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: qsTr("The activity pill is on and shows %1 larger, in the same notch. Lyrics stay here.").arg(textCard.pillAlerts && textCard.pillSongs ? qsTr("alerts and songs") : textCard.pillAlerts ? qsTr("alerts") : qsTr("songs"))
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
    }
    CustomizerNote { text: qsTr("Show") }
    RowLayout {
        Layout.fillWidth: true; spacing: 3
        enabled: textCard.tab.motionCanMorph
        CustomizerChoice { visible: !textCard.pillAlerts; text: "NOTIFICATIONS"; implicitHeight: 24; hint: "New notifications as one line. Click it to open the drawer."
                           active: textCard.tk.notifications !== false; onPicked: textCard.setTk("notifications", !active) }
        CustomizerChoice { visible: !textCard.pillSongs; text: "SONG CHANGE"; implicitHeight: 24; hint: "Artist and title when the song changes"
                           active: textCard.tk.music !== false; onPicked: textCard.setTk("music", !active) }
        CustomizerChoice { text: "LYRICS"; implicitHeight: 24; hint: "The current synced lyric line while music plays (looked up online at LRCLIB)"
                           active: textCard.tk.lyrics === true; onPicked: textCard.setTk("lyrics", !active) }
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Notch text style")
        enabled: textCard.tab.motionCanMorph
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
            + " How long a line stays is set in Notch motion › Size and delays. Lyrics stay while they keep coming."
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
    }
}
