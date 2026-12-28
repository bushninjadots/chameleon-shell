import QtQuick
import qs.services
import qs.modules.visuals
import "../visuals/Visuals.js" as V

// InkwellVisual — the visualiser in the round cover, in place of the album's picture (layout.inkwell.show): a small stage of the
// visualiser screen as a texture, so the cover's ink, its turns and its grains work with it as with InkwellArt. It runs only
// while a song plays and the cover can be seen; paused it stands still. Without a song, a graphics card or motion, the cover stays.
Item {
    id: visual
    required property var host                   // InkwellPlayer
    readonly property bool wanted: visual.host.cfg.show === "visuals" && !visual.host.plain && !Theme.reducedMotion
    readonly property bool live: visual.wanted && visual.host.animate && visual.host.shown && !visual.host.buried && MprisService.playing && !VisualsState.wanted
    readonly property bool on: visual.wanted && MprisService.hasPlayer && stage.item !== null && stage.item.frames > 40     // it begins black
    readonly property alias texture: tex
    readonly property bool has: false            // no file of its own
    readonly property url url: ""
    readonly property bool note: false
    property string turned: "tunnel"             // "change": a new one with every song
    readonly property string look: visual.host.cfg.look === "change" ? V.step(visual.turned, 0, InkLevel.off) : V.step(V.look(visual.host.cfg.look).id, 0, InkLevel.off)
    width: 320; height: 320
    Connections {
        target: MprisService
        enabled: visual.wanted
        function onTitleChanged() { if (MprisService.title !== "") visual.turned = V.step(visual.turned, 1, InkLevel.off) }
    }
    Loader {
        id: stage
        anchors.fill: parent
        active: visual.wanted
        sourceComponent: VisualsStage {
            live: visual.live
            pixels: 102400
            output: visual.host.screenName
            look: visual.look
            all: VisualsState.all
            calm: VisualsState.calm
        }
    }
    ShaderEffectSource { id: tex; width: 320; height: 320; visible: false; sourceItem: visual.wanted ? stage : null; hideSource: true; textureSize: Qt.size(320, 320); mipmap: true; smooth: true }
}
