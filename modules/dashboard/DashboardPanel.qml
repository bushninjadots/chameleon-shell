pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Io
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.bento.cards
import qs.modules.connections
import qs.modules.island
import "../../services/theme/ThemePack.js" as ThemePack

// DashboardPanel — 1260x760 modular dashboard surface with 86px 6-tab left rail, lazy pages, and corner edit ribbon.
Rectangle {
    id: panel
    property bool open: false
    property int tab: 0
    property int textFocusCount: 0
    property string themeUrlInput: ""
    property string themeInstallStatus: ""
    property var parsedTheme: null

    readonly property var metrics: parsedTheme ? parsedTheme.metrics : ({ pageWidth: 1260, pageGap: 14, columns: [372, 395, 325] })
    readonly property var shapeCfg: parsedTheme ? parsedTheme.shape : ({ rounding: 1, border: 1, labels: false, alpha: 0.94, blur: false })
    readonly property real radiusScale: Math.max(0, Number(shapeCfg.rounding ?? 1))
    readonly property int gap: Math.max(6, Number(metrics.pageGap || 14))
    readonly property var tabs: [
        { name: "HOME", icon: "⌂" }, { name: "SYSTEM", icon: "⊞" }, { name: "SCREEN", icon: "◷" },
        { name: "NETWORK", icon: "◎" }, { name: "AUDIO", icon: "♫" }, { name: "SETTINGS", icon: "⚙" }
    ]
    readonly property alias homeBoard: homeBoardItem
    signal closeRequested()

    // Bridge object matching Bento Card expectations while mapping drill-downs to dashboard tabs
    readonly property var panelBridge: QtObject {
        property bool visible: panel.open
        property string view: "home"
        property bool cockpit: (ShellState.bar("top").shape || "") === "notch"
        property bool twoCol: true
        property bool editLayout: homeBoardItem.editing
        property date agendaDate: new Date()
        property string pwTargetSsid: ""
        property var bar: ({ barId: "top", prismRimOn: false })
        signal changed()
        function registerTextFocus(on) { panel.textFocusCount = Math.max(0, panel.textFocusCount + (on ? 1 : -1)) }
        function requestClose() { panel.closeRequested() }
        function openSubView(v) {
            if (v === "wifi" || v === "bt") panel.go(3)
            else if (v === "audio") panel.go(4)
            else if (v === "power") panel.go(1)
            else if (v === "agenda") panel.go(2)
        }
        function openAgenda(d) { agendaDate = d; panel.go(2) }
    }
    BentoViews { id: dashViews; panel: panel.panelBridge }

    function go(i) { tab = ((i % tabs.length) + tabs.length) % tabs.length; textFocusCount = 0 }
    onOpenChanged: if (!open) textFocusCount = 0
    function loadSamplePack(rawJson) {
        const res = ThemePack.parseThemePack(rawJson)
        if (!res.error) parsedTheme = res
        return res
    }
    function installThemeUrl(urlText) {
        if (installProc.running) return false
        const check = ThemePack.validateThemeUrl(urlText)
        if (!check.ok) { themeInstallStatus = "[!] " + check.error; return false }
        themeInstallStatus = "Fetching " + check.fileName + "…"
        installProc.outputText = ""; installProc.errorText = ""
        installProc.command = [Qt.resolvedUrl("../../tools/theme-install.sh").toString().replace(/^file:\/\//, ""), check.url]
        installProc.running = true
        return true
    }

    Process {
        id: installProc
        property string outputText: ""
        property string errorText: ""
        stdout: StdioCollector { onStreamFinished: installProc.outputText = text.trim() }
        stderr: StdioCollector { onStreamFinished: installProc.errorText = text.trim() }
        onExited: code => panel.themeInstallStatus = code === 0 ? (outputText || qsTr("Theme installed")) : "[!] " + (errorText || outputText || qsTr("Install failed (%1)").arg(code))
    }

    radius: Math.round(16 * radiusScale)
    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.88, Number(shapeCfg.alpha ?? 0.94)))
    border.width: Math.max(0, Number(shapeCfg.border ?? 1))
    border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
    clip: true
    focus: true

    BentoInkBackdrop {
        anchors.fill: parent
        anchors.margins: 1
        shown: panel.open
        showAmbientOrb: false
        silkOpacity: 0.16
        cornerRadius: panel.radius
        useExternalPointer: true
        extMousePos: dashPtr.pointerPos
        extMouseStrength: dashPtr.pointerStrength
    }
    Rectangle {
        x: Math.max(8, panel.radius); y: 1; width: Math.max(0, panel.width - x * 2); height: 1
        color: Theme.glassSheenTop; z: 2
    }
    PointerInkLayer { id: dashPtr; anchors.fill: parent; z: 40; active: panel.open }

    Keys.onPressed: event => {
        const ctrl = Boolean(event.modifiers & Qt.ControlModifier)
        if (ctrl && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) { go(tab + ((event.modifiers & Qt.ShiftModifier || event.key === Qt.Key_Backtab) ? -1 : 1)); event.accepted = true }
        else if (ctrl && event.key >= Qt.Key_1 && event.key <= Qt.Key_6) { go(event.key - Qt.Key_1); event.accepted = true }
        else if (ctrl && event.key === Qt.Key_E && tab === 0) { homeBoardItem.editing = !homeBoardItem.editing; event.accepted = true }
        else if (event.key === Qt.Key_Escape && panel.textFocusCount === 0) { if (homeBoardItem.editing) homeBoardItem.editing = false; else panel.closeRequested(); event.accepted = true }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: panel.gap
        spacing: panel.gap

        // 86px 6-Tab Left Rail with gliding active indicator
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 86
            radius: Math.round(12 * panel.radiusScale)
            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.78)
            border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)

            Rectangle {
                x: 8; width: parent.width - 16; height: railCol.itemHeight
                y: railCol.y + panel.tab * (railCol.itemHeight + railCol.spacing)
                radius: Math.round(10 * panel.radiusScale)
                color: Theme.signal
                Behavior on y { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
            }

            Column {
                id: railCol
                readonly property real itemHeight: Math.max(32, Math.min(58, (parent.height - 42 - 5 * spacing) / 6))
                anchors.horizontalCenter: parent.horizontalCenter
                y: 10; spacing: 6
                Repeater {
                    model: panel.tabs
                    Item {
                        id: tabItem
                        required property var modelData
                        required property int index
                        readonly property bool current: panel.tab === index
                        width: 70; height: railCol.itemHeight
                        InkPointerReaction { radius: Math.round(10 * panel.radiusScale); showRail: false; selected: tabItem.current }
                        Column {
                            anchors.centerIn: parent; spacing: 3
                            BentoLabel { anchors.horizontalCenter: parent.horizontalCenter; text: tabItem.modelData.icon; font.pixelSize: Theme.sizeLg; color: tabItem.current ? Theme.base : Theme.textSecondary }
                            BentoLabel { anchors.horizontalCenter: parent.horizontalCenter; text: tabItem.modelData.name; font.pixelSize: Theme.sizeXs; color: tabItem.current ? Theme.base : Theme.textSecondary }
                        }
                        PanelAction {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            Accessible.role: Accessible.PageTab
                            label: qsTr("%1 dashboard tab").arg(tabItem.modelData.name)
                            onActivated: panel.go(tabItem.index)
                        }
                    }
                }
            }

            BentoLabel {
                anchors.bottom: parent.bottom; anchors.bottomMargin: 10; anchors.horizontalCenter: parent.horizontalCenter
                text: "CTRL+TAB"; font.pixelSize: Theme.sizeXs; color: Theme.muted
            }
        }

        // Lazy-Visited Pages Host
        Item {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true

            // Page 0: 3-col Widget Board (always mounted when visited)
            Item {
                anchors.fill: parent
                readonly property bool cur: panel.tab === 0
                property bool visited: true
                visible: cur && panel.open
                opacity: cur ? 1 : 0
                Behavior on opacity { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }
                DashboardBoard {
                    id: homeBoardItem
                    anchors.fill: parent
                    active: parent.cur && panel.open
                    panelBridge: panel.panelBridge
                    colBase: panel.metrics.columns
                    pageGap: panel.gap
                    showLegends: panel.shapeCfg.labels === true
                    cardRadius: Math.round(12 * panel.radiusScale)
                    cardBorder: Number(panel.shapeCfg.border ?? 1)
                    surfaceAlpha: Number(panel.shapeCfg.alpha ?? 0.92)
                }
            }

            // Lazy pages 1..5
            Repeater {
                model: [
                    { idx: 1, comp: sysComp }, { idx: 2, comp: screenComp },
                    { idx: 3, comp: netComp }, { idx: 4, comp: audioComp }, { idx: 5, comp: cfgComp }
                ]
                Loader {
                    id: pageLoader
                    required property var modelData
                    readonly property bool cur: panel.tab === modelData.idx
                    property bool visited: false
                    onCurChanged: if (cur) visited = true
                    anchors.fill: parent
                    active: cur && panel.open
                    sourceComponent: modelData.comp
                    visible: cur && panel.open
                    opacity: cur ? 1 : 0
                    Behavior on opacity { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }
                    transform: Translate {
                        y: pageLoader.cur ? 0 : (pageLoader.modelData.idx > panel.tab ? 28 : -28)
                        Behavior on y { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
                    }
                    onLoaded: if (item && item.active !== undefined) item.active = Qt.binding(() => pageLoader.cur && panel.open)
                }
            }
        }
    }

    // Corner Edit Ribbon (bottom-right diagonal accent toggle on Home tab)
    Item {
        anchors.right: parent.right; anchors.bottom: parent.bottom
        width: 110; height: 110
        visible: panel.tab === 0
        opacity: ribbonAct.containsMouse || homeBoardItem.editing ? 1 : 0.25
        Behavior on opacity { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(150) } }

        Shape {
            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillColor: homeBoardItem.editing ? Theme.nominal : Theme.signal
                PathMove { x: 110; y: 66 }
                PathLine { x: 110; y: 110 }
                PathLine { x: 66; y: 110 }
                PathLine { x: 110; y: 66 }
            }
        }
        BentoLabel {
            x: 84; y: 84
            text: homeBoardItem.editing ? "✓" : "✎"
            font.pixelSize: Theme.sizeMd
            color: Theme.base
        }
        PanelAction {
            id: ribbonAct
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            label: homeBoardItem.editing ? qsTr("Finish editing board") : qsTr("Customize dashboard widgets")
            onActivated: homeBoardItem.editing = !homeBoardItem.editing
        }
    }

    Component { id: sysComp; Item { property bool active: false; TelemetryCard { anchors.fill: parent; panel: panel.panelBridge } } }
    Component { id: screenComp; Item { property bool active: false; CalendarCard { anchors.fill: parent; panel: panel.panelBridge } } }
    Component { id: netComp; Item { property bool active: false; Loader { anchors.fill: parent; active: parent.active; sourceComponent: dashViews.wifi } } }
    Component { id: audioComp; Item { property bool active: false; Loader { anchors.fill: parent; active: parent.active; sourceComponent: dashViews.audio } } }
    Component {
        id: cfgComp
        ColumnLayout {
            property bool active: false
            spacing: 10
            BentoLabel { text: qsTr("THEME PACK ENGINE // SYS.CFG INTEGRATION PREVIEW"); font.pixelSize: Theme.sizeMd; color: Theme.text }
            BentoLabel {
                text: panel.parsedTheme ? qsTr("Active pack: %1 (gap %2px · rounding %3x)").arg(panel.parsedTheme.name).arg(panel.gap).arg(panel.radiusScale) : qsTr("Using live Chameleon Matugen tokens")
                font.pixelSize: Theme.sizeSm; color: Theme.textSecondary
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                IslandField { placeholder: qsTr("https://…/theme.json"); onTextChanged: panel.themeUrlInput = text; Layout.fillWidth: true; onAccepted: panel.installThemeUrl(panel.themeUrlInput) }
                IslandButton { text: qsTr("INSTALL PACK"); label: qsTr("Install JSON theme pack"); onActivated: panel.installThemeUrl(panel.themeUrlInput) }
            }
            BentoLabel { visible: panel.themeInstallStatus.length > 0; text: panel.themeInstallStatus; font.pixelSize: Theme.sizeSm; color: panel.themeInstallStatus.indexOf("[!]") === 0 ? Theme.warning : Theme.nominal }
            Item { Layout.fillHeight: true }
        }
    }
}
