pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

Scope {
    id: root
    required property var wallpaperService
    property var record: null
    signal statusReported(string line, bool failed, real progress)

    function begin(path, options) {
        const requestId = Date.now() + "-" + Math.random().toString(36).slice(2)
        const settings = options || ({})
        record = { requestId: requestId, path: path, options: settings, wallpaperOk: false, matugenResult: "pending" }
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
            const line = !wallpaperOk ? qsTr("Wallpaper apply failed; palette was not confirmed.")
                : matugenResult === "ok" ? qsTr("Wallpaper applied; Matugen palette updated.")
                : matugenResult === "failed" ? qsTr("Wallpaper applied; Matugen palette update failed.")
                : matugenResult === "superseded" ? qsTr("Wallpaper request was replaced before it applied.")
                : matugenResult === "unavailable" ? qsTr("Wallpaper applied; Matugen is unavailable.")
                : qsTr("Wallpaper applied; palette update was not requested.")
            root.statusReported(line, !wallpaperOk || matugenResult === "failed", wallpaperOk ? 1 : 0)
        }
    }
}
