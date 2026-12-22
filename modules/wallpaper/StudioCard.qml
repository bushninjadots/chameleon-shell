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
    property bool useOriginal: false
    onItemDataChanged: useOriginal = false
    signal selectRequested(string path)
    signal queueToggled(string path)
    signal batchToggled(string path)

    readonly property color badgeColor: itemData.status === "pass" ? Theme.nominal
                                      : itemData.status === "upscalable" ? Theme.signal
                                      : itemData.status === "portrait" ? Theme.decor
                                      : Theme.warning
    readonly property string badgeText: itemData.status === "pass" ? qsTr("Meets target")
                                      : itemData.status === "upscalable" ? qsTr("Can upscale 4×")
                                      : itemData.status === "portrait" ? qsTr("Portrait")
                                      : itemData.status === "small" ? qsTr("Below target") : itemData.pending ? qsTr("Reading dimensions") : qsTr("Unreadable")

    Accessible.role: Accessible.Button
    Accessible.name: itemData.w > 0 ? qsTr("%1, %2 × %3").arg(itemData.name).arg(itemData.w).arg(itemData.h) : itemData.name
    Accessible.description: badgeText
    Accessible.onPressAction: root.selectRequested(root.itemData.path)

    Rectangle {
        anchors.fill: parent; anchors.margins: 3
        radius: Theme.corner(4)
        color: cardMa.containsMouse || root.selected ? Theme.elevated : Theme.surface
        border.width: root.selected ? 1.5 : 1
        border.color: root.selected ? Theme.signal : root.queuePos >= 0 ? Theme.decor : Theme.hairline

        Image {
            id: thumbnail
            anchors { fill: parent; margins: 2; bottomMargin: 23 }
            // Use the cached 320x180 thumbnail when the scan found one (folder = Wallpapers/, set by
            // wall-prep-scan.py); fall back to the original image for any other folder.
            readonly property bool useThumb: !root.useOriginal && Boolean(root.itemData.thumb)
            source: useThumb ? String(root.itemData.thumb) : WallpaperStudioService.imageUrl(root.itemData.path)
            sourceSize.width: useThumb ? 0 : 300
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            clip: true
            onStatusChanged: if (status === Image.Error && useThumb) root.useOriginal = true
        }

        // Status pill (top-left)
        Rectangle {
            visible: !root.itemData.pending && thumbnail.status === Image.Ready
            x: 5; y: 5; height: 15; width: stLbl.implicitWidth + 8; radius: Theme.corner(2)
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86)
            border.width: 1; border.color: root.badgeColor
            Text {
                id: stLbl; anchors.centerIn: parent
                text: root.badgeText
                color: root.badgeColor; font.family: Theme.font; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
            }
        }

        MouseArea {
            id: cardMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.selectRequested(root.itemData.path)
        }

        // Panel queue button (top-right): click adds/removes from make-panels queue
        Rectangle {
            visible: root.composing || root.queuePos >= 0
            x: parent.width - width - 5; y: 5; height: 24; width: 26; radius: Theme.corner(2)
            color: root.queuePos >= 0 ? Theme.signal : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86)
            border.width: 1; border.color: root.queuePos >= 0 ? Theme.signal : (qMa.containsMouse ? Theme.text : Theme.hairline)
            Accessible.role: Accessible.Button
            Accessible.name: root.queuePos >= 0 ? ("Remove from panel queue #" + (root.queuePos + 1)) : "Add to panel queue"
            Accessible.onPressAction: root.queueToggled(root.itemData.path)
            Text {
                anchors.centerIn: parent
                text: root.queuePos >= 0 ? ("#" + (root.queuePos + 1)) : "+"
                color: root.queuePos >= 0 ? Theme.base : Theme.textSecondary
                font.family: Theme.font; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
            }
            MouseArea {
                id: qMa; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: root.queueToggled(root.itemData.path)
            }
        }

        Rectangle {
            x: parent.width - width - (root.composing || root.queuePos >= 0 ? 35 : 5)
            y: 5; height: 24; width: 26; radius: Theme.corner(2)
            color: root.batchSelected ? Theme.signal : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86)
            border.width: 1; border.color: root.batchSelected ? Theme.signal : (batchMa.containsMouse ? Theme.text : Theme.hairline)
            Accessible.role: Accessible.CheckBox
            Accessible.name: root.batchSelected ? qsTr("Remove %1 from batch selection").arg(root.itemData.name)
                : qsTr("Add %1 to batch selection").arg(root.itemData.name)
            Accessible.checked: root.batchSelected
            Accessible.onPressAction: root.batchToggled(root.itemData.path)
            Text {
                anchors.centerIn: parent
                text: root.batchSelected ? "✓" : "+"
                color: root.batchSelected ? Theme.base : Theme.textSecondary
                font.family: Theme.font; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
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
                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeSm
            }
            Text {
                id: dimLbl
                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                text: root.itemData.w > 0 ? (root.itemData.w + "×" + root.itemData.h) : "—"
                color: Theme.textSecondary; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeSm
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: thumbnail.status === Image.Error
        text: qsTr("Preview unavailable")
        color: Theme.textSecondary
        font.family: Theme.font
        font.pixelSize: Theme.sizeSm
    }


}
