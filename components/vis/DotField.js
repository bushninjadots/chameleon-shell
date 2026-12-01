.pragma library

// Replay the absolute path emitted by Geometry.js, including rounded and S-curve shoulders.
function trace(ctx, path, dx, dy) {
    ctx.beginPath()
    const commands = path.match(/[MLQCZ][^MLQCZ]*/g) || []
    for (const command of commands) {
        const op = command[0]
        if (op === "Z") { ctx.closePath(); continue }
        const points = command.slice(1).trim().split(/\s+/).map(Number)
        if (op === "M") ctx.moveTo(points[0] + dx, points[1] + dy)
        if (op === "L") ctx.lineTo(points[0] + dx, points[1] + dy)
        if (op === "Q") ctx.quadraticCurveTo(points[0] + dx, points[1] + dy, points[2] + dx, points[3] + dy)
        if (op === "C") ctx.bezierCurveTo(points[0] + dx, points[1] + dy, points[2] + dx, points[3] + dy, points[4] + dx, points[5] + dy)
    }
}

function edgeSamples(ctx, width, height, fromTop, inverse, pitch, inset) {
    const samples = []
    const direction = fromTop ? 1 : -1
    const start = fromTop ? 0 : Math.floor(height) - 1
    for (let x = pitch / 2; x < width; x += pitch) {
        let y = start
        while (y >= 0 && y < height && ctx.isPointInPath(x, y) === inverse) y += direction
        const first = y
        while (y >= 0 && y < height && ctx.isPointInPath(x, y) !== inverse) y += direction
        const span = (y - first) * direction - 2 * inset
        if (span > 0) samples.push({ x: x, y: first + inset * direction, depth: span })
    }
    return samples
}

function approach(value, target, dt, delay) {
    return target + (value - target) * Math.exp(-dt / delay)
}

function bell(distance, radius) {
    const t = distance / radius
    return Math.exp(-t * t)
}
