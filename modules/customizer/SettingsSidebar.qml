pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../PenBar.js" as PenBar

// SettingsSidebar — left navigation rail for wide SYS.CFG (>= 620 px). Uses Column + explicit anchors
// for the nav tree and icons so dynamic sub-section toggles lay out deterministically with zero overlap.
Rectangle {
    id: sidebar
    required property var host
    required property var panel
    required property var chassis
    required property var posSave

    property alias searchField: sideSearch
    signal searchAccepted()

    readonly property var navItems: [
        { v: "home",    t: "HOME",    icon: "bento"  },
        { v: "bar",     t: "BAR",     icon: "bars"   },
        { v: "look",    t: "STYLE",   icon: "panels" },
        { v: "windows", t: "WINDOWS", icon: "region" },
        { v: "system",  t: "SYSTEM",  icon: "gear"   }
    ]

    function sectionsFor(tabId) {
        if (tabId === "bar") {
            const classic = (ShellState.layout.barStyle || "classic") === "classic"
            return classic
                ? [ { v: "appearance", t: "APPEARANCE" }, { v: "modules", t: "MODULES" },
                    { v: "prism", t: "PRISM" },           { v: "clock", t: "CLOCK" } ]
                : [ { v: "appearance", t: "APPEARANCE" }, { v: "clock", t: "CLOCK" } ]
        }
        if (tabId === "look")    return [ { v: "colour", t: "COLOUR" }, { v: "shape", t: "SHAPE" }, { v: "motion", t: "MOTION" }, { v: "desktop", t: "DESKTOP" } ]
        if (tabId === "windows") return [ { v: "frame", t: "FRAME" },   { v: "layout", t: "LAYOUT" }, { v: "effects", t: "EFFECTS" } ]
        if (tabId === "system")  return [ { v: "screen", t: "SCREEN" }, { v: "reset", t: "RESET" },   { v: "tools", t: "TOOLS" },  { v: "about", t: "ABOUT" } ]
        return []
    }

    function activeSectionOf(tabId) {
        const opts = sectionsFor(tabId)
        if (!opts.length) return ""
        const cur = sidebar.host.sectionOf(tabId)
        for (const o of opts) if (o.v === cur) return cur
        return opts[0].v
    }

    color: Theme.surface
    radius: 7
    border.width: 1
    border.color: Theme.hairline

    Item {
        id: inner
        anchors.fill: parent
        anchors.margins: 10

        // Draggable brand header
        Item {
            id: dragHeader
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: 36

            LineIcon {
                id: gripIcon
                anchors { left: parent.left; top: parent.top; topMargin: 4 }
                name: "grip"
                width: 12
                height: 12
                color: Theme.muted
            }
            CustomizerLabel {
                id: brandTitle
                anchors { left: gripIcon.right; right: parent.right; top: parent.top; leftMargin: 6 }
                text: "SYS.CFG"
                font.pixelSize: Theme.sizeLg
                font.weight: Font.Bold
                color: Theme.text
            }
            CustomizerLabel {
                readonly property string style: ShellState.layout.barStyle || "classic"
                readonly property var pen: PenBar.resolve(ShellState.layout, style)
                anchors { left: parent.left; right: parent.right; top: brandTitle.bottom; topMargin: 2 }
                text: style !== "classic"
                    ? style.toUpperCase() + " · " + String(pen.edge).toUpperCase() + " " + pen.height + "PX"
                    : (sidebar.host.bar().shape || "islands").toUpperCase() + " · BTM " + (ShellState.bar("bottom").mode || "off").toUpperCase()
                color: Theme.muted
                font.pixelSize: Theme.sizeXs
                elide: Text.ElideRight
            }

            DragHandler {
                target: null
                property real startX: 0
                property real startY: 0
                onActiveChanged: {
                    if (active) { startX = sidebar.chassis.x; startY = sidebar.chassis.y }
                    else sidebar.posSave.restart()
                }
                onTranslationChanged: if (active) sidebar.panel.moveTo(startX + translation.x, startY + translation.y)
            }
            TapHandler { onDoubleTapped: sidebar.panel.resetPos() }
            HoverHandler { cursorShape: Qt.SizeAllCursor }
        }

        SettingsSearchField {
            id: sideSearch
            indexRevision: sidebar.panel.indexRev
            compact: true
            anchors { top: dragHeader.bottom; left: parent.left; right: parent.right; topMargin: 10 }
            onAccepted: sidebar.searchAccepted()
        }

        Rectangle {
            id: topRule
            anchors { top: sideSearch.bottom; left: parent.left; right: parent.right; topMargin: 10 }
            height: 1
            color: Theme.hairline
            opacity: 0.7
        }

        // Deterministic Column navigation tree + active sub-sections
        Column {
            id: navTree
            anchors { top: topRule.bottom; left: parent.left; right: parent.right; topMargin: 10 }
            spacing: 4

            Repeater {
                model: sidebar.navItems
                Column {
                    id: catGroup
                    required property var modelData
                    readonly property bool selected: sidebar.host.activeTab === modelData.v
                    readonly property var subOpts: catGroup.selected ? sidebar.sectionsFor(modelData.v) : []
                    readonly property string activeSub: catGroup.selected ? sidebar.activeSectionOf(modelData.v) : ""
                    width: navTree.width
                    spacing: 3

                    Rectangle {
                        id: catRow
                        width: catGroup.width
                        height: 30
                        radius: 6
                        color: catGroup.selected
                             ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14)
                             : (catHov.containsMouse ? Theme.elevated : "transparent")
                        border.width: catGroup.selected || catRow.activeFocus ? 1 : 0
                        border.color: catRow.activeFocus ? Theme.signal : Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.45)

                        activeFocusOnTab: true
                        Accessible.role: Accessible.PageTab
                        Accessible.name: catGroup.modelData.t
                        Accessible.selected: catGroup.selected
                        Accessible.onPressAction: { Ui.settingsTab = catGroup.modelData.v; sidebar.panel.scrollTop() }
                        Keys.onReturnPressed: { Ui.settingsTab = catGroup.modelData.v; sidebar.panel.scrollTop() }
                        Keys.onEnterPressed:  { Ui.settingsTab = catGroup.modelData.v; sidebar.panel.scrollTop() }
                        Keys.onSpacePressed:  { Ui.settingsTab = catGroup.modelData.v; sidebar.panel.scrollTop() }

                        Rectangle {
                            id: activeBar
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 5 }
                            width: 2
                            height: 14
                            radius: 1
                            color: Theme.signal
                            visible: catGroup.selected
                        }

                        LineIcon {
                            id: catIcon
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 12 }
                            name: catGroup.modelData.icon
                            width: 13
                            height: 13
                            color: catGroup.selected ? Theme.signal : Theme.textSecondary
                        }

                        CustomizerLabel {
                            anchors { left: catIcon.right; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 9; rightMargin: 8 }
                            text: catGroup.modelData.t
                            color: catGroup.selected ? Theme.text : Theme.textSecondary
                            font.pixelSize: Math.max(11, Theme.sizeRead)
                            font.weight: catGroup.selected ? Font.Bold : Font.Medium
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: catHov
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Ui.settingsTab = catGroup.modelData.v
                                sidebar.panel.scrollTop()
                            }
                        }
                    }

                    Column {
                        id: subCol
                        visible: catGroup.selected && catGroup.subOpts.length > 0
                        x: 16
                        width: catGroup.width - 16
                        spacing: 2

                        Repeater {
                            model: catGroup.subOpts
                            Rectangle {
                                id: subRow
                                required property var modelData
                                readonly property bool subOn: catGroup.activeSub === modelData.v
                                width: subCol.width
                                height: 24
                                radius: 5
                                color: subOn ? Theme.base : (subHov.containsMouse ? Theme.elevated : "transparent")
                                border.width: subOn || subRow.activeFocus ? 1 : 0
                                border.color: subRow.activeFocus ? Theme.signal : Theme.hairline

                                activeFocusOnTab: true
                                Accessible.role: Accessible.PageTab
                                Accessible.name: subRow.modelData.t
                                Accessible.selected: subRow.subOn
                                Keys.onReturnPressed: { sidebar.host.showSection(catGroup.modelData.v, subRow.modelData.v); sidebar.panel.scrollTop() }
                                Keys.onSpacePressed:  { sidebar.host.showSection(catGroup.modelData.v, subRow.modelData.v); sidebar.panel.scrollTop() }

                                Rectangle {
                                    id: subDot
                                    anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 8 }
                                    width: 4
                                    height: 4
                                    radius: 2
                                    color: subRow.subOn ? Theme.signal : Theme.muted
                                    opacity: subRow.subOn ? 1.0 : 0.45
                                }

                                CustomizerLabel {
                                    anchors { left: subDot.right; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 7; rightMargin: 6 }
                                    text: subRow.modelData.t
                                    color: subRow.subOn ? Theme.text : Theme.textSecondary
                                    font.pixelSize: Math.max(11, Theme.sizeSm)
                                    font.weight: subRow.subOn ? Font.DemiBold : Font.Normal
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: subHov
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        sidebar.host.showSection(catGroup.modelData.v, subRow.modelData.v)
                                        sidebar.panel.scrollTop()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Session actions footer anchored cleanly to bottom
        ColumnLayout {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            spacing: 6

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline; opacity: 0.7 }

            CustomizerChoice {
                visible: ShellState.sessionChanges > 0
                text: "UNDO " + ShellState.sessionChanges
                hint: "Undo every change made since you opened settings"
                Accessible.name: qsTr("Undo this session's changes")
                implicitHeight: 26
                onPicked: sidebar.host.revertSession()
            }

            Rectangle {
                visible: sidebar.host.changedCount > 0 && ShellState.sessionChanges === 0
                Layout.fillWidth: true
                implicitHeight: 22
                radius: 5
                color: Theme.base
                border.width: 1
                border.color: Theme.hairline
                CustomizerLabel {
                    anchors.centerIn: parent
                    text: sidebar.host.changedCount + " MODIFIED"
                    color: Theme.signal
                    font.pixelSize: Theme.sizeXs
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                CustomizerChoice {
                    text: "EDIT BAR"
                    active: Ui.editMode
                    hint: "Toggle bar editing and drag modules between sections"
                    implicitHeight: 26
                    onPicked: Ui.editMode = !Ui.editMode
                }
                CustomizerChoice {
                    text: "ADVANCED"
                    active: Ui.settingsAdvanced
                    hint: "Expand advanced options inside each section"
                    implicitHeight: 26
                    onPicked: Ui.settingsAdvanced = !Ui.settingsAdvanced
                }
            }
        }
    }
}
