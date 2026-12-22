pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell.Services.Mpris
import qs.services
import qs.components
import "ReactorGeom.js" as G

// ReactorBar — the content row laid over the tendril bar (the shader in ReactorFlow draws the body). Its blocks come
// in the user's order and choice (layout.reactor.sections, SYS.CFG › PANELS › MUSIC › Music dial): meta (art, source, title,
// artist, the current lyric line, the heart), transport (controls + dot-waveform seek), vis (a slot the shader fills
// with the spectrum; click cycles its style) and tabs. Each block rises in after the bar is mostly out (host slots by
// position) with opacity, a Translate and a short blur; nothing animates width. Mirrored padding for right corners.
Item {
    id: bar
    required property var host
    property Item visSlot: null
    property Item tabsSlot: null
    readonly property rect visRect: bar.visSlot ? Qt.rect(bar.host.bx + row.x + bar.visSlot.x, bar.host.by + row.y + bar.visSlot.y, bar.visSlot.width, bar.visSlot.height) : Qt.rect(0, 0, 0, 0)
    readonly property rect tabsRect: bar.tabsSlot ? Qt.rect(bar.host.bx + row.x + bar.tabsSlot.x, bar.host.by + row.y + bar.tabsSlot.y, bar.tabsSlot.width, bar.tabsSlot.height) : Qt.rect(0, 0, 0, 0)
    visible: bar.host.c0 > 0.005 || bar.host.c3 > 0.005
    enabled: bar.host.bar > 0.9

    Rectangle {
        x: row.x; width: row.width
        y: 1; height: 1
        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
        Accessible.ignored: true
    }
    PointerInkLayer { anchors.fill: parent; z: 55; active: bar.visible && bar.host.bar > 0.5 }

    component Seg: Item {
        id: seg
        property real v: 0
        property bool leftEdge: false
        opacity: seg.v
        visible: seg.v > 0.005
        transform: Translate { x: (1 - seg.v) * (bar.host.atLeft ? -10 : 10); y: (1 - seg.v) * (bar.host.want ? 8 : 3) }
        layer.enabled: bar.host.animate && seg.v > 0.01 && seg.v < 0.98
        layer.effect: MultiEffect { blurEnabled: true; blurMax: 8; blur: (1 - seg.v) * 0.5 }
    }
    component Btn: Rectangle {
        id: btn
        property string glyph: "play"
        property string label: ""
        property bool on: false
        property bool primary: false
        property bool usable: true                       // false: the player doesn't offer this
        signal activated()
        implicitWidth: btn.primary ? 36 : 30
        implicitHeight: btn.implicitWidth
        radius: btn.primary ? 18 : Theme.corner(7)
        color: btn.primary ? (btnArea.containsMouse ? bar.host.accent2 : Theme.signal)
            : btnArea.containsMouse ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
            : btn.on ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14) : "transparent"
        border.width: btn.primary ? 0 : 1
        border.color: btn.activeFocus ? Theme.signal : btn.on ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.55)
            : btnArea.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16) : "transparent"
        scale: btnArea.pressed ? 0.9 : 1
        Behavior on scale { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
        enabled: btn.usable
        opacity: btn.usable ? 1 : 0.4
        activeFocusOnTab: btn.usable
        Accessible.role: Accessible.Button
        Accessible.name: btn.label
        Accessible.checked: btn.on
        Accessible.onPressAction: btn.activated()
        Keys.onSpacePressed: btn.activated()
        Keys.onReturnPressed: btn.activated()
        ReactorGlyph {
            anchors.centerIn: parent
            width: btn.primary ? 17 : 16
            height: width
            name: btn.glyph
            color: btn.primary ? Theme.base : btn.on ? Theme.signal : btnArea.containsMouse ? Theme.text : Theme.textSecondary
        }
        MouseArea { id: btnArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: btn.activated() }
        ChameleonTooltip { visible: btnArea.containsMouse; delay: 600; text: btn.label }
    }
    component Mono: Text {
        textFormat: Text.PlainText
        color: Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: ReactorState.textSub
        font.features: Theme.fontFeatures
        elide: Text.ElideRight
    }

    // the block that takes the bar's spare room: the lists, else the visualiser, else the last one
    readonly property string filler: ["tabs", "vis"].find(k => bar.host.sections.indexOf(k) >= 0) || bar.host.sections[bar.host.sections.length - 1]
    Component {
        id: metaC
        Seg {                                            // now playing
                RowLayout {
                    id: metaRow
                    anchors.fill: parent
                    spacing: 12
                    // a new track: the cover settles in from a small dip and the title rises into place
                    property real k: 1
                    NumberAnimation { id: trackIn; target: metaRow; property: "k"; from: 0; to: 1; duration: Theme.animMs(420); easing.type: Easing.OutCubic }
                    Connections {
                        target: MprisService
                        function onTitleChanged() { if (bar.host.animate && Theme.animMs(420) > 0) trackIn.restart() }
                    }
                    Rectangle {
                        implicitWidth: 72
                        implicitHeight: 72
                        scale: 0.9 + 0.1 * metaRow.k
                        opacity: 0.35 + 0.65 * metaRow.k
                        radius: Theme.corner(8)
                        border.width: 1
                        border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                        Rectangle {
                            id: artMask
                            anchors.fill: parent
                            anchors.margins: 1
                            radius: parent.radius - 1
                            visible: false
                            layer.enabled: albumArt.status === Image.Ready
                        }
                        color: Qt.rgba(bar.host.accent.r, bar.host.accent.g, bar.host.accent.b, 0.2)
                        Text {                                   // no cover
                            anchors.centerIn: parent
                            visible: albumArt.status !== Image.Ready
                            text: "♪"
                            color: bar.host.accent
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.sizeXl
                        }
                        Image {
                            id: albumArt
                            anchors.fill: parent
                            source: MprisService.artUrl
                            sourceSize: Qt.size(144, 144)
                            anchors.margins: 1
                            clip: true
                            layer.enabled: status === Image.Ready
                            layer.effect: MultiEffect { maskEnabled: true; maskSource: artMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            visible: status === Image.Ready
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Mono {                               // the source; with several players, a click shows the next one
                                id: sourceLine
                                readonly property bool many: MprisService.players.length > 1
                                Layout.fillWidth: true
                                color: sourceArea.containsMouse || sourceLine.activeFocus ? Theme.text : sourceLine.many ? bar.host.accent : Theme.textSecondary
                                text: (sourceLine.many ? "⇄ " : "") + [G.playerName(MprisService.activePlayer?.identity),
                                       MpdService.isMpd && MpdService.status.length > 0 ? (sourceLine.width < 170 ? qsTr("%1 of %2") : qsTr("Song %1 of %2")).arg(MpdService.status.song + 1).arg(MpdService.status.length) : ""]
                                      .filter(s => s).join(" · ")
                                activeFocusOnTab: sourceLine.many
                                Accessible.role: sourceLine.many ? Accessible.Button : Accessible.StaticText
                                Accessible.name: sourceLine.many ? qsTr("Playing from %1. Show the next player").arg(MprisService.activePlayer?.identity || "") : sourceLine.text
                                Accessible.onPressAction: MprisService.cyclePlayer()
                                Keys.onReturnPressed: MprisService.cyclePlayer()
                                Keys.onSpacePressed: MprisService.cyclePlayer()
                                MouseArea { id: sourceArea; anchors.fill: parent; enabled: sourceLine.many; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: MprisService.cyclePlayer() }
                                ChameleonTooltip { visible: sourceArea.containsMouse; delay: 400; text: qsTr("%1 players open: click for the next one").arg(MprisService.players.length) }
                            }
                            Btn {
                                visible: MpdService.isMpd
                                implicitWidth: 26
                                implicitHeight: 20
                                glyph: MpdService.liked ? "heart" : "heartOff"
                                label: MpdService.liked ? qsTr("Remove from favourites") : qsTr("Add to favourites")
                                on: MpdService.liked
                                radius: 10
                                onActivated: MpdService.toggleLike()
                            }
                        }
                        Text {
                            id: titleLine
                            HoverHandler { id: titleHover }
                            ChameleonTooltip { visible: titleHover.hovered && titleLine.truncated; delay: 400; text: titleLine.text }
                            textFormat: Text.PlainText
                            Layout.fillWidth: true
                            opacity: metaRow.k
                            transform: Translate { y: (1 - metaRow.k) * 10 }
                            // a title too long for one line takes two smaller ones, in the album's place (a lyric keeps its line)
                            readonly property bool two: titleFull.advanceWidth > titleLine.width && !LyricsService.current
                            TextMetrics { id: titleFull; text: MprisService.title; font.family: Theme.fontDisplay; font.pixelSize: ReactorState.textTitle; font.weight: Font.DemiBold }
                            text: MprisService.title
                            color: Theme.text
                            font.family: Theme.fontDisplay
                            font.pixelSize: titleLine.two ? ReactorState.textMain + 1 : ReactorState.textTitle
                            font.weight: Font.DemiBold
                            wrapMode: titleLine.two ? Text.Wrap : Text.NoWrap
                            maximumLineCount: titleLine.two ? 2 : 1
                            elide: Text.ElideRight
                        }
                        Mono {                                   // the artist opens the artist page
                            id: artistLine
                            Layout.fillWidth: true
                            text: MprisService.artist ? MprisService.artist + (artistArea.containsMouse || artistLine.activeFocus ? "  ▸ " + qsTr("About") : "")
                                : (MprisService.hasPlayer ? "" : qsTr("Play a song and it shows up here"))
                            color: artistArea.containsMouse || artistLine.activeFocus ? bar.host.accent : Theme.textSecondary
                            font.underline: artistArea.containsMouse
                            activeFocusOnTab: !!MprisService.artist
                            Accessible.role: MprisService.artist ? Accessible.Link : Accessible.StaticText
                            Accessible.name: MprisService.artist ? qsTr("About %1").arg(MprisService.artist) : artistLine.text
                            Keys.onReturnPressed: bar.host.openShelf("artist")
                            MouseArea { id: artistArea; anchors.fill: parent; enabled: !!MprisService.artist; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bar.host.openShelf("artist") }
                        }
                        Text {
                            textFormat: Text.PlainText
                            Layout.fillWidth: true
                            visible: !titleLine.two
                            text: LyricsService.current || MprisService.album
                            color: LyricsService.current ? bar.host.accent2 : Theme.textSecondary
                            font.family: Theme.font
                            font.pixelSize: ReactorState.textSub
                            elide: Text.ElideRight
                        }
                    }
                }
            }
    }
    Component {
        id: transC
        Seg {                                            // transport + seek
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 6
                    RowLayout {
                        Layout.fillWidth: true
                        Btn { glyph: "shuffle"; label: MprisService.shuffle ? qsTr("Shuffle: on") : qsTr("Shuffle: off"); usable: MprisService.canShuffle; on: MprisService.shuffle; onActivated: MprisService.toggleShuffle() }
                        Item { Layout.fillWidth: true }
                        Btn { glyph: "prev"; label: qsTr("Previous"); usable: MprisService.canPrevious; onActivated: MprisService.previous() }
                        Btn { glyph: MprisService.playing ? "pause" : "play"; primary: true; usable: MprisService.canToggle; label: MprisService.playing ? qsTr("Pause") : qsTr("Play"); onActivated: MprisService.togglePlay() }
                        Btn { glyph: "next"; label: qsTr("Next"); usable: MprisService.canNext; onActivated: MprisService.next() }
                        Item { Layout.fillWidth: true }
                        Btn {
                            readonly property string mode: MprisService.loopStatus === MprisLoopState.Track ? qsTr("this song") : MprisService.loopStatus === MprisLoopState.Playlist ? qsTr("all songs") : qsTr("off")
                            glyph: "loop"
                            usable: MprisService.canLoop
                            label: qsTr("Repeat: %1").arg(mode)
                            on: MprisService.loopStatus !== MprisLoopState.None
                            onActivated: MprisService.cycleLoop()
                        }
                    }
                    ReactorSeek { Layout.fillWidth: true; host: bar.host; opacity: MprisService.canSeek && !MprisService.live ? 1 : 0.35 }
                    RowLayout {
                        Layout.fillWidth: true
                        Mono { text: G.fmt(bar.host.shownPos); color: bar.host.scrubbing ? bar.host.progInk : Theme.text }
                        Mono {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: [MprisService.shuffle ? qsTr("Shuffle") : "", MprisService.loopStatus === MprisLoopState.Track ? qsTr("Repeat one")
                                : MprisService.loopStatus === MprisLoopState.Playlist ? qsTr("Repeat all") : ""].filter(s => s).join(" · ")
                        }
                        Mono { text: MprisService.live ? qsTr("Live") : qsTr("%1 left").arg(G.fmt(Math.max(0, bar.host.len - bar.host.shownPos))) }
                    }
                }
            }
    }
    Component {
        id: visC
        Item {                                           // the shader draws the spectrum here; click cycles its style
                id: vis
                opacity: bar.host.visV
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Visualiser style: %1. Change style").arg(bar.host.visStyle)
                function cycle() { ShellState.set("layout", "reactor.visStyle", G.nextVis(bar.host.visStyle)); flash.restart() }
                Accessible.onPressAction: vis.cycle()
                Keys.onSpacePressed: vis.cycle()
                Keys.onReturnPressed: vis.cycle()
                Timer { id: flash; interval: 1200 }
                Mono {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.bottom
                    anchors.topMargin: -2
                    text: qsTr("Style: %1").arg(G.capital(bar.host.visStyle))
                    opacity: flash.running || visArea.containsMouse || vis.activeFocus ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
                }
                MouseArea { id: visArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: vis.cycle() }
                ChameleonTooltip { visible: visArea.containsMouse; delay: 600; text: qsTr("Click to change the visualiser style") }
            }
    }
    Component {
        id: tabsC
        Seg {
            Rectangle {                                  // a divider when something sits before the tabs
                visible: (parent.leftEdge || false)
                x: bar.host.atLeft ? -8 : parent.width + 7
                y: (parent.height - 72) / 2
                width: 1
                height: 72
                color: Theme.hairline
            }
            ReactorTabs { anchors.fill: parent; host: bar.host }
        }
    }

    RowLayout {
        id: row
        anchors.fill: parent
        // right-hand corners mirror the block order (the first block always sits by the dial) and the margins with
        // it; each block's own content stays left to right
        LayoutMirroring.enabled: !bar.host.atLeft
        LayoutMirroring.childrenInherit: false
        anchors.leftMargin: 66
        anchors.rightMargin: 44
        anchors.topMargin: 12
        anchors.bottomMargin: 12
        spacing: G.SECTION_GAP

        Repeater {
            model: bar.host.sections
            Loader {
                id: slot
                required property int index
                required property string modelData
                readonly property real v: bar.host.slotV(slot.index)
                readonly property bool fills: slot.modelData === bar.filler
                Layout.preferredWidth: G.SECTION_W[slot.modelData]
                Layout.minimumWidth: G.SECTION_MIN[slot.modelData]
                Layout.maximumWidth: slot.fills ? Number.POSITIVE_INFINITY : G.SECTION_W[slot.modelData]
                Layout.fillWidth: true
                Layout.fillHeight: slot.modelData !== "vis"
                Layout.preferredHeight: slot.modelData === "vis" ? 60 : -1
                sourceComponent: ({ meta: metaC, transport: transC, vis: visC, tabs: tabsC })[slot.modelData]
                onLoaded: {
                    if (slot.item.v !== undefined) slot.item.v = Qt.binding(() => slot.v)
                    if (slot.modelData === "tabs" && slot.index > 0) slot.item.leftEdge = true
                }
                Component.onCompleted: { if (slot.modelData === "vis") bar.visSlot = slot; if (slot.modelData === "tabs") bar.tabsSlot = slot }
                Component.onDestruction: { if (bar.visSlot === slot) bar.visSlot = null; if (bar.tabsSlot === slot) bar.tabsSlot = null }
            }
        }
    }
}
