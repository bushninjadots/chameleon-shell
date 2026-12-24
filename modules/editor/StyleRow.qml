import QtQuick
import qs.services

// StyleRow — one style key in the module inspector: its choices, what it follows when unset, and the reset.
EditorRow {
    id: row
    required property var host           // ModuleInspector
    required property string styleKey
    property string fallback: ""         // what the bar draws when nothing sets the key
    property bool fromBar: false         // the key has no shared tier to name: "Same as bar"
    value: host.styleLabel(styleKey, host.ov[styleKey] || "")
    overridden: host.isOv(styleKey)
    parentText: fromBar ? qsTr("Same as bar") : host.parentTier(styleKey) + " / " + host.styleLabel(styleKey, host.parentVal(styleKey) || fallback)
    resetFn: () => row.host.drop(row.styleKey)
    options: host.styleChoices(styleKey)
}
