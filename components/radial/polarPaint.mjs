// polarPaint.mjs — precision hardware Canvas 2D renderer for RadialHub.
// Single-Quadrant Focus Rule: ~70% quiet negative space, 1px hairline inactive rings (0.25 opacity),
// full accent wedges + 45° engineering blueprint leader lines ONLY on the active quadrant.

import { TAU, DEG, clamp, polarToXY, quadrantSpan, sparklinePoints } from "./polarMath.mjs";

function rgba(hex, alpha) {
    const s = String(hex || "#ffffff").replace("#", "");
    const n = s.length === 8 ? s.slice(2) : s;
    const r = parseInt(n.slice(0, 2), 16) || 0;
    const g = parseInt(n.slice(2, 4), 16) || 0;
    const b = parseInt(n.slice(4, 6), 16) || 0;
    return "rgba(" + r + "," + g + "," + b + "," + clamp(alpha, 0, 1) + ")";
}

export function paintRadialHub(ctx, w, h, st, col) {
    ctx.reset();
    ctx.clearRect(0, 0, w, h);
    if (w <= 0 || h <= 0) return;

    const ap = clamp(st.aperture || 1, 0.01, 1);
    const bl = clamp(st.bloom || 1, 0.15, 1);
    const cx = w * 0.5;
    const cy = h * 0.5;
    const rCore = 80 * ap;
    const rInner = 108 * ap;
    const rOuter = (108 + 114 * bl) * ap;
    const activeQ = st.activeQuadrant || 0;
    const search = Boolean(st.searchActive);

    // 1. Quiet dark charcoal circular chassis disc (high negative space)
    ctx.beginPath();
    ctx.arc(cx, cy, 232 * ap, 0, TAU);
    ctx.fillStyle = rgba(col.base, (st.panelOpacity || 0.94) * 0.90 * ap);
    ctx.fill();
    ctx.strokeStyle = rgba(col.hairline, 0.25 * ap);
    ctx.lineWidth = 1;
    ctx.stroke();

    // 2. Quiet inactive quadrant hairline tracks (opacity 0.25 — zero outer clutter)
    for (let q = 0; q < 4; q++) {
        const sp = quadrantSpan(q);
        const isAct = !search && q === activeQ;
        const gap = 0.03;

        // Inner ring arc
        ctx.beginPath();
        ctx.arc(cx, cy, rInner - 6 * ap, sp.start + gap, sp.end - gap, false);
        ctx.strokeStyle = isAct ? col.signal : rgba(col.hairline, 0.26 * ap);
        ctx.lineWidth = isAct ? 2 : 1;
        ctx.stroke();

        // Outer reference hairline for inactive quadrants only
        if (!isAct && !search) {
            ctx.beginPath();
            ctx.arc(cx, cy, 152 * ap, sp.start + gap, sp.end - gap, false);
            ctx.strokeStyle = rgba(col.hairline, 0.22 * ap);
            ctx.lineWidth = 1;
            ctx.stroke();
        }
    }

    // Subtle 4-axis diagonal dividers (hairline, quiet)
    const divs = [45, 135, 225, 315];
    ctx.strokeStyle = rgba(col.hairline, 0.28 * ap);
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (let i = 0; i < divs.length; i++) {
        const rad = divs[i] * DEG;
        const p0 = polarToXY(cx, cy, rCore + 4 * ap, rad);
        const p1 = polarToXY(cx, cy, 156 * ap, rad);
        ctx.moveTo(p0.x, p0.y);
        ctx.lineTo(p1.x, p1.y);
    }
    ctx.stroke();

    // 3. Active quadrant wedges (or 360° search wedges) — separated by 6px angular gaps
    const wedges = st.wedges || [];
    const sel = st.selectedIndex;
    for (let i = 0; i < wedges.length; i++) {
        const wd = wedges[i];
        const isSel = i === sel;
        const item = (st.items && st.items[i]) || {};
        const isAlert = Boolean(item.alert);
        const isNom = Boolean(item.nominal);
        const accentCol = isAlert ? col.warning : (isNom && !isSel ? col.nominal : col.signal);

        // Wedge body
        ctx.beginPath();
        ctx.arc(cx, cy, rOuter, wd.start, wd.end, false);
        ctx.arc(cx, cy, rInner, wd.end, wd.start, true);
        ctx.closePath();
        ctx.fillStyle = isSel ? rgba(accentCol, 0.16 * ap) : rgba(col.surface, 0.58 * ap);
        ctx.fill();
        ctx.strokeStyle = isSel ? rgba(accentCol, 0.85 * ap) : rgba(col.hairline, 0.42 * ap);
        ctx.lineWidth = 1;
        ctx.stroke();

        // Crisp 2px outer rim highlight on the hovered / selected wedge
        if (isSel) {
            ctx.beginPath();
            ctx.arc(cx, cy, rOuter + 1, wd.start, wd.end, false);
            ctx.strokeStyle = accentCol;
            ctx.lineWidth = 2.5;
            ctx.stroke();
        }

        // 45° Engineering Blueprint Elbow Leader (p0 → p1 → p2)
        if (bl > 0.45) {
            const leadAlpha = (isSel ? 0.95 : 0.42) * ap;
            ctx.strokeStyle = isSel ? accentCol : rgba(col.hairline, leadAlpha);
            ctx.lineWidth = isSel ? 1.5 : 1;
            ctx.beginPath();
            ctx.moveTo(wd.p0x, wd.p0y);
            ctx.lineTo(wd.p1x, wd.p1y);
            ctx.lineTo(wd.p2x, wd.p2y);
            ctx.stroke();

            // Crisp anchor pip at wedge rim
            ctx.fillStyle = isSel ? accentCol : rgba(col.muted, 0.65 * ap);
            ctx.fillRect(wd.p0x - 1.5, wd.p0y - 1.5, 3, 3);
        }
    }

    // 4. Contextual secondary telemetry ONLY for the active quadrant (no competing charts!)
    if (!search && bl > 0.6) {
        const sp = quadrantSpan(activeQ);
        // Projects-GitHub: crisp 14-day commit sparkline inside inner track of active quadrant
        if (st.activeMode === "projects-github" && st.sparkValues && st.sparkValues.length >= 2) {
            const pts = sparklinePoints(cx, cy, rCore + 6 * ap, 16 * ap, sp.start + 0.12, sp.end - 0.12, st.sparkValues);
            ctx.strokeStyle = col.nominal;
            ctx.lineWidth = 1.4;
            ctx.beginPath();
            for (let i = 0; i < pts.length; i++) {
                if (i === 0) ctx.moveTo(pts[i].x, pts[i].y);
                else ctx.lineTo(pts[i].x, pts[i].y);
            }
            ctx.stroke();
        }
        // Music: progress arc + subtle spectrum ticks on active quadrant rim only while playing
        if (st.activeMode === "music") {
            if (st.musicProgress !== undefined && st.musicProgress >= 0) {
                const a0 = sp.start + 0.12, a1 = sp.end - 0.12;
                ctx.beginPath();
                ctx.arc(cx, cy, rCore + 12 * ap, a0, a1, false);
                ctx.strokeStyle = rgba(col.elevated, 0.85);
                ctx.lineWidth = 2;
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(cx, cy, rCore + 12 * ap, a0, a0 + (a1 - a0) * clamp(st.musicProgress, 0, 1), false);
                ctx.strokeStyle = col.signal;
                ctx.lineWidth = 2;
                ctx.stroke();
            }
            const spec = st.spectrum || [];
            if (spec.length > 0 && st.showSpectrum) {
                const n = Math.min(24, spec.length);
                ctx.lineWidth = 1.5;
                for (let i = 0; i < n; i++) {
                    const v = clamp(Number(spec[i]) || 0, 0, 1);
                    if (v < 0.04) continue;
                    const rad = sp.start + 0.08 + (sp.end - sp.start - 0.16) * (i / Math.max(1, n - 1));
                    const p0 = polarToXY(cx, cy, rCore + 16 * ap, rad);
                    const p1 = polarToXY(cx, cy, rCore + 16 * ap + v * 12 * ap, rad);
                    ctx.strokeStyle = v > 0.7 ? col.signal : col.nominal;
                    ctx.beginPath(); ctx.moveTo(p0.x, p0.y); ctx.lineTo(p1.x, p1.y); ctx.stroke();
                }
            }
        }
        // Wallpapers-Theme: orbiting Matugen swatch ticks along active inner track
        if (st.activeMode === "wallpapers-theme" && st.swatches && st.swatches.length > 0) {
            const sw = st.swatches;
            const seg = (sp.end - sp.start - 0.24) / sw.length;
            for (let i = 0; i < sw.length; i++) {
                const a0 = sp.start + 0.12 + i * seg;
                ctx.beginPath();
                ctx.arc(cx, cy, rCore + 12 * ap, a0 + 0.02, a0 + seg - 0.02, false);
                ctx.strokeStyle = sw[i];
                ctx.lineWidth = 4;
                ctx.stroke();
            }
        }
    }

    // 5. Crisp reticle snap marker on center hub rim
    const retRad = st.reticleAngle !== undefined ? st.reticleAngle : quadrantSpan(activeQ).mid;
    const rp0 = polarToXY(cx, cy, rCore - 5 * ap, retRad);
    const rp1 = polarToXY(cx, cy, rCore + 9 * ap, retRad);
    ctx.strokeStyle = col.signal;
    ctx.lineWidth = 2;
    ctx.beginPath(); ctx.moveTo(rp0.x, rp0.y); ctx.lineTo(rp1.x, rp1.y); ctx.stroke();

    // 6. Center hub core disc (opaque, razor-sharp 1px perimeter)
    ctx.beginPath();
    ctx.arc(cx, cy, rCore, 0, TAU);
    ctx.fillStyle = rgba(col.base, 0.96 * ap);
    ctx.fill();
    ctx.strokeStyle = search ? col.signal : rgba(col.hairline, 0.85 * ap);
    ctx.lineWidth = search ? 1.5 : 1;
    ctx.stroke();
}
