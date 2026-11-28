pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../components/radial/polarMath.mjs" as PM
import "../../components/radial/polarMotion.mjs" as PMot

Item {
    id: overlay
    required property var root
    required property var animTimer
    anchors.fill: parent

    component Mono: Text {
        color: Theme.text; font.family: Theme.font; font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.4
    }
            Repeater {
                model: 4
                Item {
                    id: qHint
                    required property int index
                    readonly property string slotMode: ((overlay.root.rcfg && overlay.root.rcfg.slots) || {})[overlay.root.slotKeys[index]] || "projects-github"
                    readonly property bool isAct: overlay.root.activeQuadrant === index && !overlay.root.searchActive
                    readonly property var sp: overlay.root.dynamicSpans[index]
                    readonly property var pt: PM.polarToXY(overlay.root.cx, overlay.root.cy, 102 * overlay.root.apertureEased * overlay.root.dialScale, sp.mid)
                    visible: overlay.root.apertureEased > 0.45 && !overlay.root.searchActive && !isAct
                    x: Math.round(pt.x - lbl.implicitWidth / 2)
                    y: Math.round(pt.y - lbl.implicitHeight / 2)
                    Mono {
                        id: lbl
                        text: overlay.root.modeLabels[qHint.slotMode] || ""
                        color: Theme.textSecondary
                        opacity: 0.78
                    }
                }
            }

            // Mechanical Dislocation Rail Micro-Tag ("01 // SLIDE_ACTUATOR")
            Rectangle {
                visible: !overlay.root.searchActive && overlay.root.actDislocPx > 14 && overlay.root.apertureEased > 0.6
                readonly property var pt: PM.polarToXY(overlay.root.cx, overlay.root.cy, 96 * overlay.root.apertureEased * overlay.root.dialScale, overlay.root.actVec.rad)
                x: Math.round(pt.x - width / 2)
                y: Math.round(pt.y - height / 2)
                width: actTag.implicitWidth + 8
                height: 14
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.94)
                border.width: 1
                border.color: Theme.signal
                Mono {
                    id: actTag
                    anchors.centerIn: parent
                    text: "0" + (overlay.root.activeQuadrant + 1) + " // ACTUATOR"
                    color: Theme.signal
                    font.pixelSize: Theme.sizeXs - 1
                }
            }

            // Concentric VOL & BRI Arc Readout Badges for Q1 (QUICK // SYS)
            Item {
                visible: overlay.root.apertureEased > 0.5 && !overlay.root.searchActive && overlay.root.activeMode === "quick-settings"
                readonly property real sc: overlay.root.apertureEased * overlay.root.dialScale
                readonly property var sp: overlay.root.dynamicSpans[overlay.root.activeQuadrant]
                readonly property var pVol: PM.polarToXY(overlay.root.deckCx, overlay.root.deckCy, 108 * sc, sp.start + 0.34)
                readonly property var pBri: PM.polarToXY(overlay.root.deckCx, overlay.root.deckCy, 94 * sc, sp.end - 0.34)
                Rectangle {
                    x: Math.round(parent.pVol.x - width / 2); y: Math.round(parent.pVol.y - height / 2)
                    width: vTxt.implicitWidth + 8; height: 15
                    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.94); border.width: 1; border.color: AudioService.muted ? Theme.warning : Theme.signal
                    Mono { id: vTxt; anchors.centerIn: parent; text: "VOL " + Math.round(AudioService.volume * 100) + "%"; color: AudioService.muted ? Theme.warning : Theme.text; font.pixelSize: Theme.sizeXs - 1 }
                }
                Rectangle {
                    x: Math.round(parent.pBri.x - width / 2); y: Math.round(parent.pBri.y - height / 2)
                    width: bTxt.implicitWidth + 8; height: 15
                    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.94); border.width: 1; border.color: Theme.nominal
                    Mono { id: bTxt; anchors.centerIn: parent; text: "BRI " + Math.round(BrightnessService.brightness * 100) + "%"; color: Theme.text; font.pixelSize: Theme.sizeXs - 1 }
                }
            }

            // Inside-Wedge Purpose-Built Visuals: Orbital Wallpaper Thumbnails (Q3) + Sector Glyphs (Q0/Q1/Q2)
            Repeater {
                model: overlay.root.currentItems.length
                Item {
                    id: wVisual
                    required property int index
                    readonly property var item: overlay.root.currentItems[index] || ({})
                    readonly property var wd: overlay.root.wedges[index] || ({ midX: 0, midY: 0, mid: 0 })
                    readonly property bool sel: index === overlay.root.selectedIndex
                    readonly property real sc: overlay.root.apertureEased * overlay.root.dialScale
                    visible: overlay.root.apertureEased > 0.55 && overlay.root.bloomState.eased > 0.55
                    x: Math.round(wd.midX + (sel ? Math.cos(wd.mid) * 4 * sc : 0) - width / 2)
                    y: Math.round(wd.midY + (sel ? Math.sin(wd.mid) * 4 * sc : 0) - height / 2)
                    width: item.kind === "wallpaper" ? Math.round(68 * overlay.root.dialScale) : 34
                    height: item.kind === "wallpaper" ? Math.round(42 * overlay.root.dialScale) : 26

                    // Orbital wallpaper thumbnail card inside chamfered carriage
                    Rectangle {
                        visible: wVisual.item.kind === "wallpaper" && Boolean(wVisual.item.path)
                        anchors.fill: parent
                        color: Theme.surface
                        border.width: wVisual.sel ? 2 : 1
                        border.color: wVisual.sel ? Theme.signal : (wVisual.item.nominal ? Theme.nominal : Theme.hairline)
                        clip: true
                        Image {
                            anchors.fill: parent
                            anchors.margins: 1
                            source: wVisual.item.kind === "wallpaper" && wVisual.item.path ? ("file://" + wVisual.item.path) : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            sourceSize.width: 140
                            sourceSize.height: 88
                        }
                        Rectangle {
                            visible: wVisual.item.nominal === true
                            anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 2
                            width: 6; height: 6; radius: 3; color: Theme.nominal
                        }
                    }

                    // Crisp centered glyph for GIT / QUICK / MEDIA wedges
                    Mono {
                        visible: Boolean(wVisual.item.glyph) && wVisual.item.kind !== "wallpaper"
                        anchors.centerIn: parent
                        text: wVisual.item.glyph || ""
                        font.pixelSize: wVisual.item.kind === "music" ? 18 : 14
                        color: wVisual.sel ? Theme.signal : (wVisual.item.nominal ? Theme.nominal : Theme.text)
                    }
                }
            }

            // Crisp Non-Overlapping 45° Engineering Blueprint Callout Pills ([1]–[6])
            Repeater {
                model: overlay.root.currentItems.length
                Item {
                    id: callout
                    required property int index
                    readonly property var item: overlay.root.currentItems[index] || ({ label: "", sub: "" })
                    readonly property var wd: overlay.root.wedges[index] || ({ labelX: 0, p2y: 0, labelW: 184, side: 1, mid: 0 })
                    readonly property bool sel: index === overlay.root.selectedIndex
                    visible: overlay.root.apertureEased > 0.5 && overlay.root.bloomState.eased > 0.45
                    x: Math.round(wd.labelX)
                    y: Math.round(wd.p2y - height / 2)
                    width: wd.labelW
                    height: 32

                    Rectangle {
                        anchors.fill: parent
                        color: callout.sel
                             ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.98)
                             : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.94)
                        border.width: callout.sel ? Math.max(1.5, overlay.root.strokeWidth) : 1
                        border.color: callout.item.alert ? Theme.warning
                                    : callout.sel ? Theme.signal
                                    : Theme.hairline
                    }

                    // Crisp corner accent bar on selected callout
                    Rectangle {
                        visible: callout.sel
                        x: callout.wd.side > 0 ? 0 : parent.width - 3
                        width: 3; height: parent.height
                        color: callout.item.alert ? Theme.warning : Theme.signal
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left; anchors.leftMargin: 9
                        anchors.right: parent.right; anchors.rightMargin: 9
                        spacing: 1
                        Row {
                            anchors.left: callout.wd.side > 0 ? parent.left : undefined
                            anchors.right: callout.wd.side < 0 ? parent.right : undefined
                            spacing: 5
                            Mono {
                                text: "[0" + (callout.index + 1) + "]"
                                color: callout.sel ? Theme.signal : Theme.muted
                            }
                            Mono {
                                text: callout.item.label || ""
                                color: callout.item.alert ? Theme.warning : (callout.sel ? Theme.text : Theme.textSecondary)
                                elide: Text.ElideRight
                                width: Math.min(132, implicitWidth)
                            }
                        }
                        Mono {
                            width: parent.width
                            horizontalAlignment: callout.wd.side < 0 ? Text.AlignRight : Text.AlignLeft
                            text: callout.item.sub || ""
                            color: callout.item.nominal ? Theme.nominal : (callout.sel ? Theme.textSecondary : Theme.muted)
                            font.weight: Font.Medium
                            opacity: callout.sel ? 0.95 : 0.75
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent; anchors.margins: -3; hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            overlay.root.selectedIndex = callout.index
                            overlay.root.pointerInOuter = true
                            overlay.root.reticleState = PMot.snapReticle(overlay.root.reticleState, callout.wd.mid)
                            overlay.animTimer.start()
                        }
                        onClicked: (e) => overlay.root.executeItem(callout.item, e.button === Qt.RightButton)
                    }
                }
            }

            // Center Optical CD Hub Core (Album Art in MEDIA mode + Crisp Instrument Telemetry)
            Item {
                visible: overlay.root.apertureEased > 0.35
                anchors.centerIn: parent
                width: Math.round(154 * overlay.root.apertureEased * overlay.root.dialScale)
                height: Math.round(154 * overlay.root.apertureEased * overlay.root.dialScale)

                Rectangle {
                    visible: !overlay.root.searchActive && overlay.root.activeMode === "music" && overlay.root.player !== null && Boolean(overlay.root.player.trackArtUrl)
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: width * 0.5
                    color: Theme.base
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: (overlay.root.player && overlay.root.player.trackArtUrl) ? overlay.root.player.trackArtUrl : ""
                        sourceSize: Qt.size(160, 160)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.58)
                    }
                }

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 16
                    spacing: 3
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 5
                        Mono {
                            text: overlay.root.searchActive ? "SEARCH" : ("Q" + (overlay.root.activeQuadrant + 1) + " // " + (overlay.root.modeLabels[overlay.root.activeMode] || ""))
                            color: Theme.signal
                        }
                        Mono {
                            visible: !overlay.root.searchActive
                            text: "⇄"
                            color: Theme.textSecondary
                            MouseArea { anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.PointingHandCursor; onClicked: overlay.root.cycleQuadrantMode(overlay.root.activeQuadrant) }
                        }
                    }
                    Mono {
                        anchors.horizontalCenter: parent.horizontalCenter
                        horizontalAlignment: Text.AlignHCenter
                        width: parent.width
                        elide: Text.ElideRight
                        font.pixelSize: Theme.sizeMd
                        text: overlay.root.searchActive ? (overlay.root.query.toUpperCase() + "_")
                            : (overlay.root.activeMode === "music" && overlay.root.player ? (overlay.root.player.trackTitle || "PLAYBACK").toUpperCase()
                            : (overlay.root.selectedItem ? overlay.root.selectedItem.label : "IDLE"))
                        color: Theme.text
                    }
                    Mono {
                        anchors.horizontalCenter: parent.horizontalCenter
                        horizontalAlignment: Text.AlignHCenter
                        width: parent.width
                        elide: Text.ElideRight
                        font.weight: Font.Medium
                        text: overlay.root.searchActive ? (overlay.root.currentItems.length + " MATCHES · ⏎")
                            : (overlay.root.activeMode === "music" && overlay.root.player ? (overlay.root.player.trackArtist || "MPRIS // DAEMON").toUpperCase()
                            : (overlay.root.selectedItem ? overlay.root.selectedItem.sub : "HOVER · 1–6 · TYPE"))
                        color: (overlay.root.selectedItem && overlay.root.selectedItem.nominal) ? Theme.nominal : Theme.muted
                    }
                    Mono {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Ui.radialHold ? "RELEASE TO RUN" : "SPACE ⇄ · 1–6 · TYPE"
                        color: Theme.muted
                        opacity: 0.65
                        font.weight: Font.Medium
                    }
                }
            }
        }
