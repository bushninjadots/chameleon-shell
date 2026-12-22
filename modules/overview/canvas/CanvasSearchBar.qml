pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// CanvasSearchBar — Inkform living-ink darkroom searchbar integrated into the top of the Spatial Canvas:
// GPU C-ring orb morphing active match icons, typed-letter stroke bursts, bracketed results, and canvas tools.
Item {
    id: bar

    required property Item host
    readonly property bool resultsOpen: host.query.trim().length > 0 || host.searchTab !== "ALL"
    readonly property alias inputFocused: searchInput.activeFocus
    readonly property var visibleMatches: (host.matches || []).slice(0, 6)
    readonly property var activeMatch: visibleMatches.length > 0
        ? visibleMatches[Math.max(0, Math.min(host.selIdx, visibleMatches.length - 1))] : null
    readonly property color accentTint: bar.host.faultline ? Theme.signal : Theme.prismPrimary
    readonly property string modeLabel: host.editMode ? qsTr("INKFORM // EDIT & LIVE TILING")
                                      : host.hudOpen ? qsTr("INKFORM // CONTROLS HUD")
                                      : qsTr("INKFORM // OVERVIEW")
    function focusInput() { searchInput.forceActiveFocus(); searchInput.cursorPosition = searchInput.text.length }
    function blurInput() { host.forceActiveFocus() }

    // up to 960 wide, never wider than the screen allows
    width: Math.max(0, Math.min(960, parent ? parent.width - 48 : 960))
    readonly property int windowCount: (host.clients || []).filter(c => c && c.mapped !== false && c.workspace && c.workspace.id > 0).length
    implicitHeight: mainCol.implicitHeight + 18
    height: implicitHeight

    // Translucent darkroom glass container matching InkformStage aesthetic
    MouseArea { anchors.fill: parent; z: -1 }
    Rectangle {
        anchors.fill: parent
        radius: bar.host.faultline ? 0 : Theme.corner(10)
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.68, Math.min(0.84, Theme.glassFloor * 0.92)))
        border.width: bar.host.faultline ? 0 : 1
        border.color: searchInput.activeFocus || bar.resultsOpen
            ? Qt.rgba(bar.accentTint.r, bar.accentTint.g, bar.accentTint.b, 0.36)
            : Qt.rgba(bar.accentTint.r, bar.accentTint.g, bar.accentTint.b, 0.18)

        Rectangle {
            visible: bar.host.faultline
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 2; color: Theme.signal
        }
        Rectangle {
            visible: !bar.host.faultline
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            height: 1; opacity: 0.55
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.5; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } }
        }
        Rectangle {
            visible: !bar.host.faultline
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12 }
            height: 1; opacity: 0.55
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.5; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } }
        }
        Text { visible: !bar.host.faultline; x: -4; y: -8; text: "+"; color: Theme.muted; opacity: 0.5; font { family: Theme.fontMono; pixelSize: Theme.sizeMd } }
        Text { visible: !bar.host.faultline; x: -4; y: parent.height - 8; text: "+"; color: Theme.muted; opacity: 0.5; font { family: Theme.fontMono; pixelSize: Theme.sizeMd } }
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
            ? (mainCol.y + resultsCol.y + 5 + Math.min(bar.host.selIdx, bar.visibleMatches.length - 1) * 38 + 18)
            : -1
    }

    ColumnLayout {
        id: mainCol
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12; topMargin: 10 }
        spacing: 6

        // Inkform micro-header
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Rectangle { Layout.preferredWidth: 8; Layout.preferredHeight: 8; radius: 4; color: bar.accentTint }
            Text { text: bar.modeLabel; font { family: Theme.fontMono; pixelSize: Theme.sizeRead; weight: Font.Bold; letterSpacing: 1.4 } color: bar.accentTint }
            Item { Layout.fillWidth: true }
            Text {
                visible: bar.resultsOpen
                text: bar.visibleMatches.length > 0 ? String(bar.host.matches.length).padStart(2, "0") + " " + qsTr("FOUND") : qsTr("NONE")
                font { family: Theme.fontMono; pixelSize: Theme.sizeRead; weight: Font.Bold; letterSpacing: 0.8 }
                color: bar.visibleMatches.length > 0 ? bar.accentTint : Theme.textSecondary
            }
            Text { text: host.outputMeta; font { family: Theme.fontMono; pixelSize: Theme.sizeRead; letterSpacing: 1 } color: Theme.textSecondary }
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
                Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: bar.host.faultline ? 0 : Theme.corner(3)
                color: clrMa.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.6)
                border.width: bar.host.faultline ? 0 : 1; border.color: Theme.hairline
                Text { anchors.centerIn: parent; text: "×"; font { family: Theme.fontMono; pixelSize: Theme.sizeRead } color: Theme.textSecondary }
                MouseArea {
                    id: clrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    activeFocusOnTab: true
                    function act() { bar.host.query = ""; bar.focusInput() }
                    Keys.onPressed: e => { if (bar.host.controlKey(clrMa, e, () => clrMa.act(), null)) e.accepted = true }
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Clear search"); Accessible.onPressAction: act()
                    onClicked: act()
                    CanvasFocusRing {}
                }
            }

            // Compact filter tabs: ALL | WIN | APPS | CMD
            Repeater {
                model: ["ALL", "WIN", "APPS", "CMD"]
                Rectangle {
                    id: tabBtn
                    required property string modelData
                    readonly property bool on: bar.host.searchTab === modelData
                    Layout.preferredWidth: tabTxt.implicitWidth + 14; Layout.preferredHeight: 24
                    radius: bar.host.faultline ? 0 : Theme.corner(3)
                    color: on ? bar.accentTint : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.58)
                    border.width: bar.host.faultline ? 0 : 1
                    border.color: on ? bar.accentTint : Theme.hairline
                    Text {
                        id: tabTxt; anchors.centerIn: parent; text: tabBtn.modelData
                        font { family: Theme.fontMono; pixelSize: Theme.sizeRead; weight: Font.Bold; letterSpacing: 0.8 }
                        color: tabBtn.on ? Theme.base : (tabMa.containsMouse ? Theme.text : Theme.textSecondary)
                    }
                    MouseArea {
                        id: tabMa; anchors { fill: parent; topMargin: -2; bottomMargin: -2 } hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        activeFocusOnTab: true
                        Keys.onPressed: e => { if (bar.host.controlKey(tabMa, e, () => bar.host.setSearchTab(tabBtn.modelData), null)) e.accepted = true }
                        CanvasFocusRing {}
                        Accessible.role: Accessible.Button; Accessible.name: qsTr("Filter ") + tabBtn.modelData
                        Accessible.onPressAction: bar.host.setSearchTab(tabBtn.modelData)
                        onClicked: bar.host.setSearchTab(tabBtn.modelData)
                    }
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 22; color: Theme.hairline; opacity: 0.65 }

            // Quick tool buttons using Chameleon LineIcons
            Repeater {
                // a fixed model: the on-state is read per button, so toggling one does not rebuild the row and drop keyboard focus
                model: [
                    { id: "lens", icon: "region", label: "LENS" },
                    { id: "hud", icon: "gear", label: "HUD" },
                    { id: "edit", icon: "panels", label: "EDIT" },
                    { id: "fold", icon: "minus", label: "FOLD" }
                ]
                Rectangle {
                    id: toolBtn
                    required property var modelData
                    readonly property bool on: modelData.id === "hud" ? bar.host.hudOpen
                        : modelData.id === "edit" ? bar.host.editMode
                        : modelData.id === "fold" ? bar.host.folded : false
                    Layout.preferredWidth: 44; Layout.preferredHeight: 28; radius: bar.host.faultline ? 0 : Theme.corner(3)
                    color: on ? bar.accentTint : (toolMa.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.52))
                    border.width: bar.host.faultline ? 0 : 1
                    border.color: on || toolMa.containsMouse ? bar.accentTint : Theme.hairline
                    Column {
                        anchors.centerIn: parent; spacing: 1
                        LineIcon { anchors.horizontalCenter: parent.horizontalCenter; name: toolBtn.modelData.icon; width: 11; height: 11; color: toolBtn.on ? Theme.base : (toolMa.containsMouse ? bar.accentTint : Theme.text) }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: toolBtn.modelData.label; font { family: Theme.fontMono; pixelSize: Theme.sizeXs; weight: Font.Bold; letterSpacing: 0.5 } color: toolBtn.on ? Theme.base : Theme.textSecondary }
                    }
                    MouseArea {
                        id: toolMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        activeFocusOnTab: true
                        Keys.onPressed: e => { if (bar.host.controlKey(toolMa, e, () => bar.host.runCommand(toolBtn.modelData.id), null)) e.accepted = true }
                        CanvasFocusRing {}
                        Accessible.role: Accessible.Button; Accessible.name: toolBtn.modelData.label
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
                    readonly property bool sel: index === Math.min(bar.host.selIdx, Math.max(0, bar.visibleMatches.length - 1))
                    readonly property string iconUrl: modelData.icon
                        ? (String(modelData.icon).indexOf("/") === 0 ? "file://" + modelData.icon : Quickshell.iconPath(modelData.icon, true))
                        : (modelData.cls ? Quickshell.iconPath(String(modelData.cls).toLowerCase(), true) : "")
                    Layout.fillWidth: true; Layout.preferredHeight: 36

                    Rectangle { anchors.fill: parent; visible: resRow.sel; color: Qt.rgba(bar.accentTint.r, bar.accentTint.g, bar.accentTint.b, 0.11) }
                    Rectangle { anchors.fill: parent; visible: !resRow.sel && resMa.containsMouse; color: Qt.rgba(Theme.elevated.r, Theme.elevated.g, Theme.elevated.b, 0.6) }
                    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Theme.hairline; opacity: 0.35 }
                    Item { visible: resRow.sel; x: 0; y: 4; width: 5; height: parent.height - 8; Rectangle { width: 5; height: 1.5; color: bar.accentTint } Rectangle { width: 1.5; height: parent.height; color: bar.accentTint } Rectangle { y: parent.height - 1.5; width: 5; height: 1.5; color: bar.accentTint } }
                    Item { visible: resRow.sel; x: parent.width - 5; y: 4; width: 5; height: parent.height - 8; Rectangle { width: 5; height: 1.5; color: bar.accentTint } Rectangle { x: parent.width - 1.5; width: 1.5; height: parent.height; color: bar.accentTint } Rectangle { y: parent.height - 1.5; width: 5; height: 1.5; color: bar.accentTint } }

                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 10 } spacing: 10
                        Text { text: String(resRow.index + 1).padStart(2, "0"); font { family: Theme.fontMono; pixelSize: Theme.sizeRead; weight: Font.Bold } color: resRow.sel ? bar.accentTint : Theme.textSecondary }
                        Item {
                            Layout.preferredWidth: 18; Layout.preferredHeight: 18
                            Image { id: rImg; anchors.fill: parent; sourceSize: Qt.size(18, 18); asynchronous: true; fillMode: Image.PreserveAspectFit; source: resRow.iconUrl; visible: resRow.iconUrl.length > 0 && status === Image.Ready; smooth: true }
                            Rectangle {
                                anchors.fill: parent; radius: Theme.corner(2); visible: !rImg.visible
                                color: Theme.elevated; border.width: 1; border.color: resRow.sel ? bar.accentTint : Theme.hairline
                                Text { anchors.centerIn: parent; text: resRow.modelData.badge; font { family: Theme.fontMono; pixelSize: Theme.sizeXs; weight: Font.Bold } color: resRow.sel ? bar.accentTint : Theme.textSecondary }
                            }
                        }
                        Text { Layout.fillWidth: true; text: resRow.modelData.primary; textFormat: Text.PlainText; elide: Text.ElideRight; font { family: Theme.font; pixelSize: Theme.sizeMd; weight: resRow.sel ? Font.DemiBold : Font.Normal } color: resRow.sel ? Theme.text : Theme.textSecondary }
                        Text { text: resRow.modelData.secondary; textFormat: Text.PlainText; elide: Text.ElideRight; font { family: Theme.fontMono; pixelSize: Theme.sizeRead } color: Theme.textSecondary }
                        Text { visible: resRow.sel; text: "↵"; font { family: Theme.fontMono; pixelSize: Theme.sizeRead; weight: Font.Bold } color: bar.accentTint }
                    }
                    MouseArea {
                        id: resMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.Button
                        Accessible.name: resRow.modelData.secondary ? qsTr("%1, %2").arg(resRow.modelData.primary).arg(resRow.modelData.secondary) : resRow.modelData.primary
                        Accessible.onPressAction: { bar.host.selIdx = resRow.index; bar.host.activateMatch(resRow.modelData) }
                        onEntered: bar.host.selIdx = resRow.index
                        onClicked: { bar.host.selIdx = resRow.index; bar.host.activateMatch(resRow.modelData) }
                    }
                }
            }
        }

        // Inkform Keybind Footer
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            id: hints
            readonly property var picked: !bar.inputFocused && !bar.resultsOpen && !bar.host.hudOpen && !bar.host.drag
                ? bar.host.pickedClient : null
            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                textFormat: Text.PlainText
                elide: Text.ElideRight
                text: hints.picked ? [hints.picked.class, hints.picked.title].filter(Boolean).join(" · ")
                    : bar.host.hiddenWsCount > 0 ? qsTr("%1 WINDOWS · %2 MORE WORKSPACES NOT SHOWN").arg(bar.windowCount).arg(bar.host.hiddenWsCount)
                    : qsTr("%1 WINDOWS").arg(bar.windowCount)
                font { family: Theme.fontMono; pixelSize: Theme.sizeRead; letterSpacing: hints.picked ? 0 : 1 }
                color: hints.picked ? Theme.text : Theme.textSecondary
            }
            Repeater {
                model: hints.picked
                    ? [{ k: "CTRL+←→", l: qsTr("WINDOW") }, { k: "↵", l: qsTr("FOCUS") }, { k: "SHIFT+←→", l: qsTr("MOVE") }, { k: "DEL", l: qsTr("CLOSE") }, { k: "ESC", l: qsTr("BACK") }]
                    : [{ k: "TYPE", l: "SEARCH" }, { k: "CTRL+1-9", l: "JUMP" }, { k: "CTRL+←→", l: "WINDOW" }, { k: "DEL", l: "CLOSE WINDOW" }, { k: "CTRL+E", l: "EDIT" }, { k: "CTRL+H", l: "HUD" }, { k: "CTRL+F", l: "FOLD" }, { k: "ESC", l: "CLOSE" }]
                RowLayout { id: kh; required property var modelData; spacing: 4; Kbd { text: kh.modelData.k } Text { text: kh.modelData.l; font { family: Theme.fontMono; pixelSize: Theme.sizeRead; letterSpacing: 0.6 } color: Theme.textSecondary } }
            }
        }
    }
}
