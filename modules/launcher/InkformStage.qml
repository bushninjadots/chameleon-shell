pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components
import qs.modules.inkline
import "../../components/FileUrl.js" as FileUrl
// InkformStage — the launcher drawn in ink, with everything the classic one finds (= # / : and Lens, clipboard, Little Zen).
Item {
    id: stage
    required property var launcher
    property alias searchField: searchInput
    property alias resultList: listView
    signal dismissRequested()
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
    readonly property string sectionTitle: ({ files: qsTr("FILES & FOLDERS"), trans: qsTr("LIVE TRANSLATOR"), calc: qsTr("CALCULATOR"), units: qsTr("UNIT CONVERTER"), emoji: qsTr("EMOJI PICKER"), clip: qsTr("CLIPBOARD HISTORY") })[modeNow] || qsTr("RANKED RESULTS")
    readonly property color accentTint: Theme.prismPrimary
    readonly property color fgSub: Theme.textSecondary
    readonly property color fgDim: Theme.muted
    readonly property real backdropAlpha: Hypr.blurEnabled ? Math.max(0.54, Theme.hudScrimAlpha, Math.min(0.84, 0.34 + Theme.zoneLuma("center") * 0.52)) : 0.88
    readonly property bool backdropOn: String((ShellState.layout || {}).launcherBackdrop || "backdrop") !== "transparent"
    readonly property bool emptyMatches: launcher.query.trim() !== "" && (!res.length || res.every(row => (row.web && !row.promoted) || (row.file && row.kind === "WARN" && !row.path)))
    property bool imprinting: false
    property var imprintSelection: null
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
    onShownChanged: openT = shown ? 1 : 0
    Component.onCompleted: openT = shown ? 1 : 0
    InkformActivity { id: activity; stage: parent }
    Behavior on openT { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
    Accessible.role: Accessible.Dialog; Accessible.name: qsTr("Inkform application launcher")
    Rectangle {
        anchors.fill: parent
        opacity: 1 - stage.imprintT
        color: stage.dock || !stage.backdropOn ? "transparent" : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, stage.backdropAlpha)   // smoked dark glass regardless of hudContrast
        TapHandler { onTapped: stage.dismissRequested() }
    }
    InkformSilk { advancing: activity.advancing; anchors.fill: parent; shown: stage.shown && stage.backdropOn && !stage.dock && !stage.emptyMatches && !stage.imprinting; openT: stage.openT; query: stage.launcher.query }
    InklineSheet { id: sheet; anchors.fill: parent; dock: stage.dock; t: stage.openT; fade: 1 - stage.imprintT }
    Item {
        id: card; parent: sheet.well
        x: sheet.cardX; y: sheet.cardY; width: sheet.cardW; height: sheet.cardH
        opacity: (stage.dock ? Math.max(0, stage.openT * 2 - 1) : stage.openT) * (1 - 0.75 * stage.imprintT)
        scale: Theme.reducedMotion || stage.dock ? 1.0 : (0.975 + 0.025 * stage.openT)
        MouseArea { anchors.fill: parent; z: -1 }
        RowLayout {
            id: topHdr
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 36; spacing: 10
            Rectangle { Layout.preferredWidth: 18; Layout.preferredHeight: 18; radius: 9; color: stage.accentTint }
            LauncherLabel { text: qsTr("INKFORM"); color: Theme.text; font.pixelSize: Theme.sizeLg; font.weight: Font.DemiBold }
            Item { Layout.fillWidth: true }
            LauncherSmartActions { launcher: stage.launcher; visible: !stage.launcher.clipMode }
            Rectangle {
                visible: !stage.dock
                Layout.preferredWidth: 1; Layout.preferredHeight: 16
                color: Theme.hairline
            }
            Item {
                id: bgToggle
                visible: !stage.dock
                Layout.preferredWidth: bgLbl.implicitWidth + 14; Layout.preferredHeight: 20
                Rectangle {
                    anchors.fill: parent; radius: Theme.corner(4)
                    color: bgHit.containsMouse ? Theme.surface : "transparent"
                }
                Text {
                    id: bgLbl
                    anchors.centerIn: parent
                    text: stage.backdropOn ? qsTr("DIM") : qsTr("CLEAR")
                    color: !stage.backdropOn ? stage.accentTint : (bgHit.containsMouse ? Theme.text : Theme.textSecondary)
                    font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 0.6
                }
                MouseArea {
                    id: bgHit
                    anchors { fill: parent; topMargin: -2; bottomMargin: -2 }
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: stage.backdropOn ? qsTr("Background dimmed — switch to clear") : qsTr("Background clear — switch to dimmed")
                    onClicked: ShellState.set("layout", "launcherBackdrop", stage.backdropOn ? "transparent" : "backdrop")
                }
            }
        }
        Item {
            id: stageBox
            anchors { left: parent.left; right: parent.right; top: topHdr.bottom; bottom: keyBar.top; topMargin: 6; bottomMargin: 6 }
            Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: 1; opacity: 0.55; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.5; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } } }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; opacity: 0.55; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.5; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } } }
            Text { x: -4; y: -8; text: "+"; color: stage.fgDim; opacity: 0.55; font { family: Theme.fontMono; pixelSize: Theme.sizeMd } }
            Text { x: -4; y: parent.height - 9; text: "+"; color: stage.fgDim; opacity: 0.55; font { family: Theme.fontMono; pixelSize: Theme.sizeMd } }
            InkformCanvas {
                id: inkCanvas
                advancing: activity.advancing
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
                        color: Theme.text
                        selectionColor: Qt.rgba(stage.accentTint.r, stage.accentTint.g, stage.accentTint.b, 0.30)
                        selectedTextColor: Theme.text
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
            RowLayout {
                anchors { left: parent.left; bottom: parent.bottom; margins: 12 }
                spacing: 4
                LauncherLabel { text: qsTr("TOOLS"); color: stage.fgSub; font.pixelSize: Theme.sizeRead }
                Repeater {
                    model: [{ m: "apps", t: "APPS" }, { m: "files", t: "FILES" }, { m: "calc", t: "CALC" }, { m: "units", t: "UNITS" }, { m: "trans", t: "TRANS" }, { m: "emoji", t: "EMOJI" }, { m: "clip", t: "CLIP" }]
                    Rectangle {
                        id: modeBtn
                        required property var modelData
                        readonly property bool on: stage.modeNow === modelData.m
                        Layout.preferredWidth: mbLbl.implicitWidth + 12; Layout.preferredHeight: 20; radius: Theme.corner(2)
                        color: on ? stage.accentTint : (mbMa.containsMouse ? Theme.elevated : (stage.backdropOn ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.58) : "transparent"))
                        opacity: on ? 1.0 : 0.92
                        border.width: on || stage.backdropOn ? 1 : 0; border.color: on ? stage.accentTint : Theme.hairline
                        Accessible.role: Accessible.Button; Accessible.name: qsTr("Switch launcher tool to %1").arg(modelData.t)
                        Accessible.onPressAction: stage.launcher.setToolMode ? stage.launcher.setToolMode(modeBtn.modelData.m) : stage.launcher.switchMode(modeBtn.modelData.m)
                        // 20 px chip, 28 px hit area
                        MouseArea { id: mbMa; anchors { fill: parent; topMargin: -4; bottomMargin: -4 } hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: stage.launcher.setToolMode ? stage.launcher.setToolMode(modeBtn.modelData.m) : stage.launcher.switchMode(modeBtn.modelData.m) }
                        LauncherLabel { id: mbLbl; anchors.centerIn: parent; text: modeBtn.modelData.t; color: modeBtn.on ? Theme.base : stage.fgSub; font.pixelSize: Theme.sizeRead }
                    }
                }
                Rectangle {
                    visible: stage.launcher.query.length > 0
                    Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: Theme.corner(2)
                    color: clrMa.containsMouse ? Theme.elevated : (stage.backdropOn ? Theme.surface : "transparent")
                    border.width: stage.backdropOn ? 1 : 0; border.color: Theme.hairline
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Clear search")
                    MouseArea { id: clrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { stage.launcher.query = ""; searchInput.forceActiveFocus() } }
                    LauncherLabel { anchors.centerIn: parent; text: "×"; color: stage.fgSub; font.pixelSize: Theme.sizeRead }
                }
            }
            InkformResultsFx {
                id: resultsFx
                advancing: activity.advancing
                visible: !stage.emptyMatches && !stage.imprinting && stage.backdropOn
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
                    LauncherLabel { text: stage.sectionTitle; color: Theme.text; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium }
                    Item { Layout.fillWidth: true }
                    LauncherLabel { text: stage.emptyMatches ? (stage.res[0]?.web ? qsTr("No matches") : "") : String(stage.res.length).padStart(2, "0") + " " + qsTr("FOUND"); color: stage.fgSub; font.pixelSize: Theme.sizeRead }
                }
                LauncherLensPreview { Layout.fillWidth: true; visible: !stage.launcher.clipMode && CaptureService.rows.length > 0 && CaptureService.lensFile.length > 0 }
                Item {
                    id: listHost
                    Layout.fillWidth: true; clip: true
                    Layout.preferredHeight: stage.res.length > 0 ? Math.min(276, stage.res.length * 46) : 52
                    LauncherLabel { visible: stage.res.length === 0; anchors.centerIn: parent; text: stage.launcher.clipMode ? qsTr("CLIPBOARD HISTORY EMPTY") : qsTr("No matches"); color: stage.fgSub; font.pixelSize: Theme.sizeRead }
                    Rectangle {
                        visible: stage.activeRowInView
                        x: 0; width: listHost.width; height: 46; z: 0
                        y: stage.curIdx * 46 - listView.contentY
                        color: stage.backdropOn ? Qt.rgba(stage.accentTint.r, stage.accentTint.g, stage.accentTint.b, 0.11) : "transparent"
                        Behavior on y { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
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
                                    kind: rowItem.kind
                                    icon: stage.launcher.clipMode ? "" : stage.iconUrl(rowItem.modelData)
                                    badge: rowItem.badgeText
                                    ink: rowItem.modelData.kind === "WARN" ? stage.fgDim : rowItem.selected ? stage.accentTint : Theme.textSecondary
                                }
                                Text {
                                    Layout.fillWidth: true; textFormat: Text.PlainText
                                    text: stage.launcher.clipMode ? (rowItem.modelData.text || "") : (rowItem.modelData.name || "")
                                    color: rowItem.modelData.kind === "WARN" ? stage.fgDim : (rowItem.selected ? Theme.text : stage.fgSub)
                                    font { family: Theme.font; pixelSize: Theme.sizeLg; weight: rowItem.selected ? Font.DemiBold : Font.Normal }
                                    elide: Text.ElideRight
                                }
                                LauncherLabel {
                                    visible: String(rowItem.modelData.sub || (stage.launcher.clipMode ? "#" + (rowItem.modelData.id || "") : "")).length > 0
                                    text: String(rowItem.modelData.sub || (stage.launcher.clipMode ? "#" + (rowItem.modelData.id || "") : ""))
                                    color: rowItem.selected ? stage.fgSub : stage.fgDim; font.pixelSize: Theme.sizeRead
                                    Layout.maximumWidth: Math.round(listView.width * 0.6); elide: Text.ElideRight
                                }
                                Item {
                                    visible: stage.launcher.clipMode && rowItem.selected; Layout.preferredWidth: 28; Layout.preferredHeight: 28
                                    LauncherLabel { anchors.centerIn: parent; text: "×"; color: stage.accentTint; font.pixelSize: Theme.sizeRead }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: stage.launcher.deleteClipAt(rowItem.index) }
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
            LauncherLabel { visible: !stage.emptyMatches; text: stage.launcher.query.trim().length > 0 ? qsTr("LIVE MATCH · %1").arg(stage.activeItem ? (stage.activeItem.name || stage.activeItem.text || "") : qsTr("NONE")) : qsTr("READY"); color: stage.fgSub; font.pixelSize: Theme.sizeRead }
            Item { Layout.fillWidth: true }
            RowLayout {
                spacing: 8
                Repeater {
                    model: stage.launcher.clipMode ? [{ k: "↑↓", l: "NAV" }, { k: "↵", l: "COPY" }, { k: "DEL", l: "REMOVE" }, { k: "CTRL+TAB", l: "APPS" }, { k: "ESC", l: "CLOSE" }]
                                                   : [{ k: "~/", l: "FILES" }, { k: "TAB", l: "DIR" }, { k: "TR", l: "TRANS" }, { k: "=", l: "CALC" }, { k: "#", l: "UNITS" }, { k: ":", l: "EMOJI" }, { k: "ALT+↵", l: "ZEN" }]
                    RowLayout { id: kh; required property var modelData; spacing: 4; Kbd { text: kh.modelData.k } LauncherLabel { text: kh.modelData.l; color: stage.fgSub; font.pixelSize: Theme.sizeRead } }
                }
            }
        }
    }

    Connections { target: stage.launcher; function onQueryChanged() { if (searchInput.text !== stage.launcher.query) searchInput.text = stage.launcher.query } }
}
