import QtQuick
import Quickshell
import qs.services

// AshHost — the figure of ash on every screen: the demon, or the smoking girl once she is chosen and in place (services/AshFigure.qml).
Scope {
    LazyLoader { active: !AshFigure.girl; Variants { model: Quickshell.screens; SleeperLayer { required property var modelData; screen: modelData } } }
    LazyLoader { active: AshFigure.girl; Variants { model: Quickshell.screens; CybergirlLayer { required property var modelData; screen: modelData } } }
}
