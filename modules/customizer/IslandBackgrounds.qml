pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../bar/ModuleCatalog.js" as Catalog
import "../bar/BarGeometry.js" as Geometry
import "../../components/PlainWords.js" as Plain

// The bar surface, a group of modules, and the panel they open have separate owners.
ColumnLayout {
    id: root
    required property string barId
    property string moduleKey: ""
    property bool single: false
    property bool hasModule: true
    property bool frameless: false
    readonly property var cfg: ShellState.bar(barId) || {}
    readonly property var overrides: ShellState.layout.moduleOverrides || {}
    readonly property string path: "bars." + barId + "."
    readonly property string barFill: ShellState.barValue(barId, "fill") || "solid"
    readonly property string panel: cfg.popoutFill || ""
    readonly property bool individual: moduleKey !== "" && hasModule
    readonly property string key: moduleKey.split(".")[2] || ""
    readonly property var supported: ["clock", "volume", "net", "player", "overview", "weather", "battery", "bento", "herdr"]
    readonly property var sections: ["left", "center", "right"].filter(s => (cfg[s] || []).some(k =>
        !Geometry.ownsIsland(overrides[Catalog.keyOf(barId, s, k)] || {})))
    readonly property var options: [{ v: "", t: qsTr("Same as bar") }, { v: "solid", t: qsTr("Solid") },
        { v: "glass", t: ShellState.theme.glassOptics === "liquid" ? qsTr("Liquid Glass") : qsTr("Glass") }, { v: "tinted", t: qsTr("Tinted") }, { v: "gradient", t: qsTr("Gradient") }]
    Layout.fillWidth: true
    spacing: 4
    visible: individual ? supported.includes(key) : true

    CustomizerLabel {
        visible: !root.individual && root.single && !root.frameless && !ShellState.barInFrame(root.barId)
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: qsTr("This bar is one piece. Choose Islands in Bar › Layout for separate backgrounds, or use Bar › Modules › ✎ for one module.")
        color: Theme.textSecondary
    }
    Repeater {
        model: root.individual || root.single || root.frameless || ShellState.barInFrame(root.barId) ? [] : root.sections
        ColumnLayout {
            id: group
            required property string modelData
            readonly property string value: root.cfg.islandFills?.[modelData] || ""
            Layout.fillWidth: true
            spacing: 3
            CustomizerLabel {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: Plain.say(qsTr("%1 island · %2").arg(group.modelData.toUpperCase()).arg((group.value || root.barFill).toUpperCase()))
            }
            CustomizerFlowPicker {
                label: qsTr("%1 island background").arg(group.modelData)
                options: root.options.concat([{ v: "none", t: qsTr("None") }])
                current: group.value
                onChose: v => ShellState.set("layout", root.path + "islandFills." + group.modelData, v || undefined)
            }
        }
    }
    CustomizerLabel {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: root.individual ? qsTr("Popout background · %1").arg(Catalog.label(root.key)) : qsTr("Default popout background")
    }
    CustomizerFlowPicker {
        label: root.individual ? qsTr("Popout background") : qsTr("Default popout background")
        options: root.individual ? [{ v: "", t: qsTr("Default") }, { v: "bar", t: qsTr("Same as bar") }].concat(root.options.slice(1)) : root.options
        current: root.individual ? root.overrides[root.moduleKey]?.popoutFill || "" : root.panel
        onChose: v => {
            if (root.individual) ShellState.setModule(root.moduleKey, "popoutFill", v || undefined)
            else ShellState.set("layout", root.path + "popoutFill", v || undefined)
        }
    }
    CustomizerLabel {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeText
        text: root.individual ? qsTr("Default follows the bar's own popout background (Bar › Style).")
            : qsTr("Applies to panels opened by modules. For one module, use Bar › Modules › ✎ › Popout background.")
    }
}
