pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.services
import "ReactorGeom.js" as G

// ReactorArtistRow — the ARTIST tab: photo, name, origin and years, a one-line fact (first sentence of the bio), up to
// three albums you own (cover from MPD or CoverService; the playing one outlined, click plays it), up to two releases you
// don't have as dashed boxes (FIND opens the MusicBrainz page) and the artist's tags as "sounds like". Data:
// ArtistService (only the artist name leaves the machine) + MpdService.artist. Offline: owned albums only.
RowLayout {
    id: ar
    required property var host
    property bool active: false
    readonly property string name: (MprisService.artist || "").split(/\s*[,;&]\s*|\s+feat\.?\s+/i)[0]
    readonly property var info: ArtistService.get(ar.name)
    readonly property bool found: !!ar.info && !ar.info.none
    readonly property bool offline: ArtistService.failed === ar.name
    property var local: null                 // { tracks, liked, albums: [{ album, count, date, files, first }] }
    property string _for: ""
    readonly property bool shown: ar.active && ar.host.barOpen
    readonly property var owned: ar.local ? ar.local.albums.slice(0, 3) : []
    readonly property var missing: ar.found && !ar.offline
        ? G.missingAlbums(ar.info.albums, (ar.local ? ar.local.albums : []).map(a => a.album), 2) : []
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
        font.pixelSize: Theme.sizeMd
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
        Layout.minimumWidth: 80
        spacing: 1
        Text {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            text: ar.name || qsTr("No artist")
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.sizeLg
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
        Small {
            Layout.fillWidth: true
            text: ar.found ? [ar.info.country, ar.info.begin ? ar.info.begin.slice(0, 4) + "—" + (ar.info.end ? ar.info.end.slice(0, 4) : "") : ""].filter(s => s).join(" · ")
                : ArtistService.loading === ar.name ? qsTr("LOOKING UP…") : ar.offline ? qsTr("OFFLINE") : ""
            color: ar.host.accent
        }
        Small { Layout.fillWidth: true; text: ar.found ? G.firstSentence(ar.info.bio, 90) : ""; font.family: Theme.font }
    }
    Repeater {
        model: ar.owned
        Rectangle {
            id: cov
            required property var modelData
            readonly property bool now: G.albumKey(cov.modelData.album) === G.albumKey(MprisService.album)
            implicitWidth: 40
            implicitHeight: 40
            radius: Theme.corner(2)
            color: Qt.rgba(ar.host.accent.r, ar.host.accent.g, ar.host.accent.b, 0.2)
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Play album %1").arg(cov.modelData.album)
            Keys.onReturnPressed: MpdService.replaceWith(cov.modelData.files, 0)
            Image {
                anchors.fill: parent
                source: MpdService.artUrl(cov.modelData.first) || CoverService.url(ar.name, cov.modelData.album)
                sourceSize: Qt.size(80, 80)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            Rectangle { anchors.fill: parent; color: "transparent"; radius: Theme.corner(2); border.width: 2; border.color: Theme.signal; visible: cov.now || cov.activeFocus }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: MpdService.replaceWith(cov.modelData.files, 0) }
        }
    }
    Repeater {
        model: ar.missing
        Item {
            id: miss
            required property var modelData
            implicitWidth: Math.max(58, tag.implicitWidth + 16)
            implicitHeight: 40
            activeFocusOnTab: true
            Accessible.role: Accessible.Link
            Accessible.name: qsTr("%1 (%2) isn't in your library: find it on MusicBrainz").arg(miss.modelData.title).arg(miss.modelData.year)
            function find() { Qt.openUrlExternally("https://musicbrainz.org/release-group/" + miss.modelData.mbid) }
            Keys.onReturnPressed: miss.find()
            Shape {
                anchors.fill: parent
                ShapePath {
                    strokeColor: missArea.containsMouse || miss.activeFocus ? Theme.signal : Theme.muted
                    strokeWidth: 1
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [3, 3]
                    fillColor: "transparent"
                    PathPolyline { path: [Qt.point(0.5, 0.5), Qt.point(miss.width - 0.5, 0.5), Qt.point(miss.width - 0.5, miss.height - 0.5), Qt.point(0.5, miss.height - 0.5), Qt.point(0.5, 0.5)] }
                }
            }
            Column {
                anchors.centerIn: parent
                spacing: 1
                Small { anchors.horizontalCenter: parent.horizontalCenter; text: qsTr("FIND ↗"); color: ar.host.accent }
                Small { id: tag; anchors.horizontalCenter: parent.horizontalCenter; text: G.releaseTag(miss.modelData) }
            }
            MouseArea { id: missArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: miss.find() }
        }
    }
    ColumnLayout {
        visible: ar.found && ar.info.tags.length > 0
        spacing: 2
        Small { text: qsTr("SOUNDS LIKE") }
        Small { text: ar.found ? ar.info.tags.slice(0, 2).join(" · ") : ""; color: ar.host.accent2; Layout.maximumWidth: 140 }
    }
    Rectangle {                                          // the artist page in the shelf
        implicitWidth: readCol.implicitWidth + 16
        implicitHeight: 40
        radius: Theme.corner(3)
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
            Small { anchors.horizontalCenter: parent.horizontalCenter; text: qsTr("MORE ") + (ar.host.atTop ? "▾" : "▴"); color: ar.host.accent; font.bold: true }
            Small { anchors.horizontalCenter: parent.horizontalCenter; text: qsTr("BIO") }
        }
        MouseArea { id: readArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ar.host.openShelf("artist") }
    }
}
