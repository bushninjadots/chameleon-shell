pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// InkplateInspector — the Preview view's side panel with clear accent hierarchy
// (Apply as the sole solid vermilion CTA, translucent accent chips, FocusRing on keyboard navigation).
Rectangle {
    id: root

    property int currentNumber: 1
    property int totalCount: 0
    property string titleText: ""
    property string dimensionsText: ""
    property var paletteColors: []
    property bool starred: false
    property bool canStar: true              // Wallhaven results are not yours yet
    property string outputTarget: "All outputs"
    property string fitMode: "Fill"
    property string statusText: ""
    property bool hasSelection: true
    property bool expandedPreview: false

    signal starToggled()
    signal outputChangedTo(string out)
    signal fitChangedTo(string fit)
    signal applyRequested()
    signal expandToggled()

    readonly property var outputModel: ["All outputs"].concat(Quickshell.screens.map(s => s.name))

    implicitHeight: bodyCol.implicitHeight + 24
    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.56, Math.min(0.84, Theme.glassFloor * 0.85)))
    border.width: 1
    border.color: Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.22)
    radius: Theme.corner(6)

    component SegChip: Rectangle {
        id: sc
        property string text: ""
        property string hint: ""
        property bool on: false
        signal clicked()
        Layout.fillWidth: true; implicitHeight: 24; radius: Theme.corner(3)
        activeFocusOnTab: true
        Accessible.role: Accessible.Button; Accessible.name: sc.text; Accessible.description: sc.hint
        color: sc.on ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16) : (sm.pressed ? Theme.base : (sm.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)))
        border.width: 1; border.color: sc.on ? Theme.signal : (sm.containsMouse ? Theme.signal : Theme.hairline)
        FocusRing { shown: sc.activeFocus; controlRadius: Theme.corner(3) }
        Text { anchors.centerIn: parent; text: sc.text; textFormat: Text.PlainText; color: sc.on ? Theme.signal : Theme.text; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: sc.on ? Font.DemiBold : Font.Medium } }
        MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sc.clicked() }
        Keys.onSpacePressed: sc.clicked()
        Keys.onReturnPressed: sc.clicked()
        Keys.onEnterPressed: sc.clicked()
        Loader { active: sc.hint !== "" && sm.containsMouse; sourceComponent: ChameleonTooltip { parent: sc; visible: true; text: sc.hint } }
    }

    component IconBtn: Rectangle {
        id: ib
        property string text: ""; property string hint: ""; property bool accent: false; property bool lit: false; property bool enabledState: true
        signal clicked()
        opacity: enabledState ? 1 : 0.45; implicitHeight: 28; radius: Theme.corner(3)
        activeFocusOnTab: enabledState
        Accessible.role: Accessible.Button; Accessible.name: ib.accent ? ib.text : ib.hint
        color: ib.accent ? Theme.signal : (ibm.pressed ? Theme.base : (ibm.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.76)))
        border.width: 1; border.color: (ib.accent || ib.lit || ibm.containsMouse) ? Theme.signal : Theme.hairline
        FocusRing { shown: ib.activeFocus; controlRadius: Theme.corner(3) }
        Text { anchors.centerIn: parent; text: ib.text; textFormat: Text.PlainText; color: ib.accent ? Theme.base : (ib.lit ? Theme.signal : Theme.text); font { family: Theme.font; pixelSize: Theme.sizeMd; weight: ib.accent ? Font.DemiBold : Font.Medium } }
        MouseArea { id: ibm; anchors.fill: parent; enabled: ib.enabledState; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ib.clicked() }
        Keys.onSpacePressed: if (ib.enabledState) ib.clicked()
        Keys.onReturnPressed: if (ib.enabledState) ib.clicked()
        Keys.onEnterPressed: if (ib.enabledState) ib.clicked()
        Loader { active: ib.hint !== "" && ibm.containsMouse; sourceComponent: ChameleonTooltip { parent: ib; visible: true; text: ib.hint } }
    }

    ColumnLayout {
        id: bodyCol
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
        spacing: 8

        RowLayout {
            Layout.fillWidth: true; spacing: 6
            Text { Layout.fillWidth: true; text: root.totalCount > 0 ? qsTr("%1 of %2").arg(root.currentNumber).arg(root.totalCount) : qsTr("No pictures"); color: Theme.textSecondary; font { family: Theme.fontMono; pixelSize: Theme.sizeRead; features: Theme.fontFeatures } }
            Text { text: root.dimensionsText; color: Theme.muted; font { family: Theme.fontMono; pixelSize: Theme.sizeRead; features: Theme.fontFeatures } }
            IconBtn { visible: root.canStar; Layout.preferredWidth: 26; implicitHeight: 24; text: root.starred ? "★" : "☆"; lit: root.starred; hint: root.starred ? qsTr("Remove the star (F)") : qsTr("Star it (F)"); onClicked: root.starToggled() }
        }

        Text {
            Layout.fillWidth: true; elide: Text.ElideRight
            textFormat: Text.PlainText
            text: root.titleText || qsTr("No wallpaper selected")
            color: Theme.text
            font { family: Theme.fontDisplay; pixelSize: Theme.sizeLg; weight: Font.DemiBold }
        }

        RowLayout {
            visible: root.paletteColors.length > 0
            Layout.fillWidth: true; Layout.preferredHeight: 14; Layout.maximumHeight: 14; spacing: 3
            Repeater {
                model: root.paletteColors
                Rectangle { id: sw; required property var modelData; Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.corner(2); color: sw.modelData }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true; spacing: 4
            Text { text: qsTr("Screen"); color: Theme.textSecondary; font { family: Theme.fontMono; pixelSize: Theme.sizeRead } }
            ChameleonSelect {
                Layout.fillWidth: true
                model: root.outputModel.map((o, i) => i === 0 ? qsTr("All screens") : o)
                currentIndex: Math.max(0, root.outputModel.indexOf(root.outputTarget))
                Accessible.name: qsTr("Which screen to set")
                onActivated: i => root.outputChangedTo(root.outputModel[i] || "All outputs")
            }
        }

        ColumnLayout {
            Layout.fillWidth: true; spacing: 4
            Text { text: qsTr("Size on screen"); color: Theme.textSecondary; font { family: Theme.fontMono; pixelSize: Theme.sizeRead } }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                Repeater {
                    model: [{ v: "Fill", t: qsTr("Fill"), h: qsTr("Covers the whole screen; edges may be cut off") }, { v: "Fit", t: qsTr("Fit"), h: qsTr("Shows the whole picture; may leave bars at the sides") }]
                    SegChip { required property var modelData; text: modelData.t; hint: modelData.h; on: root.fitMode === modelData.v; onClicked: root.fitChangedTo(modelData.v) }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true; spacing: 6
            IconBtn { Layout.fillWidth: true; accent: true; text: qsTr("Apply ↵"); enabledState: root.hasSelection; onClicked: root.applyRequested() }
            IconBtn { Layout.preferredWidth: 32; text: root.expandedPreview ? "✕" : "⛶"; hint: root.expandedPreview ? qsTr("Smaller preview (Space)") : qsTr("Bigger preview (Space)"); lit: root.expandedPreview; onClicked: root.expandToggled() }
        }

        Text {
            visible: root.statusText.length > 0
            Layout.fillWidth: true; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
            text: root.statusText; color: root.statusText.startsWith("[!]") ? Theme.warning : Theme.textSecondary
            Accessible.role: Accessible.StatusBar
            font { family: Theme.fontMono; pixelSize: Theme.sizeRead; features: Theme.fontFeatures }
        }
    }
}
