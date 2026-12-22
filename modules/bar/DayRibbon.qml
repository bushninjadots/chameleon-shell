import QtQuick
import qs.services
import "../../components/vis/DotField.js" as Field
import "DayRibbonMath.js" as M

// DayRibbon — Inkform 24h bar timeline (geometry "dayRibbon"): strictly clipped to the chassis path, hugs notches and
// rounded corners via cached inner-contour sampling, integrates ChronoService timezones & TimeService reminders/timers.
Item {
    id: rib
    required property var bar
    required property var chassis
    anchors.fill: parent
    Accessible.ignored: true

    readonly property string style: String(ShellState.barValue(rib.bar.barId, "dayRibbonStyle") || "prism")
    readonly property bool fromTop: Boolean(rib.bar.isBottom)
    readonly property real borderInset: Math.max(0.5, Number(rib.chassis.borderSize || 1))
    readonly property string outline: rib.chassis.pathFor(rib.borderInset)
    readonly property real winW: Math.max(1, rib.bar.width)
    // Follow island/prism horizontal shifts inside the bar window without polling.
    readonly property real sx: {
        rib.chassis.x; rib.chassis.width; rib.chassis.parent ? rib.chassis.parent.x : 0
        rib.bar.width; rib.bar.dayFrac; rib.bar.focusFrac
        return rib.chassis.mapToItem(null, 0, 0).x
    }
    readonly property real nowX: rib.bar.dayFrac * rib.winW - rib.sx
    readonly property var cut: rib.chassis.cut || null
    readonly property real lumaScale: 1 - 0.34 * Theme.bgLuma

    readonly property var markers: {
        rib.bar.dayFrac; TimeService.notes; TimeService.timers
        ChronoService.tzOffsetMin; ChronoService.twelveHour
        const realNow = Date.now()
        const zb = M.dayBounds(ChronoService.zoned(new Date(realNow)))
        const effStart = realNow - zb.frac * zb.spanMs
        return M.collectMarkers(TimeService.notes, TimeService.timers, realNow, effStart, effStart + zb.spanMs, zb.dayKey, ChronoService.twelveHour)
    }

    readonly property bool hoverActive: hover.hovered && !Ui.editMode && !rib.bar.isRuler && rib.width > 12
    readonly property real hoverX: hoverActive ? M.clamp(hover.point.position.x, 0, rib.width) : -1
    readonly property real hoverFrac: hoverActive ? M.clamp((hoverX + rib.sx) / rib.winW, 0, 1) : 0
    readonly property var hoverMarker: hoverActive ? M.nearestMarker(rib.markers, rib.winW, rib.sx, hoverX, 9) : null
    readonly property string hoverText: !hoverActive ? ""
        : (hoverMarker ? (hoverMarker.clock + " · " + hoverMarker.label) : M.formatFrac(hoverFrac, ChronoService.twelveHour))

    property var _contour: null
    property bool _dirtyContour: true
    function _mix(a, b, t, alpha) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, alpha)
    }
    function _prismAt(frac, alpha) {
        const f = M.clamp(frac, 0, 1)
        if (f <= 0.55) return _mix(Theme.prismPrimary, Theme.prismSecondary, f / 0.55, alpha)
        return _mix(Theme.prismSecondary, Theme.signal, (f - 0.55) / 0.45, alpha)
    }
    function _invalidateContour() { _dirtyContour = true; cv.requestPaint() }

    onOutlineChanged: _invalidateContour()
    onWidthChanged: _invalidateContour()
    onHeightChanged: _invalidateContour()
    onFromTopChanged: _invalidateContour()
    onBorderInsetChanged: _invalidateContour()
    onStyleChanged: cv.requestPaint()
    onNowXChanged: cv.requestPaint()
    onSxChanged: cv.requestPaint()
    onCutChanged: cv.requestPaint()
    onMarkersChanged: cv.requestPaint()
    onHoverActiveChanged: cv.requestPaint()
    onHoverXChanged: if (hoverActive) cv.requestPaint()
    onLumaScaleChanged: cv.requestPaint()

    HoverHandler { id: hover; enabled: rib.visible && !Ui.editMode && !rib.bar.isRuler }

    Canvas {
        id: cv
        anchors.fill: parent
        Accessible.ignored: true
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.clearRect(0, 0, width, height)
            if (!rib.outline || width <= 2 || height <= 2) return

            if (rib._dirtyContour) {
                Field.trace(ctx, rib.outline, 0, 0)
                rib._contour = M.sampleContour(ctx, width, height, rib.fromTop, 1.5, 2)
                rib._dirtyContour = false
            }

            ctx.save()
            Field.trace(ctx, rib.outline, 0, 0)
            ctx.clip()

            const cut = rib.cut
            if (cut && cut.x2 > cut.x1) {
                ctx.beginPath()
                if (!rib.fromTop) {
                    const fy = Math.max(0, Number(cut.fillTop) || 0)
                    ctx.rect(0, 0, width, fy)
                    ctx.rect(0, fy, Math.max(0, cut.x1), height - fy)
                    ctx.rect(cut.x2, fy, Math.max(0, width - cut.x2), height - fy)
                } else {
                    const by = Math.min(height, Number(cut.fillTop) || height)
                    ctx.rect(0, by, width, height - by)
                    ctx.rect(0, 0, Math.max(0, cut.x1), by)
                    ctx.rect(cut.x2, 0, Math.max(0, width - cut.x2), by)
                }
                ctx.clip()
            }

            const cTab = rib._contour
            const fallbackY = rib.fromTop ? 2 : (height - 2)
            const luma = rib.lumaScale
            const clNow = M.clamp(rib.nowX, 0, width)
            const style = rib.style

            // 1. Elapsed / atmospheric wash
            if (style === "prism" && clNow > 0.5) {
                const g = ctx.createLinearGradient(0, 0, Math.max(2, clNow), 0)
                g.addColorStop(0, Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.045 * luma))
                g.addColorStop(0.65, Qt.rgba(Theme.prismSecondary.r, Theme.prismSecondary.g, Theme.prismSecondary.b, 0.065 * luma))
                g.addColorStop(1, Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.115 * luma))
                ctx.fillStyle = g
                ctx.fillRect(0, 0, clNow, height)
            } else if (style === "solar") {
                const sx0 = -rib.sx, sx1 = rib.winW - rib.sx
                const sg = ctx.createLinearGradient(sx0, 0, sx1, 0)
                sg.addColorStop(0, Qt.rgba(Theme.prismSecondary.r, Theme.prismSecondary.g, Theme.prismSecondary.b, 0.06 * luma))
                sg.addColorStop(0.25, Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.095 * luma))
                sg.addColorStop(0.5, Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.10 * luma))
                sg.addColorStop(0.75, Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.095 * luma))
                sg.addColorStop(1, Qt.rgba(Theme.prismSecondary.r, Theme.prismSecondary.g, Theme.prismSecondary.b, 0.06 * luma))
                ctx.fillStyle = sg
                ctx.fillRect(0, 0, width, height)
                if (clNow < width) {
                    ctx.fillStyle = Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.24)
                    ctx.fillRect(clNow, 0, width - clNow, height)
                }
            }

            // 2. Contour-hugging future guide hairline
            ctx.lineWidth = 1;
            ctx.lineCap = "round";
            const edgeFade = Math.min(10, Math.max(0, Number(rib.chassis.effRadius || rib.chassis.effChamfer || 0) * 0.5));
            const tipAlpha = (xa, xb) => {
                if (edgeFade <= 0.5)
                    return 1;
                const d = Math.min((xa + xb) * 0.5 - rib.borderInset, (width - rib.borderInset) - (xa + xb) * 0.5);
                return d <= 0 ? 0 : (d >= edgeFade ? 1 : d / edgeFade);
            };
            const step = cTab ? cTab.step : 2;
            const ys = cTab ? cTab.ys : [];
            for (let i = 0; i < ys.length - 1; i++) {
                const y0 = ys[i], y1 = ys[i + 1];
                if (!isFinite(y0) || !isFinite(y1) || Math.abs(y1 - y0) > 5)
                    continue;
                const x0 = i * step + 0.5, x1 = (i + 1) * step + 0.5;
                const m = M.mouthMask((x0 + x1) * 0.5, cut, 10) * tipAlpha(x0, x1);
                if (m <= 0.02)
                    continue;
                ctx.strokeStyle = Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10 * luma * m);
                ctx.beginPath();
                ctx.moveTo(x0, y0);
                ctx.lineTo(x1, y1);
                ctx.stroke();
            }

            // 3. Active timer horizon arcs along contour
            for (let ti = 0; ti < rib.markers.length; ti++) {
                const tm = rib.markers[ti];
                if (tm.kind !== "timer")
                    continue;
                const ax = M.clamp(tm.fromFrac * rib.winW - rib.sx, 0, width);
                const bx = M.clamp(tm.frac * rib.winW - rib.sx, 0, width);
                if (bx <= ax + 0.5)
                    continue;
                ctx.lineWidth = 2;
                for (let x = ax; x < bx; x += 2) {
                    const nx = Math.min(bx, x + 2);
                    const y0 = M.contourY(cTab, x, fallbackY), y1 = M.contourY(cTab, nx, fallbackY);
                    if (Math.abs(y1 - y0) > 5)
                        continue;
                    const m = M.mouthMask((x + nx) * 0.5, cut, 10) * tipAlpha(x, nx);
                    if (m <= 0.04)
                        continue;
                    ctx.strokeStyle = Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.78 * luma * m);
                    ctx.beginPath();
                    ctx.moveTo(x, y0);
                    ctx.lineTo(nx, y1);
                    ctx.stroke();
                }
            }

            // 4. Contour-hugging 2px elapsed prism rail
            ctx.lineWidth = 2;
            for (let i = 0; i < ys.length - 1; i++) {
                const x0 = i * step + 0.5, x1 = (i + 1) * step + 0.5;
                if (x0 >= clNow)
                    break;
                const y0 = ys[i], y1 = ys[i + 1];
                if (!isFinite(y0) || !isFinite(y1) || Math.abs(y1 - y0) > 5)
                    continue;
                const segX1 = Math.min(x1, clNow);
                const segY1 = x1 > x0 ? y0 + (y1 - y0) * ((segX1 - x0) / (x1 - x0)) : y1;
                const mx = (x0 + segX1) * 0.5;
                const m = M.mouthMask(mx, cut, 10) * tipAlpha(x0, segX1);
                if (m <= 0.02)
                    continue;
                ctx.strokeStyle = rib._prismAt((mx + rib.sx) / rib.winW, 0.88 * luma * m);
                ctx.beginPath();
                ctx.moveTo(x0, y0);
                ctx.lineTo(segX1, segY1);
                ctx.stroke();
            }

            // 5. Contour-hugging tiered hour ticks
            const dir = rib.fromTop ? 1 : -1
            const ticks = M.hourTicks(rib.winW, rib.sx, width, 2, width - 2, ChronoService.twelveHour)
            for (let hi = 0; hi < ticks.length; hi++) {
                const t = ticks[hi]
                const mask = M.mouthMask(t.x, cut, 10)
                if (mask <= 0.05) continue
                const th = t.tier === "noon" ? 7 : t.tier === "cardinal" ? 5.5 : t.tier === "mid" ? 3.5 : (style === "rail" ? 0 : 2)
                if (th <= 0) continue
                const yEdge = M.contourY(cTab, t.x, fallbackY)
                const hBoost = rib.hoverActive && Math.abs(t.x - rib.hoverX) < 34 ? (1 - Math.abs(t.x - rib.hoverX) / 34) * 0.36 : 0
                const baseA = (t.tier === "noon" ? 0.56 : t.tier === "cardinal" ? 0.42 : t.tier === "mid" ? 0.28 : 0.14) + hBoost
                const past = t.x <= rib.nowX
                const c = (past && (t.tier === "noon" || t.tier === "cardinal")) ? Theme.prismPrimary : Theme.text
                ctx.strokeStyle = Qt.rgba(c.r, c.g, c.b, M.clamp(baseA, 0, 0.92) * luma * mask)
                ctx.lineWidth = t.tier === "noon" ? 1.5 : 1
                const rx = Math.round(t.x) + 0.5
                ctx.beginPath(); ctx.moveTo(rx, yEdge); ctx.lineTo(rx, yEdge + dir * th); ctx.stroke()
            }

            // 6. Live TimeService reminder diamonds & timer end pips
            for (let mi = 0; mi < rib.markers.length; mi++) {
                const mk = rib.markers[mi]
                const mx = mk.frac * rib.winW - rib.sx
                if (mx < -5 || mx > width + 5) continue
                const mask = M.mouthMask(mx, cut, 10)
                if (mask <= 0.1) continue
                const ym = M.contourY(cTab, mx, fallbackY) + dir * 3.5
                const mc = mk.kind === "timer" || mk.past ? Theme.nominal : Theme.signal
                ctx.fillStyle = Qt.rgba(mc.r, mc.g, mc.b, 0.95 * mask)
                ctx.strokeStyle = Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.8 * mask)
                ctx.lineWidth = 1
                ctx.beginPath()
                if (mk.kind === "timer") ctx.arc(mx, ym, 2.5, 0, Math.PI * 2)
                else {
                    ctx.moveTo(mx, ym - 3.2); ctx.lineTo(mx + 3.2, ym)
                    ctx.lineTo(mx, ym + 3.2); ctx.lineTo(mx - 3.2, ym); ctx.closePath()
                }
                ctx.fill(); ctx.stroke()
            }

            // 7. Tapered Inkform now playhead & contour jewel
            if (rib.nowX >= -14 && rib.nowX <= width + 14) {
                const nx = rib.nowX
                const mask = M.mouthMask(nx, cut, 10)
                if (mask > 0.04) {
                    const hg = ctx.createLinearGradient(nx - 14, 0, nx + 14, 0)
                    hg.addColorStop(0, Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0))
                    hg.addColorStop(0.5, Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16 * luma * mask))
                    hg.addColorStop(1, Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0))
                    ctx.fillStyle = hg
                    ctx.fillRect(nx - 14, 0, 28, height)
                    if (nx >= 0 && nx <= width) {
                        const yNow = M.contourY(cTab, nx, fallbackY)
                        if (style !== "rail") {
                            const oppY = rib.fromTop ? height - 3 : 3
                            const bg = ctx.createLinearGradient(nx, yNow, nx, oppY)
                            bg.addColorStop(0, Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.72 * luma * mask))
                            bg.addColorStop(0.55, Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.24 * luma * mask))
                            bg.addColorStop(1, Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0))
                            ctx.strokeStyle = bg; ctx.lineWidth = 1.25
                            ctx.beginPath(); ctx.moveTo(nx, yNow); ctx.lineTo(nx, oppY); ctx.stroke()
                        }
                        ctx.fillStyle = Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.28 * luma * mask)
                        ctx.beginPath(); ctx.arc(nx, yNow, 5.2, 0, Math.PI * 2); ctx.fill()
                        ctx.fillStyle = Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.96 * mask)
                        ctx.beginPath(); ctx.arc(nx, yNow, 2.5, 0, Math.PI * 2); ctx.fill()
                        ctx.fillStyle = Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.92 * mask)
                        ctx.beginPath(); ctx.arc(nx, yNow, 0.9, 0, Math.PI * 2); ctx.fill()
                    }
                }
            }

            // 8. Passive pointer scrub guide
            if (rib.hoverActive && rib.hoverX >= 0 && rib.hoverX <= width && M.mouthMask(rib.hoverX, cut, 10) > 0.1) {
                const hx = rib.hoverX
                const hy = M.contourY(cTab, hx, fallbackY)
                ctx.strokeStyle = Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.28 * luma)
                ctx.lineWidth = 1
                ctx.beginPath(); ctx.moveTo(hx, hy); ctx.lineTo(hx, hy + dir * 8); ctx.stroke()
                ctx.fillStyle = Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.90)
                ctx.beginPath(); ctx.arc(hx, hy, 2, 0, Math.PI * 2); ctx.fill()
            }

            ctx.restore()
        }
    }

    Rectangle {
        id: readout
        visible: opacity > 0.01 && rib.hoverText !== ""
        opacity: rib.hoverActive && rib.width >= 80 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
        width: tipTxt.implicitWidth + 10
        height: 15
        radius: Theme.corner(4)
        x: M.clamp(rib.hoverX - width * 0.5, 8, Math.max(8, rib.width - width - 8))
        y: rib.fromTop ? Math.max(2, rib.height - height - 2) : 2
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88)
        border.width: 1
        border.color: rib.hoverMarker ? Theme.signal : Theme.hairline
        Text {
            id: tipTxt
            anchors.centerIn: parent
            text: rib.hoverText
            color: Theme.text
            font.family: Theme.fontMono
            font.pixelSize: Theme.sizeXs
            font.features: Theme.fontFeatures
            elide: Text.ElideRight
            maximumLineCount: 1
        }
    }
}
