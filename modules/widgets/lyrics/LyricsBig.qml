pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// LyricsBig — one line at a time, as big as its room allows. Between two lines the words come apart into ink and gather as
// the next ones (LyricsInk); at rest they are the real, sharp text. Without ink one line fades into the other.
Item {
    id: big
    required property var host
    readonly property bool centred: host.style === "line"
    readonly property string text: host.at >= 0 && host.at < host.steps.length ? host.steps[host.at].text : ""
    readonly property bool rest: host.at >= 0 && text === ""
    readonly property real max: Theme.sizeXl * (centred ? 3.6 : 9)
    property var spec: null                      // the words that stand: { text, px, x, y, w, h }

    function measure() {
        if (!text || width < 20 || height < 10) return null
        const f = ruler.fit(text, width, height, max)
        return { text: text, px: f.px, w: f.w, h: f.h, x: centred ? Math.round((width - f.w) / 2) : 0, y: Math.round((height - f.h) / 2) }
    }
    function change(soft) {
        const was = spec, next = measure()
        spec = next
        if (soft && host.inked && visible && (was || next) && host.playing) ink.send(was, next)
        else { ink.stop(); if (soft && next) appear.restart() }
    }
    Timer { id: refit; interval: 0; onTriggered: big.change(false) }      // not Qt.callLater: that still calls once this is gone
    onTextChanged: change(true)
    onWidthChanged: refit.restart()
    onHeightChanged: refit.restart()
    onCentredChanged: refit.restart()
    Component.onCompleted: change(false)
    LyricsRuler { id: ruler }

    Text {
        id: words
        visible: big.spec !== null && !ink.busy
        x: big.spec?.x ?? 0; y: big.spec?.y ?? 0; width: big.spec?.w ?? 0
        textFormat: Text.PlainText
        renderType: Text.CurveRendering
        wrapMode: Text.WordWrap
        horizontalAlignment: big.centred ? Text.AlignHCenter : Text.AlignLeft
        text: big.spec?.text ?? ""
        color: big.host.widgetInk.text
        style: big.host.contour ? Text.Outline : Text.Normal
        styleColor: big.host.contourColor
        lineHeight: ruler.leading
        font { family: Theme.fontDisplay; pixelSize: big.spec?.px ?? Theme.sizeXl; weight: Font.ExtraBold; letterSpacing: -(big.spec?.px ?? 0) * 0.02 }
        Accessible.role: Accessible.StaticText
        Accessible.name: text
        NumberAnimation { id: appear; target: words; property: "opacity"; from: 0; to: 1; duration: Theme.animMs(180) }
    }
    LyricsDots {
        visible: opacity > 0
        opacity: big.rest && !ink.busy ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(200) } }
        anchors.verticalCenter: parent.verticalCenter
        x: big.centred ? Math.round((parent.width - width) / 2) : 0
        host: big.host
        part: big.host.part
        size: Math.round(Math.min(Theme.sizeXl, big.height * 0.3))
    }
    LyricsInk { id: ink; anchors.fill: parent; host: big.host; centred: big.centred; leading: ruler.leading }
}
