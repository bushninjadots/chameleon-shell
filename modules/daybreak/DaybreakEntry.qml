pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.daybreak

// DaybreakEntry — one history row of the Faultline rail (sandbox .day-entry): glyph badge, app + time,
// summary, body, and a mark-read check while unread. Critical urgency gets warning ink with an explicit [!] tag.
Rectangle {
    id: entry
    required property var modelData
    required property var host

    readonly property bool read: DaybreakState.readIds[String(entry.modelData.id)] === true
    readonly property bool critical: entry.modelData.urgency === "critical"
    readonly property real padX: 0
    readonly property real padY: 20
    readonly property real gap: 12
    readonly property string bodyText: String(entry.modelData.body || "").replace(/<[^>]*>/g, "").trim()

    implicitHeight: Math.max(glyph.height, textCol.implicitHeight) + entry.padY * 2
    color: "transparent"
    Accessible.role: Accessible.ListItem
    Accessible.name: (entry.critical ? "Critical, " : "") + (entry.read ? "" : "Unread, ") + entry.modelData.appName + ": "
                     + entry.modelData.summary + (entry.bodyText ? ". " + entry.bodyText : "")

    Rectangle {
        id: glyph
        x: entry.padX
        y: entry.padY
        width: 31
        height: width
        radius: 0
        color: entry.critical ? Theme.warning : "transparent"
        border.width: 1
        border.color: entry.critical ? Theme.warning : Theme.hairline
        DaybreakIcon {
            anchors.centerIn: parent
            name: "bell"
            color: entry.critical ? Theme.base : entry.read ? Theme.muted : Theme.textSecondary
        }
    }

    Column {
        id: textCol
        x: glyph.x + glyph.width + entry.gap
        y: entry.padY
        width: Math.max(0, entry.width - x - entry.padX - 30 - entry.gap)
        spacing: 4
        Row {
            spacing: 8
            Text {
                text: entry.modelData.appName
                textFormat: Text.PlainText          // other apps' strings: never parsed as rich text
                color: Theme.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeSm
                font.weight: Font.DemiBold
            }
            Text {
                text: NotificationService.formatTime(entry.modelData.timestamp)
                color: Theme.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeSm
                font.features: Theme.fontFeatures
            }
            Text {
                visible: entry.critical
                text: "[!] CRITICAL"
                color: Theme.warning
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeSm
                font.weight: Font.DemiBold
            }
        }
        Text {
            width: parent.width
            text: entry.modelData.summary || entry.modelData.appName
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            color: entry.critical ? Theme.warning : Theme.text
            font.family: Theme.fontDisplay
            font.pixelSize: Theme.sizeXl * 1.25 // sandbox 23 / 14 px
            font.weight: Font.Bold
            lineHeight: 1
        }
        Text {
            visible: entry.bodyText !== ""
            width: parent.width
            text: entry.bodyText
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 6
            elide: Text.ElideRight
            color: Theme.textSecondary
            font.family: Theme.font
            font.pixelSize: Theme.sizeLg
            lineHeight: 1.2
        }
    }

    DaybreakButton {
        visible: !entry.read
        x: entry.width - entry.padX - width
        y: entry.padY - 2
        width: 30; height: 32
        minW: 30
        padX: 0
        icon: "check"
        square: true
        ink: Theme.text
        accessibleName: "Mark notification read"
        onActivated: DaybreakState.markRead(entry.modelData.id)
    }

    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.hairline }
}
