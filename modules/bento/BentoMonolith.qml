pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.bento.cards

// BentoMonolith — frameless "Arrival / Inkform Monolith" stage inside BentoSlab.
// Uses explicit Item + anchors so nested right-field lenses and Flickable drill-downs
// always fill their exact vertical slice without collapsing.
Item {
    id: root
    required property var slab
    required property var panel
    required property var views

    property string activeLens: "control"   // "control" | "desk" | "vitals" | "sys"
    property real lensFade: 1
    property real lensShift: 0
    readonly property bool narrow: width < 560
    readonly property bool showingSubView: root.panel.view !== "home"
    readonly property var viewTitles: ({ wifi: "WI-FI", bt: "BLUETOOTH", audio: "AUDIO", agenda: "AGENDA", power: "POWER", media: "MEDIA" })
    readonly property var lenses: [
        { id: "control", label: qsTr("CONTROL") },
        { id: "desk", label: qsTr("DESK") },
        { id: "vitals", label: qsTr("VITALS") },
        { id: "sys", label: qsTr("SYS") }
    ]

    ParallelAnimation {
        id: lensAnim
        NumberAnimation { target: root; property: "lensFade"; from: 0; to: 1; duration: Theme.animMs(160); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "lensShift"; from: 6; to: 0; duration: Theme.animMs(180); easing.type: Easing.OutCubic }
    }

    function setLens(id, triggerItem) {
        if (root.panel.view !== "home") root.panel.bar.openBento("home")
        if (root.activeLens === id) return
        root.activeLens = id
        if (!Theme.reducedMotion) lensAnim.restart()
        if (root.slab?.sweepY) root.slab.sweepY(lensBar.mapToItem(root.slab, 0, 0).y, 1)
        if (triggerItem && root.slab?.burstAt) root.slab.burstAt(triggerItem, 26)
        root.panel.changed()
    }

    function findControl(propName) {
        if (propName === "mediaRow") return orbHero.mediaRow
        if (propName === "lumRow") return controlsLens.lumRow
        if (propName === "glassTile") return controlsLens.glassTile
        if (propName === "quickControlCard") return controlsLens
        return null
    }

    function pageItem(n) {
        return ({ wifi: wifiPage, bt: btPage, audio: audioPage, agenda: agendaPage, power: powerPage, media: mediaPage })[n] || null
    }

    function focusDetail() {
        drillFlick.contentY = 0
        backChip.action.forceActiveFocus()
    }

    // Left sculptural Arrival Orb centerpiece
    BentoOrbHero {
        id: orbHero
        visible: !root.narrow
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        width: 280
        slab: root.slab
        panel: root.panel
    }

    // Vertical fading hairline with '+' registration marks
    Item {
        id: divider
        visible: !root.narrow
        anchors { left: orbHero.right; leftMargin: 6; top: parent.top; bottom: parent.bottom }
        width: 10

        BentoLabel {
            anchors { top: parent.top; horizontalCenter: parent.horizontalCenter }
            text: "+"; font.pixelSize: Theme.sizeXs; color: Theme.muted; opacity: 0.65
            Accessible.ignored: true
        }
        Rectangle {
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; bottom: parent.bottom; topMargin: 16; bottomMargin: 16 }
            width: 1; opacity: 0.68
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.14; color: Theme.hairline }
                GradientStop { position: 0.86; color: Theme.hairline }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
        BentoLabel {
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
            text: "+"; font.pixelSize: Theme.sizeXs; color: Theme.muted; opacity: 0.65
            Accessible.ignored: true
        }
    }

    // Right architectural field + anchored bottom Inkform Lens Strip
    // A scrim keeps the ink ribbons/orb out of the control field, lens strip and status row. It fades in from the
    // divider and rounds its corners like the slab, so it reads as a quieter zone, not a black box pasted on the ink.
    Item {
        id: rightField
        readonly property int edgePad: 10   // room between the content and the scrim's right edge
        Rectangle {
            anchors { fill: parent; leftMargin: root.narrow ? 0 : -12 }
            radius: Theme.corner(8)
            Accessible.ignored: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0) }
                GradientStop { position: Math.min(0.5, 72 / Math.max(1, rightField.width + 12)); color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86) }
                GradientStop { position: 1.0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86) }
            }
        }
        anchors {
            left: root.narrow ? parent.left : divider.right
            leftMargin: root.narrow ? 0 : 12
            right: parent.right
            top: parent.top
            bottom: parent.bottom
        }

        // Bottom Inkform Lens Strip (+ CONTROL · DESK · VITALS · SYS +)
        Item {
            id: lensBar
            anchors { left: parent.left; right: parent.right; rightMargin: rightField.edgePad; bottom: parent.bottom }
            height: 32

            BentoLabel {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                text: "+"; font.pixelSize: Theme.sizeXs; color: Theme.muted; opacity: 0.65; Accessible.ignored: true
            }

            Row {
                anchors.centerIn: parent
                height: parent.height
                spacing: 8

                Repeater {
                    model: root.lenses
                    Item {
                        id: lensTab
                        required property var modelData
                        readonly property bool selected: root.activeLens === lensTab.modelData.id && !root.showingSubView
                        width: lensLbl.implicitWidth + 24
                        height: parent.height

                        InkPointerReaction { z: 0; radius: Theme.corner(4); selected: lensTab.selected; showRail: false }

                        BentoLabel {
                            id: lensLbl
                            anchors.centerIn: parent
                            text: lensTab.modelData.label
                            font.pixelSize: Theme.sizeXs
                            font.weight: lensTab.selected ? Font.Bold : Font.Medium
                            color: lensTab.selected ? Theme.text : (lensHit.containsMouse ? Theme.text : Theme.textSecondary)
                        }

                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 6; rightMargin: 6 }
                            height: 2; radius: 1; color: Theme.signal
                            opacity: lensTab.selected ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
                        }

                        PanelAction {
                            id: lensHit
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            Accessible.role: Accessible.PageTab
                            Accessible.checked: lensTab.selected
                            label: qsTr("%1 view").arg(lensTab.modelData.label)
                            onActivated: root.setLens(lensTab.modelData.id, lensTab)
                        }
                    }
                }
            }

            BentoLabel {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: "+"; font.pixelSize: Theme.sizeXs; color: Theme.muted; opacity: 0.65; Accessible.ignored: true
            }
        }

        // Main right content host strictly anchored above lensBar
        Item {
            id: rightContent
            anchors { left: parent.left; right: parent.right; rightMargin: rightField.edgePad; top: parent.top; bottom: lensBar.top; bottomMargin: 8 }
            clip: true

            // Home Lenses View
            Item {
                anchors.fill: parent
                opacity: (root.showingSubView ? Math.max(0, 1 - root.panel.slideT / 0.4) : (root.panel.sliding ? root.panel.slideT : 1)) * root.lensFade
                visible: opacity > 0.01
                enabled: !root.showingSubView
                transform: Translate { y: root.lensShift }

                BentoMonoControls {
                    id: controlsLens
                    anchors { fill: parent; topMargin: 6; bottomMargin: 2 }
                    visible: root.activeLens === "control"
                    slab: root.slab
                    panel: root.panel
                    onOpenVitals: root.setLens("vitals")
                }

                Loader {
                    id: deskLoader
                    anchors { fill: parent; topMargin: 4 }
                    active: root.visible && root.activeLens === "desk"
                    visible: active
                    sourceComponent: BentoMonoDesk { slab: root.slab; panel: root.panel }
                }

                Loader {
                    id: vitalsLoader
                    anchors { fill: parent; topMargin: 4 }
                    active: root.visible && root.activeLens === "vitals"
                    visible: active
                    sourceComponent: BentoMonoVitals { slab: root.slab; panel: root.panel }
                }

                Loader {
                    id: sysLoader
                    anchors { fill: parent; topMargin: 4 }
                    active: root.visible && root.activeLens === "sys"
                    visible: active
                    sourceComponent: ColumnLayout {
                        spacing: 10
                        readonly property string bannerUrl: ControlCenterService.syncBannerWithWallpaper
                            ? (ControlCenterService.toFileUrl(WallpaperService.current) || ControlCenterService.effectiveBannerUrl)
                            : ControlCenterService.effectiveBannerUrl

                        Item {
                            Layout.fillWidth: true; Layout.preferredHeight: 82; clip: true
                            Image {
                                anchors.fill: parent; source: parent.parent.bannerUrl
                                sourceSize: Qt.size(320, 180)
                                visible: status === Image.Ready; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: 0.48
                            }
                            Rectangle {
                                anchors.fill: parent
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: "transparent" }
                                    GradientStop { position: 1.0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.92) }
                                }
                            }
                            RowLayout {
                                anchors { fill: parent; leftMargin: 8; rightMargin: 8; bottomMargin: 8 }
                                spacing: 10
                                Rectangle {
                                    Layout.preferredWidth: 44; Layout.preferredHeight: 44; Layout.alignment: Qt.AlignBottom
                                    radius: Theme.corner(6); color: Theme.surface; border.width: 1; border.color: Theme.hairline; clip: true
                                    Image { anchors.fill: parent; source: ControlCenterService.effectiveAvatarUrl; sourceSize: Qt.size(96, 96); visible: status === Image.Ready; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                    PanelAction { anchors.fill: parent; label: qsTr("Choose profile picture"); cursorShape: Qt.PointingHandCursor; onActivated: ControlCenterService.pickImage("avatar") }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.alignment: Qt.AlignBottom; spacing: 1
                                    BentoLabel { text: (ControlCenterService.hostName || ControlCenterService.userName).toUpperCase(); font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeLg; font.weight: Font.Bold; color: Theme.text; Layout.fillWidth: true }
                                    BentoLabel { text: ControlCenterService.userName + (ControlCenterService.syncBannerWithWallpaper ? " // WALLPAPER SYNC" : ""); font.pixelSize: Theme.sizeXs; color: Theme.textSecondary; Layout.fillWidth: true }
                                }
                                BentoPillChip { compact: true; text: qsTr("BANNER"); label: qsTr("Choose banner image"); Layout.alignment: Qt.AlignBottom; onActivated: ControlCenterService.pickImage("banner") }
                                BentoPillChip { compact: true; checkable: true; active: ControlCenterService.syncBannerWithWallpaper; text: qsTr("SYNC"); label: qsTr("Sync banner with wallpaper"); Layout.alignment: Qt.AlignBottom; onActivated: ControlCenterService.setSyncBanner(!ControlCenterService.syncBannerWithWallpaper) }
                            }
                        }

                        Rectangle {
                            implicitHeight: 1; Layout.fillWidth: true; opacity: 0.6
                            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } }
                        }

                        Flickable {
                            id: sysFlick
                            Layout.fillWidth: true; Layout.fillHeight: true
                            contentHeight: pFetch.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                            Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {
                                contentItem: Rectangle { implicitWidth: 2; color: Theme.textSecondary }
                                visible: sysFlick.contentHeight > sysFlick.height; active: visible
                            }
                            ProfileFetch { id: pFetch; width: parent.width - (sysFlick.contentHeight > sysFlick.height ? 6 : 4); compact: false; showLogo: true; color: "transparent"; border.width: 0 }
                        }
                    }
                }
            }

            // In-place Frameless Drill-Down View (keeps Arrival C-ring alive on the left)
            Item {
                anchors.fill: parent
                visible: root.showingSubView || (root.panel.sliding && root.panel.prevView !== "home")
                enabled: root.showingSubView
                opacity: root.showingSubView ? root.panel.slideT : Math.max(0, 1 - root.panel.slideT / 0.4)
                transform: Translate { x: root.showingSubView ? (1 - root.panel.slideT) * 24 * root.panel.slideDir : 0 }

                RowLayout {
                    id: drillHeader
                    anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 2 }
                    height: 26
                    spacing: 8
                    BentoPillChip {
                        id: backChip
                        compact: true; text: qsTr("‹ BACK"); label: qsTr("Back to Control Centre")
                        onActivated: root.panel.back()
                    }
                    BentoLabel {
                        text: root.viewTitles[root.panel.view] || "DETAILS"
                        font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold
                        color: Theme.text; Layout.fillWidth: true
                    }
                }

                Rectangle {
                    id: drillRule
                    anchors { left: parent.left; right: parent.right; top: drillHeader.bottom; topMargin: 6 }
                    height: 1; opacity: 0.65
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.hairline }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                Flickable {
                    id: drillFlick
                    anchors { left: parent.left; right: parent.right; top: drillRule.bottom; topMargin: 8; bottom: parent.bottom }
                    contentHeight: Math.max(...[wifiPage, btPage, audioPage, agendaPage, powerPage, mediaPage].map(p => p.visible ? p.implicitHeight : 0))
                    clip: true; boundsBehavior: Flickable.StopAtBounds
                    Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {
                        contentItem: Rectangle { implicitWidth: 2; color: Theme.textSecondary }
                        visible: drillFlick.contentHeight > drillFlick.height; active: visible
                    }
                    readonly property real pageW: width - (contentHeight > height ? 6 : 0)
                    readonly property bool allowFaces: root.visible && (root.showingSubView || root.panel.sliding)
                    BentoPage { id: wifiPage;   width: drillFlick.pageW; panel: root.panel; name: "wifi";   face: drillFlick.allowFaces && root.views ? root.views.wifi : null }
                    BentoPage { id: btPage;     width: drillFlick.pageW; panel: root.panel; name: "bt";     face: drillFlick.allowFaces && root.views ? root.views.bt : null }
                    BentoPage { id: audioPage;  width: drillFlick.pageW; panel: root.panel; name: "audio";  face: drillFlick.allowFaces && root.views ? root.views.audio : null }
                    BentoPage { id: agendaPage; width: drillFlick.pageW; panel: root.panel; name: "agenda"; face: drillFlick.allowFaces && root.views ? root.views.agenda : null }
                    BentoPage { id: powerPage;  width: drillFlick.pageW; panel: root.panel; name: "power";  face: drillFlick.allowFaces && root.views ? root.views.power : null }
                    BentoPage { id: mediaPage;  width: drillFlick.pageW; panel: root.panel; name: "media";  face: drillFlick.allowFaces && root.views ? root.views.media : null }
                }
            }
        }
    }
}
