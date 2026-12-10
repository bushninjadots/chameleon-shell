pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// InkformStage — Arrival living-ink launcher UI with transparent blurred backing, Matugen prism palette,
// full Spotlight (= / # / :) + Little Zen ([W] / Alt+Enter) + Lens + Clipboard parity.
Item {
    id: stage
    required property var launcher
    property alias searchField: searchInput
    property alias resultList: listView
    signal dismissRequested()

    readonly property var res: stage.launcher.results || []
    readonly property int curIdx: Math.max(0, Math.min(Math.max(0, res.length - 1), stage.launcher.currentIndex || 0))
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

    // the launcher window is only hidden between uses, so open/close follows the window, not `visible`
    readonly property bool shown: visible && !!Window.window && Window.window.visible
    property real openT: 0
    onShownChanged: openT = shown ? 1 : 0
    Component.onCompleted: openT = shown ? 1 : 0
    Behavior on openT { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }

    Accessible.role: Accessible.Dialog
    Accessible.name: qsTr("Inkform application launcher")

    // Translucent blurred backdrop (Hyprland chameleon-launcher blur sees through low alpha cleanly)
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Hypr.blurEnabled ? Math.max(0.24, Theme.hudScrimAlpha) : 0.84)   // adaptive: hud scrim on bright wallpapers
        TapHandler { onTapped: stage.dismissRequested() }
    }

    Item {
        id: card
        width: Math.min(1160, Math.max(680, parent.width - 72))
        height: Math.min(548, Math.max(428, parent.height - 92))
        anchors.centerIn: parent
        opacity: stage.openT
        scale: Theme.reducedMotion ? 1.0 : (0.975 + 0.025 * stage.openT)
        MouseArea { anchors.fill: parent; z: -1 }

        RowLayout {
            id: topHdr
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 36; spacing: 10
            Rectangle { Layout.preferredWidth: 18; Layout.preferredHeight: 18; radius: 9; color: stage.accentTint }
            LauncherLabel { text: qsTr("INKFORM"); color: Theme.text; font.pixelSize: Theme.sizeLg; font.weight: Font.DemiBold }
            Item { Layout.fillWidth: true }
            LauncherSmartActions { launcher: stage.launcher; visible: !stage.launcher.clipMode }
        }

        Item {
            id: stageBox
            anchors { left: parent.left; right: parent.right; top: topHdr.bottom; bottom: keyBar.top; topMargin: Theme.spaceSm; bottomMargin: Theme.spaceSm }

            Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: 1; opacity: 0.55; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.5; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } } }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; opacity: 0.55; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.5; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } } }
            Text { x: -4; y: -8; text: "+"; color: Theme.hudMuted; opacity: 0.55; font { family: Theme.fontMono; pixelSize: Theme.sizeMd } }
            Text { x: -4; y: parent.height - 9; text: "+"; color: Theme.hudMuted; opacity: 0.55; font { family: Theme.fontMono; pixelSize: Theme.sizeMd } }

            InkformCanvas {
                id: inkCanvas
                anchors.fill: parent
                query: stage.launcher.query
                scrollOffset: Math.max(0, queryMeasure.advanceWidth - searchInput.width + 6)
                editCursor: searchInput.cursorPosition
                activeItem: stage.activeItem
                clipMode: stage.launcher.clipMode
                ringCx: stageBox.width * 0.285
                ringCy: stageBox.height * 0.50
                ringR: Math.min(stageBox.width * 0.17, stageBox.height * 0.34)   // decoration: smaller than the results panel
                wordX: queryRow.x + queryBox.x
                wordY: queryRow.y
                wordH: queryRow.height
                wordFontFamily: Theme.fontDisplay
                wordFontSize: Theme.sizeXl * 2
                iconX: queryRow.x + glyphSpace.x + glyphSpace.width / 2
                iconY: queryRow.y + glyphSpace.y + glyphSpace.height / 2
                iconSize: glyphSpace.height
                rowYs: stage.visRowYs
                rowStartX: resultsCol.x - 12
                selectedRowIndex: stage.visSelIdx
            }

            // Centered query + leading morphing glyph space sitting inside the dynamic C-ring
            Item {
                id: queryRow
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
                        Keys.onEscapePressed: { if (stage.launcher.query.length > 0) stage.launcher.query = ""; else stage.dismissRequested() }
                        Keys.onPressed: e => {
                            if ((e.modifiers & Qt.AltModifier) && e.key >= Qt.Key_1 && e.key <= Qt.Key_3) { stage.launcher.smart(e.key - Qt.Key_0); e.accepted = true }
                            else if ((e.modifiers & Qt.ControlModifier) && (e.key === Qt.Key_J || e.key === Qt.Key_K)) { stage.launcher.moveSelection(e.key === Qt.Key_J ? 1 : -1); e.accepted = true }
                            else if (stage.launcher.clipMode && e.key === Qt.Key_Delete && ((e.modifiers & Qt.ShiftModifier) || (searchInput.selectedText.length === 0 && searchInput.cursorPosition === searchInput.text.length))) { stage.launcher.deleteClipAt(stage.launcher.currentIndex); e.accepted = true }
                        }

                        Text { visible: searchInput.text.length === 0; anchors.verticalCenter: parent.verticalCenter; text: stage.launcher.clipMode ? qsTr("Filter") : qsTr("Search"); color: Theme.hudMuted; font: searchInput.font }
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
                anchors { left: parent.left; bottom: parent.bottom; margins: Theme.spaceLg }
                spacing: 5
                LauncherLabel { text: qsTr("TOOLS"); color: Theme.hudMuted; font.pixelSize: Theme.sizeRead }
                Repeater {
                    model: [{ m: "apps", t: "APPS" }, { m: "files", t: "FILES" }, { m: "calc", t: "CALC" }, { m: "units", t: "UNITS" }, { m: "trans", t: "TRANS" }, { m: "emoji", t: "EMOJI" }, { m: "clip", t: "CLIP" }]
                    Rectangle {
                        id: modeBtn
                        required property var modelData
                        readonly property bool on: stage.modeNow === modelData.m
                        Layout.preferredWidth: mbLbl.implicitWidth + 12; Layout.preferredHeight: 20; radius: Theme.radiusXs
                        color: on ? stage.accentTint : (mbMa.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.58))
                        opacity: on ? 1.0 : 0.92
                        border.width: 1; border.color: on ? stage.accentTint : Theme.hairline
                        Accessible.role: Accessible.Button; Accessible.name: qsTr("Switch launcher tool to %1").arg(modelData.t)
                        Accessible.onPressAction: stage.launcher.setToolMode ? stage.launcher.setToolMode(modeBtn.modelData.m) : stage.launcher.switchMode(modeBtn.modelData.m)
                        // 20 px chip, 28 px hit area
                        MouseArea { id: mbMa; anchors { fill: parent; topMargin: -4; bottomMargin: -4 } hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: stage.launcher.setToolMode ? stage.launcher.setToolMode(modeBtn.modelData.m) : stage.launcher.switchMode(modeBtn.modelData.m) }
                        LauncherLabel { id: mbLbl; anchors.centerIn: parent; text: modeBtn.modelData.t; color: modeBtn.on ? Theme.base : Theme.hudMuted; font.pixelSize: Theme.sizeRead }
                    }
                }
                Rectangle {
                    visible: stage.launcher.query.length > 0
                    Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: Theme.radiusXs
                    color: clrMa.containsMouse ? Theme.elevated : Theme.surface; border.width: 1; border.color: Theme.hairline
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Clear search")
                    MouseArea { id: clrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { stage.launcher.query = ""; searchInput.forceActiveFocus() } }
                    LauncherLabel { anchors.centerIn: parent; text: "×"; color: Theme.hudMuted; font.pixelSize: Theme.sizeRead }
                }
            }

            InkformResultsFx {
                id: resultsFx
                anchors { fill: resultsCol; margins: -12 }
                z: -1
                activeRowVisible: stage.activeRowInView
                activeRowY: (stage.visRowYs.length > stage.visSelIdx ? (stage.visRowYs[stage.visSelIdx] - (resultsCol.y - 12)) : 48)
                accentColor: stage.accentTint
                pulseKey: stage.launcher.query + "|" + stage.res.length
            }

            ColumnLayout {
                id: resultsCol
                x: Math.round(stageBox.width * 0.56); width: Math.round(stageBox.width * 0.41)
                anchors.verticalCenter: parent.verticalCenter; spacing: Theme.spaceMd

                RowLayout {
                    Layout.fillWidth: true
                    LauncherLabel { text: stage.sectionTitle; color: Theme.text; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium }
                    Item { Layout.fillWidth: true }
                    LauncherLabel { text: String(stage.res.length).padStart(2, "0") + " " + qsTr("FOUND"); color: Theme.hudMuted; font.pixelSize: Theme.sizeRead }
                }

                LauncherLensPreview { Layout.fillWidth: true; visible: !stage.launcher.clipMode && CaptureService.rows.length > 0 && CaptureService.lensFile.length > 0 }

                Item {
                    id: listHost
                    Layout.fillWidth: true; clip: true
                    Layout.preferredHeight: stage.res.length > 0 ? Math.min(276, stage.res.length * 46) : 52

                    LauncherLabel { visible: stage.res.length === 0; anchors.centerIn: parent; text: stage.launcher.clipMode ? qsTr("CLIPBOARD HISTORY EMPTY") : qsTr("NO MATCHES · ALT+↵ SEARCH WEB"); color: Theme.hudMuted; font.pixelSize: Theme.sizeRead }

                    Rectangle {
                        visible: stage.activeRowInView
                        x: 0; width: listHost.width; height: 46; z: 0
                        y: stage.curIdx * 46 - listView.contentY
                        color: Qt.rgba(stage.accentTint.r, stage.accentTint.g, stage.accentTint.b, 0.11)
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
                            readonly property string iconUrl: (!stage.launcher.clipMode && modelData.icon)
                                ? (String(modelData.icon).indexOf("/") === 0 ? "file://" + modelData.icon : Quickshell.iconPath(modelData.icon, true)) : ""
                            readonly property bool showBadge: !rImg.visible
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
                                anchors.fill: parent; anchors.leftMargin: Theme.spaceLg; anchors.rightMargin: Theme.spaceLg; spacing: 10
                                LauncherLabel { text: String(rowItem.index + 1).padStart(2, "0"); color: rowItem.selected ? stage.accentTint : Theme.hudMuted; font.pixelSize: Theme.sizeRead }
                                Item {
                                    Layout.preferredWidth: rowItem.showBadge && (rowItem.modelData.command || rowItem.modelData.smart) ? Math.max(28, badgeLbl.implicitWidth + 10) : 20
                                    Layout.preferredHeight: 20
                                    Image { id: rImg; anchors.fill: parent; sourceSize: Qt.size(20, 20); asynchronous: true; source: rowItem.iconUrl; visible: rowItem.iconUrl.length > 0 && status === Image.Ready; smooth: true }
                                    Rectangle {
                                        anchors.fill: parent; radius: Theme.radiusXs; visible: rowItem.showBadge
                                        color: Theme.elevated; border.width: 1
                                        border.color: rowItem.modelData.kind === "WARN" ? Theme.hairline : ((rowItem.modelData.command || rowItem.modelData.web) ? stage.accentTint : Theme.hairline)
                                        LauncherLabel {
                                            id: badgeLbl; anchors.centerIn: parent; text: rowItem.badgeText; font.pixelSize: Theme.sizeRead
                                            color: rowItem.modelData.kind === "WARN" ? Theme.hudMuted : ((rowItem.modelData.command || rowItem.modelData.web) ? stage.accentTint : Theme.hudMuted)
                                        }
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true; textFormat: Text.PlainText
                                    text: stage.launcher.clipMode ? (rowItem.modelData.text || "") : (rowItem.modelData.name || "")
                                    color: rowItem.modelData.kind === "WARN" ? Theme.hudMuted : (rowItem.selected ? Theme.text : Theme.hudMuted)
                                    font { family: Theme.font; pixelSize: Theme.sizeLg; weight: rowItem.selected ? Font.DemiBold : Font.Normal }
                                    elide: Text.ElideRight
                                }
                                LauncherLabel {
                                    visible: String(rowItem.modelData.sub || (stage.launcher.clipMode ? "#" + (rowItem.modelData.id || "") : "")).length > 0
                                    text: String(rowItem.modelData.sub || (stage.launcher.clipMode ? "#" + (rowItem.modelData.id || "") : ""))
                                    color: rowItem.selected ? Theme.hudMuted : Theme.hudMuted; font.pixelSize: Theme.sizeRead
                                    Layout.maximumWidth: 112; elide: Text.ElideRight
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
            height: 32; spacing: 14
            LauncherLabel { text: stage.launcher.query.trim().length > 0 ? qsTr("LIVE MATCH · %1").arg(stage.activeItem ? (stage.activeItem.name || stage.activeItem.text || "") : qsTr("NONE")) : qsTr("READY"); color: Theme.hudMuted; font.pixelSize: Theme.sizeRead }
            Item { Layout.fillWidth: true }
            RowLayout {
                spacing: Theme.spaceMd
                Repeater {
                    model: stage.launcher.clipMode ? [{ k: "↑↓", l: "NAV" }, { k: "↵", l: "COPY" }, { k: "DEL", l: "REMOVE" }, { k: "CTRL+TAB", l: "APPS" }, { k: "ESC", l: "CLOSE" }]
                                                   : [{ k: "~/", l: "FILES" }, { k: "TAB", l: "DIR" }, { k: "TR", l: "TRANS" }, { k: "=", l: "CALC" }, { k: "#", l: "UNITS" }, { k: ":", l: "EMOJI" }, { k: "ALT+↵", l: "ZEN" }]
                    RowLayout { id: kh; required property var modelData; spacing: Theme.spaceXs; Kbd { text: kh.modelData.k } LauncherLabel { text: kh.modelData.l; color: Theme.hudMuted; font.pixelSize: Theme.sizeRead } }
                }
            }
        }
    }

    Connections { target: stage.launcher; function onQueryChanged() { if (searchInput.text !== stage.launcher.query) searchInput.text = stage.launcher.query } }
}
