.pragma library
// NetActions — nmcli / bluetoothctl argv builders. One place for the secret-safe connect path and UUID handling,
// kept out of NetworkService so the singleton stays inside its size ceiling.

function wifiRadio(on) { return ["nmcli", "radio", "wifi", on ? "on" : "off"] }
function btRadio(on) { return ["bluetoothctl", "power", on ? "on" : "off"] }
function bt(mac, connect) { return ["bluetoothctl", connect ? "connect" : "disconnect", mac] }
function btScan(toolDir, seconds) { return [toolDir + "/bt-action.sh", "scan", String(seconds || 8)] }
function btPair(toolDir, mac) { return [toolDir + "/bt-action.sh", "pair", mac] }
function btForget(toolDir, mac) { return [toolDir + "/bt-action.sh", "remove", mac] }

// Password path: tools/wifi-connect.sh reads the secret from stdin; argv keeps only the SSID.
function connect(ssid, password, savedUuid, toolDir) {
    if (password) return { command: [toolDir + "/wifi-connect.sh", ssid], stdin: true }
    return {
        command: savedUuid ? ["nmcli", "connection", "up", "uuid", savedUuid]
                           : ["nmcli", "device", "wifi", "connect", ssid],
        stdin: false
    }
}

function disconnect(device, uuid, ssid) {
    if (device) return ["nmcli", "device", "disconnect", device]
    return uuid ? ["nmcli", "connection", "down", "uuid", uuid]
                : ["nmcli", "connection", "down", "id", ssid]
}

function vpn(name, active, uuid) {
    return uuid ? ["nmcli", "connection", active ? "down" : "up", "uuid", uuid]
                : ["nmcli", "connection", active ? "down" : "up", "id", name]
}
