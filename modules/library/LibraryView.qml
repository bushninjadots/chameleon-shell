pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.island
import "../../services/library/LibraryLogic.js" as Logic

// LibraryView — search-first local & public-domain library workspace inside HudFrame.
HudFrame {
    id: view
    tagText: "SYS.LIBRARY // LOCAL & PUBLIC DOMAIN"
    frameStyle: (ShellState.bar("top").shape || "") === "notch" ? "cockpit" : "hairline"
    padding: 10

    property string activeTab: "local"       // local | online | saved
    property string sourceFilter: "all"
    property string formatFilter: "all"
    property bool listMode: false
    property int selectedIndex: 0
    property alias queryText: searchInput.text
    readonly property alias searchBox: searchInput

    readonly property var filteredBooks: Logic.mergeAndFilter(
        LibraryService.localBooks, LibraryService.onlineBooks, LibraryService.readLater,
        { tab: activeTab, query: searchInput.text, sourceFilter: sourceFilter, formatFilter: formatFilter }
    )
    readonly property var selectedBook: filteredBooks.length > 0
        ? filteredBooks[Math.max(0, Math.min(selectedIndex, filteredBooks.length - 1))]
        : null

    signal closeRequested()

    function focusSearch() { searchInput.forceActiveFocus() }
    function submitSearch() {
        if (activeTab === "online") LibraryService.searchOnline(searchInput.text, sourceFilter)
        else if (selectedBook) openSelected()
    }
    function openSelected() {
        if (!selectedBook) return
        if (selectedBook.path) LibraryService.openBook(selectedBook, "")
        else if (selectedBook.publicDomain && Logic.isPublicDomainDownloadUrl(selectedBook.downloadUrl)) LibraryService.downloadBook(selectedBook)
        else if (selectedBook.detailUrl) LibraryService.openExternal(selectedBook.detailUrl)
    }
    function moveSelection(delta) {
        if (!filteredBooks.length) return
        selectedIndex = Math.max(0, Math.min(filteredBooks.length - 1, selectedIndex + delta))
    }

    onFilteredBooksChanged: {
        if (selectedIndex >= filteredBooks.length) selectedIndex = Math.max(0, filteredBooks.length - 1)
    }
    onActiveTabChanged: {
        selectedIndex = 0
        if (activeTab === "local") sourceFilter = "all"
        else formatFilter = "all"
        if (activeTab === "online" && searchInput.text.trim().length > 0 && LibraryService.lastQuery !== searchInput.text.trim())
            LibraryService.searchOnline(searchInput.text, sourceFilter)
    }

    Keys.onPressed: e => {
        if (e.key === Qt.Key_Slash && !searchInput.activeFocus) {
            focusSearch(); e.accepted = true
        } else if (e.key === Qt.Key_Up) {
            moveSelection(listMode ? -1 : -2); e.accepted = true
        } else if (e.key === Qt.Key_Down) {
            moveSelection(listMode ? 1 : 2); e.accepted = true
        } else if (e.key === Qt.Key_Left && !searchInput.activeFocus) {
            moveSelection(-1); e.accepted = true
        } else if (e.key === Qt.Key_Right && !searchInput.activeFocus) {
            moveSelection(1); e.accepted = true
        } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
            if (searchInput.activeFocus && view.activeTab === "online") submitSearch()
            else openSelected()
            e.accepted = true
        } else if (e.key === Qt.Key_Escape) {
            if (searchInput.activeFocus && searchInput.text.length > 0) searchInput.text = ""
            else closeRequested()
            e.accepted = true
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // Search + Tabs + View/Rescan bar
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 28
                radius: 2
                color: Theme.base
                border.width: 1
                border.color: searchInput.activeFocus ? Theme.signal : Theme.hairline
                TextInput {
                    id: searchInput
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 8
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text
                    selectionColor: Theme.signal
                    selectedTextColor: Theme.base
                    font.family: Theme.font
                    font.features: Theme.fontFeatures
                    font.pixelSize: Theme.sizeMd
                    clip: true
                    activeFocusOnTab: true
                    Accessible.role: Accessible.EditableText
                    Accessible.name: qsTr("Search library")
                    onAccepted: view.submitSearch()
                }
                BentoLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 8
                    visible: !searchInput.text && !searchInput.activeFocus
                    text: view.activeTab === "online"
                        ? qsTr("/ Search Gutenberg, Standard Ebooks, Open Library, Archive…")
                        : qsTr("/ Filter local library & saved books…")
                    color: Theme.muted
                    font.pixelSize: Theme.sizeSm
                    font.weight: Font.Normal
                }
            }

            Repeater {
                model: [{ k: "local", t: "LOCAL" }, { k: "online", t: "ONLINE" }, { k: "saved", t: "SAVED" }]
                IslandButton {
                    required property var modelData
                    implicitHeight: 26
                    text: modelData.t
                    selected: view.activeTab === modelData.k
                    label: "Switch to " + modelData.t + " library tab"
                    onActivated: view.activeTab = modelData.k
                }
            }
            IslandButton {
                implicitHeight: 26
                visible: view.activeTab === "online"
                selected: true
                text: LibraryService.searching ? "SEARCHING…" : "SEARCH"
                label: "Search public-domain catalogs"
                onActivated: view.submitSearch()
            }
            IslandButton {
                implicitHeight: 26
                text: view.listMode ? "GRID" : "LIST"
                label: view.listMode ? "Switch to grid layout" : "Switch to list layout"
                onActivated: view.listMode = !view.listMode
            }
            IslandButton {
                implicitHeight: 26
                enabled: !LibraryService.scanning
                text: LibraryService.scanning ? "SCAN…" : "RESCAN"
                label: "Rescan local Books folder"
                onActivated: LibraryService.refreshLocal(true)
            }
            IslandButton {
                implicitHeight: 26
                text: "ESC"
                label: "Close library"
                onActivated: view.closeRequested()
            }
        }

        // Source / Format filter chips + status
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            Repeater {
                model: view.activeTab === "online"
                    ? [{ k: "all", t: "ALL" }, { k: "gutenberg", t: "GUTENBERG" }, { k: "standardebooks", t: "STD.EBOOKS" }, { k: "openlibrary", t: "OPENLIB" }, { k: "archive", t: "ARCHIVE" }]
                    : [{ k: "all", t: "ALL" }, { k: "epub", t: "EPUB" }, { k: "pdf", t: "PDF" }, { k: "other", t: "OTHER" }]
                IslandButton {
                    required property var modelData
                    implicitHeight: 24
                    text: modelData.t
                    selected: (view.activeTab === "online" ? view.sourceFilter : view.formatFilter) === modelData.k
                    label: "Filter by " + modelData.t
                    onActivated: {
                        if (view.activeTab === "online") {
                            view.sourceFilter = modelData.k
                            if (searchInput.text.trim()) LibraryService.searchOnline(searchInput.text, view.sourceFilter)
                        } else {
                            view.formatFilter = modelData.k
                        }
                    }
                }
            }
            Item { Layout.fillWidth: true }
            BentoLabel {
                text: view.filteredBooks.length + " BOOKS" + (LibraryService.statusMessage ? (" · " + LibraryService.statusMessage) : "")
                color: Theme.textSecondary
                font.pixelSize: Theme.sizeXs
            }
        }

        BentoFault { message: LibraryService.error; Layout.fillWidth: true }

        // Results + Detail Split
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: Theme.base
                border.width: 1
                border.color: Theme.hairline
                radius: 3

                BentoLabel {
                    anchors.centerIn: parent
                    width: parent.width - 32
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    visible: view.filteredBooks.length === 0
                    color: Theme.muted
                    font.pixelSize: Theme.sizeSm
                    text: (LibraryService.scanning || LibraryService.searching) ? qsTr("LOADING CATALOG…")
                        : view.activeTab === "online" ? qsTr("Press Enter to search Project Gutenberg, Standard Ebooks & Open Library.")
                        : view.activeTab === "saved" ? qsTr("No books saved for later yet.")
                        : qsTr("No books found in %1. Click RESCAN or use ONLINE to download public-domain EPUBs.").arg(LibraryService.booksDir)
                }

                Flickable {
                    id: resFlick
                    visible: view.filteredBooks.length > 0
                    anchors.fill: parent
                    anchors.margins: 6
                    contentHeight: resGrid.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    GridLayout {
                        id: resGrid
                        width: resFlick.width
                        columns: view.listMode || resFlick.width < 380 ? 1 : 2
                        columnSpacing: 6
                        rowSpacing: 6

                        Repeater {
                            model: view.filteredBooks
                            LibraryCard {
                                required property var modelData
                                required property int index
                                book: modelData
                                listMode: view.listMode
                                selected: index === view.selectedIndex
                                Layout.fillWidth: true
                                onChosen: view.selectedIndex = index
                                onPrimaryTriggered: { view.selectedIndex = index; view.openSelected() }
                            }
                        }
                    }
                }
            }

            LibraryDetail {
                Layout.preferredWidth: 310
                Layout.fillHeight: true
                book: view.selectedBook
            }
        }
    }
}
