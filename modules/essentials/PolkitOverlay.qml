pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Polkit

// PolkitOverlay — Registers the Quickshell PolkitAgent and lazy-loads PolkitDialog by URL when active.
Scope {
    id: root

    readonly property bool registered: agent.isRegistered
    readonly property bool active: agent.isActive
    property var previewFlow: null     // optional test/QA hook
    readonly property var activeFlow: previewFlow || (agent.isActive ? agent.flow : null)

    function cancelFlow() {
        if (root.previewFlow) { root.previewFlow = null; return }
        if (root.activeFlow && typeof root.activeFlow.cancelAuthenticationRequest === "function") {
            root.activeFlow.cancelAuthenticationRequest()
        }
    }

    function submitFlow(secret) {
        if (root.activeFlow && typeof root.activeFlow.submit === "function") root.activeFlow.submit(secret)
    }

    PolkitAgent {
        id: agent
    }

    LazyLoader {
        id: dialogLoader
        active: root.activeFlow !== null
        source: Qt.resolvedUrl("PolkitDialog.qml")
        onItemChanged: if (item) item.overlay = root
    }
}
