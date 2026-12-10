import QtQuick

QtObject {
    id: root

    required property var host
    required property Item panel
    required property Item grid
    required property var actions

    function toggleFullscreen() {
        host.viewerFullscreen = !host.viewerFullscreen;
        Qt.callLater(() => host.viewerFullscreen ? panel.forceActiveFocus() : grid.forceActiveFocus());
    }

    function handleEscape() {
        if (actions.inputFocused)
            panel.forceActiveFocus();
        else if (host.viewerFullscreen) {
            host.viewerFullscreen = false;
            Qt.callLater(() => grid.forceActiveFocus());
        } else
            host.closeStudio();
    }

    function handleKey(event) {
        if (!host.viewerFullscreen)
            return;
        switch (event.key) {
        case Qt.Key_Left:
            grid.selectRelative(-1);
            break;
        case Qt.Key_Right:
            grid.selectRelative(1);
            break;
        case Qt.Key_Plus:
        case Qt.Key_Equal:
            actions.zoomBy(1.25);
            break;
        case Qt.Key_Minus:
            actions.zoomBy(1 / 1.25);
            break;
        case Qt.Key_R:
            actions.rotateView();
            break;
        case Qt.Key_0:
            actions.resetView();
            break;
        case Qt.Key_F:
            host.viewerFullscreen = false;
            break;
        default:
            return;
        }
        event.accepted = true;
    }
}
