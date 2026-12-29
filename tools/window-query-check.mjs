// The window list (services/hypr/WindowQuery.qml) comes over Hyprland's socket: no program is started for it. Runs the real
// file in an offscreen Quickshell against stand-in sockets: an answer in pieces, a burst of events, an answer that never
// gets whole, a feed nobody wants any more, and no socket at all (then tools/hypr-query.sh takes over).
import assert from "node:assert/strict"
import { spawn } from "node:child_process"
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { createServer } from "node:net"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { hasProgram, skip } from "./check-env.mjs"

const root = fileURLToPath(new URL("../", import.meta.url))
const hypr = readFileSync(join(root, "services/Hypr.qml"), "utf8")
for (const fn of ["moveWindowToWorkspace", "focusWindow", "closeWindow"]) {
    const body = hypr.slice(hypr.indexOf("function " + fn + "("), hypr.indexOf("\n    }", hypr.indexOf("function " + fn + "(")))
    assert.ok(body.includes("Hyprland.dispatch(") && !body.includes("execDetached"), fn + " starts a program")
}
console.log("PASS focusing, moving and closing a window start no program")
if (!hasProgram("qs")) skip("no Quickshell (qs)")

const dir = mkdtempSync(join(tmpdir(), "chameleon-windows-"))
const sleep = ms => new Promise(done => setTimeout(done, ms))
const servers = []
try {
    mkdirSync(join(dir, "run"), { mode: 0o700 })
    copyFileSync(join(root, "services/hypr/WindowQuery.qml"), join(dir, "WindowQuery.qml"))
    // stands in for tools/hypr-query.sh: leaves a line each time it is started
    writeFileSync(join(dir, "script"), `#!/bin/sh\necho "$1" >> "${dir}/started"\nprintf '%s\\n' '{"id":7}' --- '{"address":"0xc"}' --- '[{"address":"0xc","title":"By script"}]'\n`, { mode: 0o700 })

    const win = title => ({ address: "0xa", title })
    const answer = title => [{ id: 3, name: "3" }, win(title), [win(title), { address: "0xb", title: "]\n\n\n[" }]].map(o => JSON.stringify(o)).join("\n\n\n")
    const asked = {}
    const serve = (name, reply) => {
        asked[name] = []
        const server = createServer(sock => { sock.on("error", () => {}); sock.once("data", d => { asked[name].push(String(d)); reply(sock, asked[name].length) }) })
        servers.push(server)
        return new Promise(done => server.listen(join(dir, name), done))
    }
    await serve("pieces", async sock => {
        const all = Buffer.from(answer("Grüße 日本")), cut = all.indexOf(Buffer.from("日")) + 1      // in the middle of a letter
        for (const part of [all.subarray(0, cut), all.subarray(cut, -9), all.subarray(-9)]) { sock.write(part); await sleep(40) }
        sock.end()
    })
    await serve("burst", async (sock, n) => { await sleep(60); sock.end(answer("Answer " + n)) })
    await serve("broken", (sock, n) => { if (n === 1) sock.end(answer("x").slice(0, -4)); else sock.end(answer("Whole again")) })
    await serve("unwanted", async sock => { await sleep(150); sock.end(answer("Too late")) })

    writeFileSync(join(dir, "shell.qml"), `import QtQuick
import Quickshell
ShellRoot {
    id: root
    settings.watchFiles: false
    component Feed: WindowQuery { property int told: 0; property bool failed: false; wanted: root.on; command: ["${dir}/script", path.split("/").pop()]; onSnapshotReady: told++ }
    Feed { id: pieces; path: "${dir}/pieces" }
    Feed { id: burst; path: "${dir}/burst" }
    Feed { id: broken; path: "${dir}/broken" }
    Feed { id: unwanted; path: "${dir}/unwanted" }
    Feed { id: missing; path: "${dir}/missing" }
    Feed { id: nowhere; path: "" }
    property bool on: false
    Component.onCompleted: { on = true; for (let i = 0; i < 20; i++) burst.request() }
    Timer { running: true; interval: 60; onTriggered: unwanted.wanted = false }
    Timer { running: true; interval: 500; onTriggered: { broken.failed = !broken.fresh && broken.told === 0; broken.request(); missing.request() } }
    Timer { running: true; interval: 1100; onTriggered: {
        const out = {}
        for (const [k, f] of Object.entries({ pieces, burst, broken, unwanted, missing, nowhere }))
            out[k] = { told: f.told, fresh: f.fresh, busy: f.running, failed: f.failed, workspace: f.workspace.id, title: f.window?.title ?? null, address: f.window?.address ?? null, clients: f.clients.map(c => c.title) }
        console.log("RESULT " + JSON.stringify(out)); Qt.quit()
    } }
}
`)
    const env = { ...process.env, HOME: dir, XDG_RUNTIME_DIR: join(dir, "run"), QT_QPA_PLATFORM: "offscreen" }
    for (const key of ["WAYLAND_DISPLAY", "DISPLAY", "HYPRLAND_INSTANCE_SIGNATURE", "DBUS_SESSION_BUS_ADDRESS"]) delete env[key]
    const log = await new Promise(done => {
        const qs = spawn("qs", ["-p", dir, "--no-color"], { env })
        let text = ""
        qs.stdout.on("data", d => text += d); qs.stderr.on("data", d => text += d)
        const stop = setTimeout(() => qs.kill("SIGKILL"), 20000)
        qs.on("close", () => { clearTimeout(stop); done(text) })
    })
    const line = log.split("\n").find(l => l.includes("RESULT "))
    assert.ok(line, "no result:\n" + log)
    const got = JSON.parse(line.slice(line.indexOf("RESULT ") + 7))
    assert.ok(!/TypeError|ReferenceError/.test(log), log)

    assert.equal(asked.pieces[0], "[[BATCH]]j/activeworkspace;j/activewindow;j/clients")
    assert.deepEqual([got.pieces.told, got.pieces.fresh, got.pieces.workspace, got.pieces.title, got.pieces.clients], [1, true, 3, "Grüße 日本", ["Grüße 日本", "]\n\n\n["]])
    console.log("PASS an answer in pieces is read once, whole, letters unbroken")
    assert.equal(asked.burst.length, 2, "one question under way and one after it")
    assert.deepEqual([got.burst.told, got.burst.title, got.burst.busy], [2, "Answer 2", false])
    console.log("PASS a burst of events asks twice and ends on the newest answer")
    assert.deepEqual([got.broken.failed, got.broken.fresh, got.broken.title], [true, true, "Whole again"])
    console.log("PASS half an answer is not shown, and the next question works")
    assert.deepEqual([got.unwanted.told, got.unwanted.fresh, got.unwanted.busy], [0, false, false])
    console.log("PASS an answer nobody waits for any more is dropped")
    const started = existsSync(join(dir, "started")) ? readFileSync(join(dir, "started"), "utf8").trim().split("\n") : []
    assert.deepEqual(started.filter(s => !["missing", ""].includes(s)), [], "a program was started although the socket answers")
    assert.equal(started.filter(s => s === "missing").length, 2)
    for (const k of ["missing", "nowhere"]) assert.deepEqual([got[k].fresh, got[k].address, got[k].workspace], [true, "0xc", 7])
    console.log("PASS without a socket the script answers, and only then")
} finally {
    for (const s of servers) s.close()
    rmSync(dir, { recursive: true, force: true })
}
process.exit(0)
