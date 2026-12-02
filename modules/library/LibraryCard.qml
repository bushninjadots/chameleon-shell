pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import "../../services/library/LibraryLogic.js" as Logic

// LibraryCard — compact book card (grid tile or dense list row) with cover, source badge, and 24px+ action.
Rectangle {
    id: card
    required property var book
    property bool selected: false
    property bool listMode: false
    signal chosen()
    signal primaryTriggered()

    readonly property string srcLabel: Logic.sourceLabel(book.source)
    readonly property string badgeText: book.source === "local"
        ? String(book.format || "BOOK").toUpperCase()
        : (book.publicDomain ? "PD" : "LOAN")
    readonly property string coverSource: book.coverPath
        ? ("file://" + book.coverPath)
        : (book.coverUrl && Logic.isAllowedUrl(book.coverUrl) ? book.coverUrl : "")
    readonly property string monogram: String(book.title || "?").trim().slice(0, 2).toUpperCase()

    implicitHeight: listMode ? 48 : 112
    radius: 3
    color: selected ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.12)
         : hit.containsMouse ? Theme.surface : Theme.base
    border.width: 1
    border.color: selected || hit.activeFocus ? Theme.signal : Theme.hairline

    Rectangle { visible: card.selected; width: 2; height: parent.height; color: Theme.signal }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 6
        spacing: 8

        Rectangle {
            Layout.preferredWidth: card.listMode ? 26 : 56
            Layout.preferredHeight: card.listMode ? 36 : 84
            Layout.alignment: Qt.AlignVCenter
            radius: 2
            color: Theme.elevated
            border.width: 1
            border.color: Theme.hairline
            clip: true

            Image {
                id: cov
                anchors.fill: parent
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 96
                sourceSize.height: 128
                source: card.coverSource
                visible: status === Image.Ready
            }
            BentoLabel {
                anchors.centerIn: parent
                visible: cov.status !== Image.Ready
                text: card.monogram
                color: card.book.publicDomain ? Theme.nominal : Theme.muted
                font.pixelSize: card.listMode ? Theme.sizeXs : Theme.sizeMd
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: card.listMode ? 2 : 4

            BentoLabel {
                Layout.fillWidth: true
                text: String(card.book.title || "Untitled")
                color: card.selected ? Theme.text : Theme.text
                font.pixelSize: Theme.sizeMd
                maximumLineCount: card.listMode ? 1 : 2
                wrapMode: card.listMode ? Text.NoWrap : Text.Wrap
            }
            BentoLabel {
                Layout.fillWidth: true
                text: String(card.book.author || "Unknown Author")
                color: Theme.textSecondary
                font.pixelSize: Theme.sizeSm
                font.weight: Font.Normal
            }
            Item { Layout.fillHeight: !card.listMode; visible: !card.listMode }
            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Rectangle {
                    implicitWidth: srcTxt.implicitWidth + 8
                    implicitHeight: 16
                    radius: 2
                    color: Theme.elevated
                    BentoLabel { id: srcTxt; anchors.centerIn: parent; text: card.srcLabel; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                }
                Rectangle {
                    implicitWidth: fmtTxt.implicitWidth + 8
                    implicitHeight: 16
                    radius: 2
                    color: "transparent"
                    border.width: 1
                    border.color: card.book.publicDomain ? Theme.nominal : Theme.hairline
                    BentoLabel {
                        id: fmtTxt
                        anchors.centerIn: parent
                        text: card.badgeText
                        color: card.book.publicDomain ? Theme.nominal : Theme.textSecondary
                        font.pixelSize: Theme.sizeXs
                    }
                }
                BentoLabel {
                    visible: card.book.isSaved === true
                    text: "★"
                    color: Theme.signal
                    font.pixelSize: Theme.sizeSm
                }
                Item { Layout.fillWidth: true }
            }
        }
    }

    PanelAction {
        id: hit
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        label: String(card.book.title || "Book") + " by " + String(card.book.author || "Unknown")
        onActivated: card.chosen()
        onDoubleClicked: card.primaryTriggered()
    }
}
