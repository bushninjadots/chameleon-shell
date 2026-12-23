import QtQuick
import qs.services
import "InklineArt.js" as Art

// InklineDrawing — what a panel's ink makes, drawn small and flat (InklineArt.js) for InklinePour to read. It repaints only when
// what it shows has changed.
Item {
    id: pic
    property string kind: ""                    // time | volume | net | battery | weather | bell | power
    property bool active: false
    readonly property var show: ["time", "volume", "net", "battery", "weather", "bell", "power"].indexOf(pic.kind) >= 0
    signal changed()

    property real volume: AudioService.volume
    Behavior on volume { enabled: pic.active; NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
    readonly property var timer: TimeService.timers.find(t => t.endsAt > 0 && t.pausedLeft === null) || null
    // in sixtieths, so an hour of sand is not an hour of redrawing
    readonly property real sand: pic.timer ? Math.round(60 * TimeService.timerLeft(pic.timer) / Math.max(1, pic.timer.durationMs)) / 60 : -1
    property date now: new Date()
    Timer {
        running: pic.active && pic.kind === "time"
        interval: 60000 - Date.now() % 60000 + 50
        repeat: true; triggeredOnStart: true
        onTriggered: pic.now = ChronoService.zoned(new Date())
    }
    readonly property var network: (NetworkService.networks || []).find(n => n.active) || null
    readonly property var state: {
        switch (pic.kind) {
        case "time": return { h: pic.now.getHours(), m: pic.now.getMinutes(), sand: pic.sand }
        case "volume": return { v: Math.min(1, pic.volume), muted: AudioService.muted || !AudioService.sink }
        case "net": return { on: NetworkService.connected, wifi: NetworkService.wifiOn, bars: pic.network ? Number(pic.network.signal) / 100 : NetworkService.connected ? 1 : 0 }
        case "battery": return { has: BatteryWatch.present, f: Math.max(0, Math.min(1, BatteryWatch.pct)), charging: BatteryWatch.present && !BatteryWatch.discharging, low: BatteryWatch.discharging && BatteryWatch.pct < 0.2 }
        case "weather": return { icon: WeatherService.ok ? WeatherService.icon : "cloud", day: WeatherService.day, severe: WeatherService.severe }
        case "bell": return { count: NotificationService.unreadCount, dnd: NotificationService.dnd }
        case "power": return { hold: InklineState.holding }
        }
        return ({})
    }
    readonly property string key: pic.kind + JSON.stringify(pic.state) + Theme.prismPrimary + Theme.text + Theme.base
    onKeyChanged: if (pic.active) canvas.requestPaint()
    onActiveChanged: if (pic.active) canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        visible: pic.show
        renderTarget: Canvas.Image
        onPaint: {
            const c = getContext("2d")
            if (!c || !pic.show) return
            c.reset()
            c.scale(canvas.width / 200, canvas.height / 200)
            Art.draw(c, pic.kind, pic.state, { ink: Theme.prismPrimary, soft: Theme.prismTertiary, text: Theme.text, sub: Theme.muted, faint: Theme.hairline, warn: Theme.warning })
        }
        onPainted: pic.changed()
    }
}
