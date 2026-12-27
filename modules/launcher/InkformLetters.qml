pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// InkformLetters — what is typed in the Inkform launcher is written with letters off the screen: up to three of the same
// letter (InkformGround.letters) lift from where they are, fly to the one just typed, and grow into it. The typed letter
// itself is there at once; nothing waits for them.
Item {
    id: root
    required property var pull                 // InkformPull
    readonly property var ground: pull.ground
    readonly property real density: ground.sharp.implicitWidth / pull.shotW     // pixels of the picture in one of the screen
    property string before: ""
    property var used: ({})
    property int activeFlights: 0
    readonly property int maxFlights: 9
    Accessible.ignored: true

    // the letter just typed at the end of the field, if it is one
    function typed(field) {
        const now = field.text, was = root.before
        root.before = now
        if (now.length !== was.length + 1 || !now.startsWith(was)) return
        const ch = now.slice(-1), at = now.length - 1, found = root.ground.letters, other = ch === ch.toLowerCase() ? ch.toUpperCase() : ch.toLowerCase()
        const all = (found[ch] || []).concat(other !== ch ? (found[other] || []).map(b => b.concat([true])) : [])
        const c = root.pull.ringAt, k = root.pull.keep, r = root.pull.ringR
        const near = []
        for (const b of all) {
            const x = b[0] / root.density - root.ground.origin.x, y = b[1] / root.density - root.ground.origin.y, w = b[2] / root.density, h = b[3] / root.density
            const d = Math.hypot(x - c.x, y - c.y), id = b[0] + "," + b[1]
            if (root.used[id] || x < 0 || y < 0 || d < r * 1.3 || (x > k.x && x < k.x + k.width && y > k.y && y < k.y + k.height)) continue
            near.push({ id: id, x: x, y: y, w: w, h: h, d: Math.abs(d - r * 2.2) + (h < 9 ? 200 : 0) + (b[5] ? 900 : 0),
                paper: Qt.rgba((b[4] >> 16) / 255, ((b[4] >> 8) & 255) / 255, (b[4] & 255) / 255, 1) })
        }
        near.sort((a, b) => a.d - b.d)
        // from different sides, not three out of one word
        const from = []
        const room = Math.max(0, root.maxFlights - root.activeFlights)
        for (const n of near) if (from.length < Math.min(3, room) && from.every(o => Math.hypot(o.x - n.x, o.y - n.y) > 90)) from.push(n)
        from.forEach((n, i) => { root.used[n.id] = true; root.activeFlights++; flight.createObject(root, { from: n, ch: ch, at: at, field: field, wait: i * 90, side: i % 2 ? -1 : 1 }) })
    }
    Connections { target: root.pull; function onAllowedChanged() { root.used = ({}); root.before = "" } }

    Component {
        id: flight
        Item {
            id: fly
            required property var from
            required property string ch
            required property int at
            required property Item field
            required property int wait
            required property int side
            property real t: 0                 // 0..1 on its way, ..2 soaking in
            readonly property real e: { const u = Math.min(1, fly.t), v = Math.max(0, (u - 0.18) / 0.82); return v * v * (3 - 2 * v) }
            // the box of the typed letter, recomputed only when the field or what it lies in moves (the query is
            // centred, so it shifts with every letter), resizes or changes text, not every frame of t
            readonly property rect goal: {
                for (let i = fly.field; i && i !== root.parent; i = i.parent) { i.x; i.y }
                fly.field.width; fly.field.text
                const b = glyph.tightBoundingRect, c = fly.field.positionToRectangle(fly.at)
                const p = fly.field.mapToItem(root, c.x, c.y)
                return Qt.rect(p.x + b.x, p.y + lines.ascent + b.y, b.width, b.height)
            }
            TextMetrics { id: glyph; font: fly.field.font; text: fly.ch }
            FontMetrics { id: lines; font: fly.field.font }
            readonly property real pad: 0.25
            // the place it left
            InkformLetter {
                shot: root.ground.sharp; origin: root.ground.origin; shotSize: Qt.size(root.pull.shotW, root.pull.shotH); from: fly.from; hole: true
                x: fly.from.x - fly.from.w * fly.pad; y: fly.from.y - fly.from.h * fly.pad; width: fly.from.w * (1 + 2 * fly.pad); height: fly.from.h * (1 + 2 * fly.pad)
                visible: root.pull.bends; opacity: Math.min(1, fly.t * 8) * (1 - Math.max(0, fly.t - 1.4) / 0.6)
            }
            InkformLetter {
                shot: root.ground.sharp; origin: root.ground.origin; shotSize: Qt.size(root.pull.shotW, root.pull.shotH); from: fly.from
                ink: root.pull.ink; tint: root.pull.tint; soaked: fly.e
                // it grows early, a little past its size, so that it can be read all the way
                readonly property real grown: 1 - Math.pow(1 - Math.min(1, fly.e * 2.2), 2)
                readonly property real over: 1 + 0.35 * Math.sin(Math.PI * fly.e)
                readonly property real w0: (fly.from.w + (fly.goal.width - fly.from.w) * grown) * over
                readonly property real h0: (fly.from.h + (fly.goal.height - fly.from.h) * grown) * over
                readonly property real lift: Math.sin(Math.PI * Math.min(1, fly.t))
                width: w0 * (1 + 2 * fly.pad); height: h0 * (1 + 2 * fly.pad)
                x: fly.from.x + fly.from.w / 2 + (fly.goal.x + fly.goal.width / 2 - fly.from.x - fly.from.w / 2) * fly.e - width / 2 + fly.side * lift * 46
                y: fly.from.y + fly.from.h / 2 + (fly.goal.y + fly.goal.height / 2 - fly.from.y - fly.from.h / 2) * fly.e - height / 2 - lift * 38
                rotation: fly.side * 22 * Math.sin(Math.PI * fly.e)
                opacity: Math.min(1, fly.t * 10) * (1 - Math.max(0, Math.min(1, (fly.t - 1.05) / 0.35)))
            }
            SequentialAnimation {
                running: true
                PauseAnimation { duration: Theme.animMs(fly.wait) }
                NumberAnimation { target: fly; property: "t"; from: 0; to: 1; duration: Theme.animMs(620) }
                NumberAnimation { target: fly; property: "t"; to: 2; duration: Theme.animMs(700) }
                onFinished: fly.destroy()
            }
            Component.onDestruction: root.activeFlights = Math.max(0, root.activeFlights - 1)
        }
    }
}
