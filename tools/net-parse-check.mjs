import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { runInNewContext } from "node:vm";

const source = readFileSync(new URL("../services/net/NetParse.js", import.meta.url), "utf8");
const P = runInNewContext(source.replace(/^\.pragma library\s*/m, "") + "\nthis");
const actionsSource = readFileSync(new URL("../services/net/NetActions.js", import.meta.url), "utf8");
const A = runInNewContext(actionsSource.replace(/^\.pragma library\s*/m, "") + "\nthis");
let checks = 0;
function eq(actual, expected) {
    assert.deepEqual(JSON.parse(JSON.stringify(actual)), expected);
    checks++;
}

// /proc/net/dev: physical links count once; loopback, VPN and container bridges do not double-count.
const dev = [
    "Inter-|   Receive                                                |  Transmit",
    " face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed",
    "    lo: 999 0 0 0 0 0 0 0 999 0 0 0 0 0 0 0",
    "  eth0: 1000 0 0 0 0 0 0 0 2000 0 0 0 0 0 0 0",
    " wlan0: 300 0 0 0 0 0 0 0 400 0 0 0 0 0 0 0",
    "  tun0: 5000 0 0 0 0 0 0 0 6000 0 0 0 0 0 0 0",
    "tailscale0: 7000 0 0 0 0 0 0 0 8000 0 0 0 0 0 0 0",
    "docker0: 9000 0 0 0 0 0 0 0 10000 0 0 0 0 0 0 0",
    "  veth1: 11000 0 0 0 0 0 0 0 12000 0 0 0 0 0 0 0",
    "    br0: 13000 0 0 0 0 0 0 0 14000 0 0 0 0 0 0 0",
    "  bond0: 15000 0 0 0 0 0 0 0 16000 0 0 0 0 0 0 0"
].join("\n");
eq(P.netDev(dev), { rx: 1300, tx: 2400 });
eq(P.netDev(""), { rx: 0, tx: 0 });

// first rate sample establishes a baseline; the next one divides by elapsed time
const first = P.rates(null, dev, 1000);
eq(first, { rx: 0, tx: 0, last: { rx: 1300, tx: 2400, ts: 1000 } });
const second = P.rates(first.last, dev, 2000);
eq(second, { rx: 0, tx: 0, last: { rx: 1300, tx: 2400, ts: 2000 } });
const grown = dev.replace("  eth0: 1000 0 0 0 0 0 0 0 2000", "  eth0: 3000 0 0 0 0 0 0 0 4400");
const third = P.rates(second.last, grown, 3000);
eq(third, { rx: 2000, tx: 2400, last: { rx: 3300, tx: 4800, ts: 3000 } });
eq(P.rates({ rx: 99999, tx: 99999, ts: 1000 }, dev, 2000).rx, 0);   // counter reset → no negative spike

// command builders: a password never appears in argv
const pw = A.connect("Home", "hunter2", undefined, "/tools");
eq(pw, { command: ["/tools/wifi-connect.sh", "Home"], stdin: true });
eq(pw.command.includes("hunter2"), false);
eq(A.connect("Home", "", "1111-aaaa", "/tools"), { command: ["nmcli", "connection", "up", "uuid", "1111-aaaa"], stdin: false });
eq(A.connect("Open", "", undefined, "/tools"), { command: ["nmcli", "device", "wifi", "connect", "Open"], stdin: false });
eq(A.disconnect("wlp2s0", "1111-aaaa", "Home"), ["nmcli", "device", "disconnect", "wlp2s0"]);
eq(A.disconnect("", "1111-aaaa", "Home"), ["nmcli", "connection", "down", "uuid", "1111-aaaa"]);
eq(A.disconnect("", "", "Home"), ["nmcli", "connection", "down", "id", "Home"]);
eq(A.vpn("Work", false, "3333-cccc"), ["nmcli", "connection", "up", "uuid", "3333-cccc"]);
eq(A.vpn("Work", true, ""), ["nmcli", "connection", "down", "id", "Work"]);
eq(A.wifiRadio(false), ["nmcli", "radio", "wifi", "off"]);
eq(A.btRadio(true), ["bluetoothctl", "power", "on"]);
eq(A.bt("AA:BB", true), ["bluetoothctl", "connect", "AA:BB"]);

// nmcli general status
eq(P.nmStatus("connected:full:enabled"), { parsed: true, connected: true, state: "ok", wifiOn: true });
eq(P.nmStatus("connected (local only):limited:enabled"), { parsed: true, connected: true, state: "limited", wifiOn: true });
eq(P.nmStatus("disconnected:none:disabled"), { parsed: true, connected: false, state: "offline", wifiOn: false });
eq(P.nmStatus("garbage"), { parsed: false, connected: false, state: "offline" });

// nmcli device wifi list: escaped colons, de-duplication, active first
const wifi = "*:Home\\:Net:80:WPA2\n :Home\\:Net:40:WPA2\n :Open:50:\n :Open:70:\n :Cafe:30:WPA1";
eq(P.wifiList(wifi, { "Home:Net": "uuid-home" }), [
    { ssid: "Home:Net", signal: 80, security: "WPA2", secured: true, active: true, saved: true },
    { ssid: "Open", signal: 70, security: "", secured: false, active: false, saved: false },
    { ssid: "Cafe", signal: 30, security: "WPA1", secured: true, active: false, saved: false }
]);

// nmcli connection show TYPE:ACTIVE:UUID:DEVICE:NAME (names keep escaped colons/backslashes and spaces)
const conns = [
    "802-11-wireless:yes:1111-aaaa:wlp2s0:Home\\:Net",
    "802-11-wireless:no:2222-bbbb::Other",
    "802-11-wireless:no:6666-ffff::A\\\\B",
    "802-11-wireless:no:7777-eeee::  Padded  ",
    "vpn:no:3333-cccc::Work VPN",
    "wireguard:yes:4444-dddd::wg0",
    "tun:yes:5555-eeee::tailscale0"
].join("\n");
eq(P.savedConns(conns), {
    saved: { "Home:Net": "1111-aaaa", Other: "2222-bbbb", "A\\B": "6666-ffff", "  Padded  ": "7777-eeee" },
    vpns: [
        { name: "wg0", uuid: "4444-dddd", type: "WG", active: true },
        { name: "Work VPN", uuid: "3333-cccc", type: "VPN", active: false }
    ],
    activeWifi: "1111-aaaa",
    activeWifiDevice: "wlp2s0"
});
eq(P.savedConns(""), { saved: {}, vpns: [], activeWifi: "", activeWifiDevice: "" });

// net-probe.sh ssid / bt sections
eq(P.ssid("Foo\n---\n802-11-wireless:Foo\nethernet:Wired"), "Foo");
eq(P.ssid("\n---\n802-11-wireless:Foo\nethernet:Wired"), "Foo");
eq(P.ssid("\n---\ntun:tailscale0\nethernet:Wired"), "Wired");
eq(P.wired("Foo\n---\n802-11-wireless:Foo\n802-3-ethernet:Wired"), false);
eq(P.wired("\n---\n802-11-wireless:Foo\n802-3-ethernet:Wired"), false);
eq(P.wired("\n---\nloopback:lo\n802-3-ethernet:Wired connection 1"), true);
eq(P.wired("\n---\nloopback:lo"), false);
eq(P.wired(""), false);
eq(P.bluetooth("Powered: yes\n---\nDevice AA:BB:CC:DD:EE:FF Headset\n---\nDevice AA:BB:CC:DD:EE:FF Headset\nDevice 11:22:33:44:55:66 Mouse"), {
    btOn: true,
    btConnected: true,
    devices: [
        { mac: "AA:BB:CC:DD:EE:FF", name: "Headset", connected: true },
        { mac: "11:22:33:44:55:66", name: "Mouse", connected: false }
    ],
    nearby: []
});
eq(P.bluetooth("Powered: yes\n---\n---\nDevice AA:BB:CC:DD:EE:FF Headset\n---\nDevice AA:BB:CC:DD:EE:FF Headset\nDevice 77:88:99:AA:BB:CC TV"), {
    btOn: true,
    btConnected: false,
    devices: [{ mac: "AA:BB:CC:DD:EE:FF", name: "Headset", connected: false }],
    nearby: [{ mac: "77:88:99:AA:BB:CC", name: "TV" }]
});

console.log(`NetParse: ${checks} assertions passed`);
