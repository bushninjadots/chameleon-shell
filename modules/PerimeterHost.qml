import QtQuick
import Quickshell

// PerimeterHost — mounts vertical SideRailBars (left/right) and morphed CornerDocks per screen.
Scope {
    Variants {
        model: Quickshell.screens
        SideRailBar { required property var modelData; screen: modelData; barId: "left"; edge: "left" }
    }
    Variants {
        model: Quickshell.screens
        SideRailBar { required property var modelData; screen: modelData; barId: "right"; edge: "right" }
    }
    Variants {
        model: Quickshell.screens
        CornerDock { required property var modelData; screen: modelData }
    }
}
