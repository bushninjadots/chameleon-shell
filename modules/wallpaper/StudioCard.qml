pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// StudioCard — thumbnail tile in WallpaperStudio showing resolution, triage badge, and panel queue index.
Item {
    id: root
    required property var itemData
    required property bool selected
    required property bool composing
    required property bool batchSelected
    required property int queuePos          // -1 when not queued for make-panels
    property bool labelled: false          // a page that works on sizes or selections is open: show the badge and the box
    property bool ticking: false           // the page for several pictures is open: every card shows its box
    readonly property bool attended: labelled || selected || hover.hovered
    signal selectRequested(string path)
    signal viewRequested(string path)
    signal rangeRequested()                  // Shift and click: everything from the selected picture to this one
    signal queueToggled(string path)
    signal batchToggled(string path)

    readonly property color badgeColor: itemData.status === "pass" ? Theme.nominal
                                      : itemData.status === "upscalable" ? Theme.text
                                      : itemData.status === "portrait" ? Theme.decor
                                      : Theme.warning
    readonly property string badgeText: itemData.status === "pass" ? qsTr("Large enough")
                                      : itemData.status === "upscalable" ? qsTr("Can be upscaled")
                                      : itemData.status === "portrait" ? qsTr("Tall")
                                      : itemData.status === "small" ? qsTr("Too small") : itemData.pending ? qsTr("Reading size") : qsTr("Cannot be read")

    HoverHandler { id: hover }
    Accessible.role: Accessible.Button
    Accessible.name: itemData.w > 0 ? qsTr("%1, %2 × %3").arg(itemData.name).arg(itemData.w).arg(itemData.h) : itemData.name
    Accessible.description: badgeText
    Accessible.onPressAction: root.selectRequested(root.itemData.path)

    Rectangle {
        anchors.fill: parent; anchors.margins: 3
        radius: Theme.corner(4)
        color: cardMa.containsMouse || root.selected ? Theme.elevated : Theme.surface
        border.width: root.selected ? 1.5 : 1
        border.color: root.selected ? Theme.signal : root.queuePos >= 0 ? Theme.decor : Theme.outline

        StudioThumb {
            id: thumbnail
            anchors { fill: parent; margins: 2; bottomMargin: 24 }
            entry: root.itemData
        }

        // Status pill (top-left)
        Rectangle {
            visible: root.attended && !root.itemData.pending && thumbnail.status === Image.Ready
            x: 5; y: 5; height: 15; width: stLbl.implicitWidth + 8; radius: Theme.corner(2)
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86)
            border.width: 1; border.color: root.badgeColor
            Text {
                id: stLbl; anchors.centerIn: parent
                text: root.badgeText
                color: root.badgeColor; font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold
            }
        }

        MouseArea {
            id: cardMa
            Accessible.ignored: true   // the card has the name
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: event => {
                if (event.modifiers & Qt.ShiftModifier) root.rangeRequested()
                else if (event.modifiers & Qt.ControlModifier) root.batchToggled(root.itemData.path)
                else root.selectRequested(root.itemData.path)
            }
            onDoubleClicked: event => { if (!(event.modifiers & (Qt.ShiftModifier | Qt.ControlModifier))) root.viewRequested(root.itemData.path) }
        }

        // Panel queue button (top-right): click adds/removes from make-panels queue
        Rectangle {
            visible: root.composing || root.queuePos >= 0
            x: parent.width - width - 5; y: 5; height: 24; width: 26; radius: Theme.corner(2)
            color: root.queuePos >= 0 ? Theme.signal : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86)
            border.width: 1; border.color: root.queuePos >= 0 ? Theme.signal : (qMa.containsMouse ? Theme.text : Theme.outline)
            Accessible.role: Accessible.Button
            Accessible.name: root.queuePos >= 0 ? qsTr("Take out of the collage") : qsTr("Add to the collage")
            Accessible.onPressAction: root.queueToggled(root.itemData.path)
            Text {
                anchors.centerIn: parent
                text: root.queuePos >= 0 ? ("#" + (root.queuePos + 1)) : "+"
                color: root.queuePos >= 0 ? Theme.base : Theme.textSecondary
                font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold
            }
            MouseArea {
                id: qMa; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: root.queueToggled(root.itemData.path)
            }
        }

        Rectangle {
            visible: root.ticking || root.selected || hover.hovered || root.batchSelected
            x: parent.width - width - (root.composing || root.queuePos >= 0 ? 35 : 5)
            y: 5; height: 24; width: 24; radius: Theme.corner(2)
            color: root.batchSelected ? Theme.signal : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86)
            border.width: 1; border.color: root.batchSelected ? Theme.signal : (batchMa.containsMouse ? Theme.text : Theme.textSecondary)
            Accessible.role: Accessible.CheckBox
            Accessible.name: root.batchSelected ? qsTr("Untick %1").arg(root.itemData.name)
                : qsTr("Tick %1").arg(root.itemData.name)
            Accessible.checked: root.batchSelected
            Accessible.onPressAction: root.batchToggled(root.itemData.path)
            Text {
                anchors.centerIn: parent
                text: root.batchSelected ? "✓" : ""
                color: root.batchSelected ? Theme.base : Theme.textSecondary
                font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold
            }
            MouseArea {
                id: batchMa; anchors.fill: parent; anchors.margins: -3
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: root.batchToggled(root.itemData.path)
            }
        }

        // Bottom metadata bar
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 2 }
            height: 21; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88)
            Text {
                anchors { left: parent.left; leftMargin: 4; right: dimLbl.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
                text: root.itemData.name; elide: Text.ElideMiddle
                textFormat: Text.PlainText
                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeRead
            }
            Text {
                id: dimLbl
                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                text: root.itemData.w > 0 ? (root.itemData.w + "×" + root.itemData.h) : "—"
                color: Theme.textSecondary; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeRead
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: thumbnail.status === Image.Error
        text: qsTr("Preview unavailable")
        color: Theme.textSecondary
        font.family: Theme.font
        font.pixelSize: Theme.sizeRead
    }
}
