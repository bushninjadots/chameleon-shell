import QtQuick
import qs.services

// Tabular monospace label used by every bar module.
// Honors per-module `textRole` overrides set in LiveBarEditor when present on an ancestor Module.
Text {
    textFormat: Text.PlainText
    property bool strong: false
    property bool ignoreTextOverride: false
    property color baseColor: Theme.text
    readonly property string _modTextRole: {
        let p = parent
        for (let i = 0; i < 12 && p; i++) {   // deep enough for nested notch/ear labels (HerdrModule)
            if (p.textRole !== undefined) return String(p.textRole || "")
            p = p.parent
        }
        return ""
    }
    color: (!ignoreTextOverride && _modTextRole.length > 0) ? Theme.namedColor(_modTextRole, baseColor) : baseColor
    font.family: Theme.font
    font.features: Theme.fontFeatures
    font.pixelSize: Theme.sizeMd
    font.weight: strong ? Font.Bold : Font.Medium
    font.letterSpacing: 0.5
    verticalAlignment: Text.AlignVCenter
}
