pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

Item {
    id: root
    required property var arcWin
    anchors.fill: parent
    visible: root.arcWin.activeFace === "composite"

    component Mono: Text {
        color: Theme.text; font.family: Theme.font; font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.4
    }
    component PillBtn: Rectangle {
        id: pb
        property string label: ""; property bool active: false; property bool accent: false
        signal tapped()
        implicitWidth: lbl.implicitWidth + 12; implicitHeight: 19
        color: pb.active ? Theme.signal : (ma.containsMouse ? Theme.elevated : Theme.surface)
        border.width: 1; border.color: pb.active || pb.accent ? Theme.signal : Theme.hairline
        Mono { id: lbl; anchors.centerIn: parent; text: pb.label; color: pb.active ? Theme.base : (pb.accent ? Theme.signal : Theme.text); font.pixelSize: Theme.sizeXs }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.arcWin.markInteracted(); pb.tapped() } }
    }
            // Upper-Inner Offset Spinning Vinyl Rotor (68×68px)
            Rectangle {
                id: compVinyl
                width: 68; height: 68; radius: 34
                x: root.arcWin.isRight ? (parent.width - width - 4) : 4
                y: root.arcWin.isBottom ? 24 : (parent.height - height - 24)
                color: Theme.surface
                border.width: 1.5
                border.color: root.arcWin.mediaPlaying ? Theme.signal : Theme.hairline
                clip: true

                Item {
                    anchors.fill: parent
                    RotationAnimator on rotation {
                        from: 0; to: 360; duration: 4600; loops: Animation.Infinite
                        running: !Theme.reducedMotion && root.arcWin.visible && root.arcWin.activeFace === "composite" && root.arcWin.expandFrac > 0.5 && root.arcWin.mediaPlaying
                    }
                    Rectangle { anchors.centerIn: parent; width: 56; height: 56; radius: 28; color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.42) }
                    Rectangle { anchors.centerIn: parent; width: 44; height: 44; radius: 22; color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.35) }
                    Rectangle {
                        anchors.centerIn: parent; width: 30; height: 30; radius: 15; color: Theme.signal; clip: true
                        Image {
                            visible: root.arcWin.player !== null && Boolean(root.arcWin.player.trackArtUrl)
                            anchors.fill: parent
                            source: (root.arcWin.player && root.arcWin.player.trackArtUrl) ? root.arcWin.player.trackArtUrl : ""
                            sourceSize: Qt.size(60, 60)
                            fillMode: Image.PreserveAspectCrop; asynchronous: true
                        }
                    }
                    Rectangle { anchors.centerIn: parent; width: 6; height: 6; radius: 3; color: Theme.base }
                    Rectangle { x: 32; y: 3; width: 3; height: 8; color: Theme.signal }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: { root.arcWin.markInteracted(); if (root.arcWin.player) root.arcWin.player.togglePlaying(); else root.arcWin.faceIndex = 2 }
                }
            }

            // Side Status Block: Vermilion [DOY | WK] + Live Weather + Dot-Matrix Signal Bar
            Column {
                x: root.arcWin.isRight ? 0 : 78
                y: root.arcWin.isBottom ? 24 : (parent.height - 86)
                width: 142
                spacing: 4
                Rectangle {
                    width: doyLbl.implicitWidth + 12; height: 18; color: Theme.signal
                    Mono { id: doyLbl; anchors.centerIn: parent; text: "[" + root.arcWin.dayOfYear + " | " + String(root.arcWin.weekNum).padStart(2, "0") + "]"; color: Theme.base; font.pixelSize: Theme.sizeSm }
                }
                Mono {
                    text: WeatherService.conditionGlyph + " " + Math.round(WeatherService.temperature) + "°C // " + WeatherService.conditionText
                    color: Theme.text; font.pixelSize: Theme.sizeXs
                }
                Mono {
                    text: WeatherService.city + " · W:" + Math.round(WeatherService.windKmh) + "KM/H"
                    color: Theme.textSecondary; font.pixelSize: Theme.sizeXs - 1; font.weight: Font.Medium
                }
                // Dot-matrix signal pips
                Row {
                    spacing: 3
                    Repeater {
                        model: 8
                        Rectangle {
                            required property int index
                            width: 5; height: 5; radius: 2.5
                            color: index < (root.arcWin.mediaPlaying ? 7 : 4) ? (index >= 5 ? Theme.signal : Theme.nominal) : Theme.elevated
                        }
                    }
                }
            }

            // Center Focal Readout: Huge CMF Dot-Matrix Clock / Active Timer
            Column {
                anchors.left: parent.left; anchors.right: parent.right
                y: root.arcWin.isBottom ? 104 : 36
                spacing: 4
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8
                    DotMatrixText {
                        text: ChronoService.tmRunning ? ChronoService.formatCountdown(ChronoService.tmRemainingMs)
                            : ChronoService.swRunning ? ChronoService.formatMs(ChronoService.swElapsedMs, false)
                            : root.arcWin.hhmm
                        dotSize: 4.4; dotGap: 1.8; charGap: 4.5
                        color: ChronoService.tmFinished ? Theme.signal : Theme.text
                        showOffDots: true
                    }
                    Column {
                        anchors.bottom: parent.bottom; spacing: 3
                        Mono { text: ChronoService.tmRunning ? "TMR" : ChronoService.swRunning ? "SW" : (":" + root.arcWin.secStr); color: Theme.signal; font.pixelSize: Theme.sizeMd }
                        Mono { text: NotificationService.unreadCount > 0 ? ("N:" + NotificationService.unreadCount) : "NOM"; color: NotificationService.unreadCount > 0 ? Theme.warning : Theme.nominal; font.pixelSize: Theme.sizeXs - 1 }
                    }
                }
                Mono {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                    text: root.arcWin.player ? ((root.arcWin.player.trackTitle || "MEDIA").toUpperCase() + (root.arcWin.player.trackArtist ? " — " + root.arcWin.player.trackArtist.toUpperCase() : ""))
                        : Qt.formatDate(root.arcWin.nowDate, "dddd · dd MMM yyyy").toUpperCase()
                    color: Theme.textSecondary; font.pixelSize: Theme.sizeXs
                }
            }

            // Bottom Hardware Transport + Pomodoro + Scratchpad Rail
            RowLayout {
                anchors.left: parent.left; anchors.right: parent.right
                y: root.arcWin.isBottom ? (parent.height - height) : 0
                spacing: 3
                PillBtn { label: "⏮"; onTapped: if (root.arcWin.player) root.arcWin.player.previous() }
                PillBtn { label: root.arcWin.mediaPlaying ? "⏸" : "▶"; active: root.arcWin.mediaPlaying; onTapped: if (root.arcWin.player) root.arcWin.player.togglePlaying() }
                PillBtn { label: "⏭"; onTapped: if (root.arcWin.player) root.arcWin.player.next() }
                PillBtn {
                    label: ChronoService.tmRunning ? "■ TMR" : "⏱ 25M"
                    active: ChronoService.tmRunning; Layout.fillWidth: true
                    onTapped: ChronoService.tmStartPause()
                }
                PillBtn {
                    label: "SCR"
                    onTapped: Quickshell.execDetached(["hyprctl", "dispatch", "togglespecialworkspace", "magic"])
                }
            }
}
