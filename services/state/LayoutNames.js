.pragma library

// LayoutNames — the window layouts the shell offers, and the one check every route uses: the main layout (LayoutRequest),
// one workspace's own layout (Hypr.setWorkspaceLayout) and saved or imported settings (StateRules.workspaceLayoutsError).

var names = ["scrolling", "dwindle", "master"]

function valid(name) { return typeof name === "string" && names.indexOf(name) >= 0 }
// numbered workspaces only: "1", "12". Hyprland gives named and special ones negative numbers that change per session.
function validWorkspace(id) { return /^[1-9][0-9]{0,8}$/.test(String(id)) }
// "" when fine. "default" and "" mean "no layout of its own" and are never saved.
function error(ws, name) {
    if (!validWorkspace(ws)) return "ERR: hypr.workspaceLayouts needs a workspace number, got " + JSON.stringify(ws)
    if (!valid(name)) return "ERR: hypr.workspaceLayouts." + ws + " must be one of " + names.join("|") + ", got " + JSON.stringify(name)
    return ""
}
