pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../../services/news/NewsLines.js" as Lines

// NewsCard — PANELS › NEWS: the spoken news. The switch, the sources you follow, the voice, and when it keeps quiet.
CustomizerCard {
    id: card
    readonly property var cfg: NewsService.cfg
    readonly property bool on: NewsService.enabled
    title: qsTr("Spoken news")
    searchWords: "news voice read aloud speak talking host rss feed youtube channel podcast notification announce headlines"
    badge: !on ? qsTr("OFF") : NewsService.speaking ? qsTr("SPEAKING") : NewsService.checking ? qsTr("LOOKING") : qsTr("%1 FOLLOWED").arg(NewsService.sources.length)
    description: qsTr("When something new comes from a site, YouTube channel or podcast you follow, you get a notification and a voice tells you what it is.")
    function look() { if (visible) RadioService.measure() }   // are the voices here?
    Component.onCompleted: look()
    onVisibleChanged: look()

    TacticalToggle {
        settingsRow: true
        label: qsTr("Spoken news")
        settingFile: "layout"; settingPath: "news.enabled"
        checked: card.on
        onToggled: on => NewsService.set("enabled", on)
    }

    CustomizerLabel { text: qsTr("What you follow"); font.pixelSize: Theme.sizeRead }
    CustomizerNote { visible: NewsService.sources.length === 0; text: qsTr("Nothing yet. Add a news site by its address, a YouTube channel by its @name, or a podcast by its name.") }
    Flow {
        Layout.fillWidth: true
        spacing: 4
        Repeater {
            model: NewsService.sources
            CustomizerChoice {
                required property var modelData
                readonly property string wrong: NewsService.errors[modelData.url] || ""
                readonly property string what: modelData.kind === "youtube" ? qsTr("YouTube channel") : modelData.kind === "podcast" ? qsTr("Podcast") : qsTr("News site")
                text: (wrong ? "[!] " : "") + modelData.name + "  ×"
                hint: (wrong ? qsTr("%1 It is tried again at the next look. ").arg(wrong) : "") + qsTr("%1. Press to stop following.").arg(what)
                implicitWidth: Math.min(card.width - 40, Math.max(60, captionWidth + 14)); implicitHeight: 26; Layout.fillWidth: false
                onPicked: NewsService.remove(modelData.url)
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 30
            radius: Theme.corner(4)
            color: Theme.base
            border.width: 1; border.color: input.activeFocus ? Theme.signal : Theme.hairline
            TextInput {
                id: input
                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                maximumLength: 500
                color: Theme.text; selectionColor: Theme.signal
                font.family: Theme.font; font.pixelSize: Theme.sizeRead
                activeFocusOnTab: true
                Accessible.role: Accessible.EditableText
                Accessible.name: qsTr("Site, YouTube channel or podcast to follow")
                onAccepted: NewsService.find(text)
            }
            CustomizerLabel {
                visible: !input.text
                anchors { left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8; verticalCenter: parent.verticalCenter }
                elide: Text.ElideRight
                text: qsTr("bbc.com/news, @channel or a podcast's name")
                color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
            }
        }
        CustomizerChoice {
            Layout.fillWidth: false
            enabled: !NewsService.finding && input.text.trim() !== ""
            text: NewsService.finding ? qsTr("LOOKING") : qsTr("FOLLOW")
            onPicked: NewsService.find(input.text)
        }
    }
    Connections { target: NewsService; function onFound() { input.text = "" } }
    CustomizerNote { visible: NewsService.findError !== ""; text: "[!] " + NewsService.findError; color: Theme.warning }

    TacticalToggle {
        Layout.topMargin: 8
        settingsRow: true
        label: qsTr("Read it aloud")
        settingFile: "layout"; settingPath: "news.speak"
        checked: NewsService.aloud
        onToggled: on => NewsService.set("speak", on)
    }
    ColumnLayout {
        visible: NewsService.aloud && !NewsService.voices
        Layout.fillWidth: true
        spacing: 6
        CustomizerNote { text: qsTr("The voices are the radio's, and they are not on this computer yet. They are fetched once and everything is spoken here, not online. Until then you only get the notification.") }
        CustomizerChoice {
            enabled: !NewsService.fetching
            text: NewsService.fetching ? qsTr("DOWNLOADING") : qsTr("DOWNLOAD THE VOICES (%1 MB)").arg(400)
            onPicked: NewsService.fetchVoices()
        }
        CustomizerNote { visible: NewsService.fetchStep !== ""; text: NewsService.fetchStep }
    }
    CustomizerNote { visible: NewsService.trouble !== ""; text: "[!] " + NewsService.trouble; color: Theme.warning }
    ColumnLayout {
        visible: NewsService.aloud
        Layout.fillWidth: true
        spacing: 8
        CustomizerFlowPicker {
            showLabel: true; label: qsTr("Voice")
            settingFile: "layout"; settingPath: "news.voice"
            options: [ { v: "max", t: "MAX", hint: qsTr("Quick, American") }, { v: "vera", t: "VERA", hint: qsTr("Warm, American") }, { v: "george", t: "GEORGE", hint: qsTr("Calm, British") }, { v: "isabella", t: "ISABELLA", hint: qsTr("Brisk, British") } ]
            current: card.cfg.voice || "max"
            onChose: v => { if (NewsService.set("voice", v) && NewsService.voices) NewsService.sample() }
        }
        CustomizerFlowPicker {
            showLabel: true; label: qsTr("How it talks")
            settingFile: "layout"; settingPath: "news.style"
            options: [ { v: "host", t: qsTr("LIKE A HOST"), hint: qsTr("\"Coming up…\", and what it thinks of it") }, { v: "plain", t: qsTr("JUST THE NEWS"), hint: qsTr("The source, the title and a sentence or two") } ]
            current: card.cfg.style || "host"
            onChose: v => NewsService.set("style", v)
        }
        CustomizerFlowPicker {
            showLabel: true; label: qsTr("Loudness of the voice")
            settingFile: "layout"; settingPath: "news.volume"
            options: [ { v: "quiet", t: qsTr("QUIET") }, { v: "normal", t: qsTr("NORMAL") }, { v: "loud", t: qsTr("LOUD") } ]
            current: card.cfg.volume || "normal"
            onChose: v => NewsService.set("volume", v)
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            CustomizerChoice {
                enabled: NewsService.speaking || NewsService.voices && NewsService.latest.length > 0
                text: NewsService.speaking ? qsTr("STOP TALKING") : qsTr("READ ME THE LATEST")
                hint: qsTr("The five newest things from everything you follow")
                onPicked: NewsService.speaking ? NewsService.stop() : NewsService.readLatest()
            }
            CustomizerChoice {
                enabled: !NewsService.checking && NewsService.sources.length > 0
                text: NewsService.checking ? qsTr("LOOKING") : qsTr("LOOK NOW")
                onPicked: NewsService.check()
            }
        }
    }
    CustomizerNote { visible: card.on && NewsService.aloud && NewsService.hush !== ""; text: qsTr("Nothing is said now, because %1. New things wait in your notifications.").arg(NewsService.hush) }

    CustomizerMore {
        text: qsTr("When it looks, and when it keeps quiet")
        CustomizerFlowPicker {
            showLabel: true; label: qsTr("Look for news every")
            settingFile: "layout"; settingPath: "news.every"
            options: [ { v: 15, t: qsTr("15 MIN") }, { v: 30, t: qsTr("30 MIN") }, { v: 60, t: qsTr("HOUR") }, { v: 180, t: qsTr("3 HOURS") } ]
            current: card.cfg.every || 30
            onChose: v => NewsService.set("every", v)
        }
        CustomizerFlowPicker {
            showLabel: true; label: qsTr("Quiet at night")
            settingFile: "layout"; settingPath: "news.night"
            options: [ { v: "", t: qsTr("NEVER") }, { v: "22-8", t: "22 – 8" }, { v: "23-8", t: "23 – 8" }, { v: "0-9", t: "0 – 9" }, { v: "2-10", t: "2 – 10" } ]
            current: card.cfg.night ?? "23-8"
            onChose: v => NewsService.set("night", v)
        }
        TacticalToggle {
            settingsRow: true
            label: qsTr("Pause music while it talks")
            settingFile: "layout"; settingPath: "news.pause"
            checked: card.cfg.pause !== false
            onToggled: on => NewsService.set("pause", on)
        }
        CustomizerNote { text: qsTr("It never talks in a call, while you share your screen, in a full-screen game, with Do not disturb on, or while the radio plays. At most %1 things are read at a time; the rest are notifications only. YouTube Shorts are left out.").arg(Lines.MOST_SPOKEN) }
    }
}
