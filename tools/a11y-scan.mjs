// a11y-scan — reads QML into a tree of objects and finds every click / tap area in it (used by a11y-check.mjs).
//
// Not a full QML parser: it follows braces, strings and comments, which is enough to know which object a line belongs to.
import { readFileSync, readdirSync } from "node:fs"
import { join } from "node:path"

export function qmlFiles(...dirs) {
    const out = []
    const walk = d => { for (const e of readdirSync(d, { withFileTypes: true })) { const p = join(d, e.name); if (e.isDirectory()) walk(p); else if (p.endsWith(".qml")) out.push(p) } }
    dirs.forEach(walk)
    return out.sort()
}

// { type, own, kids, parent, line }: `own` is the object's own text, without the objects inside it
export function parse(src) {
    const root = { type: "", own: "", kids: [], line: 1 }
    let cur = root, i = 0, line = 1
    const skipTo = j => { for (; i < j; i++) if (src[i] === "\n") line++ }
    while (i < src.length) {
        const c = src[i]
        if (c === "/" && src[i + 1] === "/") { const j = src.indexOf("\n", i); skipTo(j < 0 ? src.length : j); continue }
        if (c === "/" && src[i + 1] === "*") { const j = src.indexOf("*/", i); skipTo(j < 0 ? src.length : j + 2); continue }
        if (c === '"' || c === "'" || c === "`") {
            let j = i + 1
            while (j < src.length && src[j] !== c) j += src[j] === "\\" ? 2 : 1
            cur.own += src.slice(i, j + 1).replace(/[{}]/g, " ")
            skipTo(j + 1); continue
        }
        if (c === "{") {
            const m = /(?:^|[\s:;{[,(])([A-Z][\w.]*)(?:\s+on\s+[\w.]+)?\s*$/.exec(cur.own)
            const kid = { type: m ? m[1] : "{", own: "", kids: [], parent: cur, line }
            cur.kids.push(kid); cur = kid
        } else if (c === "}") {
            const done = cur
            cur = cur.parent ?? root
            cur.own = done.type === "{" ? cur.own + "{ " + done.own + " }" : cur.own.replace(/[A-Z][\w.]*(\s+on\s+[\w.]+)?\s*$/, "") + ";"
        } else cur.own += c
        if (c === "\n") line++
        i++
    }
    return root
}

// the QML object around `o` (blocks of script do not count)
export function objectAround(o) { let p = o.parent; while (p && p.type === "{") p = p.parent; return p && p.type ? p : null }

const flag = (o, key) => new RegExp("\\bAccessible\\." + key + "\\b|\\bAccessible\\s*\\{[^}]*\\b" + key + "\\s*:").test(o.own)
export const isLabelled = o => flag(o, "role") && flag(o, "name")
export const isIgnored = o => flag(o, "ignored")

const num = (o, key) => { const m = new RegExp("(?:^|[\\s;{])" + key.replace(".", "\\.") + "\\s*:\\s*(-?\\d+(?:\\.\\d+)?)\\s*(?:[;}\\n]|$)").exec(o.own); return m ? Number(m[1]) : null }
function side(o, axis) {   // the size in pixels when it is written as a plain number, else null
    const own = num(o, axis) ?? num(o, axis === "width" ? "Layout.preferredWidth" : "Layout.preferredHeight") ?? num(o, axis === "width" ? "implicitWidth" : "implicitHeight")
    if (own !== null || !/anchors\.fill\s*:\s*parent\b|anchors\s*\{[^}]*fill\s*:\s*parent\b/.test(o.own)) return own
    const p = objectAround(o), outer = p && side(p, axis)
    if (outer === null || !p) return null
    const group = { own: /anchors\s*(\{[^}]*\})/.exec(o.own)?.[1] ?? "" }
    const margin = key => num(o, "anchors." + key) ?? num(group, key)
    const all = margin("margins") ?? 0, [a, b] = axis === "width" ? ["leftMargin", "rightMargin"] : ["topMargin", "bottomMargin"]
    return outer - (margin(a) ?? all) - (margin(b) ?? all)
}

// Every MouseArea / TapHandler that reacts to a click or tap.
//   named      it, or the item it sits in, has a role and a name
//   ignored    it, or that item, is marked Accessible.ignored: the control it repeats has the name
//   secondary  middle or right button only: a shortcut, never the only way
export function tapAreas(root) {
    const out = []
    const visit = o => {
        if (/^(MouseArea|TapHandler)$/.test(o.type) && /\bon(Clicked|Tapped)\s*:/.test(o.own)) {
            const p = objectAround(o), buttons = /acceptedButtons\s*:\s*([^;\n]+)/.exec(o.own)?.[1] ?? "Qt.LeftButton"
            const area = o.type === "TapHandler" ? p : o, grow = o.type === "TapHandler" ? 2 * (num(o, "margin") ?? 0) : 0
            const size = axis => { const n = area ? side(area, axis) : null; return n === null ? null : n + grow }
            out.push({
                type: o.type, line: o.line,
                named: isLabelled(o) || Boolean(p && isLabelled(p)),
                ignored: isIgnored(o) || Boolean(p && isIgnored(p)),
                secondary: !/LeftButton|AllButtons/.test(buttons),
                width: size("width"), height: size("height"),
                // a reusable control (role set, name left to whoever uses it)
                nameless: [o, p].some(x => x && x.parent && !x.parent.type && flag(x, "role") && !flag(x, "name"))
            })
        }
        o.kids.forEach(visit)
    }
    visit(root)
    return out
}

export const scanFile = path => tapAreas(parse(readFileSync(path, "utf8"))).map(t => ({ file: path, ...t }))

// every place in `path` that uses the component `type`
export function objects(path, type) {
    const out = []
    const visit = o => { if (o.type === type || o.type.endsWith("." + type)) out.push(o); o.kids.forEach(visit) }
    visit(parse(readFileSync(path, "utf8")))
    return out
}
