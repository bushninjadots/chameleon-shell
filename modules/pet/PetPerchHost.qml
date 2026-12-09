pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services

// PetPerchHost — DeskPet's side of the prism trip (chameleon-til): is there a prism on Cham's screen to climb to, and
// the click-through PetPerch actor while PetBrain is in "perch". On landing he carries on from under the prism.
Item {
    id: host
    required property var pet
    property var rect: null

    // the centre prism on Cham's screen, in that screen's coordinates; null = nothing to climb to
    function prismRect() {
        const it = Ui.prismItem
        if (!it || !it.visible || !it.barWin || it.barWin.screen !== host.pet.screen || it.width <= 0) return null
        const p = it.mapToItem(null, 0, 0)
        return { x: (it.barWin.screenOriginX || 0) + p.x, y: (it.barWin.screenOriginY || 0) + p.y, w: it.width, h: it.height }
    }
    // DeskPet.startHop: true when he went up instead of hopping
    function tryClimb() {
        host.rect = host.prismRect()
        if (!host.rect) return false
        host.pet.feed("perchStart")
        return host.pet.brain.state === "perch"
    }

    LazyLoader {
        active: host.pet.brain.state === "perch" && host.rect !== null
        PetPerch {
            screen: host.pet.screen
            startX: host.pet.origin.x - (host.pet.screen ? host.pet.screen.x : 0) + host.pet.phys.x
            floorY: host.pet.origin.y - (host.pet.screen ? host.pet.screen.y : 0) + host.pet.phys.y
            prismRect: host.rect
            skinColor: host.pet.skinColor
            onFinished: landX => Qt.callLater(() => host.pet.landFromPerch(landX))   // not from inside its own animation
        }
    }
}
