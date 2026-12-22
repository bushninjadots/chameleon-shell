pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "ReactorGeom.js" as G

// ReactorArtistRow — the Artist tab: photo, name, one line of facts (genre, origin, years), the albums you own that fit
// (cover from MPD or CoverService; the playing one outlined, click plays it) and "Show more", which opens the artist page
// with the biography and the releases you don't have. Data: ArtistService (only the artist name leaves the machine) +
// MpdService.artist. Offline: owned albums only.
RowLayout {
    id: ar
    required property var host
    property bool active: false
    readonly property string name: MprisService.primaryArtist
    readonly property var info: ArtistService.get(ar.name)
    readonly property bool found: !!ar.info && !ar.info.none
    readonly property bool offline: ArtistService.failed === ar.name
    property var local: null                 // { tracks, liked, albums: [{ album, count, date, files, first }] }
    property string _for: ""
    readonly property bool shown: ar.active && ar.host.barOpen
    readonly property var owned: ar.local ? ar.local.albums.slice(0, ar.width > 520 ? 3 : 2) : []
    spacing: 10

    function load() {
        if (!ar.shown || !ar.name) return
        ArtistService.request(ar.name)
        if (MpdService.isMpd && ar._for !== ar.name) {
            ar._for = ar.name
            ar.local = null
            MpdService.artist(ar.name, r => {
                if (ar._for !== ar.name) return
                ar.local = r
                MpdService.fetchArts((r.albums || []).slice(0, 3).map(a => a.first).filter(f => f))
            })
        }
    }
    onShownChanged: ar.load()
    onNameChanged: ar.load()

    component Small: Text {
        textFormat: Text.PlainText
        color: Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: ReactorState.textSub
        elide: Text.ElideRight
    }

    Rectangle {
        implicitWidth: 44
        implicitHeight: 44
        radius: Theme.corner(2)
        color: Qt.rgba(ar.host.accent.r, ar.host.accent.g, ar.host.accent.b, 0.2)
        Image {
            anchors.fill: parent
            source: !ar.found || !ar.info.image ? "" : ar.info.image.charAt(0) === "/" ? "file://" + ar.info.image : ar.info.image
            sourceSize: Qt.size(88, 88)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: status === Image.Ready
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.minimumWidth: 120
        spacing: 2
        Text {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            text: ar.name || qsTr("No artist")
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: ReactorState.textMain
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
        Small {
            Layout.fillWidth: true
            text: ar.found ? [G.capital((ar.info.tags || [])[0]), G.years(ar.info), ar.info.country].filter(s => s).join(" · ")
                : ArtistService.loading === ar.name ? qsTr("Looking up…") : ar.offline ? qsTr("No details: can't reach MusicBrainz") : ""
        }
    }
    Repeater {
        model: ar.owned
        Rectangle {
            id: cov
            required property var modelData
            readonly property bool now: G.albumKey(cov.modelData.album) === G.albumKey(MprisService.album)
            implicitWidth: 44
            implicitHeight: 44
            radius: Theme.corner(2)
            color: Qt.rgba(ar.host.accent.r, ar.host.accent.g, ar.host.accent.b, 0.2)
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Play album %1").arg(cov.modelData.album)
            Keys.onReturnPressed: MpdService.replaceWith(cov.modelData.files, 0)
            Image {
                anchors.fill: parent
                source: MpdService.artUrl(cov.modelData.first) || CoverService.url(ar.name, cov.modelData.album)
                sourceSize: Qt.size(88, 88)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            Rectangle { anchors.fill: parent; color: "transparent"; radius: Theme.corner(2); border.width: 2; border.color: Theme.signal; visible: cov.now || cov.activeFocus }
            ChameleonTooltip { visible: covArea.containsMouse; delay: 300; text: cov.Accessible.name }
            MouseArea { id: covArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: MpdService.replaceWith(cov.modelData.files, 0) }
        }
    }
    Rectangle {                                          // the artist page in the shelf
        implicitWidth: readCol.implicitWidth + 20
        implicitHeight: 44
        radius: Theme.corner(7)
        color: readArea.containsMouse ? Qt.rgba(ar.host.accent.r, ar.host.accent.g, ar.host.accent.b, 0.14) : "transparent"
        border.width: 1
        border.color: activeFocus ? Theme.signal : readArea.containsMouse ? ar.host.accent : Qt.rgba(ar.host.accent.r, ar.host.accent.g, ar.host.accent.b, 0.45)
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Read more about %1").arg(ar.name)
        Keys.onReturnPressed: ar.host.openShelf("artist")
        Column {
            id: readCol
            anchors.centerIn: parent
            Small { anchors.horizontalCenter: parent.horizontalCenter; text: qsTr("Show more %1").arg(ar.host.atTop ? "▾" : "▴"); color: Theme.text; font.bold: true }
            Small { anchors.horizontalCenter: parent.horizontalCenter; text: qsTr("bio, albums") }
        }
        MouseArea { id: readArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ar.host.openShelf("artist") }
    }
}
