pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

ColumnLayout {
    id: root
    required property string moduleKey
    required property var overrides

    readonly property var styleFields: [
        { key: "fill", label: qsTr("Background") },
        { key: "opacity", label: qsTr("Opacity") },
        { key: "border", label: qsTr("Outline") },
        { key: "borderSize", label: qsTr("Outline width") },
        { key: "borderColor", label: qsTr("Outline color") },
        { key: "shapeOverride", label: qsTr("Shape") },
        { key: "cornerRadius", label: qsTr("Corner radius") },
        { key: "chamferSize", label: qsTr("Chamfer size") },
        { key: "chamferAngle", label: qsTr("Chamfer angle") },
        { key: "skewAngle", label: qsTr("Skew angle") },
        { key: "accent", label: qsTr("Accent") },
        { key: "textColor", label: qsTr("Text color") },
        { key: "density", label: qsTr("Density") },
        { key: "padX", label: qsTr("Padding") }
    ]
    readonly property var customFields: styleFields.filter(field => overrides[field.key] !== undefined)
    Layout.fillWidth: true
    spacing: 4

    RowLayout {
        Layout.fillWidth: true
        EditorLabel {
            text: root.customFields.length ? qsTr("Custom module style") : qsTr("Using bar style")
            Layout.fillWidth: true
        }
        EditorChip {
            visible: root.customFields.length > 0
            text: qsTr("Use bar style")
            hint: qsTr("Clear this module’s appearance overrides")
            Layout.fillWidth: false
            implicitWidth: 112
            onPicked: root.useBarStyle()
        }
    }

    EditorLabel {
        visible: root.customFields.length > 0
        text: qsTr("Overrides: %1").arg(root.customFields.map(field => field.label).join(", "))
        color: Theme.textSecondary
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }

    function useBarStyle() {
        if (!moduleKey || !customFields.length) return
        const patch = {}
        for (const field of customFields) patch[field.key] = undefined
        ShellState.setModuleMany(moduleKey, patch)
    }
}
