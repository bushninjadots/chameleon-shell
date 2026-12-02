pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.bento
import qs.modules.island
import "../../services/library/LibraryLogic.js" as Logic

// LibraryDetail — selected book inspector: cover, metadata, Open / Download EPUB, Save, and legal loan/store links.
Rectangle {
    id: detail
    property var book: null
    readonly property var links: Logic.legalLinks(book)
    readonly property bool hasLocalPath: Boolean(book && book.path)
    readonly property bool canDownload: Boolean(book && !book.path && book.publicDomain && Logic.isPublicDomainDownloadUrl(book.downloadUrl))
    readonly property bool saved: book ? LibraryService.isReadLater(book) : false
    readonly property string coverSource: !book ? ""
        : book.coverPath ? ("file://" + book.coverPath)
        : (book.coverUrl && Logic.isAllowedUrl(book.coverUrl) ? book.coverUrl : "")

    color: Theme.base
    border.width: 1
    border.color: Theme.hairline
    radius: 3

    BentoLabel {
        anchors.centerIn: parent
        visible: !detail.book
        text: qsTr("SELECT A BOOK FOR ACTIONS & LEGAL LINKS")
        color: Theme.muted
        font.pixelSize: Theme.sizeSm
    }

    Flickable {
        visible: detail.book !== null
        anchors.fill: parent
        anchors.margins: 10
        contentHeight: col.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        ColumnLayout {
            id: col
            width: parent.width
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Rectangle {
                    Layout.preferredWidth: 52
                    Layout.preferredHeight: 74
                    radius: 2
                    color: Theme.elevated
                    border.width: 1
                    border.color: Theme.hairline
                    clip: true
                    Image {
                        id: img
                        anchors.fill: parent
                        asynchronous: true
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 104
                        sourceSize.height: 148
                        source: detail.coverSource
                        visible: status === Image.Ready
                    }
                    BentoLabel {
                        anchors.centerIn: parent
                        visible: img.status !== Image.Ready
                        text: detail.book ? String(detail.book.format || "BK").toUpperCase() : ""
                        color: Theme.muted
                        font.pixelSize: Theme.sizeXs
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    BentoLabel {
                        Layout.fillWidth: true
                        text: detail.book ? String(detail.book.title || "") : ""
                        font.pixelSize: Theme.sizeLg
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                    }
                    BentoLabel {
                        Layout.fillWidth: true
                        text: detail.book ? String(detail.book.author || "Unknown Author") : ""
                        color: Theme.textSecondary
                        font.pixelSize: Theme.sizeMd
                        font.weight: Font.Medium
                    }
                    BentoLabel {
                        Layout.fillWidth: true
                        text: detail.book ? [
                            Logic.sourceLabel(detail.book.source),
                            detail.book.format ? String(detail.book.format).toUpperCase() : "",
                            detail.book.size ? Logic.formatBytes(detail.book.size) : "",
                            detail.book.year ? String(detail.book.year) : "",
                            detail.book.isbn ? ("ISBN " + detail.book.isbn) : ""
                        ].filter(Boolean).join(" · ") : ""
                        color: Theme.muted
                        font.pixelSize: Theme.sizeXs
                    }
                }
            }

            BentoLabel {
                visible: Boolean(detail.book && detail.book.summary)
                Layout.fillWidth: true
                text: detail.book ? String(detail.book.summary || "") : ""
                color: Theme.textSecondary
                font.pixelSize: Theme.sizeSm
                font.weight: Font.Normal
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight
            }

            // Primary actions (Open / Download EPUB / Save)
            Flow {
                Layout.fillWidth: true
                spacing: 5
                IslandButton {
                    visible: detail.hasLocalPath
                    implicitHeight: 24
                    selected: true
                    text: "OPEN (" + Logic.readerLabel(LibraryService.activeReader) + ")"
                    label: "Open book in " + LibraryService.activeReader
                    onActivated: LibraryService.openBook(detail.book, "")
                }
                Repeater {
                    model: detail.hasLocalPath ? LibraryService.readerChoices : []
                    IslandButton {
                        required property var modelData
                        implicitHeight: 24
                        visible: modelData.id !== LibraryService.activeReader
                        text: modelData.label
                        label: "Open in " + modelData.label
                        onActivated: LibraryService.openBook(detail.book, modelData.id)
                    }
                }
                IslandButton {
                    visible: detail.canDownload
                    implicitHeight: 24
                    on: true
                    enabled: !LibraryService.downloading
                    text: LibraryService.downloading ? "DOWNLOADING…" : "DOWNLOAD EPUB"
                    label: "Download public-domain EPUB"
                    onActivated: LibraryService.downloadBook(detail.book)
                }
                IslandButton {
                    visible: Boolean(detail.book && detail.book.detailUrl && Logic.isAllowedUrl(detail.book.detailUrl))
                    implicitHeight: 24
                    text: "SOURCE PAGE"
                    label: "Open book page on source catalog"
                    onActivated: LibraryService.openExternal(detail.book.detailUrl)
                }
                IslandButton {
                    implicitHeight: 24
                    selected: detail.saved
                    text: detail.saved ? "SAVED ★" : "READ LATER"
                    label: detail.saved ? "Remove from saved" : "Save to Read Later"
                    onActivated: LibraryService.toggleReadLater(detail.book)
                }
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.hairline }
            BentoLabel { text: qsTr("BORROW // LIBRARY CARD"); color: Theme.muted; font.pixelSize: Theme.sizeXs }
            Flow {
                Layout.fillWidth: true
                spacing: 5
                Repeater {
                    model: detail.links.loans
                    IslandButton {
                        required property var modelData
                        implicitHeight: 24
                        text: modelData.label.toUpperCase()
                        label: "Borrow on " + modelData.label
                        onActivated: LibraryService.openExternal(modelData.url)
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.hairline }
            BentoLabel { text: qsTr("BUY / SUBSCRIPTION"); color: Theme.muted; font.pixelSize: Theme.sizeXs }
            Flow {
                Layout.fillWidth: true
                spacing: 5
                Repeater {
                    model: detail.links.stores
                    IslandButton {
                        required property var modelData
                        implicitHeight: 24
                        text: modelData.label.toUpperCase()
                        label: "Open on " + modelData.label
                        onActivated: LibraryService.openExternal(modelData.url)
                    }
                }
            }
        }
    }
}
