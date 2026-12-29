pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components
import "../../../components/FileUrl.js" as FileUrl

// CanvasSearchBar — the search bar at the top of the overview: living-ink orb that takes the match's icon, filters, view
// tools, results, and a foot that says what the pointer or the picked window can do.
Item {
    id: bar

    required property Item host
    readonly property bool resultsOpen: host.query.trim().length > 0 || host.searchTab !== "ALL"
    readonly property alias inputFocused: searchInput.activeFocus
    // six rows at a time: the list scrolls just far enough to keep the selected match in view
    readonly property int rows: 6
    property int firstRow: 0
    readonly property int selIdx: host.selIdx
    onSelIdxChanged: firstRow = Math.max(0, Math.min(firstRow, selIdx), selIdx - rows + 1)
    readonly property var visibleMatches: (host.matches || []).slice(firstRow, firstRow + rows)
    readonly property int selRow: Math.max(0, Math.min(selIdx - firstRow, visibleMatches.length - 1))
    property string toolHint: ""                // the hovered or focused tool's one-line explanation
    readonly property var activeMatch: visibleMatches.length > 0
        ? visibleMatches[selRow] : null
    readonly property color accentTint: bar.host.borderless ? Theme.signal : Theme.prismPrimary
    readonly property string modeLabel: host.editMode ? qsTr("Workspaces in one row")
                                      : host.hudOpen ? qsTr("Controls") : qsTr("Workspaces")
    function focusInput() { searchInput.forceActiveFocus(); searchInput.cursorPosition = searchInput.text.length }
    function blurInput() { host.forceActiveFocus() }

    // up to 1100 wide, never wider than the screen allows
    width: Math.max(0, Math.min(1100, parent ? parent.width - 48 : 1100))
    readonly property int windowCount: (host.clients || []).filter(c => c && c.mapped !== false && c.workspace && c.workspace.id > 0).length
    implicitHeight: mainCol.implicitHeight + 18
    // the height without results: the cards are laid out under this, so searching never moves them
    readonly property real restHeight: header.implicitHeight + 42 + hints.implicitHeight + 2 * mainCol.spacing + 18
    height: implicitHeight

    // Translucent darkroom glass container matching InkformStage aesthetic
    MouseArea { anchors.fill: parent; z: -1 }
    Rectangle {
        anchors.fill: parent
        radius: bar.host.borderless ? 0 : Theme.corner(10)
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.68, Math.min(0.84, Theme.glassFloor * 0.92)))
        border.width: bar.host.borderless ? 0 : 1
        border.color: searchInput.activeFocus || bar.resultsOpen
            ? Qt.rgba(bar.accentTint.r, bar.accentTint.g, bar.accentTint.b, 0.36)
            : Qt.rgba(bar.accentTint.r, bar.accentTint.g, bar.accentTint.b, 0.18)

        Rectangle {
            visible: bar.host.borderless
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 2; color: Theme.signal
        }
        Rectangle {
            visible: !bar.host.borderless
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            height: 1; opacity: 0.55
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.5; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } }
        }
        Rectangle {
            visible: !bar.host.borderless
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12 }
            height: 1; opacity: 0.55
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.5; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } }
        }
        Text { visible: !bar.host.borderless && !ShellState.lineless; x: -4; y: -8; text: "+"; color: Theme.muted; opacity: 0.5; font { family: Theme.fontMono; pixelSize: Theme.sizeMd } }
        Text { visible: !bar.host.borderless && !ShellState.lineless; x: -4; y: parent.height - 8; text: "+"; color: Theme.muted; opacity: 0.5; font { family: Theme.fontMono; pixelSize: Theme.sizeMd } }
    }

    // Living-ink C-ring orb, icon morph, typed-letter bursts, and result tendrils
    CanvasSearchInk {
        id: searchInk
        anchors.fill: parent; z: 5
        host: bar.host
        query: bar.host.query
        editCursor: searchInput.cursorPosition
        activeMatch: bar.activeMatch
        orbCx: mainCol.x + 25
        orbCy: mainCol.y + promptRow.y + promptRow.height * 0.5
        orbR: 20
        wordX: mainCol.x + inputWrap.x
        wordY: mainCol.y + promptRow.y
        wordH: promptRow.height
        rowStartX: mainCol.x + 12
        selectedRowY: (bar.resultsOpen && bar.visibleMatches.length > 0)
            ? (mainCol.y + resultsCol.y + 5 + bar.selRow * 38 + 18)
            : -1
    }

    ColumnLayout {
        id: mainCol
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12; topMargin: 10 }
        spacing: 6

        RowLayout {
            id: header
            Layout.fillWidth: true; spacing: 8
            Rectangle { Layout.preferredWidth: 8; Layout.preferredHeight: 8; radius: 4; color: bar.accentTint }
            Text { text: bar.modeLabel; font { family: Theme.font; pixelSize: Theme.sizeLg; weight: Font.DemiBold } color: bar.accentTint }
            Item { Layout.fillWidth: true }
            Text {
                visible: bar.resultsOpen
                text: bar.host.matches.length === 0 ? qsTr("Nothing found")
                    : bar.host.matches.length > bar.rows ? qsTr("%1 to %2 of %3").arg(bar.firstRow + 1).arg(bar.firstRow + bar.visibleMatches.length).arg(bar.host.matches.length)
                    : bar.host.matches.length === 1 ? qsTr("1 found") : qsTr("%1 found").arg(bar.host.matches.length)
                font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.DemiBold }
                color: bar.visibleMatches.length > 0 ? bar.accentTint : Theme.textSecondary
            }
            Text { text: host.outputMeta; font { family: Theme.font; pixelSize: Theme.sizeRead } color: Theme.textSecondary }
        }

        // Inkform Prompt Row: C-ring orb slot + editorial display TextInput + tabs + tools
        RowLayout {
            id: promptRow
            Layout.fillWidth: true; Layout.preferredHeight: 42; spacing: 8

            Item { Layout.preferredWidth: 50; Layout.preferredHeight: 42 }

            Item {
                id: inputWrap
                Layout.fillWidth: true; Layout.preferredHeight: 42

                TextInput {
                    id: searchInput
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width; clip: true; cursorVisible: false
                    color: Theme.text
                    selectionColor: Qt.rgba(bar.accentTint.r, bar.accentTint.g, bar.accentTint.b, 0.30)
                    selectedTextColor: Theme.text
                    font { family: Theme.fontDisplay; pixelSize: Math.round(Theme.sizeXl * 1.35); weight: Font.Medium; letterSpacing: -0.4 }
                    text: host.query
                    onTextChanged: if (host.query !== text) host.query = text
                    Accessible.role: Accessible.EditableText
                    Accessible.name: qsTr("Search workspaces, windows, apps and commands")
                    Keys.onPressed: e => { if (host.handleKey(e, true)) e.accepted = true }

                    Text {
                        visible: searchInput.text.length === 0; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        elide: Text.ElideRight
                        text: qsTr("Search workspaces, windows, apps…") + "\u009c" + qsTr("Search…")
                        color: Theme.textSecondary; font: searchInput.font
                    }
                }

                // Custom 2px prism caret + soft centered prism underline highlight
                Rectangle {
                    width: 2; height: Math.round(Theme.sizeXl * 1.45); anchors.verticalCenter: parent.verticalCenter
                    x: Math.min(parent.width - 2, Math.max(0, searchInput.cursorRectangle.x))
                    color: bar.accentTint; visible: searchInput.activeFocus && searchInput.selectedText.length === 0
                    Behavior on x { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
                }
                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: 1; opacity: searchInput.activeFocus ? 0.85 : 0.40
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.hairline }
                        GradientStop { position: 0.5; color: searchInput.activeFocus ? bar.accentTint : Theme.hairline }
                        GradientStop { position: 1.0; color: Theme.hairline }
                    }
                }
            }

            // Clear button when query non-empty
            Rectangle {
                visible: host.query.length > 0
                Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: bar.host.borderless ? 0 : Theme.corner(3)
                color: clrMa.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.6)
                border.width: bar.host.borderless ? 0 : 1; border.color: Theme.outline
                Text { anchors.centerIn: parent; text: "×"; font { family: Theme.fontMono; pixelSize: Theme.sizeRead } color: Theme.textSecondary }
                MouseArea {
                    id: clrMa; anchors.fill: parent; anchors.margins: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    activeFocusOnTab: true
                    function act() { bar.host.query = ""; bar.focusInput() }
                    Keys.onPressed: e => { if (bar.host.controlKey(clrMa, e, () => clrMa.act(), null)) e.accepted = true }
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Clear search"); Accessible.onPressAction: act()
                    onClicked: act()
                    CanvasFocusRing {}
                }
            }

            // What the search looks through
            Repeater {
                model: [{ id: "ALL", label: qsTr("All") }, { id: "WIN", label: qsTr("Windows") }, { id: "APPS", label: qsTr("Apps") }, { id: "CMD", label: qsTr("Actions") }]
                Rectangle {
                    id: tabBtn
                    required property var modelData
                    readonly property bool on: bar.host.searchTab === modelData.id
                    Layout.preferredWidth: tabTxt.implicitWidth + 14; Layout.preferredHeight: 24
                    radius: bar.host.borderless ? 0 : Theme.corner(3)
                    color: on ? bar.accentTint : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.58)
                    border.width: bar.host.borderless ? 0 : 1
                    border.color: on ? bar.accentTint : Theme.outline
                    Text {
                        id: tabTxt; anchors.centerIn: parent; text: tabBtn.modelData.label
                        font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.DemiBold }
                        color: tabBtn.on ? Theme.base : (tabMa.containsMouse ? Theme.text : Theme.textSecondary)
                    }
                    MouseArea {
                        id: tabMa; anchors { fill: parent; topMargin: -2; bottomMargin: -2 } hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        activeFocusOnTab: true
                        Keys.onPressed: e => { if (bar.host.controlKey(tabMa, e, () => bar.host.setSearchTab(tabBtn.modelData.id), null)) e.accepted = true }
                        CanvasFocusRing {}
                        Accessible.role: Accessible.Button; Accessible.name: qsTr("Search in: %1").arg(tabBtn.modelData.label)
                        Accessible.onPressAction: bar.host.setSearchTab(tabBtn.modelData.id)
                        onClicked: bar.host.setSearchTab(tabBtn.modelData.id)
                    }
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 22; color: Theme.hairline; opacity: 0.65 }

            // Quick tool buttons using Chameleon LineIcons
            Repeater {
                // a fixed model: the on-state is read per button, so toggling one does not rebuild the row and drop keyboard focus
                model: [
                    { id: "lens", icon: "region", label: qsTr("Lens"), hint: qsTr("Read text or a QR code from anywhere on the screen") },
                    { id: "hud", icon: "gear", label: qsTr("Controls"), hint: qsTr("Volume, brightness, screenshots and system readings (Ctrl+H)") },
                    { id: "edit", icon: "panels", label: qsTr("One row"), hint: qsTr("Line every workspace up side by side (Ctrl+E)") },
                    { id: "fold", icon: "minus", label: qsTr("Dim others"), hint: qsTr("Fade every workspace but the current one (Ctrl+F)") }
                ]
                Rectangle {
                    id: toolBtn
                    required property var modelData
                    readonly property bool on: modelData.id === "hud" ? bar.host.hudOpen
                        : modelData.id === "edit" ? bar.host.editMode
                        : modelData.id === "fold" ? bar.host.folded : false
                    Layout.preferredWidth: Math.max(44, toolTxt.implicitWidth + 14); Layout.preferredHeight: 20 + toolTxt.implicitHeight; radius: bar.host.borderless ? 0 : Theme.corner(3)
                    color: on ? bar.accentTint : (toolMa.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.52))
                    border.width: bar.host.borderless ? 0 : 1
                    border.color: on || toolMa.containsMouse ? bar.accentTint : Theme.outline
                    Column {
                        anchors.centerIn: parent; spacing: 1
                        LineIcon { anchors.horizontalCenter: parent.horizontalCenter; name: toolBtn.modelData.icon; width: 11; height: 11; color: toolBtn.on ? Theme.base : (toolMa.containsMouse ? bar.accentTint : Theme.text) }
                        Text { id: toolTxt; anchors.horizontalCenter: parent.horizontalCenter; text: toolBtn.modelData.label; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.DemiBold } color: toolBtn.on ? Theme.base : Theme.textSecondary }
                    }
                    MouseArea {
                        id: toolMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        activeFocusOnTab: true
                        Keys.onPressed: e => { if (bar.host.controlKey(toolMa, e, () => bar.host.runCommand(toolBtn.modelData.id), null)) e.accepted = true }
                        readonly property bool told: containsMouse || activeFocus
                        onToldChanged: if (told) bar.toolHint = toolBtn.modelData.hint; else if (bar.toolHint === toolBtn.modelData.hint) bar.toolHint = ""
                        CanvasFocusRing {}
                        Accessible.role: Accessible.Button; Accessible.name: toolBtn.modelData.label; Accessible.description: toolBtn.modelData.hint
                        Accessible.onPressAction: bar.host.runCommand(toolBtn.modelData.id); onClicked: bar.host.runCommand(toolBtn.modelData.id)
                    }
                }
            }
        }

        // Inkform Inline Result Rows (max 6 rows, with selection brackets & app/window icons)
        ColumnLayout {
            id: resultsCol
            visible: bar.resultsOpen
            Layout.fillWidth: true; spacing: 2

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline; opacity: 0.55 }

            Repeater {
                model: bar.visibleMatches
                Item {
                    id: resRow
                    required property var modelData
                    required property int index
                    readonly property bool sel: index === bar.selRow
                    readonly property string iconUrl: modelData.icon
                        ? (String(modelData.icon).indexOf("/") === 0 ? FileUrl.of(modelData.icon) : Quickshell.iconPath(modelData.icon, true))
                        : (modelData.cls ? Quickshell.iconPath(String(modelData.cls).toLowerCase(), true) : "")
                    Layout.fillWidth: true; Layout.preferredHeight: 36

                    Rectangle { anchors.fill: parent; visible: resRow.sel; color: Qt.rgba(bar.accentTint.r, bar.accentTint.g, bar.accentTint.b, 0.11) }
                    Rectangle { anchors.fill: parent; visible: !resRow.sel && resMa.containsMouse; color: Qt.rgba(Theme.elevated.r, Theme.elevated.g, Theme.elevated.b, 0.6) }
                    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Theme.hairline; opacity: 0.35 }
                    Item { visible: resRow.sel; x: 0; y: 4; width: 5; height: parent.height - 8; Rectangle { width: 5; height: 1.5; color: bar.accentTint } Rectangle { width: 1.5; height: parent.height; color: bar.accentTint } Rectangle { y: parent.height - 1.5; width: 5; height: 1.5; color: bar.accentTint } }
                    Item { visible: resRow.sel; x: parent.width - 5; y: 4; width: 5; height: parent.height - 8; Rectangle { width: 5; height: 1.5; color: bar.accentTint } Rectangle { x: parent.width - 1.5; width: 1.5; height: parent.height; color: bar.accentTint } Rectangle { y: parent.height - 1.5; width: 5; height: 1.5; color: bar.accentTint } }

                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 10 } spacing: 10
                        Text { text: String(bar.firstRow + resRow.index + 1).padStart(2, " "); font { family: Theme.fontMono; pixelSize: Theme.sizeRead; weight: Font.Bold } color: resRow.sel ? bar.accentTint : Theme.textSecondary }
                        Item {
                            Layout.preferredWidth: 18; Layout.preferredHeight: 18
                            Image { id: rImg; anchors.fill: parent; sourceSize: Qt.size(18, 18); asynchronous: true; fillMode: Image.PreserveAspectFit; source: resRow.iconUrl; visible: resRow.iconUrl.length > 0 && status === Image.Ready; smooth: true }
                            Rectangle {
                                anchors.fill: parent; radius: Theme.corner(2); visible: !rImg.visible
                                color: Theme.elevated; border.width: 1; border.color: resRow.sel ? bar.accentTint : Theme.outline
                                Text { anchors.centerIn: parent; text: resRow.modelData.badge; font { family: Theme.fontMono; pixelSize: resRow.modelData.badge.length > 2 ? Theme.sizeXs : Theme.sizeRead; weight: Font.Bold } color: resRow.sel ? bar.accentTint : Theme.textSecondary }
                            }
                        }
                        Text { Layout.fillWidth: true; text: resRow.modelData.primary; textFormat: Text.PlainText; elide: Text.ElideRight; font { family: Theme.font; pixelSize: Theme.sizeMd; weight: resRow.sel ? Font.DemiBold : Font.Normal } color: resRow.sel ? Theme.text : Theme.textSecondary }
                        Text { Layout.maximumWidth: parent.width * 0.45; text: resRow.modelData.secondary; textFormat: Text.PlainText; elide: Text.ElideRight; font { family: Theme.font; pixelSize: Theme.sizeRead } color: Theme.textSecondary }
                        Text { visible: resRow.sel; text: "↵"; font { family: Theme.fontMono; pixelSize: Theme.sizeRead; weight: Font.Bold } color: bar.accentTint }
                    }
                    MouseArea {
                        id: resMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.Button
                        Accessible.name: resRow.modelData.secondary ? qsTr("%1, %2").arg(resRow.modelData.primary).arg(resRow.modelData.secondary) : resRow.modelData.primary
                        Accessible.onPressAction: { bar.host.selIdx = bar.firstRow + resRow.index; bar.host.activateMatch(resRow.modelData) }
                        // on movement only: rows that scroll under a resting pointer must not steal the keyboard's choice
                        onPositionChanged: bar.host.selIdx = bar.firstRow + resRow.index
                        onClicked: { bar.host.selIdx = bar.firstRow + resRow.index; bar.host.activateMatch(resRow.modelData) }
                    }
                }
            }
        }

        // Foot: what is under the pointer or picked, and the few keys that matter for it
        RowLayout {
            id: hints
            Layout.fillWidth: true; spacing: 10
            readonly property bool quiet: bar.resultsOpen || bar.host.hudOpen || Boolean(bar.host.drag)
            readonly property var picked: !bar.inputFocused && !quiet ? bar.host.pickedClient : null
            readonly property var pointed: quiet || picked ? null : bar.host.hoverClient
            readonly property var told: picked || pointed
            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                textFormat: Text.PlainText
                elide: Text.ElideRight
                text: bar.toolHint ? bar.toolHint
                    : hints.told ? [hints.told.class, hints.told.title].filter(Boolean).join(" · ")
                    : (bar.windowCount === 1 ? qsTr("1 window") : qsTr("%1 windows").arg(bar.windowCount))
                        + (bar.host.hiddenWsCount > 0 ? ", " + qsTr("%1 more workspaces not shown").arg(bar.host.hiddenWsCount) : "")
                font { family: Theme.font; pixelSize: Theme.sizeRead }
                color: bar.toolHint || hints.told ? Theme.text : Theme.textSecondary
            }
            Repeater {
                model: bar.toolHint ? []
                    : bar.host.drag ? [{ k: "Esc", l: qsTr("put it back") }]
                    : hints.picked ? [{ k: "Shift + arrows", l: qsTr("move it") }, { k: "Enter", l: qsTr("open it") }, { k: "Del", l: qsTr("close it") }, { k: "Esc", l: qsTr("let go") }]
                    : hints.pointed ? [{ k: "Click", l: qsTr("open it") }, { k: "Drag", l: qsTr("move it") }, { k: "Middle-click", l: qsTr("close it") }]
                    : bar.resultsOpen ? [{ k: "↑ ↓", l: qsTr("choose") }, { k: "Enter", l: qsTr("open") }, { k: "Esc", l: qsTr("clear") }]
                    : bar.host.hudOpen ? [{ k: "Tab", l: qsTr("next control") }, { k: "Esc", l: qsTr("back to workspaces") }]
                    : [{ k: "Drag", l: qsTr("move a window") }, { k: "Ctrl + ← →", l: qsTr("pick a window") }, { k: "Ctrl + 1–9", l: qsTr("go to a workspace") }, { k: "Esc", l: bar.host.editMode ? qsTr("back") : qsTr("close") }]
                RowLayout {
                    id: kh
                    required property var modelData
                    spacing: 4
                    Kbd { text: kh.modelData.k; pixelSize: Theme.sizeSm }
                    Text { text: kh.modelData.l; font { family: Theme.font; pixelSize: Theme.sizeRead } color: Theme.textSecondary }
                }
            }
        }
    }
}
