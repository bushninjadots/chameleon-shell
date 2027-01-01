pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../bar/ModuleCatalog.js" as Catalog
import "../../services/state/ModuleStyle.js" as MS

// ModuleStyleCard — BAR › STYLE: style many modules at once. Pick a scope, set border, thickness, colour, fill
// and radius in a draft (previewed here), then APPLY writes the scope's shared tier (global, a bar, a section, or
// the picked modules), never each module. Overrides that still win are listed below with reset controls.
CustomizerCard {
    id: card
    required property var ctx
    title: "Bar and island style"
    searchWords: "stepped steps border shape fill rounding"
    badge: (scopeSel.count === 1 ? qsTr("1 module") : qsTr("%1 modules").arg(scopeSel.count)) + " · " + (card.val("border") || "hairline").toUpperCase()
    description: "The look of the bars themselves and of their islands: pick a bar or one part of it, set the style, then press Apply. For the pills inside, use Bar › Modules: one at a time, or All modules at once."

    LinesOffNote { part: "bar" }

    property var draft: ({})
    readonly property bool dirty: Object.keys(draft).length > 0
    readonly property var scope: scopeSel.scope
    onScopeChanged: draft = ({})

    // the value this scope shares now: its own tier, or what it inherits
    function shared(k) {
        const G = ShellState.geometry, L = ShellState.layout, s = card.scope
        if (s.kind === "all") return (G.global || {})[k]
        if (s.kind === "bar") return MS.value(G, L, s.barId, "", k)
        if (s.kind === "section") return MS.value(G, L, s.barId, s.barId + "." + s.section + ".x", k)
        const mk = s.modules[0]
        return mk ? ShellState.resolve(MS.barOf(mk.split(".")[0]), mk, k) : (G.global || {})[k]
    }
    function val(k) { return draft[k] !== undefined ? draft[k] : shared(k) }
    function setDraft(k, v) { const d = Object.assign({}, draft); d[k] = v; draft = d }
    function dropDraft(k) { const d = Object.assign({}, draft); delete d[k]; draft = d }
    function apply() {
        if (!dirty || scope.kind === "selected" && !scope.modules.length) return
        const patch = {}
        for (const k of Object.keys(draft)) patch[k] = draft[k] === "" ? undefined : draft[k]   // AUTO = inherit
        const s = scope
        card.ctx.risky(qsTr("Bar and island style · %1").arg(scopeSel.name), () => ShellState.editModuleStyle((G, L) => MS.apply(G, L, s, patch)))
        draft = ({})
    }

    ModuleStyleScope { id: scopeSel; defaultBar: card.ctx.barId || "top" }

    // live preview of the draft on three sample modules
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 52
        radius: Theme.corner(6)
        color: Theme.base
        border.width: 1
        border.color: Theme.outline
        Accessible.role: Accessible.Graphic
        Accessible.name: qsTr("Preview: %1 border, %2 px, %3 fill").arg(card.val("border") || "hairline").arg(card.val("borderSize") ?? 1).arg(card.val("fill") || "solid")
        Row {
            anchors.centerIn: parent
            spacing: 8
            Repeater {
                model: [qsTr("Clock"), qsTr("Network"), qsTr("Volume")]
                AdaptiveContainer {
                    id: sample
                    required property string modelData
                    width: label.implicitWidth + 24
                    height: 28
                    chassisProfile: "island"
                    fillMode: card.val("fill") || "solid"
                    borderMode: card.val("border") || "hairline"
                    borderColorName: card.val("borderColor") || ""
                    borderSize: Number(card.val("borderSize") ?? 1)
                    radius: Number(card.val("cornerRadius") ?? 4)
                    chamfer: Number(card.val("chamferSize") ?? 0)
                    panelOpacity: 0.92
                    CustomizerLabel { id: label; anchors.centerIn: parent; text: sample.modelData; color: Theme.text; font.pixelSize: Theme.sizeRead }
                }
            }
        }
    }

    CustomizerFlowPicker {
        Layout.fillWidth: true
        showLabel: true
        label: qsTr("Button style")
        options: Catalog.styleOptions.buttonStyle
        current: card.val("buttonStyle") || ""
        onChose: v => card.setDraft("buttonStyle", v)
    }
    CustomizerLabel { text: qsTr("Border style"); color: Theme.textSecondary; font.pixelSize: Theme.sizeText }
    GridLayout {
        Layout.fillWidth: true
        columns: 4
        rowSpacing: 3
        columnSpacing: 3
        Repeater {
            model: Catalog.styleOptions.border.filter(o => o.v !== "")
            CustomizerChoice {
                required property var modelData
                Layout.fillWidth: true
                text: modelData.t
                active: (card.val("border") || "hairline") === modelData.v
                onPicked: card.setDraft("border", modelData.v)
            }
        }
    }
    Repeater {
        model: Catalog.stepStyles
        CustomizerFlowPicker {
            required property var modelData
            Layout.fillWidth: true
            visible: card.val("border") === "stepped"
            showLabel: true
            label: modelData.t
            options: Catalog.styleOptions[modelData.k]
            current: card.val(modelData.k) || modelData.d
            onChose: v => card.setDraft(modelData.k, v)
        }
    }
    CustomizerSlider {
        Layout.fillWidth: true
        label: qsTr("Border thickness")
        enabled: card.val("border") !== "none"
        from: 0; to: 4; step: 1; unit: "px"; displayScale: 1
        value: Number(card.val("borderSize") ?? 1)
        onMoved: v => card.setDraft("borderSize", v)
        resetAction: () => card.dropDraft("borderSize")
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Border colour")
        options: Catalog.styleOptions.borderColor
        current: card.val("borderColor") || ""
        onChose: v => card.setDraft("borderColor", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Fill")
        options: Catalog.styleOptions.fill.filter(o => o.v !== "")
        current: card.val("fill") || "solid"
        onChose: v => card.setDraft("fill", v)
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        CustomizerSlider {
            Layout.fillWidth: true
            label: qsTr("Corner rounding")
            enabled: Number(card.val("cornerRadius") ?? 4) < 99
            from: 0; to: 14; step: 1; unit: "px"; displayScale: 1
            value: Math.min(14, Number(card.val("cornerRadius") ?? 4))
            onMoved: v => card.setDraft("cornerRadius", v)
            resetAction: () => card.dropDraft("cornerRadius")
        }
        CustomizerChoice {
            Layout.fillWidth: false
            implicitWidth: captionWidth + 20
            text: qsTr("Pill")
            hint: qsTr("Fully rounded ends")
            active: Number(card.val("cornerRadius") ?? 4) >= 99
            onPicked: card.setDraft("cornerRadius", active ? 4 : 999)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 6
        CustomizerChoice {
            Layout.fillWidth: true
            enabled: card.dirty && (card.scope.kind !== "selected" || card.scope.modules.length > 0)
            active: enabled
            text: qsTr("Apply to %1").arg(scopeSel.name.toUpperCase())
            hint: card.scope.kind === "selected" ? qsTr("Writes these modules' own style")
                : qsTr("Writes the shared style of %1 modules; nothing is set per module").arg(scopeSel.count)
            onPicked: card.apply()
        }
        CustomizerChoice {
            Layout.fillWidth: false
            implicitWidth: captionWidth + 20
            enabled: card.dirty
            text: qsTr("Discard")
            hint: qsTr("Drop the draft and show the current style")
            onPicked: card.draft = ({})
        }
    }

    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.hairline; Accessible.ignored: true }
    ModuleStyleOverrides { ctx: card.ctx; scope: card.scope; scopeName: scopeSel.name }
}
