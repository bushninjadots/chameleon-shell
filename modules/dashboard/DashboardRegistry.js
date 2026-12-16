.pragma library

// Single source of dashboard card sizing and lifecycle metadata.
// Extension data cannot load QML, shell commands or network resources.
var BUILTINS = {
        controls:  { file: "ControlsCard.qml",  fixed: 224, min: 200, delay: 60,  label: "Toggles" },
        media:     { file: "MediaCard.qml",     fixed: false, min: 210, delay: 90, label: "Player" },
        calendar:  { file: "CalendarCard.qml",  fixed: 260, min: 240, delay: 120, label: "Calendar", retain: true },
        telemetry: { file: "TelemetryCard.qml", fixed: false, min: 190, delay: 150, label: "Telemetry", retain: true },
        notes:     { file: "NotesCard.qml",     fixed: false, min: 150, delay: 180, label: "Notes", retain: true },
        timers:    { file: "", fixed: 92, min: 92, delay: 100, label: "Timers", sub: "Stopwatch & countdown pill sync" },
        workspaces:{ file: "WorkspacesCard.qml", fixed: 104, min: 96, delay: 0, label: "Workspaces", sub: "Focused monitor workspace overview" }
}
var ORDER = ["controls", "media", "calendar", "telemetry", "notes", "timers", "workspaces"]
function validExtension(item) {
    return item && typeof item === "object" && !Array.isArray(item) &&
        Object.keys(item).every(k => ["id","type","title","body"].includes(k)) &&
        typeof item.id === "string" && /^ext-[a-z0-9][a-z0-9-]{0,39}$/.test(item.id) &&
        item.type === "text" && typeof item.title === "string" && item.title.trim().length > 0 &&
        item.title.length <= 60 && typeof item.body === "string" && item.body.length <= 4000
}
function catalog(extensions) {
    const out = Object.assign({}, BUILTINS)
    for (const e of (Array.isArray(extensions) ? extensions.slice(0,20) : [])) {
        if (!validExtension(e) || Object.prototype.hasOwnProperty.call(out,e.id)) continue
        out[e.id] = {file:"",fixed:false,min:130,delay:0,label:e.title,sub:e.body,retain:false,extension:true}
    }
    return out
}
function keys(specs) { return ORDER.concat(Object.keys(specs).filter(k => k.startsWith("ext-"))) }
