pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../../services/sysinfo/SysInfoParse.js" as Parse

// ProfileFetch — fastfetch inside the profile banner: user@host, then OS / kernel / uptime / packages / WM / CPU /
// GPU / memory / disk (SysInfoService runs fastfetch once per open). `compact` keeps the short list for a
// card-width banner; `showLogo` puts the distro logo beside the facts (full-width banner).
Rectangle {
    id: root
    property bool compact: false
    property bool showLogo: false
    property real now: Date.now()
    readonly property var keys: ["OS", "KERNEL", "UPTIME", "PACKAGES", "WM", "CPU", "MEMORY"]
    readonly property var shown: root.compact ? SysInfoService.rows.filter(r => root.keys.indexOf(r.key) >= 0) : SysInfoService.rows

    implicitHeight: body.implicitHeight + 12
    radius: Theme.radiusSm
    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.62)
    border.width: 1
    border.color: Theme.hairline

    // a user only while shown: FETCH off (hidden) runs no fastfetch
    property bool _counted: false
    function _count(on) {
        if (on === root._counted) return
        root._counted = on
        SysInfoService.users = Math.max(0, SysInfoService.users + (on ? 1 : -1))
    }
    onVisibleChanged: root._count(root.visible)
    Component.onCompleted: root._count(root.visible)
    Component.onDestruction: root._count(false)

    // UPTIME stays live from the boot time: one tick a minute while the banner is on screen
    Timer {
        interval: 60000
        repeat: true
        running: root.visible && SysInfoService.bootMs > 0
        onTriggered: root.now = Date.now()
    }

    RowLayout {
        id: body
        x: 7; y: 6; width: parent.width - 14
        spacing: Theme.spaceLg

        Text {
            visible: root.showLogo && SysInfoService.logo.length > 0
            text: SysInfoService.logo
            textFormat: Text.PlainText
            color: Theme.decor
            font.family: Theme.font
            font.pixelSize: Theme.sizeXs
            font.weight: Font.Bold
            lineHeight: 0.92
            Layout.alignment: Qt.AlignVCenter
            Accessible.ignored: true
        }

        ColumnLayout {
            spacing: 1
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop

            RowLayout {
                spacing: 0
                Layout.fillWidth: true
                BentoLabel { text: ControlCenterService.userName; font.pixelSize: Theme.sizeSm }
                BentoLabel { text: "@"; font.pixelSize: Theme.sizeSm; color: Theme.textSecondary }
                BentoLabel { text: ControlCenterService.hostName || "localhost"; font.pixelSize: Theme.sizeSm; Layout.fillWidth: true }
                BentoLabel {
                    text: SysInfoService.busy ? "…" : "↻"
                    font.pixelSize: Theme.sizeSm
                    color: refreshAct.activeFocus ? Theme.signalInk : Theme.textSecondary
                    Layout.preferredWidth: 14
                    horizontalAlignment: Text.AlignHCenter
                    PanelAction { id: refreshAct; anchors.fill: parent; anchors.margins: -3; label: qsTr("Refresh system info"); cursorShape: Qt.PointingHandCursor; onActivated: SysInfoService.refresh() }
                }
            }
            Rectangle { implicitHeight: 1; color: Theme.hairline; Layout.fillWidth: true; Layout.bottomMargin: Theme.spaceXxs }

            Repeater {
                model: root.shown
                RowLayout {
                    id: row
                    required property var modelData
                    spacing: Theme.spaceSm
                    Layout.fillWidth: true
                    BentoLabel {
                        text: row.modelData.key
                        font.pixelSize: Theme.sizeXs
                        color: Theme.textSecondary
                        Layout.preferredWidth: 54
                    }
                    BentoLabel {
                        text: row.modelData.key === "UPTIME" && SysInfoService.bootMs > 0
                              ? Parse.uptime(root.now - SysInfoService.bootMs) : row.modelData.value
                        font.pixelSize: Theme.sizeXs
                        font.weight: Font.Medium
                        Layout.fillWidth: true
                    }
                }
            }

            BentoLabel {
                visible: SysInfoService.rows.length === 0
                text: SysInfoService.error === "missing" ? "[!] " + qsTr("Install fastfetch to see system info")
                    : SysInfoService.error === "failed" ? "[!] " + qsTr("fastfetch failed — press ↻ to retry")
                    : qsTr("Reading system info…")
                color: SysInfoService.error ? Theme.warningInk : Theme.textSecondary
                font.pixelSize: Theme.sizeXs
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
        }
    }
}
