pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import "../ControlCenterLayout.js" as LayoutMath

// ProfileCard — avatar + PC name over a wallpaper-synced or custom banner (legible contrast scrim).
// EDIT LAYOUT shows drag grips: the banner's bottom edge sets its height, the avatar's top-right corner its size, the
// banner's right edge switches card / full-slab width (ControlCenterService.profile; arrow keys on a focused grip).
// `wide`: drawn by BentoSlab above the bays at full slab width. FETCH (on by default) lays the fastfetch facts over
// the banner: on the right beside the avatar when there is room, above the avatar row in a narrow card.
Item {
    id: root
    required property var panel
    property bool wide: false

    readonly property var metrics: ControlCenterService.profileMetrics
    // live sizes while a grip is dragged (-1 = use the saved size); committed on release
    property real dragBanner: -1
    property real dragAvatar: -1
    property real spanDx: 0
    readonly property real avatarPx: root.dragAvatar >= 0 ? root.dragAvatar : root.metrics.avatarPx
    readonly property real bannerPx: Math.max(root.dragBanner >= 0 ? root.dragBanner : root.metrics.bannerPx, root.avatarPx + 34)
    readonly property string spanPreview: editUiLoader.item && editUiLoader.item.widthDragging ? LayoutMath.spanAfterDrag(ControlCenterService.profile.span, root.spanDx) : ""
    readonly property string bannerUrl: ControlCenterService.syncBannerWithWallpaper
        ? (ControlCenterService.toFileUrl(WallpaperService.current) || ControlCenterService.effectiveBannerUrl)
        : ControlCenterService.effectiveBannerUrl
    readonly property string avatarUrl: ControlCenterService.effectiveAvatarUrl
    readonly property string initials: ControlCenterService.userName.slice(0, 2).toUpperCase()
    readonly property string pcName: (ControlCenterService.hostName || ControlCenterService.userName).toUpperCase()
    readonly property bool showFetch: root.metrics.fetch
    readonly property bool fetchSide: root.width >= 480
    readonly property real fetchW: root.fetchSide ? Math.min(470, Math.round(root.width * 0.58)) : root.width - 16
    readonly property real fetchH: fetchLoader.visible && fetchLoader.item ? fetchLoader.item.implicitHeight : 0
    readonly property real bannerH: !root.showFetch ? root.bannerPx
        : root.fetchSide ? Math.max(root.bannerPx, root.fetchH + 16)
        : Math.max(root.bannerPx, root.fetchH + root.avatarPx + 30)
    readonly property bool showTools: hover.hovered || root.panel.editLayout || avatarBtn.activeFocus || bannerBtn.activeFocus || syncBtn.activeFocus
    readonly property real tunerH: editUiLoader.visible && editUiLoader.item ? editUiLoader.item.tunerH : 0

    implicitHeight: frame.height + (tunerH > 0 ? tunerH + 6 : 0) + (pickerFault.visible ? pickerFault.implicitHeight + 5 : 0)

    Rectangle {
        id: frame
        width: parent.width
        height: root.bannerH
        radius: Theme.radiusMd
        color: Theme.surface
        border.width: 1
        border.color: Theme.hairline
        clip: true

        Rectangle {
            anchors.fill: parent
            visible: bannerImg.status !== Image.Ready
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.elevated }
                GradientStop { position: 0.6; color: Theme.surface }
                GradientStop { position: 1.0; color: Theme.base }
            }
        }
        Image {
            id: bannerImg
            anchors.fill: parent
            source: root.bannerUrl
            visible: status === Image.Ready
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: root.wide ? Qt.size(840, 320) : Qt.size(300, 320)
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.18) }
                GradientStop { position: 0.45; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.32) }
                GradientStop { position: 1.0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88) }
            }
        }

        Loader {
            id: fetchLoader
            active: root.showFetch
            visible: active
            width: root.fetchW
            anchors { top: parent.top; right: parent.right; margins: Theme.spaceMd }
            sourceComponent: ProfileFetch {
                compact: !root.fetchSide
                showLogo: root.fetchSide && root.width >= 640
            }
        }

        RowLayout {
            spacing: 10
            anchors { left: parent.left; bottom: parent.bottom; margins: Theme.spaceMd }
            width: (root.showFetch && root.fetchSide ? frame.width - root.fetchW - 8 : frame.width) - 16

            Rectangle {
                radius: Theme.radiusMd
                color: Theme.elevated
                border.width: 1
                border.color: avatarBtn.activeFocus ? Theme.signal : Theme.hairline
                clip: true
                Layout.preferredWidth: root.avatarPx; Layout.preferredHeight: root.avatarPx
                Layout.alignment: Qt.AlignBottom

                Image {
                    id: avatarImg
                    anchors.fill: parent
                    source: root.avatarUrl
                    visible: status === Image.Ready
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(144, 144)
                }
                BentoLabel {
                    anchors.centerIn: parent
                    visible: avatarImg.status !== Image.Ready
                    text: root.initials
                    font.pixelSize: root.avatarPx >= 52 ? Theme.sizeXl : Theme.sizeMd
                    color: Theme.text
                }
                PanelAction {
                    id: avatarBtn
                    anchors.fill: parent
                    label: qsTr("Choose profile picture")
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onActivated: ControlCenterService.pickImage("avatar")
                }
            }

            ColumnLayout {
                spacing: 1
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignBottom
                BentoLabel {
                    text: root.pcName
                    font.pixelSize: root.avatarPx >= 52 ? Theme.sizeXl : root.showFetch && !root.fetchSide ? Theme.sizeMd : Theme.sizeLg
                    Layout.fillWidth: true
                    Accessible.name: qsTr("Computer name %1").arg(root.pcName)
                }
                BentoLabel {
                    text: ControlCenterService.userName + (root.panel.editLayout ? "  //  " + qsTr("PROFILE EDIT")
                          : ControlCenterService.syncBannerWithWallpaper ? "  //  " + qsTr("WALLPAPER BANNER") : "")
                    font.pixelSize: Theme.sizeXs
                    color: Theme.textSecondary
                    Layout.fillWidth: true
                }
            }

            Row {
                spacing: Theme.spaceXs
                opacity: root.showTools ? 1 : 0.65
                Layout.alignment: Qt.AlignBottom

                ProfileChip { id: bannerBtn; text: qsTr("BANNER"); label: qsTr("Choose banner image"); onActivated: ControlCenterService.pickImage("banner") }
                ProfileChip {
                    id: syncBtn
                    text: qsTr("SYNC")
                    on: ControlCenterService.syncBannerWithWallpaper
                    label: qsTr("Sync banner with wallpaper")
                    onActivated: ControlCenterService.setSyncBanner(!ControlCenterService.syncBannerWithWallpaper)
                }
            }
        }

        HoverHandler { id: hover }

        // full-width preview while the right-edge grip is dragged
        Rectangle {
            visible: root.spanPreview !== ""
            anchors.centerIn: parent
            width: spanLbl.implicitWidth + 16; height: 22; radius: Theme.radiusSm
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88)
            border.width: 1; border.color: Theme.signal
            BentoLabel {
                id: spanLbl
                anchors.centerIn: parent
                font.pixelSize: Theme.sizeSm
                color: Theme.signalInk
                text: root.spanPreview === ControlCenterService.profile.span
                      ? (root.spanPreview === "wide" ? qsTr("← DRAG IN FOR CARD WIDTH") : qsTr("DRAG OUT FOR FULL WIDTH →"))
                      : (root.spanPreview === "wide" ? qsTr("RELEASE: FULL WIDTH") : qsTr("RELEASE: CARD WIDTH"))
            }
        }
    }

    // ── EDIT LAYOUT grips & tuner (lazy-created only while editLayout is active) ──
    Loader {
        id: editUiLoader
        active: root.panel.editLayout
        visible: active
        width: parent.width
        sourceComponent: Item {
            readonly property bool widthDragging: widthGrip.dragging
            readonly property real tunerH: tuner.implicitHeight
            width: root.width

            ProfileGrip {
                label: qsTr("Banner height, %1 pixels").arg(Math.round(root.bannerPx))
                x: (frame.width - width) / 2; y: frame.height - height / 2; z: 5
                property real start: 0
                onMoved: (dx, dy) => { if (root.dragBanner < 0) start = root.bannerPx; root.dragBanner = LayoutMath.clampProfile("banner", start + dy) }
                onReleased: { if (root.dragBanner >= 0) ControlCenterService.setProfile("bannerPx", root.dragBanner); root.dragBanner = -1 }
                onStepped: (dx, dy) => ControlCenterService.setProfile("bannerPx", root.metrics.bannerPx + dy * 8)
            }
            ProfileGrip {
                cursor: Qt.SizeBDiagCursor; width: 14; height: 14
                label: qsTr("Avatar size, %1 pixels").arg(Math.round(root.avatarPx))
                x: 8 + root.avatarPx - width / 2; y: frame.height - 8 - root.avatarPx - height / 2; z: 5
                property real start: 0
                onMoved: (dx, dy) => { if (root.dragAvatar < 0) start = root.avatarPx; root.dragAvatar = LayoutMath.clampProfile("avatar", start + (dx - dy) / 2) }
                onReleased: { if (root.dragAvatar >= 0) ControlCenterService.setProfile("avatarPx", root.dragAvatar); root.dragAvatar = -1 }
                onStepped: (dx, dy) => ControlCenterService.setProfile("avatarPx", root.metrics.avatarPx + (dx - dy) * 4)
            }
            ProfileGrip {
                id: widthGrip
                horizontal: true; cursor: Qt.SizeHorCursor
                label: ControlCenterService.profile.span === "wide" ? qsTr("Banner width: full. Left arrow for card width") : qsTr("Banner width: card. Right arrow for full width")
                x: frame.width - width / 2; y: (frame.height - height) / 2; z: 5
                onMoved: (dx, dy) => root.spanDx = dx
                onReleased: (dx, dy) => {
                    const next = LayoutMath.spanAfterDrag(ControlCenterService.profile.span, dx)
                    root.spanDx = 0
                    if (next !== ControlCenterService.profile.span) { ControlCenterService.setProfile("span", next); root.panel.changed() }
                }
                onStepped: (dx, dy) => {
                    const next = dx > 0 ? "wide" : dx < 0 ? "card" : ControlCenterService.profile.span
                    if (next !== ControlCenterService.profile.span) { ControlCenterService.setProfile("span", next); root.panel.changed() }
                }
            }
            Flow {
                id: tuner
                y: frame.height + 6
                width: parent.width; spacing: Theme.spaceXs
                BentoLabel { text: qsTr("DRAG THE GRIPS TO RESIZE"); font.pixelSize: Theme.sizeXs; color: Theme.textSecondary; height: 18; verticalAlignment: Text.AlignVCenter }
                Item { width: 6; height: 18 }
                ProfileChip { text: qsTr("FETCH"); on: ControlCenterService.profile.fetch; label: qsTr("Show system info in the banner"); onActivated: ControlCenterService.setProfile("fetch", !ControlCenterService.profile.fetch) }
                ProfileChip {
                    text: qsTr("RESET SIZE"); label: qsTr("Reset avatar and banner size")
                    onActivated: {
                        ControlCenterService.setProfile("avatarPx", LayoutMath.PROFILE_DEFAULT.avatarPx)
                        ControlCenterService.setProfile("bannerPx", LayoutMath.PROFILE_DEFAULT.bannerPx)
                        ControlCenterService.setProfile("span", "card")
                        root.panel.changed()
                    }
                }
            }
        }
    }

    BentoFault {
        id: pickerFault
        anchors.top: frame.bottom
        anchors.topMargin: root.tunerH > 0 ? root.tunerH + 11 : 5
        width: parent.width
        message: ControlCenterService.pickError
    }

    component ProfileChip: Rectangle {
        id: chip
        property alias text: chipLbl.text
        property alias label: chipAct.label
        property bool on: false          // a toggle that is ON (nominal)
        signal activated()
        implicitWidth: chipLbl.implicitWidth + 10; implicitHeight: 18; radius: Theme.radiusXs
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.82)
        border.width: 1
        border.color: chipAct.activeFocus ? Theme.signal : chip.on ? Theme.nominal : Theme.hairline
        BentoLabel { id: chipLbl; anchors.centerIn: parent; font.pixelSize: Theme.sizeXs; color: chip.on ? Theme.nominalInk : Theme.textSecondary }
        PanelAction { id: chipAct; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onActivated: chip.activated() }
    }
}
