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
    searchWords: "news voice read aloud speak talking host rss feed system updates packages youtube channel podcast notification announce headlines mastodon bluesky social github project steam game patch notes topic cool fact did you know catch me up missed breaking radio pop-up popup widget notch talking edge split ink words eclipse quiet pill dad human"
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

    TacticalToggle {
        settingsRow: true
        label: qsTr("System updates too")
        settingFile: "layout"; settingPath: "news.updates"
        checked: NewsService.withUpdates
        onToggled: on => NewsService.set("updates", on)
    }
    CustomizerNote { visible: card.on && NewsService.withUpdates; text: UpdatesService.checked && !UpdatesService.ok ? qsTr("The updates could not be counted: %1").arg(UpdatesService.error) : qsTr("Once a day at most: how many wait, the ones that matter, and whether you need to restart.") }

    TacticalToggle {
        settingsRow: true
        label: qsTr("Updates of your Steam games")
        settingFile: "layout"; settingPath: "news.games"
        checked: NewsService.withGames
        onToggled: on => NewsService.set("games", on)
    }
    CustomizerNote { visible: card.on && NewsService.withGames; text: qsTr("What changed in the 12 you played last. Steam is asked for their news, without your account.") }

    TacticalToggle {
        settingsRow: true
        label: qsTr("About the band that plays")
        settingFile: "layout"; settingPath: "news.music"
        checked: NewsService.withMusic
        onToggled: on => NewsService.set("music", on)
    }
    CustomizerNote { visible: card.on && NewsService.withMusic; text: ArtistService.online ? qsTr("One thing from its Wikipedia article, once a day for each band and never two in a row.") : qsTr("Online music lookups are off (Settings › System › Activity privacy), so there is nothing to tell.") }
    TacticalToggle {
        settingsRow: true
        label: qsTr("A cool fact now and then")
        settingFile: "layout"; settingPath: "news.facts"
        checked: card.cfg.facts !== false
        onToggled: on => NewsService.set("facts", on)
    }
    CustomizerNote { visible: card.on && card.cfg.facts !== false; text: qsTr("From \"Did you know\" on Wikipedia's front page, four hours apart at least.") }
    TacticalToggle {
        settingsRow: true
        label: qsTr("Pictures on the Front page widget")
        settingFile: "layout"; settingPath: "news.pictures"
        checked: NewsPage.pictures
        onToggled: on => NewsService.set("pictures", on)
    }
    CustomizerNote { visible: card.on && NewsPage.pictures; text: qsTr("Each story's own picture, fetched from where the story keeps it and only while the widget is on your desktop. Without it Cham stands in. You add the widget under Settings › Desktop › Desktop widgets.") }
    TacticalToggle {
        settingsRow: true
        label: qsTr("The story of the website you're on")
        settingFile: "layout"; settingPath: "news.site"
        checked: card.cfg.site === true
        onToggled: on => NewsService.set("site", on)
    }
    CustomizerNote { text: qsTr("This reads your browser's history here, on this computer, to see which site is open. Only the site's name is sent, to Wikipedia. Private windows are never seen, and sites whose name says bank, mail, health or adult are left out.") }
    TacticalToggle {
        settingsRow: true
        visible: RadioService.enabled
        label: qsTr("Breaking news on the radio")
        settingFile: "layout"; settingPath: "news.breaking"
        checked: card.cfg.breaking !== false
        onToggled: on => NewsService.set("breaking", on)
    }
    CustomizerNote { visible: card.on && RadioService.enabled && card.cfg.breaking !== false; text: qsTr("While the radio plays, new things cut into any station. Max Buffer tells them and hands back.") }
    TacticalToggle {
        settingsRow: true
        label: qsTr("Hello when the desktop starts")
        settingFile: "layout"; settingPath: "news.hello"
        checked: card.cfg.hello !== false
        onToggled: on => NewsService.set("hello", on)
    }

    CustomizerLabel { text: qsTr("What you follow"); font.pixelSize: Theme.sizeRead }
    CustomizerNote { visible: NewsService.sources.length === 0; text: qsTr("Nothing yet. Add a news site by its address, a YouTube channel by its @name, a podcast by its name, somebody on Mastodon (@name@server) or Bluesky, a group on Lemmy (!name@server), a GitHub project by its address, or a topic with a # in front.") }
    Repeater {
        model: NewsService.sources.length      // a number: a changed row stays, and with it the focus and the place on the page
        RowLayout {
            id: row
            required property int index
            readonly property var modelData: NewsService.sources[index] || ({ url: "", name: "" })
            readonly property string wrong: NewsService.errors[modelData.url] || ""
            readonly property string what: modelData.kind === "youtube" ? qsTr("YouTube channel") : modelData.kind === "podcast" ? qsTr("Podcast") : modelData.kind === "social" ? qsTr("Person") : modelData.kind === "game" ? qsTr("Game") : modelData.kind === "project" ? qsTr("Project") : modelData.kind === "topic" ? qsTr("Topic") : modelData.kind === "group" ? qsTr("Group") : qsTr("News site")
            Layout.fillWidth: true
            spacing: 6
            CustomizerLabel { Layout.fillWidth: true; elide: Text.ElideRight; text: (row.wrong ? "[!] " : "") + row.modelData.name + " · " + (row.wrong || row.what); color: row.wrong ? Theme.warning : Theme.text; font.pixelSize: Theme.sizeRead }
            CustomizerChoice {
                visible: NewsService.aloud
                Layout.fillWidth: false
                active: !row.modelData.quiet
                text: row.modelData.quiet ? qsTr("SILENT") : qsTr("SPOKEN")
                hint: row.modelData.quiet ? qsTr("Only a notification. Press to have it read aloud") : qsTr("Read aloud when it comes. Press for only a notification")
                Accessible.name: row.modelData.name + ", " + text
                onPicked: NewsService.silence(row.modelData.url, !row.modelData.quiet)
            }
            CustomizerChoice {
                Layout.fillWidth: false; Layout.minimumWidth: 28
                text: "×"
                hint: qsTr("Stop following %1").arg(row.modelData.name)
                Accessible.name: hint
                onPicked: NewsService.remove(row.modelData.url)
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
                text: qsTr("bbc.com/news, @channel, #topic or a podcast's name")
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
    CustomizerNote { visible: NewsService.ideas.length > 0; text: qsTr("Good ones to start with. Press one to follow it:") }
    Flow {
        Layout.fillWidth: true
        spacing: 6
        visible: NewsService.ideas.length > 0
        CustomizerChoice {
            Layout.fillWidth: false; implicitWidth: captionWidth + 14; implicitHeight: 24
            visible: NewsService.ideas.length > 1
            enabled: !NewsService.finding
            text: NewsService.finding ? qsTr("LOOKING") : qsTr("FOLLOW THEM ALL")
            onPicked: NewsService.follow(NewsService.ideas)
        }
        Repeater {
            model: NewsService.ideas
            CustomizerChoice {
                required property var modelData
                enabled: !NewsService.finding
                Layout.fillWidth: false; implicitWidth: captionWidth + 14; implicitHeight: 24
                text: "+ " + modelData.name
                Accessible.name: qsTr("Follow %1").arg(modelData.name)
                onPicked: NewsService.follow([modelData])
            }
        }
    }

    TacticalToggle {
        Layout.topMargin: 8
        settingsRow: true
        label: qsTr("Read it aloud")
        settingFile: "layout"; settingPath: "news.speak"
        checked: NewsService.aloud
        onToggled: on => NewsService.set("speak", on)
    }
    CustomizerNote { text: NewsService.aloud ? qsTr("New things are read out as they come. Listen on a notification says it again.") : qsTr("New things come silently. Click one, or press Listen on it, to hear it.") }
    ColumnLayout {
        visible: !NewsService.voices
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
        Layout.fillWidth: true
        spacing: 8
        CustomizerFlowPicker {
            showLabel: true; label: qsTr("Voice")
            settingFile: "layout"; settingPath: "news.voice"
            options: [ { v: "max", t: "MAX", hint: qsTr("Quick, American") }, { v: "vera", t: "VERA", hint: qsTr("Warm, American") }, { v: "george", t: "GEORGE", hint: qsTr("Calm, British") }, { v: "isabella", t: "ISABELLA", hint: qsTr("Brisk, British") }, { v: "dad", t: qsTr("DAD"), hint: qsTr("Slow, deep and goofy. He would rather be on the couch") } ]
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
            showLabel: true; label: qsTr("Pop-up while it talks")
            settingFile: "layout"; settingPath: "news.look"
            options: [ { v: "edge", t: qsTr("TALKING EDGE"), hint: qsTr("The voice shakes the edge of the bar, with the words to read along") }, { v: "split", t: qsTr("SPLIT"), hint: qsTr("The glass cracks open and light comes out") }, { v: "words", t: qsTr("INK WORDS"), hint: qsTr("The words themselves, made of ink") }, { v: "eclipse", t: qsTr("ECLIPSE"), hint: qsTr("A dark drop with light around it, no text") }, { v: "pill", t: qsTr("QUIET PILL"), hint: qsTr("Nothing opens: a small line in the middle of the bar") }, { v: "off", t: qsTr("NOTIFICATION"), hint: qsTr("The ordinary notification") } ]
            current: NewsVoice.chosen
            onChose: v => { if (NewsService.set("look", v) && card.on && NewsService.voices && !NewsService.speaking) NewsService.sample() }
        }
        CustomizerNote {
            visible: NewsVoice.chosen !== "off"
            text: qsTr("It opens from the bar in the place of the notification. Click it for the story and to stop the voice.")
                + (!NewsVoice.shaders && ["split", "words", "eclipse"].includes(NewsVoice.chosen) ? " " + qsTr("This look needs a graphics card, so you see the words of Talking edge instead.")
                    : NewsVoice.still && NewsVoice.chosen !== "pill" ? " " + qsTr("With less motion on, it shows only the words.") : NewsVoice.chosen === "words" && InkLevel.off ? " " + qsTr("Ink is switched off, so you see the words of Talking edge.") : "")
        }
        CustomizerFlowPicker {
            showLabel: true; label: qsTr("Loudness of the voice")
            settingFile: "layout"; settingPath: "news.volume"
            options: [ { v: "quiet", t: qsTr("QUIET") }, { v: "normal", t: qsTr("NORMAL") }, { v: "loud", t: qsTr("LOUD") } ]
            current: card.cfg.volume || "normal"
            onChose: v => NewsService.set("volume", v)
        }
        CustomizerChoice {
            enabled: NewsService.live && NewsService.voices && !NewsService.speaking
            text: NewsService.missed.length ? qsTr("CATCH ME UP (%1)").arg(NewsService.missed.length) : qsTr("CATCH ME UP")
            hint: qsTr("Everything you did not hear, in two minutes. It is in the notification list too")
            onPicked: NewsService.catchUp()
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            CustomizerChoice {
                enabled: NewsService.speaking || NewsService.voices && (NewsService.latest.length > 0 || NewsService.updates !== null)
                text: NewsService.speaking ? qsTr("STOP TALKING") : qsTr("READ ME THE LATEST")
                hint: qsTr("The five newest things from everything you follow")
                onPicked: NewsService.speaking ? NewsService.stop() : NewsService.readLatest()
            }
            CustomizerChoice {
                enabled: !NewsService.checking && NewsService.live
                text: NewsService.checking ? qsTr("LOOKING") : qsTr("LOOK NOW")
                onPicked: { NewsService.check(); if (NewsService.withUpdates) UpdatesService.refresh() }
            }
        }
    }
    CustomizerNote { visible: card.on && NewsService.aloud && NewsService.hush !== ""; text: qsTr("Nothing is said by itself now, because %1. New things wait in your notifications.").arg(NewsService.hush) }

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
        CustomizerNote { text: qsTr("It never talks by itself in a call, while you share your screen, in a full-screen game, with Do not disturb on, or while the radio plays. At most %1 things are read at a time; the rest are notifications only. YouTube Shorts are left out.").arg(Lines.MOST_SPOKEN) }
    }
}
