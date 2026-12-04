.pragma library

// HubRoute — where the old drawer IPC calls (connections / mixer / bento VIEW, shell.qml) go. A themed bar
// (layout.barStyle other than "classic") replaces the classic top bar, and Bento lives only on that bar, so those
// calls open the Control Hub with the matching panel instead (Ui.openHub). Pure; checked by tools/pen-hub-check.mjs.

// true when Bento cannot open: a themed bar is active, or the focused top bar is missing / not active
function useHub(layout, bar) {
    return ((layout && layout.barStyle) || "classic") !== "classic" || !bar || bar.activeBar === false
}

// Bento view -> Control Hub panel ("" = the plain Hub); views without a hub panel open the plain Hub
function hubView(view) {
    var map = { wifi: "wifi", bt: "bt", audio: "audio" }
    return Object.prototype.hasOwnProperty.call(map, String(view)) ? map[String(view)] : ""
}
