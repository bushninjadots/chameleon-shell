.pragma library
// NetParse — pure parsers for NetworkService (nmcli / bluetoothctl / /proc/net/dev output). No QML state.

// /proc/net/dev → summed byte counters for real links only.
// Virtual/tunnel/bridge interfaces carry traffic already counted on the physical link (a VPN doubles it),
// so they are excluded by name: lo, tun/tap, tailscale, docker/veth, virbr/vnet, br0/br-*, bond/team, wg,
// zt, podman, cni, flannel, kube, ifb, dummy. (A renamed tunnel cannot be detected without per-interface sysfs reads.)
const VIRTUAL_IFACE = /^(?:lo|tun|tap|tailscale|docker|veth|virbr|br[0-9]|br-|bond[0-9]|team[0-9]|wg|zt|podman|cni|flannel|kube|ifb|dummy|vnet)/
function netDev(text) {
    const lines = String(text || "").split("\n")
    let rx = 0, tx = 0
    for (let i = 2; i < lines.length; i++) {
        const line = lines[i]
        const colon = line.indexOf(":")
        if (colon < 0) continue
        const iface = line.slice(0, colon).trim()
        if (!iface || VIRTUAL_IFACE.test(iface)) continue
        const cols = line.slice(colon + 1).trim().split(/\s+/)
        if (cols.length < 9) continue
        rx += Number(cols[0]) || 0
        tx += Number(cols[8]) || 0
    }
    return { rx: rx, tx: tx }
}

// One rate sample from /proc/net/dev: { rx, tx, last }. The first sample (or a counter reset) reports 0.
function rates(prev, text, now) {
    const c = netDev(text)
    const last = { rx: c.rx, tx: c.tx, ts: now }
    if (!prev) return { rx: 0, tx: 0, last: last }
    const dt = (now - prev.ts) / 1000.0
    const ok = dt > 0 && c.rx >= prev.rx && c.tx >= prev.tx
    return { rx: ok ? (c.rx - prev.rx) / dt : 0, tx: ok ? (c.tx - prev.tx) / dt : 0, last: last }
}

// nmcli -t field splitter: `\:` and `\\` are literal, every other colon separates fields.
function splitEscaped(line) {
    const cols = []
    let cur = ""
    for (let i = 0; i < line.length; i++) {
        const ch = line[i]
        if (ch === "\\" && i + 1 < line.length && (line[i + 1] === ":" || line[i + 1] === "\\")) {
            cur += line[i + 1]
            i++
        } else if (ch === ":") {
            cols.push(cur)
            cur = ""
        } else {
            cur += ch
        }
    }
    cols.push(cur)
    return cols
}

// nmcli -t -f STATE,CONNECTIVITY,WIFI general status → { parsed, connected, state, wifiOn | undefined }
function nmStatus(text) {
    const parts = (String(text || "").trim().split("\n")[0] || "").split(":")
    if (parts.length < 2) return { parsed: false, connected: false, state: "offline", wifiOn: undefined }
    const st = (parts[0] || "").trim().toLowerCase()
    const conn = (parts[1] || "").trim().toLowerCase()
    const wifiOn = (parts[2] || "").trim().toLowerCase() === "enabled"
    if (st.indexOf("connected") === 0) {
        const limited = conn === "limited" || conn === "portal" || st.indexOf("local") >= 0 || st.indexOf("site") >= 0
        return { parsed: true, connected: true, state: limited ? "limited" : "ok", wifiOn: wifiOn }
    }
    return { parsed: true, connected: false, state: "offline", wifiOn: wifiOn }
}

// tools/net-probe.sh ssid → active Wi-Fi SSID, else first non-virtual active connection name
function ssid(text) {
    const sections = String(text || "").split(/^---$/m)
    const wifiSsid = (sections[0] || "").trim()
    if (wifiSsid.length > 0) return splitEscaped(wifiSsid)[0]
    const activeLines = (sections[1] || "").trim().split("\n")
    let fallback = ""
    for (let i = 0; i < activeLines.length; i++) {
        const l = activeLines[i]
        const cols = splitEscaped(l)
        if (cols.length < 2) continue
        const type = cols[0].trim()
        const name = cols[1].trim()
        if (type === "loopback" || type === "bridge" || type === "tun") continue
        if (type === "802-11-wireless") return name
        if (!fallback && name) fallback = name
    }
    return fallback
}

// same text → true when a cable carries the connection and no Wi-Fi does
function wired(text) {
    const sections = String(text || "").split(/^---$/m)
    if ((sections[0] || "").trim().length > 0) return false
    const types = (sections[1] || "").trim().split("\n").map(l => splitEscaped(l)[0].trim())
    return types.indexOf("802-11-wireless") < 0 && types.some(t => t === "802-3-ethernet" || t === "ethernet")
}

// nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY → sorted, de-duplicated list
function wifiList(raw, savedMap) {
    const lines = String(raw || "").split("\n")
    const bySsid = Object.create(null)   // null prototype: an SSID named "constructor"/"__proto__" stays data
    for (let i = 0; i < lines.length; i++) {
        const line = lines[i]
        if (!line || line.length < 3) continue
        const cols = splitEscaped(line)
        if (cols.length < 4) continue
        const active = cols[0].trim() === "*"
        const name = cols[1].replace(/\r$/, "")           // SSID may contain significant spaces; keep verbatim
        if (!name) continue
        const sig = Math.max(0, Math.min(100, parseInt(cols[2]) || 0))
        const sec = cols[3].trim()
        const prev = bySsid[name]
        if (!prev || active || (!prev.active && sig > prev.signal)) {
            bySsid[name] = {
                ssid: name,
                signal: prev ? Math.max(sig, prev.signal) : sig,
                security: sec === "--" ? "" : sec,
                secured: sec.length > 0 && sec !== "--",
                active: active || (prev ? prev.active : false),
                saved: !!(savedMap && Object.prototype.hasOwnProperty.call(savedMap, name) && savedMap[name])
            }
        }
    }
    const arr = Object.keys(bySsid).map(k => bySsid[k])
    arr.sort((a, b) => (a.active !== b.active ? (a.active ? -1 : 1) : b.signal - a.signal))
    return arr
}

// nmcli -t -f TYPE,ACTIVE,UUID,DEVICE,NAME connection show
// → { saved: { profile: uuid }, vpns: [{ name, uuid, type, active }], activeWifi: uuid, activeWifiDevice: device }
// UUIDs are used for up/down so a profile whose name differs from its SSID still activates correctly;
// the device is used to disconnect the link actually carrying the active connection.
function savedConns(text) {
    const lines = String(text || "").split("\n")
    const saved = Object.create(null)
    const vpns = []
    let activeWifi = "", activeWifiDevice = ""
    for (let i = 0; i < lines.length; i++) {
        const l = lines[i]
        if (!l) continue
        const cols = splitEscaped(l)
        if (cols.length < 5) continue
        const type = cols[0].trim()
        const active = cols[1].trim() === "yes"
        const uuid = cols[2].trim()
        const device = cols[3].trim()
        const name = cols[4].replace(/\r$/, "")
        if (!name) continue
        if (type === "802-11-wireless") {
            if (uuid) saved[name] = uuid
            if (active && uuid) { activeWifi = uuid; activeWifiDevice = device }
        } else if (type === "vpn" || type === "wireguard") {
            vpns.push({ name: name, uuid: uuid, type: type === "wireguard" ? "WG" : "VPN", active: active })
        }
    }
    vpns.sort((a, b) => (a.active !== b.active ? (a.active ? -1 : 1) : a.name.localeCompare(b.name)))
    return { saved: saved, vpns: vpns, activeWifi: activeWifi, activeWifiDevice: activeWifiDevice }
}

// tools/net-probe.sh bt → { btOn, btConnected, devices: [{ mac, name, connected }] }
function bluetooth(text) {
    const sections = String(text || "").split(/^---$/m)
    const btOn = (sections[0] || "").trim().indexOf("yes") >= 0
    const re = /^Device\s+([0-9A-Fa-f:]{17})\s+(.*)$/
    const connMap = {}
    let anyConnected = false
    const connLines = (sections[1] || "").trim().split("\n")
    for (let i = 0; i < connLines.length; i++) {
        const m = connLines[i].match(re)
        if (m) { connMap[m[1]] = m[2].trim() || m[1]; anyConnected = true }
    }
    const devs = []
    const seen = {}
    const pairedLines = (sections[2] || "").trim().split("\n")
    for (let i = 0; i < pairedLines.length; i++) {
        const m = pairedLines[i].match(re)
        if (m) { seen[m[1]] = true; devs.push({ mac: m[1], name: m[2].trim() || m[1], connected: !!connMap[m[1]] }) }
    }
    for (const mac in connMap) if (!seen[mac]) devs.push({ mac: mac, name: connMap[mac], connected: true })
    const nearby = []
    const allLines = (sections[3] || "").trim().split("\n")
    for (let i = 0; i < allLines.length; i++) {
        const m = allLines[i].match(re)
        if (!m || seen[m[1]] || connMap[m[1]]) continue
        nearby.push({ mac: m[1], name: m[2].trim() || m[1] })
    }
    devs.sort((a, b) => (a.connected !== b.connected ? (a.connected ? -1 : 1) : a.name.localeCompare(b.name)))
    nearby.sort((a, b) => a.name.localeCompare(b.name))
    return { btOn: btOn, btConnected: btOn && anyConnected, devices: devs, nearby: nearby }
}
