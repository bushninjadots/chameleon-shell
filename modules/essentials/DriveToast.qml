pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services

// DriveToast — Tracks USB arrival notifications and lazy-loads DriveToastWindow by URL.
Scope {
    id: root

    property var drive: null
    property bool toastVisible: false
    property real remainingMs: 5000

    function dismiss() { toastVisible = false }

    Connections {
        target: DriveService
        function onDriveArrived(d) {
            if (!d || Ui.drivesOpen) return
            root.drive = d
            root.remainingMs = 5000
            root.toastVisible = true
        }
    }

    LazyLoader {
        active: root.toastVisible && root.drive !== null
        source: Qt.resolvedUrl("DriveToastWindow.qml")
        onItemChanged: if (item) item.host = root
    }
}
