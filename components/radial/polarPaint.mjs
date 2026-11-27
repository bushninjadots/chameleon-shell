// polarPaint.mjs — pure Canvas 2D polar renderer for RadialHub (zero hardcoded hex; all colors from Theme).

import { TAU, DEG, clamp, polarToXY, quadrantSpan, sparklinePoints } from "./polarMath.mjs";

function rgba(hex, alpha) {
    const s = String(hex || "#ffffff").replace("#", "");
    const n = s.length === 8 ? s.slice(2) : s;
    const r = parseInt(n.slice(0, 2), 16) || 0;
    const g = parseInt(n.slice(2, 4), 16) || 0;
    const b = parseInt(n.slice(4, 6), 16) || 0;
    return "rgba(" + r + "," + g + "," + b + "," + clamp(alpha, 0, 1) + ")";
}

export function paintRadialChassis(ctx, w, h, st, col) {
    ctx.reset();
    if (w <= 0 || h <= 0) return;

    const ap = clamp(st.aperture || 1, 0.01, 1);
    const cx = w * 0.5;
    const cy = h * 0.5;
    const rCore = 68 * ap;
    const rMid = 148 * ap;
    const rOuter = 216 * ap;
    const activeQ = st.activeQuadrant || 0;

    // 1. Subtle radial backing disc
    ctx.beginPath();
    ctx.arc(cx, cy, rOuter + 14, 0, TAU);
    ctx.fillStyle = rgba(col.base, (st.panelOpacity || 0.92) * 0.88 * ap);
    ctx.fill();
    ctx.strokeStyle = rgba(col.hairline, 0.75 * ap);
    ctx.lineWidth = 1;
    ctx.stroke();

    // 2. Concentric polar calibration rings & degree ticks
    const rings = [rCore, rCore + 24 * ap, rMid, rOuter];
    for (let i = 0; i < rings.length; i++) {
        ctx.beginPath();
        ctx.arc(cx, cy, rings[i], 0, TAU);
        ctx.strokeStyle = rgba(col.hairline, (i === 0 ? 0.85 : 0.42) * ap);
        ctx.lineWidth = 1;
        ctx.stroke();
    }

    // 72 calibration ticks along outer rim (5° increments)
    ctx.strokeStyle = rgba(col.hairline, 0.55 * ap);
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (let d = 0; d < 360; d += 5) {
        const rad = d * DEG + (st.wheelAngle || 0) * 0.15;
        const major = (d % 45 === 0);
        const p0 = polarToXY(cx, cy, rOuter - (major ? 7 : 3), rad);
        const p1 = polarToXY(cx, cy, rOuter, rad);
        ctx.moveTo(p0.x, p0.y);
        ctx.lineTo(p1.x, p1.y);
    }
    ctx.stroke();

    // 3. Divided 4-quadrant core ring & diagonal spokes
    const divs = [45, 135, 225, 315];
    ctx.strokeStyle = rgba(col.hairline, 0.65 * ap);
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (let i = 0; i < divs.length; i++) {
        const rad = divs[i] * DEG;
        const p0 = polarToXY(cx, cy, rCore, rad);
        const p1 = polarToXY(cx, cy, rOuter, rad);
        ctx.moveTo(p0.x, p0.y);
        ctx.lineTo(p1.x, p1.y);
    }
    ctx.stroke();

    // Active quadrant highlight wedge & thick inner signal arc
    const span = quadrantSpan(activeQ);
    ctx.beginPath();
    ctx.arc(cx, cy, rOuter, span.start, span.end, false);
    ctx.arc(cx, cy, rCore, span.end, span.start, true);
    ctx.closePath();
    ctx.fillStyle = rgba(col.signal, 0.07 * ap);
    ctx.fill();

    ctx.beginPath();
    ctx.arc(cx, cy, rCore + 3 * ap, span.start + 0.04, span.end - 0.04, false);
    ctx.strokeStyle = col.signal;
    ctx.lineWidth = 2.5;
    ctx.stroke();

    // 4. Optional live audio spectrum radial ticks on outer rim (when music plays)
    const spec = st.spectrum || [];
    if (spec.length > 0 && st.showSpectrum) {
        ctx.lineWidth = 2;
        for (let i = 0; i < spec.length; i++) {
            const v = clamp(Number(spec[i]) || 0, 0, 1);
            if (v < 0.03) continue;
            const rad = (i / spec.length) * TAU - Math.PI * 0.5;
            const p0 = polarToXY(cx, cy, rOuter + 2, rad);
            const p1 = polarToXY(cx, cy, rOuter + 2 + v * 22 * ap, rad);
            ctx.strokeStyle = v > 0.72 ? col.signal : col.nominal;
            ctx.beginPath();
            ctx.moveTo(p0.x, p0.y);
            ctx.lineTo(p1.x, p1.y);
            ctx.stroke();
        }
    }

    // 5. Polar sparkline (14-day GitHub commit velocity or music playback progress arc)
    const spark = st.sparkValues || [];
    if (spark.length >= 2) {
        const pts = sparklinePoints(cx, cy, rMid + 14 * ap, 34 * ap, 232 * DEG, 308 * DEG, spark);
        ctx.strokeStyle = col.nominal;
        ctx.lineWidth = 1.6;
        ctx.beginPath();
        for (let i = 0; i < pts.length; i++) {
            if (i === 0) ctx.moveTo(pts[i].x, pts[i].y);
            else ctx.lineTo(pts[i].x, pts[i].y);
        }
        ctx.stroke();
        // Radial dot-matrix stems under each sample
        ctx.fillStyle = col.signal;
        for (let i = 0; i < pts.length; i++) {
            if (pts[i].value > 0.05) {
                ctx.fillRect(pts[i].x - 1.5, pts[i].y - 1.5, 3, 3);
            }
        }
    }

    // 6. Music progress arc along bottom sector when playback progress is provided
    if (st.musicProgress !== undefined && st.musicProgress >= 0) {
        const p = clamp(st.musicProgress, 0, 1);
        const a0 = 56 * DEG;
        const a1 = 124 * DEG;
        ctx.beginPath();
        ctx.arc(cx, cy, rMid + 20 * ap, a0, a1, false);
        ctx.strokeStyle = rgba(col.elevated, 0.9);
        ctx.lineWidth = 3;
        ctx.stroke();
        if (p > 0.005) {
            ctx.beginPath();
            ctx.arc(cx, cy, rMid + 20 * ap, a0, a0 + (a1 - a0) * p, false);
            ctx.strokeStyle = col.signal;
            ctx.lineWidth = 3;
            ctx.stroke();
        }
    }

    // 7. Outer spoke lines connecting core ring to active lollipop nodes
    const nodes = st.spokes || [];
    for (let i = 0; i < nodes.length; i++) {
        const nd = nodes[i];
        const sel = i === st.selectedIndex;
        ctx.strokeStyle = sel ? col.signal : rgba(col.hairline, 0.7);
        ctx.lineWidth = sel ? 1.5 : 1;
        ctx.beginPath();
        ctx.moveTo(nd.x0, nd.y0);
        ctx.lineTo(nd.x, nd.y);
        ctx.stroke();
    }

    // 8. Reticle snap indicator on inner ring
    const retRad = st.reticleAngle !== undefined ? st.reticleAngle : span.mid;
    const rp0 = polarToXY(cx, cy, rCore - 6 * ap, retRad);
    const rp1 = polarToXY(cx, cy, rCore + 10 * ap, retRad);
    ctx.strokeStyle = col.signal;
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.moveTo(rp0.x, rp0.y);
    ctx.lineTo(rp1.x, rp1.y);
    ctx.stroke();

    // 9. Center hub disc (opaque chassis for search / readout)
    ctx.beginPath();
    ctx.arc(cx, cy, rCore - 4 * ap, 0, TAU);
    ctx.fillStyle = rgba(col.base, 0.96 * ap);
    ctx.fill();
    ctx.strokeStyle = st.searchActive ? col.signal : rgba(col.hairline, 0.9 * ap);
    ctx.lineWidth = st.searchActive ? 1.5 : 1;
    ctx.stroke();
}
