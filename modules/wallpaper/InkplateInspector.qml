pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// InkplateInspector — compact zero-void darkroom inspector with clear accent hierarchy
// (Apply as the sole solid vermilion CTA, translucent accent chips, FocusRing on keyboard navigation).
Rectangle {
    id: root

    property int currentNumber: 1
    property int totalCount: 0
    property string titleText: ""
    property string dimensionsText: "—"
    property var paletteColors: []
    property bool starred: false
    property string outputTarget: "All outputs"
    property string fitMode: "Fill"
    property string speedMode: "Normal"
    property string statusText: ""
    property bool hasSelection: true
    property bool expandedPreview: false

    signal starToggled()
    signal outputChangedTo(string out)
    signal fitChangedTo(string fit)
    signal speedChangedTo(string spd)
    signal applyRequested()
    signal expandToggled()

    readonly property var outputModel: ["All outputs"].concat(Quickshell.screens.map(s => s.name))

    implicitHeight: bodyCol.implicitHeight + 24
    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.56, Math.min(0.84, Theme.glassFloor * 0.85)))
    border.width: 1
    border.color: Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.22)
    radius: Theme.radiusLg

    component SegChip: Rectangle {
        id: sc
        property string text: ""
        property bool on: false
        signal clicked()
        Layout.fillWidth: true; implicitHeight: 24; radius: Theme.radiusSm
        activeFocusOnTab: true
        Accessible.role: Accessible.Button; Accessible.name: sc.text
        color: sc.on ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16) : (sm.pressed ? Theme.base : (sm.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)))
        border.width: 1; border.color: sc.on ? Theme.signal : (sm.containsMouse ? Theme.signal : Theme.hairline)
        FocusRing { shown: sc.activeFocus; controlRadius: 3 }
        Text { anchors.centerIn: parent; text: sc.text; textFormat: Text.PlainText; color: sc.on ? Theme.signalInk : Theme.text; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: sc.on ? Font.DemiBold : Font.Medium } }
        MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sc.clicked() }
        Keys.onSpacePressed: sc.clicked()
        Keys.onReturnPressed: sc.clicked()
        Keys.onEnterPressed: sc.clicked()
    }

    component IconBtn: Rectangle {
        id: ib
        property string text: ""; property bool accent: false; property bool lit: false; property bool enabledState: true
        signal clicked()
        opacity: enabledState ? 1 : 0.45; implicitHeight: 28; radius: Theme.radiusSm
        activeFocusOnTab: enabledState
        Accessible.role: Accessible.Button; Accessible.name: ib.text
        color: ib.accent ? Theme.signal : (ibm.pressed ? Theme.base : (ibm.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.76)))
        border.width: 1; border.color: (ib.accent || ib.lit || ibm.containsMouse) ? Theme.signal : Theme.hairline
        FocusRing { shown: ib.activeFocus; controlRadius: 3 }
        Text { anchors.centerIn: parent; text: ib.text; textFormat: Text.PlainText; color: ib.accent ? Theme.base : (ib.lit ? Theme.signalInk : Theme.text); font { family: Theme.font; pixelSize: Theme.sizeMd; weight: ib.accent ? Font.DemiBold : Font.Medium } }
        MouseArea { id: ibm; anchors.fill: parent; enabled: ib.enabledState; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ib.clicked() }
        Keys.onSpacePressed: if (ib.enabledState) ib.clicked()
        Keys.onReturnPressed: if (ib.enabledState) ib.clicked()
        Keys.onEnterPressed: if (ib.enabledState) ib.clicked()
    }

    ColumnLayout {
        id: bodyCol
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.spaceLg }
        spacing: 9

        RowLayout {
            Layout.fillWidth: true; spacing: Theme.spaceSm
            Text { Layout.fillWidth: true; text: qsTr("PRINT %1 / %2").arg(String(root.currentNumber).padStart(2, "0")).arg(String(root.totalCount).padStart(2, "0")); color: Theme.textSecondary; font { family: Theme.fontMono; pixelSize: Theme.sizeRead; letterSpacing: 1.0 } }
            Text { text: root.dimensionsText; color: Theme.muted; font { family: Theme.fontMono; pixelSize: Theme.sizeRead; features: Theme.fontFeatures } }
            IconBtn { Layout.preferredWidth: 26; implicitHeight: 24; text: root.starred ? "★" : "☆"; lit: root.starred; onClicked: root.starToggled() }
        }

        Text {
            Layout.fillWidth: true; elide: Text.ElideRight
            text: root.titleText || qsTr("No wallpaper selected")
            color: Theme.text
            font { family: Theme.fontDisplay; pixelSize: Theme.sizeLg; weight: Font.DemiBold }
        }

        RowLayout {
            Layout.fillWidth: true; Layout.preferredHeight: 14; Layout.maximumHeight: 14; spacing: 3
            Repeater {
                model: root.paletteColors.length > 0 ? root.paletteColors : [Theme.surface, Theme.elevated, Theme.hairline, Theme.muted, Theme.signal]
                Rectangle { id: sw; required property var modelData; Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.radiusXs; color: sw.modelData }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true; spacing: Theme.spaceXs
            Text { text: qsTr("OUTPUT"); color: Theme.textSecondary; font { family: Theme.fontMono; pixelSize: Theme.sizeRead; letterSpacing: 1.0 } }
            ChameleonSelect {
                Layout.fillWidth: true
                model: root.outputModel
                currentIndex: Math.max(0, root.outputModel.indexOf(root.outputTarget))
                Accessible.name: qsTr("Target display output")
                onActivated: i => root.outputChangedTo(root.outputModel[i] || "All outputs")
            }
        }

        ColumnLayout {
            Layout.fillWidth: true; spacing: Theme.spaceXs
            Text { text: qsTr("FRAMING"); color: Theme.textSecondary; font { family: Theme.fontMono; pixelSize: Theme.sizeRead; letterSpacing: 1.0 } }
            RowLayout {
                Layout.fillWidth: true; spacing: 5
                Repeater {
                    model: ["Fill", "Fit"]
                    SegChip { required property string modelData; text: modelData; on: root.fitMode === modelData; onClicked: root.fitChangedTo(modelData) }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true; spacing: Theme.spaceXs
            Text { text: qsTr("INK SPEED"); color: Theme.textSecondary; font { family: Theme.fontMono; pixelSize: Theme.sizeRead; letterSpacing: 1.0 } }
            RowLayout {
                Layout.fillWidth: true; spacing: 5
                Repeater {
                    model: ["Fast", "Normal", "Slow"]
                    SegChip { required property string modelData; text: modelData; on: root.speedMode === modelData; onClicked: root.speedChangedTo(modelData) }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true; spacing: Theme.spaceSm
            IconBtn { Layout.fillWidth: true; accent: true; text: qsTr("Apply ↵"); enabledState: root.hasSelection; onClicked: root.applyRequested() }
            IconBtn { Layout.preferredWidth: 32; text: root.expandedPreview ? "✕" : "⛶"; lit: root.expandedPreview; onClicked: root.expandToggled() }
        }

        Text {
            visible: root.statusText.length > 0
            Layout.fillWidth: true; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
            text: root.statusText; color: Theme.textSecondary
            Accessible.role: Accessible.StatusBar
            font { family: Theme.fontMono; pixelSize: Theme.sizeRead; features: Theme.fontFeatures }
        }
    }
}
