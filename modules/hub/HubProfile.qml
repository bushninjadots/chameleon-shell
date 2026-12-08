pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// HubProfile — the profile banner card (sandbox .hub-profile): a banner image faded out at both ends by base-colour washes, a dark wash
// behind the text on the left, the editable profile name, a big tabular clock and the long date.
// Data: name = ShellState.layout.profile.name; banner = ControlCenterService (the same banner Bento's profile card uses:
// its picked image, or the current wallpaper while "sync with wallpaper" is on or nothing is picked).
// The name commits on Enter / focus loss through ShellState.set("layout", "profile.name", …); Escape reverts.
Item {
    id: prof
    required property var host
    readonly property var profile: (ShellState.layout || {}).profile || ({})
    readonly property string savedName: prof.profile.name || ""
    readonly property string fallbackName: ControlCenterService.userName.charAt(0).toUpperCase() + ControlCenterService.userName.slice(1)
    readonly property string bannerPath: (!ControlCenterService.syncBannerWithWallpaper && ControlCenterService.bannerPath) || WallpaperService.current || ""
    readonly property bool narrow: prof.host.mode === 1

    implicitHeight: prof.narrow ? 185 : prof.host.mode === 2 ? 220 : 245

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

    Image {
        id: banner
        anchors.fill: parent
        visible: status === Image.Ready
        source: prof.bannerPath ? ControlCenterService.toFileUrl(prof.bannerPath) : ""
        fillMode: Image.PreserveAspectCrop
        clip: true
        horizontalAlignment: Image.AlignRight
        sourceSize.width: Math.max(320, Math.round(prof.width))
        asynchronous: true
        cache: true
    }
    // the banner fades out at its right end (sandbox mask-image 94 % → 100 %); the left end sits under the wash below
    Rectangle {
        anchors.right: parent.right
        width: parent.width * 0.08; height: parent.height
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: prof.host.a(Theme.base, 0) }
            GradientStop { position: 1.0; color: prof.host.a(Theme.base, prof.host.faultline ? 0.6 : 0.92) }
        }
    }
    // sandbox .hub-profile::before: the text side reads on a wash of the base colour
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: prof.host.a(Theme.base, prof.host.faultline ? 0.78 : 1) }
            GradientStop { position: 0.24; color: prof.host.a(Theme.base, 0.72) }
            GradientStop { position: 0.58; color: prof.host.a(Theme.base, 0) }
        }
    }

    Column {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        spacing: 0

        HubText {
            text: qsTr("LOCAL PROFILE")
            color: Theme.textSecondary
            font.family: Theme.fontMono
            font.pixelSize: Theme.sizeSm
            font.letterSpacing: 1
        }
        Item {
            width: Math.min(280, prof.width * 0.7)
            height: nameInput.implicitHeight + 8
            TextInput {
                id: nameInput
                property bool editing: false
                y: 4
                width: parent.width
                text: prof.savedName || prof.fallbackName
                maximumLength: 36
                color: Theme.text
                selectionColor: Theme.signal
                selectedTextColor: Theme.base
                font.family: Theme.font
                font.pixelSize: Math.round(Theme.sizeXl * 1.4)
                font.weight: Font.Bold
                clip: true
                activeFocusOnTab: true
                Accessible.role: Accessible.EditableText
                Accessible.name: qsTr("Profile name")
                function commit() {
                    const v = text.trim()
                    if (v !== prof.savedName && v !== prof.fallbackName) ShellState.set("layout", "profile.name", v)
                    if (!v) text = Qt.binding(() => prof.savedName || prof.fallbackName)
                }
                onEditingFinished: commit()
                Keys.onEscapePressed: {
                    text = Qt.binding(() => prof.savedName || prof.fallbackName)
                    prof.host.forceActiveFocus()
                }
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width; height: 1
                visible: nameInput.activeFocus || nameHover.hovered
                color: nameInput.activeFocus ? Theme.signal : Theme.hairline
            }
            HoverHandler { id: nameHover; cursorShape: Qt.IBeamCursor }
        }
        Item { width: 1; height: prof.narrow ? 13 : 21 }
        HubText {
            text: Qt.formatTime(prof.host.zonedNow, ChronoService.timeFormat(true))
            font.family: Theme.fontDisplay
            font.pixelSize: prof.narrow ? Math.round(Theme.sizeXl * 2.7) : prof.host.mode === 2 ? Theme.sizeXl * 3 : Math.round(Theme.sizeXl * 3.6)
            font.weight: Font.Bold
            font.letterSpacing: -1.5
            font.features: { "tnum": 1 }
            Accessible.name: qsTr("Time %1").arg(text)
        }
        HubText {
            topPadding: 5
            text: prof.host.zonedNow.toLocaleDateString(ChronoService.locale, "dddd, MMMM d")
            color: Theme.textSecondary
            font.pixelSize: Theme.sizeLg
        }
    }
}
