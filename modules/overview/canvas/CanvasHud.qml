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

    // telemetry rows: a fixed key list (rows built once; an inline array of live values rebuilt every row on each
    // SystemStats tick, even with the overview closed), values only while the HUD shows
    function row(k) {
        if (!hud.visible) return { k: "", v: "", hot: false }
        if (k === "cpu") return { k: qsTr("CPU"), v: hud.cpuPct + "%", hot: hud.cpuPct > 80 }
        if (k === "mem") return { k: qsTr("MEMORY"), v: SystemStats.memTotalGiB > 0 ? SystemStats.memUsedGiB.toFixed(1) + " / " + Math.round(SystemStats.memTotalGiB) + " GB" : (hud.memPct + "%"), hot: hud.memPct > 85 }
        if (k === "temp") return { k: qsTr("TEMP"), v: hud.tempC > 0 ? hud.tempC + "°C" : "—", hot: hud.tempC > 85 }
        if (k === "power") return { k: qsTr("POWER"), v: hud.batPct >= 0 ? (BatteryWatch.discharging ? hud.batPct + "%" : "AC · " + hud.batPct + "%") : "AC", hot: false }
        return { k: qsTr("SIGNAL"), v: NotificationService.unreadCount > 0 ? qsTr("%1 UNREAD").arg(NotificationService.unreadCount) : qsTr("QUIET"), hot: false }
    }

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
            spacing: 12

            Text {
                text: hud.tagPrefix
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold; font.letterSpacing: 2
                color: Theme.textSecondary
            }

            CanvasHudSlider {
                host: hud.host
                Layout.fillWidth: true
                label: AudioService.muted ? qsTr("VOLUME · MUTED") : qsTr("VOLUME")
                a11yName: qsTr("Volume")
                level: AudioService.volume
                dimmed: AudioService.muted
                rightToggles: true
                onSetLevel: v => AudioService.setVolume(v)
                onToggled: AudioService.toggleMute()
            }
            CanvasHudSlider {
                host: hud.host
                visible: BrightnessService.available
                Layout.fillWidth: true
                label: qsTr("BRIGHTNESS")
                a11yName: qsTr("Brightness")
                level: BrightnessService.brightness
                minLevel: 0.05
                onSetLevel: v => BrightnessService.set(v)
            }

            // Toggle pills: a fixed id list (an inline array of live values rebuilt every row on each toggle, which
            // destroyed the keyboard-focused MouseArea); label/value/state are computed per id inside the delegate
            Repeater {
                model: ["dnd", "mic", "edit"]
                Item {
                    id: tRow
                    required property string modelData
                    readonly property string pid: modelData
                    readonly property bool active: pid === "dnd" ? NotificationService.dnd
                        : pid === "mic" ? !AudioService.micMuted : hud.host.editMode
                    readonly property string label: pid === "dnd" ? qsTr("DO NOT DISTURB")
                        : pid === "mic" ? qsTr("MICROPHONE") : qsTr("EDIT & TILING")
                    readonly property string val: pid === "dnd" ? (NotificationService.dnd ? qsTr("ON") : qsTr("OFF"))
                        : pid === "mic" ? (AudioService.micMuted ? qsTr("MUTED") : qsTr("LIVE"))
                        : (hud.host.editMode ? qsTr("ACTIVE") : qsTr("CANVAS"))
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34

                    Rectangle { x: 0; y: 0; width: parent.width; height: 1; color: Theme.hairline }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: tRow.label
                        font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 1.1
                        color: Theme.text
                    }
                    Rectangle {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        width: 78; height: 22
                        color: tRow.active ? Theme.nominal : Theme.elevated
                        Text {
                            anchors.centerIn: parent
                            textFormat: Text.PlainText
                            text: tRow.val
                            font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold
                            color: tRow.active ? Theme.base : Theme.textSecondary
                        }
                    }
                    MouseArea {
                        id: tMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        activeFocusOnTab: true
                        Keys.onPressed: e => { if (hud.host.controlKey(tMa, e, () => tMa.act(), null)) e.accepted = true }
                        CanvasFocusRing {}
                        function act() {
                            if (tRow.pid === "dnd") NotificationService.setDnd(!NotificationService.dnd)
                            else if (tRow.pid === "mic") AudioService.toggleMicMute()
                            else hud.host.toggleEdit()
                        }
                        Accessible.role: Accessible.CheckBox
                        Accessible.name: tRow.label
                        Accessible.checked: tRow.active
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
                spacing: 8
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
                            activeFocusOnTab: true
                            Keys.onPressed: e => { if (hud.host.controlKey(capMa, e, () => hud.host.runCapture(capBtn.modelData.id), null)) e.accepted = true }
                            CanvasFocusRing {}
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
            spacing: 8

            Text {
                text: qsTr("SYSTEM // TELEMETRY")
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold; font.letterSpacing: 2
                color: Theme.textSecondary
            }

            Repeater {
                model: ["cpu", "mem", "temp", "power", "signal"]
                Item {
                    id: mRow
                    required property string modelData
                    readonly property var r: hud.row(modelData)
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: mRow.r.k
                        font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 1.4
                        color: Theme.textSecondary
                    }
                    Text {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        textFormat: Text.PlainText
                        text: (mRow.r.hot ? "[!] " : "") + mRow.r.v
                        font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold
                        color: mRow.r.hot ? Theme.warning : Theme.text
                    }
                    Rectangle { visible: !mRow.r.hot; x: 0; y: parent.height - 1; width: parent.width; height: 1; color: Theme.hairline }
                    HazardBar { visible: mRow.r.hot; variant: "warning"; x: 0; y: parent.height - 3; width: parent.width; height: 3 }
                }
            }

            Item { Layout.fillHeight: true }

            // Now Playing + Transport
            Text {
                text: qsTr("NOW PLAYING")
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 2
                color: Theme.textSecondary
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
                spacing: 8

                // fixed ids: the playing state only changes the delegate's glyph, it never rebuilds the row
                Repeater {
                    model: ["prev", "toggle", "next"]
                    Rectangle {
                        id: mb
                        required property string modelData
                        readonly property string glyph: modelData === "prev" ? "⏮"
                            : modelData === "toggle" ? (MprisService.playing ? "⏸" : "▶") : "⏭"
                        Layout.preferredWidth: 36; Layout.preferredHeight: 28
                        color: mbMa.containsMouse ? Theme.signal : Theme.elevated
                        Text {
                            anchors.centerIn: parent
                            text: mb.glyph
                            font.pixelSize: Theme.sizeMd
                            color: mbMa.containsMouse ? Theme.base : Theme.text
                        }
                        MouseArea {
                            id: mbMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            activeFocusOnTab: true
                            Keys.onPressed: e => { if (hud.host.controlKey(mbMa, e, () => mbMa.act(), null)) e.accepted = true }
                            CanvasFocusRing {}
                            function act() {
                                if (mb.modelData === "prev") MprisService.previous()
                                else if (mb.modelData === "toggle") MprisService.togglePlay()
                                else MprisService.next()
                            }
                            Accessible.role: Accessible.Button
                            Accessible.name: mb.modelData === "prev" ? qsTr("Previous track") : mb.modelData === "toggle" ? qsTr("Play or pause") : qsTr("Next track")
                            Accessible.onPressAction: act()
                            onClicked: act()
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Row {
                    spacing: 2
                    Layout.alignment: Qt.AlignVCenter
                    Repeater {
                        model: 16
                        Rectangle {
                            id: hudBar
                            required property int index
                            readonly property real amp: hud.visible && !Theme.reducedMotion && AudioService.spectrum && AudioService.spectrum.length
                                ? Number(AudioService.spectrum[index % AudioService.spectrum.length]) || 0 : 0
                            // fixed geometry, scaled from the base: a level change never re-lays-out the row
                            width: 3
                            height: 24
                            color: Theme.prismPrimary
                            opacity: index % 3 === 0 ? 1 : 0.6
                            transform: Scale { origin.y: hudBar.height; yScale: (4 + 20 * Math.max(0.12, hudBar.amp)) / hudBar.height }
                        }
                    }
                }
            }
        }
    }
}
