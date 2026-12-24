pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

Scope {
    id: root
    required property var wallpaperService
    property var record: null
    property var fits: ({})                  // how each picture was put up
    signal statusReported(string line, bool failed, real progress)

    function begin(path, options) {
        const requestId = Date.now() + "-" + Math.random().toString(36).slice(2)
        const settings = options || ({})
        // what to go back to: only a change on every screen has one picture to put back
        const old = settings.output ? "" : String(root.wallpaperService.current || "")
        const previous = old && old !== path && old !== "horizon" ? { path: old, options: { fit: fits[old] || "Fill" } } : null
        fits[path] = settings.fit
        record = { requestId: requestId, path: path, options: settings, wallpaperOk: false, matugenResult: "pending", previous: previous }
        root.wallpaperService.apply(path, Object.assign({}, settings, { requestId: requestId }))
    }

    function retry() {
        if (record && (!record.wallpaperOk || record.matugenResult === "failed")) begin(record.path, record.options)
    }

    Connections {
        target: root.wallpaperService
        function onStudioApplyFinished(path, scheme, output, requestId, wallpaperOk, matugenResult) {
            const previous = root.record
            if (!previous || previous.requestId !== requestId) return
            root.record = Object.assign({}, previous, { wallpaperOk: wallpaperOk, matugenResult: matugenResult })
            const line = !wallpaperOk ? qsTr("The wallpaper could not be set.")
                : matugenResult === "ok" ? qsTr("New wallpaper set, and the shell took its colours.")
                : matugenResult === "failed" ? qsTr("New wallpaper set, but the colours could not be updated.")
                : matugenResult === "superseded" ? qsTr("Another wallpaper was set first.")
                : matugenResult === "unavailable" ? qsTr("New wallpaper set. The colours stay, because Matugen is not installed.")
                : qsTr("New wallpaper set.")
            root.statusReported(line, !wallpaperOk || matugenResult === "failed", wallpaperOk ? 1 : 0)
        }
    }
}
