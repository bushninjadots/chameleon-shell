pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.services
import qs.components
import "ReactorGeom.js" as G

// ReactorArtistPage — the shelf's ARTIST page, to read more than the tab's one line: photo, name, kind, origin and
// years, the genre tags, the whole Wikipedia summary with a link to the article, every album you own (click plays it)
// and every studio release you don't have (dashed; FIND opens MusicBrainz). Data: ArtistService (only the artist name
// leaves the machine, cached 30 days) + MpdService.artist. Scrolls with the wheel or the keyboard.
Flickable {
    id: page
    required property var host
    property bool active: false
    readonly property string name: MprisService.primaryArtist
    readonly property var info: ArtistService.get(page.name)
    readonly property bool found: !!page.info && !page.info.none
    property var local: null
    property string _for: ""
    readonly property var owned: page.local ? page.local.albums : []
    readonly property var missing: page.found ? G.missingAlbums(page.info.albums, page.owned.map(a => a.album), 40) : []
    contentHeight: col.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    activeFocusOnTab: true
    Keys.onDownPressed: page.contentY = Math.min(page.contentHeight - page.height, page.contentY + 40)
    Keys.onUpPressed: page.contentY = Math.max(0, page.contentY - 40)

    function load() {
        if (!page.active || !page.name) return
        ArtistService.request(page.name)
        if (MpdService.isMpd && page._for !== page.name) {
            page._for = page.name
            page.local = null
            MpdService.artist(page.name, r => {
                if (page._for !== page.name) return
                page.local = r
                MpdService.fetchArts((r.albums || []).map(a => a.first).filter(f => f))
            })
        }
    }
    onActiveChanged: page.load()
    onNameChanged: page.load()
    function img(s) { return !s ? "" : s.charAt(0) === "/" ? "file://" + s : s }

    component Label: ChamLabel {          // the reader's secondary mono line
        color: Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: ReactorState.textSub
        font.weight: Font.Normal
    }
    component Link: Text {
        textFormat: Text.PlainText
        id: lk
        signal go()
        color: lkArea.containsMouse || lk.activeFocus ? page.host.accent2 : page.host.accent
        font.family: Theme.fontMono
        font.pixelSize: ReactorState.textSub
        font.underline: lkArea.containsMouse || lk.activeFocus
        activeFocusOnTab: true
        Accessible.role: Accessible.Link
        Accessible.name: lk.text
        Keys.onReturnPressed: lk.go()
        MouseArea { id: lkArea; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: lk.go() }
    }
    component Album: Item {
        id: al
        property url cover: ""
        property string title: ""
        property string sub: ""
        property bool dashed: false
        property bool now: false
        signal go()
        implicitWidth: 104
        implicitHeight: 104 + 58
        activeFocusOnTab: true
        Accessible.role: al.dashed ? Accessible.Link : Accessible.Button
        Accessible.name: al.dashed ? qsTr("%1 isn't in your library: find it on MusicBrainz").arg(al.title) : qsTr("Play album %1").arg(al.title)
        Keys.onReturnPressed: al.go()
        Rectangle {
            width: 104; height: 104; radius: Theme.corner(3)
            color: Qt.rgba(page.host.accent.r, page.host.accent.g, page.host.accent.b, al.dashed ? 0.06 : 0.2)
            scale: alArea.containsMouse ? 1.04 : 1
            Behavior on scale { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
            Image {
                anchors.fill: parent
                source: al.cover
                sourceSize: Qt.size(208, 208)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                opacity: al.dashed ? 0.45 : 1
                visible: status === Image.Ready
            }
            Shape {
                anchors.fill: parent
                visible: al.dashed
                ShapePath {
                    strokeColor: alArea.containsMouse || al.activeFocus ? Theme.signal : Theme.muted
                    strokeWidth: 1
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [3, 3]
                    fillColor: "transparent"
                    PathPolyline { path: [Qt.point(0.5, 0.5), Qt.point(103.5, 0.5), Qt.point(103.5, 103.5), Qt.point(0.5, 103.5), Qt.point(0.5, 0.5)] }
                }
            }
            Rectangle {                                  // hover: what a click does
                anchors.fill: parent
                radius: Theme.corner(3)
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72)
                visible: alArea.containsMouse || al.activeFocus
                border.width: 1
                border.color: Theme.signal
                Label { anchors.centerIn: parent; text: al.dashed ? qsTr("Look up ↗") : qsTr("▶ Play"); color: Theme.text; font.bold: true }
            }
            Rectangle { anchors.fill: parent; radius: Theme.corner(3); color: "transparent"; border.width: 2; border.color: Theme.signal; visible: al.now }
        }
        Text {
            id: alTitle
            y: 108; width: 104
            textFormat: Text.PlainText
            text: al.title
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: ReactorState.textSub
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
        Label { y: alTitle.y + alTitle.height + 2; width: 104; text: al.sub; elide: Text.ElideRight }
        MouseArea { id: alArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: al.go() }
    }

    ColumnLayout {
        id: col
        width: page.width - 8
        spacing: 12
        RowLayout {
            spacing: 12
            Rectangle {
                implicitWidth: 84; implicitHeight: 84; radius: Theme.corner(3)
                color: Qt.rgba(page.host.accent.r, page.host.accent.g, page.host.accent.b, 0.2)
                Image {
                    anchors.fill: parent
                    source: page.found ? page.img(page.info.image) : ""
                    sourceSize: Qt.size(168, 168)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: status === Image.Ready
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Text { Layout.fillWidth: true; textFormat: Text.PlainText; text: page.name || qsTr("No artist playing"); color: Theme.text; font.family: Theme.fontDisplay; font.pixelSize: ReactorState.textTitle; font.weight: Font.DemiBold; elide: Text.ElideRight }
                Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: page.found ? [page.info.country, G.years(page.info),
                                        page.info.disambiguation].filter(s => s).join(" · ")
                        : ArtistService.loading === page.name ? qsTr("Looking up…") : ArtistService.failed === page.name ? qsTr("[!] Can't reach MusicBrainz: showing your own albums only") : ""
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: page.found ? page.info.tags : []
                        Rectangle {
                            required property string modelData
                            implicitWidth: tg.implicitWidth + 12
                            implicitHeight: 22
                            radius: 11
                            color: "transparent"
                            border.width: 1
                            border.color: Qt.rgba(page.host.accent2.r, page.host.accent2.g, page.host.accent2.b, 0.6)
                            Label { id: tg; anchors.centerIn: parent; text: parent.modelData; color: Theme.text }
                        }
                    }
                }
            }
        }
        Text {
            Layout.fillWidth: true
            visible: text.length > 0
            textFormat: Text.PlainText
            text: page.found ? page.info.bio : ""
            rightPadding: 8
            wrapMode: Text.WordWrap
            lineHeight: 1.35
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: ReactorState.textMain
        }
        Link { visible: page.found && !!page.info.wiki; text: qsTr("Read more on Wikipedia ↗"); onGo: Qt.openUrlExternally(page.info.wiki) }
        Label { visible: page.owned.length > 0; text: qsTr("In your library (%1)").arg(page.owned.length); color: Theme.text; font.weight: Font.DemiBold }
        Flow {
            Layout.fillWidth: true
            spacing: 12
            Repeater {
                model: page.owned
                Album {
                    required property var modelData
                    cover: MpdService.artUrl(modelData.first) || CoverService.url(page.name, modelData.album)
                    title: modelData.album
                    sub: [String(modelData.date || "").slice(0, 4), G.count(modelData.count, qsTr("song"), qsTr("songs"))].filter(s => s).join(" · ")
                    now: G.albumKey(modelData.album) === G.albumKey(MprisService.album)
                    onGo: MpdService.replaceWith(modelData.files, 0)
                }
            }
        }
        Label { visible: page.missing.length > 0; text: qsTr("Not in your library (%1)").arg(page.missing.length); color: Theme.text; font.weight: Font.DemiBold }
        Flow {
            Layout.fillWidth: true
            spacing: 12
            Repeater {
                model: page.missing
                Album {
                    required property var modelData
                    dashed: true
                    cover: page.img(modelData.cover)
                    title: modelData.title
                    sub: G.releaseTag(modelData)
                    onGo: Qt.openUrlExternally("https://musicbrainz.org/release-group/" + modelData.mbid)
                }
            }
        }
    }
    Rectangle {                                          // scroll position
        visible: page.contentHeight > page.height
        x: page.width - 2
        y: page.contentY + page.visibleArea.yPosition * page.height
        width: 2
        height: Math.max(16, page.visibleArea.heightRatio * page.height)
        color: Theme.hairline
    }
}
