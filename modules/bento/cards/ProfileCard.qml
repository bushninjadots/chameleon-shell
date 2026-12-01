pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento

// ProfileCard — editable avatar + wallpaper-synced or custom banner with legible contrast scrim.
Item {
    id: root
    required property var panel

    readonly property string bannerUrl: ControlCenterService.syncBannerWithWallpaper
        ? (ControlCenterService.toFileUrl(WallpaperService.current) || ControlCenterService.effectiveBannerUrl)
        : ControlCenterService.effectiveBannerUrl
    readonly property string avatarUrl: ControlCenterService.effectiveAvatarUrl
    readonly property string initials: ControlCenterService.userName.slice(0, 2).toUpperCase()
    readonly property bool showTools: hover.hovered || root.panel.editLayout || avatarBtn.activeFocus || bannerBtn.activeFocus || syncBtn.activeFocus

    implicitHeight: 98 + (pickerFault.visible ? pickerFault.implicitHeight + 5 : 0)

    Rectangle {
        id: frame
        width: parent.width
        height: 98
        radius: 4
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
            sourceSize: Qt.size(300, 120)
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.28) }
                GradientStop { position: 1.0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86) }
            }
        }

        RowLayout {
            spacing: 8
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8 }

            Rectangle {
                radius: 4
                color: Theme.elevated
                border.width: 1
                border.color: avatarBtn.activeFocus ? Theme.signal : Theme.hairline
                clip: true
                Layout.preferredWidth: 36; Layout.preferredHeight: 36

                Image {
                    id: avatarImg
                    anchors.fill: parent
                    source: root.avatarUrl
                    visible: status === Image.Ready
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(48, 48)
                }
                BentoLabel {
                    anchors.centerIn: parent
                    visible: avatarImg.status !== Image.Ready
                    text: root.initials
                    font.pixelSize: Theme.sizeMd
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
                BentoLabel { text: root.panel.editLayout ? "PROFILE // EDIT" : ControlCenterService.userLabel; font.pixelSize: Theme.sizeMd; Layout.fillWidth: true }
                BentoLabel {
                    text: ControlCenterService.syncBannerWithWallpaper ? "WALLPAPER BANNER" : "CUSTOM BANNER"
                    font.pixelSize: Theme.sizeXs
                    color: Theme.textSecondary
                    Layout.fillWidth: true
                }
            }
        }

        Row {
            spacing: 4
            opacity: root.showTools ? 1 : 0.65
            anchors { top: parent.top; right: parent.right; margins: 6 }

            Rectangle {
                implicitWidth: banLbl.implicitWidth + 10; implicitHeight: 16; radius: 2
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.82)
                border.width: 1; border.color: bannerBtn.activeFocus ? Theme.signal : Theme.hairline
                BentoLabel { id: banLbl; anchors.centerIn: parent; text: "BANNER"; font.pixelSize: Theme.sizeXs }
                PanelAction { id: bannerBtn; anchors.fill: parent; label: qsTr("Choose banner image"); hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onActivated: ControlCenterService.pickImage("banner") }
            }
            Rectangle {
                implicitWidth: syncLbl.implicitWidth + 10; implicitHeight: 16; radius: 2
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.82)
                border.width: 1; border.color: ControlCenterService.syncBannerWithWallpaper ? Theme.nominal : Theme.hairline
                BentoLabel { id: syncLbl; anchors.centerIn: parent; text: "SYNC"; font.pixelSize: Theme.sizeXs; color: ControlCenterService.syncBannerWithWallpaper ? Theme.nominal : Theme.textSecondary }
                PanelAction { id: syncBtn; anchors.fill: parent; label: qsTr("Sync banner with wallpaper"); hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onActivated: ControlCenterService.setSyncBanner(!ControlCenterService.syncBannerWithWallpaper) }
            }
        }

        HoverHandler { id: hover }
    }
    BentoFault {
        id: pickerFault
        anchors.top: frame.bottom
        anchors.topMargin: 5
        width: parent.width
        message: ControlCenterService.pickError
    }
}
