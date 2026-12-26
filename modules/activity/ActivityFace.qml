pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.bar as Bar
import qs.modules.island as Island

// ActivityFace — one activity pop-up, drawn from ActivityPresence.view: a picture or sign, a title with a line under it,
// and what counts on the right. Every event uses the same three places, so any of them reads at a glance.
//   slim  one line (what goes on for a while, and the pill bars, which are as high as the bar)
// It says how much room it wants (implicitWidth / implicitHeight, up to maxW); the host gives it that and moves.
Item {
    id: face
    property var view: null
    property bool slim: false
    property real maxW: 420
    property bool hovered: false
    property bool strip: false             // slim music is the visualiser alone, or under the line being sung (a notch)
    property string output: ""
    readonly property bool visual: v.mode === "media" && ActivityService.visualiser !== "off"
    readonly property bool bare: visual && slim && strip && !v.sung
    readonly property real visualH: !visual || (slim && !strip) ? 0 : (slim && v.sung ? 12 : 20) + (ActivityService.visualiser !== "tracker" ? 0 : slim ? 8 : 24)     // the tracker's fan needs height
    readonly property real wordsH: bare ? 0 : slim ? Math.max(18, titleT.implicitHeight) : Math.max(36, words.implicitHeight)
    signal stopped(); signal jumped(string address); signal dismissed()

    readonly property var v: view || ({ mode: "", icon: "bell", image: "", tone: "", title: "", sub: "", trail: "", meter: -1, ring: -1, level: -1, more: 0, note: null, playing: false, dim: false })
    readonly property color toneColor: v.tone === "warning" ? Theme.warning : v.tone === "nominal" ? Theme.nominal : Theme.text
    readonly property bool hasMeter: v.meter >= 0
    readonly property var buttons: v.mode !== "notify" || !v.note || slim ? [] : (v.note.actions || []).filter(a => a.id !== "default" && a.label).slice(0, 2)

    readonly property real leadW: slim ? 14 : 36
    readonly property real gap: slim ? 8 : 10
    readonly property real sideW: side.width > 0 ? side.width + gap : 0
    readonly property real textMax: Math.max(60, maxW - leadW - gap - sideW)
    readonly property real textMin: slim ? 60 : hasMeter ? 200 : 120
    readonly property real titleW: Math.ceil(titleM.advanceWidth) + 2 + (inlineTrail ? trailM.advanceWidth + 12 : 0)
    readonly property bool twoLines: !slim && v.mode === "notify" && subM.advanceWidth > textMax
    // with a meter the number stands at the end of the title, over the end of the bar; otherwise it is large, on its own
    readonly property bool inlineTrail: hasMeter && !slim
    implicitWidth: bare ? Math.min(maxW, 240) : visual && slim && strip ? maxW : leadW + gap + sideW + Math.min(textMax, Math.max(textMin, titleW, slim || hasMeter ? 0 : Math.ceil(subM.advanceWidth) + 2))
    implicitHeight: wordsH + visualH + (wordsH > 0 && visualH > 0 ? 6 : 0)

    TextMetrics { id: titleM; font: titleT.font; text: face.v.title }
    TextMetrics { id: subM; font: subT.font; text: face.v.sub }
    TextMetrics { id: trailM; font: trailInline.font; text: face.v.trail }

    // one event taking over from another: the new words come up in place of the old ones
    readonly property string key: v.mode + "|" + (v.note ? v.note.id : v.mode === "media" ? v.title : "")
    onKeyChanged: if (visible && Theme.animMs(100) > 0) arrive.restart()
    ParallelAnimation {
        id: arrive
        NumberAnimation { target: body; property: "opacity"; from: 0; to: 1; duration: Theme.animMs(180); easing.type: Easing.OutCubic }
        NumberAnimation { target: rise; property: "y"; from: 5; to: 0; duration: Theme.animMs(200); easing.type: Easing.OutCubic }
    }

    Item {
        id: body
        visible: !face.bare
        width: parent.width; height: face.visualH > 0 ? face.wordsH : parent.height
        transform: Translate { id: rise }

        ActivitySign { id: sign; view: face.v; slim: face.slim; tone: face.toneColor; width: face.leadW; height: width; anchors.verticalCenter: parent.verticalCenter }

        Column {
            id: words
            x: face.leadW + face.gap
            width: Math.max(0, parent.width - x - face.sideW)
            anchors.verticalCenter: parent.verticalCenter
            spacing: face.hasMeter ? 8 : 2
            Item {
                width: parent.width; height: titleT.implicitHeight
                ChamLabel {
                    id: titleT
                    width: parent.width - (face.inlineTrail ? trailInline.implicitWidth + 10 : 0)
                    text: face.v.title; elide: Text.ElideRight; maximumLineCount: 1
                    font.pixelSize: face.slim ? Theme.sizeMd : Theme.sizeLg; font.letterSpacing: 0
                    font.weight: face.slim ? Font.Medium : Font.DemiBold
                    color: face.v.tone === "warning" ? Theme.warning : Theme.text
                }
                ChamLabel {
                    id: trailInline
                    visible: face.inlineTrail
                    anchors { right: parent.right; baseline: titleT.baseline }
                    text: face.v.trail; font.pixelSize: Theme.sizeLg; font.letterSpacing: 0
                    color: face.v.dim ? Theme.textSecondary : Theme.text
                }
            }
            ChamLabel {
                id: subT
                visible: !face.slim && !face.hasMeter && text !== ""
                width: parent.width
                text: face.v.sub
                wrapMode: face.twoLines ? Text.Wrap : Text.NoWrap; maximumLineCount: face.twoLines ? 2 : 1; elide: Text.ElideRight
                font.pixelSize: Theme.sizeRead; font.weight: Font.Normal; font.letterSpacing: 0; color: Theme.textSecondary
            }
            Item {     // the track; its fill slides, so moving it lays nothing out
                visible: face.hasMeter && !face.slim
                width: parent.width; height: 4; clip: true
                Rectangle { anchors.fill: parent; radius: height / 2; color: Theme.hairline }
                Rectangle {
                    width: parent.width; height: parent.height; radius: height / 2
                    color: face.v.dim ? Theme.muted : face.v.mode === "volume" ? Theme.signal : Theme.nominal
                    x: -width * (1 - Math.max(0, face.v.meter))
                    Behavior on x { enabled: face.visible && face.width > 0; NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
                }
            }
        }

        Row {
            id: side
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 8
            ChamLabel {     // the number that counts, large
                visible: text !== "" && !face.inlineTrail
                anchors.verticalCenter: parent.verticalCenter
                text: face.v.trail; font.letterSpacing: 0
                font.pixelSize: face.slim ? Theme.sizeMd : Theme.sizeXl; font.weight: face.slim ? Font.DemiBold : Font.Medium
                color: face.v.dim ? Theme.textSecondary : Theme.text
            }
            Island.IslandButton { visible: face.v.mode === "recording"; anchors.verticalCenter: parent.verticalCenter; implicitHeight: face.slim ? 20 : 24; text: qsTr("Stop"); label: qsTr("Stop recording"); onActivated: face.stopped() }
            Island.IslandButton { visible: face.v.mode === "herdr" && Boolean(face.v.jump); anchors.verticalCenter: parent.verticalCenter; implicitHeight: face.slim ? 20 : 24; text: qsTr("Go there"); onActivated: face.jumped(face.v.jump) }
            Repeater {
                model: face.buttons
                Island.IslandButton {
                    required property var modelData
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined      // no parent while it is taken away
                    width: Math.min(110, implicitWidth); clip: true
                    text: modelData.label
                    onActivated: { NotificationService.invokeAction(face.v.note.id, modelData.id); face.dismissed() }
                }
            }
            ChamLabel { visible: face.v.mode === "notify" && face.v.more > 0; anchors.verticalCenter: parent.verticalCenter; text: qsTr("+%1").arg(face.v.more); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            Item {     // music: it plays; under the pointer, its buttons
                visible: face.v.mode === "media"
                anchors.verticalCenter: parent.verticalCenter
                width: face.slim ? (face.visual && !face.strip ? 64 : face.visual ? 0 : 14) : 80; height: face.slim ? 14 : 24
                Bar.EqBars { anchors { right: parent.right; rightMargin: face.slim ? 0 : 6; verticalCenter: parent.verticalCenter } playing: Boolean(face.v.playing); color: Theme.nominal; visible: !transport.visible && !face.visual }
                Loader { active: face.visual && face.slim && !face.strip; anchors.fill: parent; sourceComponent: ActivityVisual { output: face.output } }
                Row {
                    id: transport
                    visible: !face.slim && face.hovered && MprisService.hasPlayer
                    anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    ActivityIconButton { name: "prev"; label: qsTr("Previous song"); onActivated: MprisService.previous() }
                    ActivityIconButton { name: MprisService.playing ? "pause" : "play"; label: MprisService.playing ? qsTr("Pause") : qsTr("Play"); onActivated: MprisService.togglePlay() }
                    ActivityIconButton { name: "next"; label: qsTr("Next song"); onActivated: MprisService.next() }
                }
            }
            ActivityIconButton { visible: face.v.mode === "notify" && !face.slim; opacity: face.hovered ? 1 : 0.6; anchors.verticalCenter: parent.verticalCenter; name: "close"; label: qsTr("Hide this alert"); onActivated: face.dismissed() }
        }
    }

    Loader {
        active: face.visualH > 0
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: face.visualH
        sourceComponent: ActivityVisual { output: face.output }
    }
}
