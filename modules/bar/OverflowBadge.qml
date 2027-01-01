pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components
import "./ModuleCatalog.js" as Catalog
import "../../components/PlainWords.js" as Plain

// OverflowBadge — interactive +N badge for fitted notch & expander rows.
// Opens a scrollable overflow view by pointer or keyboard (Enter/Space) and returns focus to +N on close.
Item {
    id: badge
    required property var barWin
    required property var hiddenKeys
    property string sectionPrefix: "overflow"
    property string accentName: ""
    property string textRole: ""
    property bool enabledTrigger: true
    property bool inlinePreview: false
    property bool open: false

    readonly property int count: Array.isArray(hiddenKeys) ? hiddenKeys.length : 0
    readonly property bool hasOverflow: count > 0
    readonly property bool overflowOpen: open && hasOverflow
    readonly property bool isBottom: Boolean(barWin && barWin.isBottom)
    readonly property string barId: barWin && barWin.barId ? barWin.barId : "top"
    readonly property string _notifyKey: "overflow:" + sectionPrefix
    readonly property alias sheetItem: sheetLoader.item

    function syncNotify() {
        if (barWin && typeof barWin.notifyExpander === "function")
            barWin.notifyExpander(badge._notifyKey, badge.overflowOpen)
    }
    function openFromKeyboard() {
        if (!open) shelfFocus.begin()
        toggle()
    }
    function toggle() {
        if (!enabledTrigger || !hasOverflow || Ui.editMode) return
        if (open) close(); else open = true
    }
    function close(restoreFocus) {
        shelfFocus.end()
        if (!open) return
        open = false
        if (restoreFocus !== false) {
            Qt.callLater(() => { if (badge.visible && badge.enabledTrigger) badge.forceActiveFocus(Qt.BacktabFocusReason) })
        }
    }
    ExpanderShelfFocus { id: shelfFocus; bar: badge.barWin; opener: badge; onDismissed: badge.close() }

    function releaseFocus() {
        const parent = badge.parent
        Qt.callLater(() => { if (parent) parent.forceActiveFocus() })
    }
    onOverflowOpenChanged: syncNotify()
    onHasOverflowChanged: {
        if (!hasOverflow && open) open = false
        if (!hasOverflow && badge.activeFocus) releaseFocus()
    }
    onEnabledTriggerChanged: if (!enabledTrigger && badge.activeFocus) releaseFocus()
    Connections {
        target: Ui
        function onEditModeChanged() { if (Ui.editMode && badge.activeFocus) badge.releaseFocus() }
    }
    Connections {
        target: Ui
        function onEditModeChanged() { if (Ui.editMode && badge.open) badge.close(false) }
    }
    Component.onDestruction: {
        if (barWin && typeof barWin.notifyExpander === "function") barWin.notifyExpander(badge._notifyKey, false)
    }

    visible: hasOverflow || activeFocus
    implicitWidth: Math.max(24, lbl.implicitWidth + 10)
    implicitHeight: 24
    // keep eligibility until focus has been handed off, otherwise Qt warns about clearing it on the focused item
    activeFocusOnTab: activeFocus || (visible && enabledTrigger && !Ui.editMode)
    Accessible.role: Accessible.Button
    Accessible.name: "Show " + count + " hidden modules"
    Accessible.checked: open
    Accessible.onPressAction: toggle()
    Keys.onSpacePressed: openFromKeyboard()
    Keys.onReturnPressed: openFromKeyboard()
    Keys.onEnterPressed: openFromKeyboard()
    Keys.onEscapePressed: if (open) close()

    Rectangle {
        anchors.fill: parent
        radius: badge.barWin ? (Number(ShellState.barValue(badge.barWin.barId, "chamferSize")) > 0 ? 0
              : Number(ShellState.barValue(badge.barWin.barId, "cornerRadius")) >= 99 ? 10
              : Math.min(Math.round((Number(ShellState.barValue(badge.barWin.barId, "cornerRadius")) || 8) * 0.6), 6)) : 4
        color: badge.overflowOpen ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
             : (badgeMa.containsMouse || badge.activeFocus) ? Theme.elevated : Theme.surface
        border.width: 1
        border.color: badge.overflowOpen || badge.activeFocus ? Theme.signal : Theme.outline
        BarLabel {
            id: lbl
            anchors.centerIn: parent
            text: "+" + badge.count
            baseColor: badge.overflowOpen || badge.activeFocus ? Theme.signal : Theme.textSecondary
            ignoreTextOverride: true
            font.pixelSize: Theme.sizeXs
            strong: badge.overflowOpen
        }
    }

    MouseArea {
        id: badgeMa
        anchors.fill: parent
        anchors.margins: -3
        enabled: badge.enabledTrigger && !Ui.editMode
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: { badge.forceActiveFocus(Qt.MouseFocusReason); badge.toggle() }
    }

    component OverflowSheet: AdaptiveContainer {
        id: sheet
        readonly property alias closeButton: closeBtn
        readonly property alias listView: overflowFlick
        function focusEntry() { closeBtn.forceActiveFocus(Qt.TabFocusReason) }

        barId: badge.barId
        chassisProfile: "panel"; onBar: true
        useBezelFinish: Boolean(badge.barWin && badge.barWin.bezelMerged)
        edge: badge.isBottom ? "bottom" : "top"
        prismRim: Boolean(badge.barWin && badge.barWin.prismRimOn)
        prismBevel: prismRim
        glassRefract: Boolean(prismRim && fillMode === "glass")
        refractScreen: badge.barWin && badge.barWin.screen ? badge.barWin.screen : null
        implicitWidth: 268
        implicitHeight: Math.min(256, 36 + Math.min(206, overflowCol.implicitHeight + 8) + 12)
        focus: true
        Keys.onEscapePressed: badge.close()

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                BarLabel {
                    text: qsTr("Hidden (%1)").arg(badge.count)
                    baseColor: Theme.textSecondary
                    font.pixelSize: Theme.sizeXs
                    strong: true
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    id: closeBtn
                    width: 24; height: 24; radius: Theme.corner(4)
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: "Close hidden modules"
                    Accessible.onPressAction: badge.close()
                    Keys.onSpacePressed: badge.close()
                    Keys.onReturnPressed: badge.close()
                    Keys.onEnterPressed: badge.close()
                    Keys.onEscapePressed: badge.close()
                    color: closeMa.containsMouse || activeFocus ? Theme.elevated : "transparent"
                    border.width: activeFocus ? 1 : 0
                    border.color: Theme.signal
                    BarLabel { anchors.centerIn: parent; text: "✕"; baseColor: Theme.textSecondary; font.pixelSize: Theme.sizeSm }
                    MouseArea {
                        id: closeMa
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: badge.close()
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.hairline }

            Flickable {
                id: overflowFlick
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(206, overflowCol.implicitHeight + 4)
                contentWidth: width
                contentHeight: overflowCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height
                Keys.onEscapePressed: badge.close()
                Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {
                    contentItem: Rectangle { implicitWidth: 2; color: Theme.textSecondary }
                    visible: overflowFlick.interactive
                    active: visible
                }

                Column {
                    id: overflowCol
                    width: overflowFlick.width - (overflowFlick.interactive ? 6 : 0)
                    spacing: 4
                    Repeater {
                        model: badge.hiddenKeys || []
                        Item {
                            id: ovRow
                            required property string modelData
                            readonly property string src: badge.barWin && typeof badge.barWin.resolveModuleSource === "function"
                                ? badge.barWin.resolveModuleSource(modelData) : ""
                            width: overflowCol.width
                            height: Math.max(28, ovMod.item ? ovMod.item.implicitHeight + 4 : 28)

                            RowLayout {
                                anchors.fill: parent
                                spacing: 8
                                BarLabel {
                                    text: Plain.say(Catalog.label(ovRow.modelData))
                                    baseColor: Theme.muted
                                    font.pixelSize: Theme.sizeXs
                                    Layout.preferredWidth: 112
                                    elide: Text.ElideRight
                                }
                                Item { Layout.fillWidth: true }
                                Loader {
                                    id: ovMod
                                    active: badge.overflowOpen && ovRow.src !== ""
                                    source: active ? Qt.resolvedUrl("../" + ovRow.src) : ""
                                    Layout.alignment: Qt.AlignVCenter
                                    onLoaded: {
                                        if (!item) return
                                        item.barId = badge.barId
                                        item.moduleKey = Catalog.keyOf(badge.barId, badge.sectionPrefix, ovRow.modelData)
                                        item.bar = badge.barWin
                                        item.density = "compact"
                                        if (badge.accentName) item.accentName = badge.accentName
                                        if (badge.textRole) item.textRole = badge.textRole
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Loader {
        active: badge.overflowOpen && !badge.inlinePreview
        sourceComponent: PopupWindow {
            id: popWin
            visible: !shelfFocus.waiting
            grabFocus: shelfFocus.keyboard
            onVisibleChanged: if (!visible && shelfFocus.keyboard && !shelfFocus.waiting) badge.close()
            anchor.item: badge
            anchor.edges: badge.isBottom ? Edges.Top : Edges.Bottom
            anchor.gravity: badge.isBottom ? Edges.Top : Edges.Bottom
            anchor.margins.top: badge.isBottom ? 0 : 6
            anchor.margins.bottom: badge.isBottom ? 6 : 0
            implicitWidth: popSheet.implicitWidth
            implicitHeight: popSheet.implicitHeight
            color: "transparent"
            HyprlandFocusGrab {
                windows: badge.barWin ? [popWin, badge.barWin] : [popWin]
                active: popWin.visible && !shelfFocus.keyboard
                onCleared: badge.close()
            }
            OverflowSheet { id: popSheet; Component.onCompleted: Qt.callLater(popSheet.focusEntry) }
        }
    }

    Loader {
        id: sheetLoader
        active: badge.overflowOpen && badge.inlinePreview
        visible: active
        x: 0; y: badge.height + 4
        sourceComponent: OverflowSheet { id: inlineSheet; Component.onCompleted: Qt.callLater(inlineSheet.focusEntry) }
    }
}
