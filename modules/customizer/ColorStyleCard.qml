pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../../services/theme/Oklch.js" as OK

CustomizerCard {
    id: card
    title: qsTr("Colour finish")
    description: qsTr("How strongly the wallpaper's colours show. Pick one to preview it, then press APPLY. Your borders, corners and opacity stay.")
    property string draft: ""
    readonly property string styleName: draft || Theme.colorStyle
    // glass optics has one control, THEME › CORNERS & GLASS › Shell glass; the preview shows whatever is set there
    readonly property string optics: ShellState.theme.glassOptics || "refract"
    readonly property bool dirty: styleName !== Theme.colorStyle
    function applyDraft() {
        if (draft) ShellState.set("theme", "colorStyle", draft)
        draft = ""
    }
    badge: dirty ? qsTr("PREVIEW") : qsTr("LIVE")
    CustomizerFlowPicker {
        label: qsTr("Colour finish")
        options: OK.STYLES.map(v => ({ v: v, t: v.toUpperCase() }))
        current: card.styleName
        onChose: v => card.draft = v
    }
    ColorStylePreview { styleName: card.styleName; optics: card.optics }
    CustomizerLabel {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeRead
        text: qsTr("The preview uses your glass optics (%1), set in THEME › CORNERS & GLASS › Shell glass.").arg(card.optics.toUpperCase())
              + " " + (card.optics === "liquid" ? qsTr("LIQUID bends what is on screen at the rim of glass and tinted panels. Solid and frameless ones keep their fill.")
                                                : qsTr("The coloured rim is switched there too."))
    }
    RowLayout {
        Layout.fillWidth: true
        CustomizerChoice {
            text: qsTr("CANCEL")
            enabled: card.dirty
            onPicked: card.draft = ""
        }
        CustomizerChoice {
            text: qsTr("APPLY")
            enabled: card.dirty
            active: card.dirty
            onPicked: card.applyDraft()
        }
    }
}
