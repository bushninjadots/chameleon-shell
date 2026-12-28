import QtQuick
import qs.services
import qs.components

// NewsStory — the news pop-up when it was tapped: what is being told, with a button that opens it and one that stops the voice.
Column {
    id: root
    spacing: 4
    Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: NewsVoice.source + (NewsVoice.waiting ? " · " + qsTr("getting the voice ready…") : ""); color: Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeMd } }
    Text {
        textFormat: Text.PlainText
        width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
        text: (NewsVoice.title || qsTr("Reading what is new")).replace(/\+\+/g, "\u2060+\u2060+")      // C++ stays in one piece
        color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeLg; weight: Font.DemiBold; features: ({ calt: 0, liga: 0 }) }
    }
    Item { width: 1; height: 3 }
    Row {
        spacing: 6
        Press { visible: Boolean(NewsVoice.item && NewsVoice.item.url); text: qsTr("Open"); onPressed: { AppCatalog.open(NewsVoice.item.url); NewsVoice.card = false } }
        Press { visible: NewsVoice.talking; text: qsTr("Stop talking"); onPressed: NewsService.stop() }
    }
    component Press: Rectangle {
        id: btn
        property string text: ""
        signal pressed()
        width: Math.ceil(name.implicitWidth) + 20; height: Math.max(26, Math.ceil(name.implicitHeight) + 10)
        radius: Theme.corner(5)
        color: act.containsMouse ? Theme.elevated : Theme.surface
        border.width: 1; border.color: Theme.hairline
        Text { id: name; anchors.centerIn: parent; text: btn.text; color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeMd; weight: Font.Medium } }
        PanelAction { id: act; anchors.fill: parent; label: btn.text; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onActivated: btn.pressed() }
    }
}
