pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "ChipFit.js" as ChipFit
import "../../components/PlainWords.js" as Plain

// SectionChips — the section strip at the top of a SYS.CFG tab: one section shows at a time (SettingsSection).
// Text tabs with an underline, so they never read as one more option picker. The open section lives in the host
// (ctx.sectionOf / ctx.showSection); a stale or hidden one falls back to the first. Left/Right move between chips.
// When the names do not fit in one row the strip takes a second one instead of shortening them.
Item {
    id: strip
    required property var ctx
    required property string tabId
    property var options: []                 // [{ v, t }]
    readonly property string current: {
        const s = strip.ctx.sectionOf(strip.tabId)
        for (const o of strip.options) if (o.v === s) return s
        return strip.options.length ? strip.options[0].v : ""
    }
    function pick(v) { strip.ctx.showSection(strip.tabId, v); if (strip.ctx.scrollTop) strip.ctx.scrollTop() }

    Layout.fillWidth: true
    implicitHeight: visible ? Math.max(26, row.implicitHeight) : 0
    visible: strip.options.length > 1 && !(strip.ctx && strip.ctx.sidebarSections === true)
    Accessible.role: Accessible.PageTabList
    Accessible.name: qsTr("Sections")

    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.hairline }
    GridLayout {
        id: row
        anchors.fill: parent
        rowSpacing: 2; columnSpacing: 2
        columns: fit.columns
        property int built: 0                 // see CustomizerPicker
        readonly property var fit: {
            row.built
            const need = []
            for (let i = 0; i < rep.count; i++) { const c = rep.itemAt(i); if (c) need.push(c.captionWidth) }
            return ChipFit.fit(need, row.width, 2)
        }
        Repeater {
            id: rep
            model: strip.options
            onItemAdded: row.built++
            Item {
                id: chip
                required property var modelData
                required property int index
                readonly property bool on: strip.current === chip.modelData.v
                function go(d) {
                    const n = strip.options.length, j = (chip.index + d + n) % n
                    strip.pick(strip.options[j].v)
                    const next = rep.itemAt(j)
                    if (next) next.forceActiveFocus(Qt.TabFocusReason)
                }
                readonly property real captionWidth: Math.ceil(caption.implicitWidth) + 4
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: row.fit.cell || chip.captionWidth
                implicitHeight: 26
                activeFocusOnTab: true
                Accessible.role: Accessible.PageTab
                Accessible.name: chip.modelData.t
                Accessible.selected: chip.on
                Accessible.onPressAction: strip.pick(chip.modelData.v)
                Keys.onLeftPressed: chip.go(-1)
                Keys.onRightPressed: chip.go(1)
                Keys.onReturnPressed: strip.pick(chip.modelData.v)
                Keys.onEnterPressed: strip.pick(chip.modelData.v)
                Keys.onSpacePressed: strip.pick(chip.modelData.v)

                Rectangle {
                    radius: Theme.corner(4)
                    anchors.fill: parent
                    color: hov.containsMouse && !chip.on ? Theme.elevated : "transparent"
                    border.width: chip.activeFocus ? 1 : 0
                    border.color: Theme.signal
                }
                Text {
                    id: caption
                    anchors.centerIn: parent
                    width: parent.width - 4
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: Plain.say(chip.modelData.t)
                    color: chip.on ? Theme.text : Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.sizeText; font.weight: chip.on ? Font.Bold : Font.Medium
                    font.letterSpacing: 0.6
                }
                Rectangle {                              // selection underline
                    anchors.bottom: parent.bottom
                    width: parent.width; height: 2
                    color: Theme.signal
                    visible: chip.on
                }
                MouseArea {
                    id: hov
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: strip.pick(chip.modelData.v)
                }
            }
        }
    }
}
