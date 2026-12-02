pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.bento
import "../../services/library/LibraryLogic.js" as Logic

// LibraryBody — compact quick-read popout body inside BarPopoutStage & standalone LibraryPopup.
ColumnLayout {
    id: root
    property var popouts: null
    property bool active: true
    property bool cockpit: false
    property real panelW: 360
    property bool _held: false
    readonly property string title: qsTr("LIBRARY")
    readonly property string meta: LibraryService.localBooks.length + " LOCAL"
    readonly property color metaColor: LibraryService.error ? Theme.warning : Theme.nominal
    readonly property var quickBooks: (LibraryService.localBooks.length ? LibraryService.localBooks : LibraryService.readLater).slice(0, 5)
    signal changed()

    function syncUsers() {
        const want = root.active
        if (want === root._held) return
        root._held = want
        LibraryService.users = Math.max(0, LibraryService.users + (want ? 1 : -1))
    }

    onActiveChanged: syncUsers()
    Component.onCompleted: syncUsers()
    Component.onDestruction: if (root._held) { root._held = false; LibraryService.users = Math.max(0, LibraryService.users - 1) }
    spacing: 6

    BentoFault { message: LibraryService.error; Layout.fillWidth: true }

    BentoLabel {
        visible: root.quickBooks.length === 0
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        color: Theme.muted
        font.pixelSize: Theme.sizeSm
        text: LibraryService.scanning
            ? qsTr("SCANNING LOCAL BOOKS…")
            : qsTr("No indexed books yet. Open Full Library to scan or search Gutenberg.")
    }

    Repeater {
        model: root.quickBooks
        Rectangle {
            id: row
            required property var modelData
            Layout.fillWidth: true
            implicitHeight: 34
            radius: 2
            color: Theme.base
            border.width: 1
            border.color: Theme.hairline

            RowLayout {
                anchors.fill: parent
                anchors.margins: 5
                spacing: 6
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    BentoLabel { Layout.fillWidth: true; text: String(row.modelData.title || ""); font.pixelSize: Theme.sizeSm }
                    BentoLabel {
                        Layout.fillWidth: true
                        text: String(row.modelData.author || "") + " · " + Logic.sourceLabel(row.modelData.source)
                        color: Theme.textSecondary
                        font.pixelSize: Theme.sizeXs
                        font.weight: Font.Normal
                    }
                }
                IslandButton {
                    implicitHeight: 24
                    visible: Boolean(row.modelData.path)
                    selected: true
                    text: "OPEN"
                    label: "Open " + String(row.modelData.title || "book")
                    onActivated: {
                        LibraryService.openBook(row.modelData, "")
                        if (root.popouts && root.popouts.close) root.popouts.close()
                    }
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        IslandButton {
            Layout.fillWidth: true
            implicitHeight: 24
            selected: true
            text: "OPEN FULL LIBRARY"
            label: "Open full library window"
            onActivated: {
                if (root.popouts && root.popouts.close) root.popouts.close()
                Ui.openLibrary("")
            }
        }
        IslandButton {
            implicitHeight: 24
            enabled: !LibraryService.scanning
            text: LibraryService.scanning ? "SCAN…" : "RESCAN"
            label: "Rescan local Books folder"
            onActivated: LibraryService.refreshLocal(true)
        }
    }
}
