import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../../components/PlainWords.js" as Plain

Rectangle {
    id: ch
    property string text: ""
    readonly property real captionWidth: Math.ceil(caption.implicitWidth)
    property bool active: false
    property string hint: ""
    property int textSize: Theme.sizeText
    property bool segmented: false
    // interactive:false keeps the chip enabled-looking and hoverable (so its hint tooltip can explain why)
    // while gating the action, focus and pressed feedback. enabled:false still disables the whole item.
    property bool interactive: true
    signal picked()

    activeFocusOnTab: enabled && interactive
    Accessible.role: Accessible.Button
    Accessible.name: text.length > 1 || !hint ? text : hint   // glyph-only chips (↺, ✕, ←) are named by their hint
    Accessible.description: hint
    Accessible.selected: active
    Accessible.onPressAction: if (enabled && interactive) picked()
    Keys.onSpacePressed: if (ch.enabled && ch.interactive) picked()
    Keys.onReturnPressed: if (ch.enabled && ch.interactive) picked()
    Keys.onEnterPressed: if (ch.enabled && ch.interactive) picked()
    readonly property bool usable: enabled && interactive
    readonly property bool filled: active && usable   // unavailable: the chosen option is outlined, so its name stays readable
    opacity: usable ? 1 : active ? 0.8 : 0.5
    HintTip { shown: m.containsMouse && (ch.hint.length > 0 || caption.truncated); text: Plain.say(ch.hint || ch.text) }

    // In a layout a chip asks for its whole caption and is never narrower than its longest word; past that the caption
    // wraps and the chip grows taller, so larger text or a narrow panel never cuts it off.
    readonly property real captionPad: 8
    Layout.fillWidth: true
    Layout.preferredWidth: Math.max(24, ch.implicitWidth, ch.captionWidth + ch.captionPad)
    Layout.minimumWidth: Math.max(24, Math.ceil(longestWord.advanceWidth) + ch.captionPad)
    Layout.minimumHeight: Math.ceil(caption.implicitHeight) + 4
    TextMetrics {
        id: longestWord
        font: caption.font
        text: Plain.say(ch.text).split(/\s+/).reduce((a, b) => b.length > a.length ? b : a, "")
    }
    implicitHeight: ch.segmented ? 26 : 30
    radius: Theme.corner(ch.segmented ? 4 : 5)
    color: filled ? Theme.signal
         : active ? Theme.elevated
         : (m.pressed && ch.enabled && ch.interactive ? Theme.surface
         : m.containsMouse ? Theme.elevated
         : (ch.segmented ? "transparent" : Theme.base))
    border.width: ch.segmented ? ((ch.activeFocus || !ch.usable && ch.active) && !ch.filled ? 1 : 0) : (activeFocus || !filled ? 1 : 0)
    border.color: activeFocus ? (filled ? Theme.text : Theme.signal) : active && !usable ? Theme.textSecondary : Theme.outline

    CustomizerLabel {
        id: caption
        anchors.fill: parent
        anchors.leftMargin: ch.captionPad / 2
        anchors.rightMargin: ch.captionPad / 2
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WordWrap
        elide: Text.ElideRight      // last resort, for callers that set a fixed size
        text: Plain.say(ch.text)
        color: ch.filled ? Theme.base : ch.active ? Theme.text : Theme.textSecondary   // interactive label: textSecondary, not muted (contrast)
        font.pixelSize: ch.textSize
        font.weight: ch.active ? Font.Bold : Font.Medium
    }
    // Hover stays live for an interactive:false chip, so its hint tooltip can explain why it is unavailable.
    // Clicking / keys only act when enabled && interactive; the original public API is unchanged.
    MouseArea {
        id: m
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: ch.enabled && ch.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (!ch.enabled || !ch.interactive) return
            ch.forceActiveFocus(Qt.MouseFocusReason)
            ch.picked()
        }
    }
}
