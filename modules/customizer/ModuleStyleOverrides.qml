pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../bar/ModuleCatalog.js" as Catalog
import "../../services/state/ModuleStyle.js" as MS

// ModuleStyleOverrides — what still wins over the shared style inside a scope: per-module overrides and, for a
// wider scope, bar or section tiers. Each row resets to shared; the header clears every one in the scope.
ColumnLayout {
    id: ov
    required property var ctx
    required property var scope
    required property string scopeName
    readonly property var found: MS.overrides(ShellState.geometry, ShellState.layout, scope)
    readonly property var rows: found.tiers.map(t => ({ tier: t.tier, barId: t.barId, section: t.section, keys: t.keys, mk: "" }))
        .concat(found.modules.map(m => ({ tier: "module", mk: m.mk, keys: m.keys })))
    property bool showAll: false
    readonly property var keyNames: ({ fill: qsTr("fill"), border: qsTr("border"), stepShape: qsTr("step shape"), stepShow: qsTr("what the step does"), borderSize: qsTr("thickness"),
                                       borderColor: qsTr("colour"), cornerRadius: qsTr("rounding"), chamferSize: qsTr("corner cut"), buttonStyle: qsTr("button style") })

    function title(r) {
        if (r.tier === "bar") return qsTr("%1 BAR").arg(r.barId.toUpperCase())
        if (r.tier === "section") return qsTr("%1 · %2").arg(r.barId.toUpperCase()).arg(r.section.toUpperCase())
        const p = r.mk.split(".")
        return Catalog.label(p[2] || "") + "  " + (p[0] === "corner" ? qsTr("CORNER") : p[0].toUpperCase() + " · " + p[1].toUpperCase())
    }
    function resetRow(r) {
        ov.ctx.risky(qsTr("Reset %1 to shared style").arg(title(r)), () => ShellState.editModuleStyle((G, L) => {
            if (r.tier === "module") return { layout: MS.resetModule(L, r.mk) }
            const unset = {}
            r.keys.forEach(k => unset[k] = undefined)
            return MS.apply(G, L, { kind: r.tier, barId: r.barId, section: r.section }, unset)
        }))
    }
    function clearAll() {
        ov.ctx.risky(qsTr("Clear overrides in %1").arg(ov.scopeName), () => ShellState.editModuleStyle((G, L) => MS.clearOverrides(G, L, ov.scope)))
    }

    Layout.fillWidth: true
    spacing: 4

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        CustomizerLabel {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: ov.found.count === 0 ? qsTr("Every module here follows this style.")
                : ov.found.count === 1 ? qsTr("One thing here keeps its own style.")
                : qsTr("%1 things here keep their own style.").arg(ov.found.count)
            color: Theme.textSecondary
            font.pixelSize: Theme.sizeText
        }
        CustomizerChoice {
            visible: ov.found.count > 0
            Layout.fillWidth: false
            implicitWidth: captionWidth + 20
            text: qsTr("CLEAR ALL")
            hint: qsTr("Remove every own style in %1, so all of it looks the same").arg(ov.scopeName)
            onPicked: ov.clearAll()
        }
    }
    Repeater {
        model: ov.showAll ? ov.rows : ov.rows.slice(0, 6)
        RowLayout {
            id: line
            required property var modelData
            Layout.fillWidth: true
            spacing: 6
            Rectangle {
                implicitWidth: badge.implicitWidth + 10
                implicitHeight: 18
                radius: Theme.corner(3)
                color: "transparent"
                border.width: 1
                border.color: Theme.textSecondary
                Accessible.ignored: true
                CustomizerLabel {
                    id: badge
                    anchors.centerIn: parent
                    text: line.modelData.tier === "module" ? qsTr("OWN STYLE") : line.modelData.tier === "bar" ? qsTr("WHOLE BAR") : qsTr("SECTION")
                    color: Theme.textSecondary
                    font.pixelSize: Theme.sizeSm
                }
            }
            CustomizerLabel {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: ov.title(line.modelData) + "  " + line.modelData.keys.map(k => ov.keyNames[k] || k).join(", ")
                color: Theme.text
                font.pixelSize: Theme.sizeText
            }
            CustomizerChoice {
                Layout.fillWidth: false
                implicitWidth: captionWidth + 16
                implicitHeight: 26
                text: qsTr("FOLLOW THE OTHERS")
                hint: qsTr("Remove its own style, so it looks like the rest")
                Accessible.name: qsTr("Reset %1 to shared style").arg(ov.title(line.modelData))
                onPicked: ov.resetRow(line.modelData)
            }
        }
    }
    CustomizerChoice {
        visible: ov.rows.length > 6
        Layout.fillWidth: false
        implicitWidth: captionWidth + 20
        text: ov.showAll ? qsTr("SHOW FEWER") : qsTr("SHOW %1 MORE").arg(ov.rows.length - 6)
        onPicked: ov.showAll = !ov.showAll
    }
}
