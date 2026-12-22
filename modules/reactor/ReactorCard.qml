import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import qs.services
import qs.components

// ReactorCard — one compact row (the bar's tabs and the shelf lists): an optional index, a 30 px cover (or the title's
// first letter on a tint when there is none), a title and a sub line. Plain rows: hover lays a soft tint, only the
// focused or playing row gets an outline. With queueable, hover (or focus) shows ▶ play now and ⤵ play next.
Rectangle {
    id: card
    required property var host
    property string num: ""
    property url art: ""
    property string title: ""
    property string sub: ""
    property bool current: false
    property bool queueable: false
    readonly property bool hot: area.containsMouse || nowBtn.hovered || nextBtn.hovered
    signal picked()
    signal queueNext()

    Layout.fillWidth: true
    Layout.minimumWidth: 60
    Layout.maximumWidth: 260          // two cards don't stretch across the whole bar (R-3); the row left-aligns them
    implicitHeight: 40
    radius: Theme.corner(7)
    color: "transparent"
    InkPointerReaction {
        anchors.fill: parent
        active: card.hot
        selected: card.current
        radius: Theme.corner(7)
        accent: card.current ? Theme.signal : card.host.accent
    }
    border.width: card.activeFocus || card.current ? 1 : 0
    border.color: Theme.signal
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: card.title + (card.sub ? ", " + card.sub : "")
    Accessible.onPressAction: card.picked()
    Keys.onSpacePressed: card.picked()
    Keys.onReturnPressed: card.picked()

    component Act: Rectangle {
        id: act
        property string glyph: ""
        property string label: ""
        readonly property bool hovered: actArea.containsMouse
        signal hit()
        implicitWidth: 26
        implicitHeight: 26
        radius: 13
        color: act.hovered ? card.host.accent : Qt.rgba(card.host.accent.r, card.host.accent.g, card.host.accent.b, 0.16)
        Accessible.role: Accessible.Button
        Accessible.name: act.label
        Text { anchors.centerIn: parent; text: act.glyph; color: act.hovered ? Theme.base : Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd }
        MouseArea { id: actArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: act.hit() }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: { card.forceActiveFocus(Qt.MouseFocusReason); card.picked() }
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        spacing: 8
        Text {
            visible: card.num !== ""
            text: card.num
            color: Theme.textSecondary
            font.family: Theme.fontMono
            font.pixelSize: Theme.sizeMd
        }
        Rectangle {
            implicitWidth: 30
            implicitHeight: 30
            radius: Theme.corner(6)
            border.width: 1
            border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
            Rectangle {
                id: artMask
                anchors.fill: parent
                anchors.margins: 1
                radius: parent.radius - 1
                visible: false
                layer.enabled: cover.status === Image.Ready
            }
            color: Qt.rgba(card.host.accent.r, card.host.accent.g, card.host.accent.b, 0.16)
            Text {                                       // no cover: the title's first letter
                anchors.centerIn: parent
                visible: cover.status !== Image.Ready
                text: (card.title.match(/[\p{L}\p{N}]/u) || ["♪"])[0].toUpperCase()
                color: card.host.accent
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.sizeLg
                font.weight: Font.DemiBold
            }
            Image {
                id: cover
                anchors.fill: parent
                source: card.art
                sourceSize: Qt.size(60, 60)
                anchors.margins: 1
                clip: true
                layer.enabled: status === Image.Ready
                layer.effect: MultiEffect { maskEnabled: true; maskSource: artMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.animMs(180) } }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: card.title
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.sizeLg
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: card.sub
                color: card.current ? Theme.signal : Theme.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeMd
                elide: Text.ElideRight
            }
        }
        Act {
            id: nowBtn
            visible: card.queueable && (card.hot || card.activeFocus)
            glyph: "▶"
            label: qsTr("Play %1 now").arg(card.title)
            onHit: card.picked()
        }
        Act {
            id: nextBtn
            visible: card.queueable && (card.hot || card.activeFocus)
            glyph: "⤵"
            label: qsTr("Play %1 next").arg(card.title)
            onHit: card.queueNext()
        }
    }
}
