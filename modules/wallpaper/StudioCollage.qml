pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// StudioCollage — the Collage page: the pictures, how it will look, and its settings. CollageStage shows it, large on request.
StudioPage {
    id: root
    readonly property var studio: WallpaperStudioService
    readonly property var collage: studio.collage
    readonly property int count: collage.queue.length
    readonly property string pickedPath: collage.queue[collage.picked] || ""
    readonly property var ticked: studio.batch.selectedPaths.filter(p => collage.indexOf(p) < 0)
    signal resultRequested()
    title: qsTr("Collage")
    about: count < 2 ? qsTr("Joins 2 to 6 pictures into one wallpaper. Press + on the pictures you want, or drop them on this window.")
        : qsTr("Drag a picture in the preview to choose which part shows. Scroll to enlarge it, double-click to put it back.")

    CollageStage {
        visible: !root.collage.large
        Layout.fillWidth: true
        Layout.preferredHeight: root.count < 2 ? 56 : Math.min(260, width / root.collage.shape)
    }
    StudioNote { text: root.collage.problem; bad: true }
    StudioQueueStrip { Layout.fillWidth: true; visible: root.count > 0 }
    RowLayout {
        Layout.fillWidth: true
        visible: root.count > 0
        spacing: 4
        Text { Layout.fillWidth: true; Layout.minimumWidth: 0; elide: Text.ElideRight; text: root.width < 290 ? "" : qsTr("%1 of %2").arg(root.count).arg(root.collage.most); color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeRead }
        StudioBtn { visible: root.count > 1; text: root.collage.large ? qsTr("Small") : qsTr("Large"); hint: qsTr("Shows the preview large, in place of the folder's pictures"); active: root.collage.large; onClicked: root.collage.large = !root.collage.large }
        StudioBtn { visible: root.count > 1; text: qsTr("Mix"); hint: qsTr("Puts the pictures in another order. You can also drag them above."); onClicked: root.collage.mix() }
        StudioBtn { text: qsTr("Take out"); hint: qsTr("Takes the marked picture out of the collage"); enabledBtn: root.pickedPath !== ""; onClicked: root.collage.remove(root.pickedPath) }
        StudioBtn { text: qsTr("Clear"); hint: qsTr("Takes all pictures out"); onClicked: root.collage.clear() }
    }
    StudioBtn {
        Layout.fillWidth: true
        visible: root.ticked.length > 0 && root.count < root.collage.most
        text: root.ticked.length === 1 ? qsTr("Add the ticked picture") : qsTr("Add the %1 ticked pictures").arg(root.ticked.length)
        onClicked: root.collage.add(root.ticked)
    }
    Text { text: qsTr("Layout"); color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold }
    CollageLayouts {}
    StudioNote { text: root.collage.hasBackdrop ? qsTr("The first picture lies behind the others.") : root.collage.mode === "feature" ? qsTr("The first picture is the large one.") : root.collage.mode === "mosaic" ? qsTr("Cuts off as little of each picture as it can.") : "" }
    StudioChoice {
        label: qsTr("Space between pictures")
        options: [ { k: 0, t: qsTr("None") }, { k: 6, t: qsTr("Small") }, { k: 12, t: qsTr("Medium") }, { k: 24, t: qsTr("Large") } ]
        current: root.collage.gap
        onPicked: key => root.collage.gap = key
    }
    StudioChoice {
        visible: !root.collage.hasBackdrop && !root.collage.edgeToEdge
        label: qsTr("Behind the pictures")
        options: [ { k: "auto", t: qsTr("Automatic"), hint: qsTr("What suits the layout") }, { k: "dark", t: qsTr("Dark") }, { k: "light", t: qsTr("Light") },
            { k: "tint", t: qsTr("Their colour"), hint: qsTr("A dark shade of the pictures' own colours") }, { k: "blur", t: qsTr("Blurred"), hint: qsTr("A soft copy of the first picture") } ]
        current: root.collage.ground
        onPicked: key => root.collage.ground = key
    }
    StudioChoice {
        visible: root.collage.slants
        label: qsTr("Slant")
        options: [6, 10, 15].map(n => ({ k: n, t: n + "°" }))
        current: root.collage.angle
        onPicked: key => root.collage.angle = key
    }
    StudioChoice {
        label: qsTr("Line around each picture")
        options: [ { k: false, t: qsTr("Off") }, { k: true, t: qsTr("On") } ]
        current: root.collage.line
        onPicked: key => root.collage.line = key
    }
    StudioNote {
        text: !root.collage.soft.length ? ""
            : root.collage.soft.length === root.count ? qsTr("These pictures are small for this screen and will look soft. Upscale them first for a sharp result.")
            : root.collage.soft.length === 1 ? qsTr("Picture %1 is small for its place and will look soft. Upscale it first for a sharp result.").arg(root.collage.soft[0] + 1)
            : qsTr("Pictures %1 are small for their places and will look soft. Upscale them first for a sharp result.").arg(root.collage.soft.map(i => i + 1).join(", "))
    }
    StudioBtn {
        Layout.fillWidth: true; primary: true
        text: root.studio.busyAction === "panels" ? qsTr("Making the collage…") : root.studio.busy ? qsTr("Wait for the current task") : qsTr("Make the wallpaper")
        hint: qsTr("Saves it in the results folder, %1 × %2").arg(root.studio.minW).arg(root.studio.minH)
        enabledBtn: !root.studio.busy && root.count >= 2
        onClicked: root.collage.make()
    }
    StudioBtn {
        Layout.fillWidth: true
        visible: !root.studio.busy && /\/collage-[^\/]*$/.test(root.studio.lastOutput)
        text: qsTr("See the finished one")
        hint: qsTr("Full screen. You can set it as your wallpaper there.")
        onClicked: root.resultRequested()
    }
}
