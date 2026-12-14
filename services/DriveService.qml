pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "drives/DriveParse.js" as DP

// DriveService — event-driven removable/USB drive watcher (udevadm + lsblk) and udisksctl mount/eject controller.
Singleton {
    id: root

    property var drives: []
    readonly property int count: drives ? drives.length : 0
    readonly property int mountedCount: {
        let c = 0
        for (let i = 0; i < (drives || []).length; i++) if (drives[i].mounted) c++
        return c
    }
    property string busyDev: ""
    property string errorText: ""
    property bool armed: false
    property string _pendingOpenDev: ""
    property string _pendingPowerOff: ""

    signal driveArrived(var drive)

    function refresh() {
        if (!queryProc.running) queryProc.running = true
    }

    function clearError() { errorText = "" }

    function mount(devPath, openAfter) {
        if (!devPath || actProc.running) return
        errorText = ""
        busyDev = devPath
        _pendingOpenDev = openAfter ? devPath : ""
        _pendingPowerOff = ""
        actProc.command = ["udisksctl", "mount", "-b", devPath]
        actProc.running = true
    }

    function unmount(devPath) {
        if (!devPath || actProc.running) return
        errorText = ""
        busyDev = devPath
        _pendingOpenDev = ""
        _pendingPowerOff = ""
        actProc.command = ["udisksctl", "unmount", "-b", devPath]
        actProc.running = true
    }

    function eject(devPath, parentDev) {
        if (!devPath || actProc.running) return
        errorText = ""
        busyDev = devPath
        _pendingOpenDev = ""
        const item = (drives || []).find(d => d.devPath === devPath)
        if (item && item.mounted) {
            _pendingPowerOff = parentDev || item.parentDev || devPath
            actProc.command = ["udisksctl", "unmount", "-b", devPath]
        } else {
            _pendingPowerOff = ""
            actProc.command = ["udisksctl", "power-off", "-b", parentDev || devPath]
        }
        actProc.running = true
    }

    function open(mountPoint) {
        if (!mountPoint) return
        Quickshell.execDetached(["xdg-open", mountPoint])
    }

    Timer { interval: 2200; running: true; onTriggered: root.armed = true }
    Timer { id: debounceRefresh; interval: 360; onTriggered: root.refresh() }

    Component.onCompleted: refresh()
    Component.onDestruction: { if (udevProc.running) udevProc.running = false }

    Process {
        id: udevProc
        command: [Quickshell.shellDir + "/tools/drives-watch.sh"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("add") >= 0 || line.indexOf("remove") >= 0 || line.indexOf("change") >= 0) {
                    debounceRefresh.restart()
                }
            }
        }
        onExited: if (udevRestartTimer) udevRestartTimer.restart()
    }
    Timer { id: udevRestartTimer; interval: 4000; onTriggered: if (!udevProc.running) udevProc.running = true }

    Process {
        id: queryProc
        command: [Quickshell.shellDir + "/tools/drives-query.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                const prev = root.drives || []
                const next = DP.parseDrives(text)
                root.drives = next
                if (root._pendingOpenDev) {
                    const target = next.find(d => d.devPath === root._pendingOpenDev)
                    root._pendingOpenDev = ""
                    if (target && target.mounted) root.open(target.mountPoint)
                }
                if (root.armed) {
                    const arrived = DP.diffArrivals(prev, next)
                    if (arrived.length > 0) root.driveArrived(arrived[0])
                }
            }
        }
    }

    Process {
        id: actProc
        property string errOut: ""
        stderr: StdioCollector { onStreamFinished: actProc.errOut = text.trim() }
        onExited: (code, status) => {
            if (code !== 0) {
                root.errorText = actProc.errOut || qsTr("Drive operation failed (%1)").arg(code)
                root.busyDev = ""
                root._pendingOpenDev = ""
                root._pendingPowerOff = ""
                root.refresh()
                return
            }
            if (root._pendingPowerOff) {
                const target = root._pendingPowerOff
                root._pendingPowerOff = ""
                actProc.command = ["udisksctl", "power-off", "-b", target]
                actProc.running = true
                return
            }
            root.busyDev = ""
            root.refresh()
        }
    }
}
