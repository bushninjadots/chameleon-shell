pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

Item {
    id: root
    required property var arcWin
    anchors.fill: parent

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
        ColumnLayout {
            visible: root.arcWin.activeFace === "vinyl"
            anchors.fill: parent
            anchors.topMargin: root.arcWin.isBottom ? 20 : 2
            anchors.bottomMargin: root.arcWin.isBottom ? 2 : 20
            spacing: 4

            Item {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 136; Layout.preferredHeight: 136
                Rectangle {
                    anchors.fill: parent; radius: 68
                    color: Theme.surface; border.width: 1.5; border.color: root.arcWin.mediaPlaying ? Theme.signal : Theme.hairline
                    clip: true
                    Item {
                        anchors.fill: parent
                        RotationAnimator on rotation {
                            from: 0; to: 360; duration: 4200; loops: Animation.Infinite
                            running: root.arcWin.visible && root.arcWin.activeFace === "vinyl" && root.arcWin.expandFrac > 0.5 && root.arcWin.mediaPlaying
                        }
                        Rectangle { anchors.centerIn: parent; width: 120; height: 120; radius: 60; color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.35) }
                        Rectangle { anchors.centerIn: parent; width: 102; height: 102; radius: 51; color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.30) }
                        Rectangle { anchors.centerIn: parent; width: 84; height: 84; radius: 42; color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.30) }
                        Rectangle {
                            anchors.centerIn: parent; width: 60; height: 60; radius: 30; color: Theme.signal; clip: true
                            Image {
                                visible: root.arcWin.player !== null && Boolean(root.arcWin.player.trackArtUrl)
                                anchors.fill: parent
                                source: (root.arcWin.player && root.arcWin.player.trackArtUrl) ? root.arcWin.player.trackArtUrl : ""
                                sourceSize: Qt.size(120, 120)
                                fillMode: Image.PreserveAspectCrop; asynchronous: true
                            }
                        }
                        Rectangle { anchors.centerIn: parent; width: 10; height: 10; radius: 5; color: Theme.base }
                        Rectangle { x: 66; y: 4; width: 3.5; height: 12; color: Theme.signal }
                    }
                }
            }
            Mono {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                font.pixelSize: Theme.sizeSm
                text: root.arcWin.player ? (root.arcWin.player.trackTitle || "NO TRACK").toUpperCase() : "NO ACTIVE PLAYER"
            }
            Mono {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                text: root.arcWin.player ? (root.arcWin.player.trackArtist || "MPRIS").toUpperCase() : "START MPD / MEDIA TO SPIN"
                color: Theme.muted; font.weight: Font.Medium
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                PillBtn { label: "⏮"; Layout.fillWidth: true; onTapped: if (root.arcWin.player) root.arcWin.player.previous() }
                PillBtn { label: root.arcWin.mediaPlaying ? "PAUSE" : "PLAY"; active: root.arcWin.mediaPlaying; Layout.fillWidth: true; onTapped: if (root.arcWin.player) root.arcWin.player.togglePlaying() }
                PillBtn { label: "⏭"; Layout.fillWidth: true; onTapped: if (root.arcWin.player) root.arcWin.player.next() }
                PillBtn { label: "−"; onTapped: AudioService.setVolume(Math.max(0, AudioService.volume - 0.05)) }
                PillBtn { label: "+"; onTapped: AudioService.setVolume(Math.min(1, AudioService.volume + 0.05)) }
            }
        }

        // ── FACE 3: CALENDAR (Spacious 24×20px Day Cells) ──
        ColumnLayout {
            id: calFace
            visible: root.arcWin.activeFace === "calendar"
            anchors.fill: parent
            anchors.topMargin: root.arcWin.isBottom ? 22 : 2
            anchors.bottomMargin: root.arcWin.isBottom ? 2 : 22
            spacing: 5
            readonly property date viewDate: new Date(root.arcWin.nowDate.getFullYear(), root.arcWin.nowDate.getMonth() + root.arcWin.calMonthOffset, 1)
            readonly property var calCells: {
                const y = viewDate.getFullYear(), m = viewDate.getMonth()
                const firstDow = (new Date(y, m, 1).getDay() + 6) % 7
                const daysInMon = new Date(y, m + 1, 0).getDate()
                const cells = []
                for (let i = 0; i < firstDow; i++) cells.push(0)
                for (let d = 1; d <= daysInMon; d++) cells.push(d)
                while (cells.length < 42) cells.push(0)
                return cells
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                PillBtn { label: "◀"; implicitWidth: 24; onTapped: root.arcWin.calMonthOffset-- }
                Mono {
                    Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; font.pixelSize: Theme.sizeSm
                    text: Qt.formatDate(calFace.viewDate, "MMMM yyyy").toUpperCase()
                    color: Theme.signal
                }
                PillBtn { visible: root.arcWin.calMonthOffset !== 0; label: "•"; implicitWidth: 20; onTapped: root.arcWin.calMonthOffset = 0 }
                PillBtn { label: "▶"; implicitWidth: 24; onTapped: root.arcWin.calMonthOffset++ }
            }
            GridLayout {
                Layout.fillWidth: true; columns: 7; rowSpacing: 3; columnSpacing: 3
                Repeater {
                    model: ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]
                    Mono { required property string modelData; text: modelData; color: Theme.muted; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; font.pixelSize: Theme.sizeXs - 1 }
                }
                Repeater {
                    model: calFace.calCells
                    Rectangle {
                        id: dayCell
                        required property int modelData
                        readonly property bool isToday: modelData > 0 && root.arcWin.calMonthOffset === 0 && modelData === root.arcWin.nowDate.getDate()
                        Layout.fillWidth: true; implicitWidth: 24; implicitHeight: 20
                        color: isToday ? Theme.signal : (modelData > 0 ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.55) : "transparent")
                        border.width: isToday ? 0 : (modelData > 0 ? 1 : 0)
                        border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.30)
                        Mono {
                            anchors.centerIn: parent
                            text: dayCell.modelData > 0 ? String(dayCell.modelData) : ""
                            color: dayCell.isToday ? Theme.base : Theme.text
                            font.pixelSize: Theme.sizeXs
                        }
                    }
                }
            }
        }

        // ── FACE 4: NOTIFICATIONS (Live NotificationService Feed) ──
        ColumnLayout {
            visible: root.arcWin.activeFace === "notifications"
            anchors.fill: parent
            anchors.topMargin: root.arcWin.isBottom ? 24 : 2
            anchors.bottomMargin: root.arcWin.isBottom ? 2 : 24
            spacing: 6

            RowLayout {
                Layout.fillWidth: true; spacing: 4
                Mono { text: "ALERTS // " + String(NotificationService.unreadCount).padStart(2, "0"); color: NotificationService.unreadCount > 0 ? Theme.signal : Theme.muted; font.pixelSize: Theme.sizeSm; Layout.fillWidth: true }
                PillBtn { label: NotificationService.dnd ? "DND ON" : "DND"; active: NotificationService.dnd; onTapped: NotificationService.setDnd(!NotificationService.dnd) }
                PillBtn { visible: NotificationService.unreadCount > 0; label: "CLR"; onTapped: NotificationService.dismissAll() }
            }

            Flickable {
                Layout.fillWidth: true; Layout.fillHeight: true
                contentHeight: nCol.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                ColumnLayout {
                    id: nCol; width: parent.width; spacing: 4
                    Repeater {
                        model: NotificationService.activeNotifications.slice(0, 6)
                        Rectangle {
                            id: nCard; required property var modelData
                            Layout.fillWidth: true; implicitHeight: 38
                            color: Theme.surface; border.width: 1
                            border.color: modelData.urgency === "critical" ? Theme.signal : Theme.hairline
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 6; spacing: 4
                                Column {
                                    Layout.fillWidth: true; spacing: 2
                                    Mono { width: parent.width; elide: Text.ElideRight; text: String(nCard.modelData.summary || nCard.modelData.appName || "ALERT").toUpperCase() }
                                    Mono { width: parent.width; elide: Text.ElideRight; text: String(nCard.modelData.body || ""); color: Theme.muted; font.pixelSize: Theme.sizeXs - 1; font.weight: Font.Medium }
                                }
                                Mono {
                                    text: "✕"; color: Theme.muted
                                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: NotificationService.dismiss(nCard.modelData.id) }
                                }
                            }
                        }
                    }
                    Mono {
                        visible: NotificationService.unreadCount === 0
                        Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 42
                        text: "ALL CLEAR // NO ALERTS"; color: Theme.muted; font.pixelSize: Theme.sizeSm
                    }
                }
            }
        }
}
