pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../../services/theme/Oklch.js" as OK

CustomizerCard {
    id: card
    title: qsTr("Colour finish")
    description: qsTr("Preview the current wallpaper with and without a border. Apply keeps your border, geometry and opacity settings.")
    property string draft: ""
    readonly property string styleName: draft || Theme.colorStyle
    // glass optics has one control, THEME › SHAPE › Glass; the preview shows whatever is set there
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
        text: qsTr("The preview uses your glass optics (%1), set in THEME › SHAPE › Glass.").arg(card.optics.toUpperCase())
              + " " + (card.optics === "liquid" ? qsTr("Liquid Glass refracts live screen content (rim-only) on glass and tinted shell surfaces. Solid and frameless surfaces keep their fill.")
                                                : qsTr("Prism glass controls the rim there too."))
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
