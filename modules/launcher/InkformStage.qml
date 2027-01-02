pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components
import qs.modules.inkline
import "../../components/FileUrl.js" as FileUrl
import "../../services/theme/Contrast.js" as Contrast
// InkformStage — the launcher drawn in ink, with everything the classic one finds (= # / : and Lens, clipboard, the web).
Item {
    id: stage
    required property var launcher
    property alias searchField: searchInput
    property alias resultList: listView
    signal dismissRequested()
    property bool overWindows: false; property var captureScreen: null   // windows are open behind it; the screen to draw the ink from (null: the wallpaper)
    property point captureOrigin: Qt.point(0, 0); property rect nearby: Qt.rect(0, 0, 0, 0)   // the window in use
    property var leave: null; readonly property real cover: leave?.cover ?? 1; readonly property bool pulling: pull.allowed   // InkformLeave
    property var dock: null                    // Inkline: hang from this bar edge (InklineState.dockFor) instead of filling the screen
    readonly property var res: (imprinting ? imprintSelection?.rows : launcher.results) || []
    readonly property int curIdx: Math.max(0, Math.min(Math.max(0, res.length - 1), (imprinting ? imprintSelection?.index : launcher.currentIndex) || 0))
    readonly property var activeItem: res.length > 0 ? res[curIdx] : null
    readonly property int visStart: Math.max(0, Math.floor(listView.contentY / 46))
    readonly property int visCount: Math.min(6, Math.max(0, res.length - visStart))
    readonly property bool activeRowInView: res.length > 0 && curIdx >= visStart && curIdx < visStart + visCount
    readonly property var visRowYs: {
        const out = []
        const topY = resultsCol.y + listHost.y + visStart * 46 - listView.contentY
        for (let i = 0; i < visCount; i++) out.push(topY + i * 46 + 23)
        return out
    }
    readonly property int visSelIdx: Math.max(0, Math.min(Math.max(0, visCount - 1), curIdx - visStart))
    readonly property string modeNow: stage.launcher.activeMode || (stage.launcher.clipMode ? "clip" : "apps")
    readonly property string sectionTitle: ({ files: qsTr("Files & Folders"), trans: qsTr("Live translator"), calc: qsTr("Calculator"), units: qsTr("Unit converter"), emoji: qsTr("Emoji picker"), clip: qsTr("Clipboard history") })[modeNow] || (stage.launcher.query.trim() ? qsTr("Results") : qsTr("Your apps"))
    // clear: dark ink over a bright screen and light ink over a dark one (linear light, so the middle is 0.2), whatever the theme.
    // Without a picture of the screen the wallpaper decides, and over windows the theme.
    readonly property real groundLuma: ground.brightness(0.2, 0.26, 0.6, 0.5)
    readonly property bool flip: clear && (groundLuma >= 0 ? groundLuma > 0.22 : overWindows ? Theme.isLight : WallZonesService.rectStats(0.2, 0.26, 0.6, 0.5, Theme.bgLuma).mean > 0.22) !== Theme.isLight
    readonly property color ink: flip ? Theme.base : Theme.text
    readonly property color paper: flip ? Theme.text : Theme.base
    readonly property color behind: Theme.q(Contrast.widgetBackground(groundLuma >= 0 ? groundLuma : Theme.zoneLuma("center"), Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, backdropAlpha)))   // the backdrop over the screen: the words keep 4.5:1 on it
    function legible(c) { const f = Contrast.floorColor(c, [behind], 5.1); return Qt.rgba(f.r, f.g, f.b, c.a < 1 ? Contrast.floorAlpha(f, c.a, [behind], 5.1) : 1) }
    readonly property color accentTint: !flip ? (clear || dock ? Theme.prismPrimary : legible(Theme.prismPrimary)) : Theme.isLight ? Qt.lighter(Theme.prismPrimary, 1.9) : Qt.darker(Theme.prismPrimary, 2.4)
    readonly property color fgSub: clear ? Qt.alpha(ink, 0.9) : dock ? Theme.textSecondary : legible(Theme.textSecondary)
    readonly property color fgDim: clear ? Qt.alpha(ink, 0.72) : dock ? Theme.muted : legible(Theme.muted)
    readonly property color wash: clear ? Qt.alpha(paper, 0.6) : Theme.surface   // under the pointer
    readonly property real backdropAlpha: Hypr.blurEnabled ? Math.max(0.54, Theme.hudScrimAlpha, Math.min(0.84, 0.34 + Theme.zoneInkLuma("center") * 0.52)) : 0.88
    readonly property bool backdropOn: String((ShellState.layout || {}).launcherBackdrop || "backdrop") !== "transparent"
    readonly property bool clear: !dock && !backdropOn   // no backing at all: the ink and the words lie on whatever is behind
    readonly property bool emptyMatches: launcher.query.trim() !== "" && (!res.length || res.every(row => (row.web && !row.promoted) || (row.file && row.kind === "WARN" && !row.path)))
    property bool imprinting: false; property var imprintSelection: null
    property real imprintT: 0
    onImprintingChanged: if (!imprinting) imprintT = 0
    NumberAnimation on imprintT { running: stage.imprinting && !Theme.reducedMotion; from: 0; to: 1; duration: Theme.animMs(180); easing.type: Easing.OutCubic }
    function iconUrl(item) {
        const name = String(item?.icon || "")
        return name.startsWith("/") ? FileUrl.of(name) : name.startsWith("file://") ? name : name ? Quickshell.iconPath(name, true) : ""
    }
    // the launcher window is only hidden between uses, so open/close follows the window, not `visible`
    readonly property bool shown: visible && !!Window.window && Window.window.visible
    property real openT: 0
    readonly property bool revealed: shown && ground.settled   // a blink later: the picture of the screen must not hold the launcher
    onRevealedChanged: { openT = revealed ? 1 : 0; if (revealed && ground.real) inkCanvas.gather() }
    Component.onCompleted: openT = revealed ? 1 : 0
    InkformGround {
        id: ground
        anchors.fill: parent
        screen: stage.dock ? null : stage.captureScreen; origin: stage.captureOrigin; active: stage.shown || Ui.launcherOpen   // DIM / CLEAR hides it for a moment: keep the picture
        field: Qt.rect(card.x + stageBox.x, card.y + stageBox.y, stageBox.width, stageBox.height)
    }
    InkformActivity { id: activity; stage: parent; busy: pull.flying }
    Behavior on openT { NumberAnimation { duration: Theme.animPanel; easing.type: Easing.OutCubic } }
    Accessible.role: Accessible.Dialog; Accessible.name: qsTr("Inkform application launcher")
    SpokenChoice { active: stage.shown && !stage.imprinting; text: !stage.activeItem ? (stage.launcher.query ? qsTr("No matches") : "") : stage.launcher.clipMode ? String(stage.activeItem.text || qsTr("Clipboard entry")) : String(stage.activeItem.name || "") }
    Rectangle {
        anchors.fill: parent
        opacity: (1 - stage.imprintT) * (stage.imprinting ? 1 : stage.cover)
        color: stage.dock || stage.clear ? "transparent" : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, stage.backdropAlpha)   // smoked dark glass regardless of hudContrast
        TapHandler { onTapped: stage.dismissRequested() } Accessible.ignored: true
    }
    InkformSilk { advancing: activity.advancing; anchors.fill: parent; shown: stage.shown && !stage.clear && !stage.dock && !stage.emptyMatches && !stage.imprinting; openT: stage.openT; query: stage.launcher.query }
    InkformPull {
        id: pull; anchors.fill: parent
        opacity: stage.openT; leave: stage.leave; nearby: stage.nearby
        quiet: Qt.rect(card.x + stageBox.x + queryRow.x + queryBox.x, card.y + stageBox.y + queryRow.y, queryBox.width + 88, queryRow.height)
        ground: ground; on: stage.revealed && !stage.dock && !stage.emptyMatches; bends: stage.clear
        ringAt: Qt.point(card.x + stageBox.x + inkCanvas.ringCx, card.y + stageBox.y + inkCanvas.ringCy); ringR: inkCanvas.ringR
        keep: Qt.rect(card.x + stageBox.x + resultsCol.x - 12, card.y, resultsCol.width + 24, card.height); ink: stage.ink; tint: inkCanvas.hue(0)
    }
    InklineSheet { id: sheet; anchors.fill: parent; dock: stage.dock; t: stage.openT; fade: 1 - stage.imprintT }
    Item {
        id: card; parent: sheet.well
        x: sheet.cardX; y: sheet.cardY; width: sheet.cardW; height: sheet.cardH
        opacity: (stage.dock ? Math.max(0, stage.openT * 2 - 1) : stage.openT) * (1 - 0.75 * stage.imprintT) * (stage.imprinting ? 1 : stage.cover)
        scale: Theme.reducedMotion || stage.dock ? 1.0 : (0.975 + 0.025 * stage.openT)
        MouseArea { anchors.fill: parent; z: -1 }
        // clear: a soft shade that follows the letters keeps them readable over any picture or window
        Repeater { model: stage.clear ? [topHdr, queryRow, tools, resultsCol, keyBar] : []; TextShade { required property Item modelData; target: modelData; shade: stage.paper; ink: stage.ink; behind: ground.texture; sharp: ground.real ? ground.sharp : ground.texture; sharpView: pull.view; field: ground.real ? ground : null; shift: Qt.point(card.x, card.y) } }
        RowLayout {
            id: topHdr
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 36; spacing: 10
            Item { Layout.fillWidth: true }
            LauncherSmartActions { launcher: stage.launcher; ink: stage.ink; sub: stage.fgSub; dim: stage.fgDim; wash: stage.wash; visible: !stage.launcher.clipMode }
            InkformBackdropToggle { visible: !stage.dock; stage: stage }
        }
        Item {
            id: stageBox
            anchors { left: parent.left; right: parent.right; top: topHdr.bottom; bottom: keyBar.top; topMargin: 6; bottomMargin: 6 }
            Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: 1; opacity: 0.55; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.5; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } } }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; opacity: 0.55; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.5; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } } }
            Repeater { model: [-8, stageBox.height - 9]; Text { required property real modelData; x: -4; y: modelData; text: "+"; color: stage.fgDim; opacity: 0.55; font { family: Theme.fontMono; pixelSize: Theme.sizeMd } } }
            InkformCanvas {
                id: inkCanvas
                advancing: activity.advancing; clear: stage.clear || !!stage.dock; ink: stage.ink; ground: ground; held: !stage.revealed
                anchors.fill: parent
                visible: !stage.emptyMatches
                opacity: 1 - stage.imprintT
                transform: Scale { origin.x: inkCanvas.iconX; origin.y: inkCanvas.iconY; xScale: 1 - 0.90 * stage.imprintT; yScale: xScale }
                query: stage.launcher.query
                scrollOffset: Math.max(0, queryMeasure.advanceWidth - searchInput.width + 6)
                editCursor: searchInput.cursorPosition
                activeItem: stage.activeItem
                onMotionRequested: activity.wake()
                clipMode: stage.launcher.clipMode
                ringCx: stageBox.width * 0.285
                ringCy: stageBox.height * 0.50
                ringR: Math.min(stageBox.width * 0.17, stageBox.height * 0.34)   // decoration: smaller than the results panel
                wordX: queryRow.x + queryBox.x
                wordReach: Math.max(ringCx - wordX, queryRow.x + glyphSpace.x + (stage.activeItem ? glyphSpace.width : 0) - ringCx)
                wordY: queryRow.y; wordH: queryRow.height
                wordFontFamily: Theme.fontDisplay
                wordFontSize: Theme.sizeXl * 2
                iconX: queryRow.x + glyphSpace.x + glyphSpace.width / 2
                iconY: queryRow.y + glyphSpace.y + glyphSpace.height / 2
                iconSize: glyphSpace.height
                rowYs: stage.visRowYs
                rowStartX: resultsCol.x - 12
                selectedRowIndex: stage.visSelIdx
            }
            InkformEmptyRing { visible: stage.emptyMatches; radius: inkCanvas.ringR; x: inkCanvas.ringCx - radius; y: inkCanvas.ringCy - radius }
            Image {
                x: inkCanvas.iconX - width / 2; y: inkCanvas.iconY - height / 2
                width: inkCanvas.iconSize; height: width
                source: stage.launcher.clipMode ? "" : stage.iconUrl(stage.activeItem)
                sourceSize: Qt.size(160, 160)
                asynchronous: true
                fillMode: Image.PreserveAspectFit
                visible: stage.imprinting && status === Image.Ready
                opacity: Math.sin(Math.PI * stage.imprintT)
                scale: 1 - 0.68 * stage.imprintT
                Accessible.ignored: true
            }
            Item {
                id: queryRow
                opacity: 1 - stage.imprintT
                x: Math.round(stageBox.width * 0.04)
                y: Math.round((stageBox.height - height) * 0.50)
                width: Math.round(stageBox.width * 0.48)
                height: 74
                Item {
                    id: queryBox
                    readonly property real textW: Math.max(12, Math.min(queryRow.width - 96, queryMeasure.advanceWidth + 6))
                    width: Math.min(queryRow.width - 96, Math.max(88, textW))
                    x: Math.round(Math.max(0, (queryRow.width - (width + 88)) * 0.5))
                    height: queryRow.height
                    TextMetrics {
                        id: queryMeasure
                        font { family: Theme.fontDisplay; pixelSize: Theme.sizeXl * 2; weight: Font.Medium; letterSpacing: -0.8 }
                        text: searchInput.text.length > 0 ? searchInput.text : (stage.launcher.clipMode ? qsTr("Filter") : qsTr("Search"))
                    }
                    TextInput {
                        id: searchInput
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        color: stage.ink
                        selectionColor: Qt.rgba(stage.accentTint.r, stage.accentTint.g, stage.accentTint.b, 0.30)
                        selectedTextColor: stage.ink
                        cursorVisible: false; clip: true
                        font { family: Theme.fontDisplay; pixelSize: Theme.sizeXl * 2; weight: Font.Medium; letterSpacing: -0.8 }
                        Accessible.role: Accessible.EditableText
                        Accessible.name: stage.launcher.clipMode ? qsTr("Filter clipboard") : qsTr("Search applications, commands and web")
                        text: stage.launcher.query
                        onTextChanged: stage.launcher.query = text
                        Keys.onUpPressed: stage.launcher.moveSelection(-1)
                        Keys.onDownPressed: stage.launcher.moveSelection(1)
                        Keys.onTabPressed: e => { if (e.modifiers & Qt.ControlModifier) stage.launcher.switchMode(stage.launcher.clipMode ? "apps" : "clip"); else if (!stage.launcher.completeActivePath || !stage.launcher.completeActivePath()) stage.launcher.moveSelection(1) }
                        Keys.onBacktabPressed: stage.launcher.moveSelection(-1)
                        Keys.onReturnPressed: e => { if (e.modifiers & Qt.AltModifier) { if (!stage.launcher.openActiveFolder || !stage.launcher.openActiveFolder()) stage.launcher.openWebQuery() } else stage.launcher.launchIndex(stage.launcher.currentIndex) }
                        Keys.onEnterPressed: e => { if (e.modifiers & Qt.AltModifier) { if (!stage.launcher.openActiveFolder || !stage.launcher.openActiveFolder()) stage.launcher.openWebQuery() } else stage.launcher.launchIndex(stage.launcher.currentIndex) }
                        Keys.onEscapePressed: stage.dismissRequested()
                        Keys.onPressed: e => {
                            if ((e.modifiers & Qt.AltModifier) && e.key >= Qt.Key_1 && e.key <= Qt.Key_3) { stage.launcher.smart(e.key - Qt.Key_0); e.accepted = true }
                            else if ((e.modifiers & Qt.ControlModifier) && (e.key === Qt.Key_J || e.key === Qt.Key_K)) { stage.launcher.moveSelection(e.key === Qt.Key_J ? 1 : -1); e.accepted = true }
                            else if (stage.launcher.clipMode && e.key === Qt.Key_Delete && ((e.modifiers & Qt.ShiftModifier) || (searchInput.selectedText.length === 0 && searchInput.cursorPosition === searchInput.text.length))) { stage.launcher.deleteClipAt(stage.launcher.currentIndex); e.accepted = true }
                        }
                        Text { visible: searchInput.text.length === 0; anchors.verticalCenter: parent.verticalCenter; text: stage.launcher.clipMode ? qsTr("Filter") : qsTr("Search"); color: stage.fgSub; font: searchInput.font }
                    }
                    Rectangle {
                        width: 2; height: Math.round(Theme.sizeXl * 2.1); anchors.verticalCenter: parent.verticalCenter
                        x: Math.min(parent.width - 2, Math.max(0, searchInput.cursorRectangle.x))
                        color: stage.accentTint; visible: searchInput.activeFocus && searchInput.selectedText.length === 0
                    }
                }
                Item { id: glyphSpace; x: queryBox.x + queryBox.width + 14; width: 74; height: 74; anchors.verticalCenter: parent.verticalCenter }
            }
            InkformTools { id: tools; stage: stage; anchors { left: parent.left; bottom: parent.bottom; margins: 12 } onCleared: { stage.launcher.query = ""; searchInput.forceActiveFocus() } }
            InkformResultsFx {
                id: resultsFx
                advancing: activity.advancing
                visible: !stage.emptyMatches && !stage.imprinting && !stage.clear
                anchors { fill: resultsCol; margins: -12 }
                z: -1
                activeRowVisible: stage.activeRowInView
                activeRowY: (stage.visRowYs.length > stage.visSelIdx ? (stage.visRowYs[stage.visSelIdx] - (resultsCol.y - 12)) : 48)
                accentColor: stage.accentTint
                pulseKey: stage.launcher.query + "|" + stage.res.length
                onPulseKeyChanged: activity.wake()
            }
            ColumnLayout {
                id: resultsCol
                opacity: 1 - stage.imprintT
                x: Math.round(stageBox.width * 0.56); width: stageBox.width - x - 12   // the panel frame (margins -12) ends on the stage edge, like the header and hint rows
                anchors.verticalCenter: parent.verticalCenter; spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    LauncherLabel { text: stage.sectionTitle; color: stage.ink; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium }
                    Item { Layout.fillWidth: true }
                    LauncherLabel { text: stage.emptyMatches ? (stage.res[0]?.web ? qsTr("No matches") : "") : String(stage.res.length); color: stage.fgSub; font.pixelSize: Theme.sizeRead }
                }
                LauncherLensPreview { Layout.fillWidth: true; visible: !stage.launcher.clipMode && CaptureService.rows.length > 0 && CaptureService.lensFile.length > 0 }
                Item {
                    id: listHost
                    Layout.fillWidth: true; clip: true
                    Layout.preferredHeight: stage.res.length > 0 ? Math.min(276, stage.res.length * 46) : 52
                    LauncherLabel { visible: stage.res.length === 0; anchors.centerIn: parent; text: stage.launcher.clipMode ? qsTr("Clipboard history empty") : qsTr("No matches"); color: stage.fgSub; font.pixelSize: Theme.sizeRead }
                    Rectangle {
                        visible: stage.activeRowInView
                        x: 0; width: listHost.width; height: 46; z: 0
                        y: stage.curIdx * 46 - listView.contentY
                        color: Qt.alpha(stage.accentTint, stage.clear ? 0 : 0.11)
                        Behavior on y { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animQuick; easing.type: Easing.OutCubic } }
                    }

                    ListView {
                        id: listView
                        anchors.fill: parent; visible: stage.res.length > 0; clip: true
                        boundsBehavior: Flickable.StopAtBounds; model: stage.res

                        delegate: Item {
                            id: rowItem
                            required property var modelData
                            required property int index
                            readonly property bool selected: index === stage.curIdx
                            readonly property string kind: stage.launcher.clipMode ? "clipboard" : modelData.file ? "file" : modelData.command ? "command" : modelData.entry || !modelData.smart ? "app" : "other"
                            readonly property string badgeText: stage.launcher.clipMode ? (modelData.isImage ? "IMG" : "#")
                                : modelData.command ? String(modelData.kind || "CMD")
                                : modelData.smart ? String(modelData.kind || "*")
                                : (modelData.name || "?").charAt(0).toUpperCase()

                            width: listView.width; height: 46
                            Accessible.role: Accessible.ListItem
                            Accessible.name: stage.launcher.clipMode ? String(modelData.text || "Clipboard entry") : String(modelData.name || "Application")
                            Accessible.onPressAction: stage.launcher.launchIndex(rowItem.index)

                            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Theme.hairline; opacity: 0.45 }
                            Item { visible: rowItem.selected; x: 0; y: 5; width: 5; height: parent.height - 10; Rectangle { width: 5; height: 1.5; color: stage.accentTint } Rectangle { width: 1.5; height: parent.height; color: stage.accentTint } Rectangle { y: parent.height - 1.5; width: 5; height: 1.5; color: stage.accentTint } }
                            Item { visible: rowItem.selected; x: parent.width - 5; y: 5; width: 5; height: parent.height - 10; Rectangle { width: 5; height: 1.5; color: stage.accentTint } Rectangle { x: parent.width - 1.5; width: 1.5; height: parent.height; color: stage.accentTint } Rectangle { y: parent.height - 1.5; width: 5; height: 1.5; color: stage.accentTint } }

                            MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onEntered: stage.launcher.currentIndex = rowItem.index; onClicked: stage.launcher.launchIndex(rowItem.index) }

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10
                                LauncherLabel { text: String(rowItem.index + 1).padStart(2, "0"); color: rowItem.selected ? stage.accentTint : stage.fgDim; font.pixelSize: Theme.sizeRead }
                                InkformResultMark {
                                    kind: rowItem.kind; bare: stage.clear
                                    icon: stage.launcher.clipMode ? "" : stage.iconUrl(rowItem.modelData)
                                    badge: rowItem.badgeText
                                    ink: rowItem.modelData.kind === "WARN" ? stage.fgDim : rowItem.selected ? stage.accentTint : stage.fgSub
                                }
                                Text {
                                    id: rowName; Layout.fillWidth: true; textFormat: Text.PlainText
                                    text: stage.launcher.clipMode ? (rowItem.modelData.text || "") : (rowItem.modelData.name || "")
                                    color: rowItem.modelData.kind === "WARN" ? stage.fgDim : (rowItem.selected ? stage.ink : stage.fgSub)
                                    font { family: Theme.font; pixelSize: Theme.sizeLg; weight: rowItem.selected ? Font.DemiBold : Font.Normal }
                                    elide: Text.ElideRight
                                }
                                LauncherLabel {
                                    visible: String(rowItem.modelData.sub || (stage.launcher.clipMode ? "#" + (rowItem.modelData.id || "") : "")).length > 0
                                    text: String(rowItem.modelData.sub || (stage.launcher.clipMode ? "#" + (rowItem.modelData.id || "") : ""))
                                    color: rowItem.selected ? stage.fgSub : stage.fgDim; font.pixelSize: Theme.sizeRead
                                    Layout.maximumWidth: Math.round(Math.min(listView.width * 0.6, Math.max(listView.width * 0.25, listView.width - rowName.implicitWidth - 170))); elide: Text.ElideRight
                                }
                                Item {
                                    visible: stage.launcher.clipMode && rowItem.selected; Layout.preferredWidth: 28; Layout.preferredHeight: 28
                                    LauncherLabel { anchors.centerIn: parent; text: "×"; color: stage.accentTint; font.pixelSize: Theme.sizeRead }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Delete this clip"); Accessible.onPressAction: stage.launcher.deleteClipAt(rowItem.index); onClicked: stage.launcher.deleteClipAt(rowItem.index) }
                                }
                                LauncherLabel { visible: !stage.launcher.clipMode && rowItem.selected; text: "↵"; color: stage.accentTint; font.pixelSize: Theme.sizeRead }
                            }
                        }
                    }
                }
            }
        }
        RowLayout {
            id: keyBar
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 32; spacing: 12
            Item { Layout.fillWidth: true }
            RowLayout {
                spacing: 8
                Repeater {
                    model: stage.launcher.clipMode ? [{ k: "↑↓", l: qsTr("Choose") }, { k: "↵", l: qsTr("Copy") }, { k: "Del", l: qsTr("Remove") }, { k: "Ctrl+Tab", l: qsTr("Apps") }, { k: "Esc", l: qsTr("Close") }]
                                                   : [{ k: "↵", l: qsTr("Open") }, { k: "Tab", l: qsTr("Complete a folder") }, { k: "Alt+↵", l: qsTr("Search the web") }, { k: "Esc", l: qsTr("Close") }]
                    RowLayout { id: kh; required property var modelData; spacing: 4; Kbd { text: kh.modelData.k; bare: stage.clear; foregroundColor: stage.clear ? stage.ink : stage.fgSub } LauncherLabel { text: kh.modelData.l; color: stage.fgSub; font.pixelSize: Theme.sizeRead } }
                }
            }
        }
    }

    Connections { target: stage.launcher; function onQueryChanged() { pull.tug(searchInput); if (searchInput.text !== stage.launcher.query) searchInput.text = stage.launcher.query } }
}
