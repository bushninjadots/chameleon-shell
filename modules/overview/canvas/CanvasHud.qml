pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "CanvasMath.js" as CM

// CanvasHud — Symmetric dual-wing Controls & Telemetry HUD flanking the vertical spine (toggle with Ctrl+H / HUD button).
Item {
    id: hud

    required property Item host
    readonly property string tagPrefix: host.faultline ? "CONTROLS // FAULTLINE" : "CONTROLS // CHAMELEON"
    readonly property int cpuPct: Math.round((SystemStats.cpu || 0) * 100)
    readonly property int memPct: Math.round((SystemStats.mem || 0) * 100)
    readonly property int tempC: Math.round(SystemStats.cpuTemp || 0)
    readonly property int batPct: BatteryWatch.present ? Math.round(Math.max(0, BatteryWatch.pct) * 100) : -1

    readonly property real p: host.hudP
    visible: p > 0.01
    enabled: p > 0.5
    opacity: CM.clamp(p * 1.4, 0, 1)

    // ── Left Wing: Audio, Brightness, DND, Quick Captures ──────────────────────
    Item {
        id: leftWing
        width: 304
        height: 416
        x: Math.max(24, Math.round(hud.width / 2 - 96 - width))
        y: Math.round((hud.height - height) / 2)
        transform: Rotation {
            origin.x: leftWing.width
            origin.y: leftWing.height * 0.5
            axis { x: 0; y: 1; z: 0 }
            angle: Theme.reducedMotion ? 0 : (1 - hud.p) * -86
        }

        CanvasSurface { anchors.fill: parent; active: true; bgAlpha: 0.86 }
        MouseArea { anchors.fill: parent; z: -1 }

        // Facing spine edge accent
        Rectangle { x: parent.width - 2; y: Math.round(parent.height / 2 - 36); width: 2; height: 72; color: Theme.hairline }

        ColumnLayout {
            anchors { fill: parent; margins: 20 }
            spacing: Theme.spaceLg

            Text {
                text: hud.tagPrefix
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold; font.letterSpacing: 2
                color: Theme.textSecondary
            }

            // Volume interactive slider
            Column {
                Layout.fillWidth: true
                spacing: Theme.spaceSm
                RowLayout {
                    width: parent.width
                    Text { text: AudioService.muted ? qsTr("VOLUME · MUTED") : qsTr("VOLUME"); font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 1.4; color: Theme.textSecondary }
                    Item { Layout.fillWidth: true }
                    Text { text: Math.round(AudioService.volume * 100) + "%"; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold; color: Theme.text }
                }
                Item {
                    width: parent.width; height: 18
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; color: Theme.elevated }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(parent.width * AudioService.volume); height: 4; color: AudioService.muted ? Theme.muted : Theme.signal }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        function setFromX(mx) { AudioService.setVolume(Math.max(0, Math.min(1, mx / width))) }
                        onPressed: m => m.button === Qt.RightButton ? AudioService.toggleMute() : setFromX(m.x)
                        onPositionChanged: m => { if (pressed && (m.buttons & Qt.LeftButton)) setFromX(m.x) }
                    }
                }
            }

            // Brightness interactive slider
            Column {
                visible: BrightnessService.available
                Layout.fillWidth: true
                spacing: Theme.spaceSm
                RowLayout {
                    width: parent.width
                    Text { text: qsTr("BRIGHTNESS"); font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 1.4; color: Theme.textSecondary }
                    Item { Layout.fillWidth: true }
                    Text { text: Math.round(BrightnessService.brightness * 100) + "%"; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold; color: Theme.text }
                }
                Item {
                    width: parent.width; height: 18
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; color: Theme.elevated }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(parent.width * BrightnessService.brightness); height: 4; color: Theme.signal }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function setFromX(mx) { BrightnessService.set(Math.max(0.05, Math.min(1, mx / width))) }
                        onPressed: m => setFromX(m.x)
                        onPositionChanged: m => { if (pressed) setFromX(m.x) }
                    }
                }
            }

            // Toggle pills
            Repeater {
                model: [
                    { id: "dnd", label: qsTr("DO NOT DISTURB"), val: NotificationService.dnd ? qsTr("ON") : qsTr("OFF"), on: NotificationService.dnd },
                    { id: "mic", label: qsTr("MICROPHONE"), val: AudioService.micMuted ? qsTr("MUTED") : qsTr("LIVE"), on: AudioService.micMuted },
                    { id: "edit", label: qsTr("EDIT & TILING"), val: hud.host.editMode ? qsTr("ACTIVE") : qsTr("CANVAS"), on: hud.host.editMode }
                ]
                Item {
                    id: tRow
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34

                    Rectangle { x: 0; y: 0; width: parent.width; height: 1; color: Theme.hairline }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: tRow.modelData.label
                        font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 1.1
                        color: Theme.text
                    }
                    Rectangle {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        width: 78; height: 22
                        color: tRow.modelData.on ? Theme.signal : Theme.elevated
                        Text {
                            anchors.centerIn: parent
                            text: tRow.modelData.val
                            font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold
                            color: tRow.modelData.on ? Theme.base : Theme.textSecondary
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function act() {
                            if (tRow.modelData.id === "dnd") NotificationService.setDnd(!NotificationService.dnd)
                            else if (tRow.modelData.id === "mic") AudioService.toggleMicMute()
                            else hud.host.toggleEdit()
                        }
                        Accessible.role: Accessible.CheckBox
                        Accessible.name: tRow.modelData.label
                        Accessible.checked: Boolean(tRow.modelData.on)
                        Accessible.onPressAction: act()
                        Accessible.onToggleAction: act()
                        onClicked: act()
                    }
                }
            }

            Item { Layout.fillHeight: true }

            // Quick Capture Row
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceMd
                Repeater {
                    model: [
                        { id: "region", label: qsTr("AREA SHOT") },
                        { id: "output", label: qsTr("FULL SHOT") },
                        { id: "lens", label: qsTr("LENS OCR") }
                    ]
                    Rectangle {
                        id: capBtn
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        color: capMa.containsMouse ? Theme.signal : Theme.elevated
                        Text {
                            anchors.centerIn: parent
                            text: capBtn.modelData.label
                            font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold
                            color: capMa.containsMouse ? Theme.base : Theme.text
                        }
                        MouseArea {
                            id: capMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            Accessible.role: Accessible.Button
                            Accessible.name: capBtn.modelData.label
                            Accessible.onPressAction: hud.host.runCapture(capBtn.modelData.id)
                            onClicked: hud.host.runCapture(capBtn.modelData.id)
                        }
                    }
                }
            }
        }
    }

    // ── Right Wing: Live Telemetry + Media Transport ───────────────────────────
    Item {
        id: rightWing
        width: 304
        height: 416
        x: Math.min(hud.width - width - 24, Math.round(hud.width / 2 + 96))
        y: Math.round((hud.height - height) / 2)
        transform: Rotation {
            origin.x: 0
            origin.y: rightWing.height * 0.5
            axis { x: 0; y: 1; z: 0 }
            angle: Theme.reducedMotion ? 0 : (1 - hud.p) * 86
        }

        CanvasSurface { anchors.fill: parent; active: true; bgAlpha: 0.86 }
        MouseArea { anchors.fill: parent; z: -1 }

        // Facing spine edge accent
        Rectangle { x: 0; y: Math.round(parent.height / 2 - 36); width: 2; height: 72; color: Theme.hairline }

        ColumnLayout {
            anchors { fill: parent; margins: 20 }
            spacing: Theme.spaceMd

            Text {
                text: qsTr("SYSTEM // TELEMETRY")
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold; font.letterSpacing: 2
                color: Theme.textSecondary
            }

            Repeater {
                model: [
                    { k: qsTr("CPU"), v: hud.cpuPct + "%", hot: hud.cpuPct > 80 },
                    { k: qsTr("MEMORY"), v: SystemStats.memTotalGiB > 0 ? SystemStats.memUsedGiB.toFixed(1) + " / " + Math.round(SystemStats.memTotalGiB) + " GB" : (hud.memPct + "%"), hot: hud.memPct > 85 },
                    { k: qsTr("TEMP"), v: hud.tempC > 0 ? hud.tempC + "°C" : "—", hot: hud.tempC > 85 },
                    { k: qsTr("POWER"), v: hud.batPct >= 0 ? (BatteryWatch.discharging ? hud.batPct + "%" : "AC · " + hud.batPct + "%") : "AC", hot: false },
                    { k: qsTr("SIGNAL"), v: NotificationService.unreadCount > 0 ? qsTr("%1 UNREAD").arg(NotificationService.unreadCount) : qsTr("QUIET"), hot: false }
                ]
                Item {
                    id: mRow
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: mRow.modelData.k
                        font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 1.4
                        color: Theme.textSecondary
                    }
                    Text {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: (mRow.modelData.hot ? "[!] " : "") + mRow.modelData.v
                        font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold
                        color: mRow.modelData.hot ? Theme.warningInk : Theme.text
                    }
                    Rectangle { visible: !mRow.modelData.hot; x: 0; y: parent.height - 1; width: parent.width; height: 1; color: Theme.hairline }
                    HazardBar { visible: mRow.modelData.hot; variant: "warning"; x: 0; y: parent.height - 3; width: parent.width; height: 3 }
                }
            }

            Item { Layout.fillHeight: true }

            // Now Playing + Transport
            Text {
                text: qsTr("NOW PLAYING")
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 2
                color: Theme.muted
            }
            Text {
                Layout.fillWidth: true
                text: MprisService.hasPlayer ? MprisService.title : qsTr("Nothing playing")
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.DemiBold
                color: Theme.text
            }
            Text {
                Layout.fillWidth: true
                visible: MprisService.artist !== ""
                text: MprisService.artist.toUpperCase()
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 1.4
                color: Theme.textSecondary
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceMd

                Repeater {
                    model: [
                        { id: "prev", glyph: "⏮" },
                        { id: "toggle", glyph: MprisService.playing ? "⏸" : "▶" },
                        { id: "next", glyph: "⏭" }
                    ]
                    Rectangle {
                        id: mb
                        required property var modelData
                        Layout.preferredWidth: 36; Layout.preferredHeight: 28
                        color: mbMa.containsMouse ? Theme.signal : Theme.elevated
                        Text {
                            anchors.centerIn: parent
                            text: mb.modelData.glyph
                            font.pixelSize: Theme.sizeMd
                            color: mbMa.containsMouse ? Theme.base : Theme.text
                        }
                        MouseArea {
                            id: mbMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            function act() {
                                if (mb.modelData.id === "prev") MprisService.previous()
                                else if (mb.modelData.id === "toggle") MprisService.togglePlay()
                                else MprisService.next()
                            }
                            Accessible.role: Accessible.Button
                            Accessible.name: mb.modelData.id === "prev" ? qsTr("Previous track") : mb.modelData.id === "toggle" ? qsTr("Play or pause") : qsTr("Next track")
                            Accessible.onPressAction: act()
                            onClicked: act()
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Row {
                    spacing: Theme.spaceXxs
                    Layout.alignment: Qt.AlignVCenter
                    Repeater {
                        model: 16
                        Rectangle {
                            required property int index
                            readonly property real amp: !Theme.reducedMotion && AudioService.spectrum && AudioService.spectrum.length
                                ? Number(AudioService.spectrum[index % AudioService.spectrum.length]) || 0 : 0
                            width: 3
                            height: Math.round(4 + 20 * Math.max(0.12, amp))
                            anchors.bottom: parent ? parent.bottom : undefined
                            color: Theme.prismPrimary
                            opacity: index % 3 === 0 ? 1 : 0.6
                        }
                    }
                }
            }
        }
    }
}
