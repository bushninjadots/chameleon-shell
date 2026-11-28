.pragma library
// NetParse — pure parsers for NetworkService (nmcli / bluetoothctl / /proc/net/dev output). No QML state.

// /proc/net/dev → summed non-loopback byte counters
function netDev(text) {
    const lines = String(text || "").split("\n")
    let rx = 0, tx = 0
    for (let i = 2; i < lines.length; i++) {
        const line = lines[i]
        const colon = line.indexOf(":")
        if (colon < 0) continue
        const iface = line.slice(0, colon).trim()
        if (!iface || iface === "lo") continue
        const cols = line.slice(colon + 1).trim().split(/\s+/)
        if (cols.length < 9) continue
        rx += Number(cols[0]) || 0
        tx += Number(cols[8]) || 0
    }
    return { rx: rx, tx: tx }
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
    const sections = String(text || "").split("\n---\n")
    const wifiSsid = (sections[0] || "").trim()
    if (wifiSsid.length > 0) return wifiSsid
    const activeLines = (sections[1] || "").trim().split("\n")
    let fallback = ""
    for (let i = 0; i < activeLines.length; i++) {
        const l = activeLines[i]
        const idx = l.indexOf(":")
        if (idx < 0) continue
        const type = l.slice(0, idx).trim()
        const name = l.slice(idx + 1).trim()
        if (type === "loopback" || type === "bridge" || type === "tun") continue
        if (type === "802-11-wireless") return name
        if (!fallback && name) fallback = name
    }
    return fallback
}

// nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY (handles escaped colons \:) → sorted, de-duplicated list
function wifiList(raw, savedMap) {
    const lines = String(raw || "").split("\n")
    const bySsid = {}
    for (let i = 0; i < lines.length; i++) {
        const line = lines[i]
        if (!line || line.length < 3) continue
        const cols = []
        let cur = ""
        for (let j = 0; j < line.length; j++) {
            if (line[j] === "\\" && j + 1 < line.length && line[j + 1] === ":") { cur += ":"; j++ }
            else if (line[j] === ":") { cols.push(cur); cur = "" }
            else cur += line[j]
        }
        cols.push(cur)
        if (cols.length < 4) continue
        const active = cols[0].trim() === "*"
        const name = cols[1].trim()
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
                saved: !!(savedMap && savedMap[name])
            }
        }
    }
    const arr = Object.keys(bySsid).map(k => bySsid[k])
    arr.sort((a, b) => (a.active !== b.active ? (a.active ? -1 : 1) : b.signal - a.signal))
    return arr
}

// nmcli -t -f TYPE,ACTIVE,NAME connection show → { saved: {ssid: true}, vpns: [{ name, type, active }] }
function savedConns(text) {
    const lines = String(text || "").trim().split("\n")
    const saved = {}
    const vpns = []
    for (let i = 0; i < lines.length; i++) {
        const l = lines[i]
        const i1 = l.indexOf(":")
        if (i1 < 0) continue
        const i2 = l.indexOf(":", i1 + 1)
        if (i2 < 0) continue
        const type = l.slice(0, i1).trim()
        const active = l.slice(i1 + 1, i2).trim() === "yes"
        const name = l.slice(i2 + 1).replace(/\\:/g, ":").trim()
        if (!name) continue
        if (type === "802-11-wireless") saved[name] = true
        else if (type === "vpn" || type === "wireguard") vpns.push({ name: name, type: type === "wireguard" ? "WG" : "VPN", active: active })
    }
    vpns.sort((a, b) => (a.active !== b.active ? (a.active ? -1 : 1) : a.name.localeCompare(b.name)))
    return { saved: saved, vpns: vpns }
}

// tools/net-probe.sh bt → { btOn, btConnected, devices: [{ mac, name, connected }] }
function bluetooth(text) {
    const sections = String(text || "").split("\n---\n")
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
    devs.sort((a, b) => (a.connected !== b.connected ? (a.connected ? -1 : 1) : a.name.localeCompare(b.name)))
    return { btOn: btOn, btConnected: btOn && anyConnected, devices: devs }
}
