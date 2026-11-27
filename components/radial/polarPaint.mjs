// polarPaint.mjs — precision hardware Canvas 2D renderer for RadialHub (CHAM-19).
// Features:
//   • Solid matte carbon backing disc (r = 250px, 0.92 opacity + 1px hairline ring + cardinal vernier ticks)
//   • Dynamic 170° active quadrant expansion vs 3 compact ~63° inactive tabs
//   • Purpose-built instrument visuals per quadrant:
//       - GIT: 14-day commit sparkline + CI status dots
//       - QUICK: Dual interactive curved arc sliders (VOL + BRI) with thumb knobs
//       - MEDIA: Full curved playback progress ring + live cava radial outer spectrum bars
//       - WALL: Orbiting 5-dot Matugen swatch palette ring + subtle frame guides

import { TAU, DEG, clamp, polarToXY, dynamicQuadrantSpans, sparklinePoints } from "./polarMath.mjs";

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
    const rDisc = 250 * ap;
    const rCore = 80 * ap;
    const rInner = 122 * ap;
    const rOuter = (122 + 114 * bl) * ap;
    const activeQ = st.activeQuadrant || 0;
    const search = Boolean(st.searchActive);
    const spans = dynamicQuadrantSpans(activeQ);
    const actSpan = spans[activeQ];

    // 1. Matte carbon smoked backing disc (r = 250px, 0.92 opacity) so nothing bleeds through
    ctx.beginPath();
    ctx.arc(cx, cy, rDisc, 0, TAU);
    ctx.fillStyle = rgba(col.base, 0.92 * ap);
    ctx.fill();
    ctx.strokeStyle = rgba(col.hairline, 0.55 * ap);
    ctx.lineWidth = 1;
    ctx.stroke();

    // Subtle precision outer vernier calibration ticks around the 250px rim
    ctx.strokeStyle = rgba(col.hairline, 0.24 * ap);
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (let deg = 0; deg < 360; deg += 10) {
        const major = (deg % 30 === 0);
        const rad = deg * DEG;
        const p0 = polarToXY(cx, cy, rDisc - (major ? 7 : 3) * ap, rad);
        const p1 = polarToXY(cx, cy, rDisc - 1 * ap, rad);
        ctx.moveTo(p0.x, p0.y);
        ctx.lineTo(p1.x, p1.y);
    }
    ctx.stroke();

    // 2. Dynamic 4-quadrant ring (170° active vs 3 compact ~63° inactive tabs)
    for (let q = 0; q < 4; q++) {
        const sp = spans[q];
        const isAct = !search && q === activeQ;
        const gap = 0.025;

        if (!isAct && !search) {
            // Compact inactive quadrant tab track
            ctx.beginPath();
            ctx.arc(cx, cy, rInner - 4 * ap, sp.start + gap, sp.end - gap, false);
            ctx.arc(cx, cy, rCore + 6 * ap, sp.end - gap, sp.start + gap, true);
            ctx.closePath();
            ctx.fillStyle = rgba(col.surface, 0.38 * ap);
            ctx.fill();
            ctx.strokeStyle = rgba(col.hairline, 0.34 * ap);
            ctx.lineWidth = 1;
            ctx.stroke();

            // Quiet outer reference arc
            ctx.beginPath();
            ctx.arc(cx, cy, 162 * ap, sp.start + gap, sp.end - gap, false);
            ctx.strokeStyle = rgba(col.hairline, 0.18 * ap);
            ctx.lineWidth = 1;
            ctx.stroke();
        } else if (isAct) {
            // Active quadrant bright inner boundary rail
            ctx.beginPath();
            ctx.arc(cx, cy, rInner - 4 * ap, sp.start + gap, sp.end - gap, false);
            ctx.strokeStyle = col.signal;
            ctx.lineWidth = 2;
            ctx.stroke();
        }

        // Dynamic radial divider spoke at each quadrant boundary
        const dp0 = polarToXY(cx, cy, rCore + 3 * ap, sp.start);
        const dp1 = polarToXY(cx, cy, (isAct ? rOuter + 4 : 162) * ap, sp.start);
        ctx.strokeStyle = rgba(col.hairline, 0.32 * ap);
        ctx.lineWidth = 1;
        ctx.beginPath();
        ctx.moveTo(dp0.x, dp0.y);
        ctx.lineTo(dp1.x, dp1.y);
        ctx.stroke();
    }

    // 3. Active quadrant wedges (or 360° search wedges)
    const wedges = st.wedges || [];
    const sel = st.selectedIndex;
    const isWall = !search && st.activeMode === "wallpapers-theme";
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
        ctx.fillStyle = isSel
            ? rgba(accentCol, isWall ? 0.22 * ap : 0.20 * ap)
            : rgba(col.surface, isWall ? 0.45 * ap : 0.68 * ap);
        ctx.fill();
        ctx.strokeStyle = isSel ? rgba(accentCol, 0.92 * ap) : rgba(col.hairline, 0.46 * ap);
        ctx.lineWidth = isSel ? 1.5 : 1;
        ctx.stroke();

        // Outer rim highlight on active wedge
        if (isSel) {
            ctx.beginPath();
            ctx.arc(cx, cy, rOuter + 1.5, wd.start, wd.end, false);
            ctx.strokeStyle = accentCol;
            ctx.lineWidth = 2.5;
            ctx.stroke();
        }

        // CI / status dot inside inner corner of wedge for GIT & QUICK items
        if (!search && (item.ciStatus || item.nominal || item.alert)) {
            const dotPt = polarToXY(cx, cy, rInner + 10 * ap, wd.mid);
            ctx.beginPath();
            ctx.arc(dotPt.x, dotPt.y, 3 * ap, 0, TAU);
            ctx.fillStyle = item.alert ? col.warning : (item.nominal ? col.nominal : col.signal);
            ctx.fill();
        }

        // Blueprint Elbow Leader (p0 → p1 → p2)
        if (bl > 0.45) {
            const leadAlpha = (isSel ? 0.95 : 0.46) * ap;
            ctx.strokeStyle = isSel ? accentCol : rgba(col.hairline, leadAlpha);
            ctx.lineWidth = isSel ? 1.5 : 1;
            ctx.beginPath();
            ctx.moveTo(wd.p0x, wd.p0y);
            ctx.lineTo(wd.p1x, wd.p1y);
            ctx.lineTo(wd.p2x, wd.p2y);
            ctx.stroke();

            ctx.fillStyle = isSel ? accentCol : rgba(col.muted, 0.72 * ap);
            ctx.fillRect(wd.p0x - 1.5, wd.p0y - 1.5, 3, 3);
        }
    }

    // 4. Purpose-built per-quadrant inner/outer instrument overlays
    if (!search && bl > 0.5) {
        const a0 = actSpan.start + 0.09;
        const a1 = actSpan.end - 0.09;
        const aMid = (a0 + a1) * 0.5;

        // Q1 — GIT // REPOS: 14-day commit activity sparkline along the wide 170° inner track
        if (st.activeMode === "projects-github" && st.sparkValues && st.sparkValues.length >= 2) {
            const pts = sparklinePoints(cx, cy, rCore + 10 * ap, 22 * ap, a0 + 0.05, a1 - 0.05, st.sparkValues);
            ctx.strokeStyle = col.nominal;
            ctx.lineWidth = 1.6;
            ctx.beginPath();
            for (let i = 0; i < pts.length; i++) {
                if (i === 0) ctx.moveTo(pts[i].x, pts[i].y);
                else ctx.lineTo(pts[i].x, pts[i].y);
            }
            ctx.stroke();
            for (let i = 0; i < pts.length; i++) {
                if (pts[i].value > 0.1) {
                    ctx.fillStyle = pts[i].value > 0.65 ? col.signal : col.nominal;
                    ctx.fillRect(pts[i].x - 1.5, pts[i].y - 1.5, 3, 3);
                }
            }
        }

        // Q2 — QUICK // SYS: Dual Interactive Curved Arc Sliders (VOL + BRI) in the inner 170° track
        if (st.activeMode === "quick-settings") {
            const rSl = (rCore + rInner - 4 * ap) * 0.5;
            const gapSl = 0.07;
            // Slider 1: VOLUME (first half)
            const v0 = a0, v1 = aMid - gapSl;
            const volFrac = clamp(st.volume || 0, 0, 1);
            const vThumb = v0 + (v1 - v0) * volFrac;
            ctx.beginPath(); ctx.arc(cx, cy, rSl, v0, v1, false);
            ctx.strokeStyle = rgba(col.elevated, 0.95); ctx.lineWidth = 7 * ap; ctx.lineCap = "butt"; ctx.stroke();
            ctx.beginPath(); ctx.arc(cx, cy, rSl, v0, vThumb, false);
            ctx.strokeStyle = st.muted ? col.warning : col.signal; ctx.lineWidth = 7 * ap; ctx.stroke();
            const vp = polarToXY(cx, cy, rSl, vThumb);
            ctx.beginPath(); ctx.arc(vp.x, vp.y, 5 * ap, 0, TAU);
            ctx.fillStyle = col.text; ctx.fill();
            ctx.strokeStyle = col.base; ctx.lineWidth = 1.5; ctx.stroke();

            // Slider 2: BRIGHTNESS (second half)
            const b0 = aMid + gapSl, b1 = a1;
            const briFrac = clamp(st.brightness !== undefined ? st.brightness : 1, 0, 1);
            const bThumb = b0 + (b1 - b0) * briFrac;
            ctx.beginPath(); ctx.arc(cx, cy, rSl, b0, b1, false);
            ctx.strokeStyle = rgba(col.elevated, 0.95); ctx.lineWidth = 7 * ap; ctx.stroke();
            ctx.beginPath(); ctx.arc(cx, cy, rSl, b0, bThumb, false);
            ctx.strokeStyle = col.nominal; ctx.lineWidth = 7 * ap; ctx.stroke();
            const bp = polarToXY(cx, cy, rSl, bThumb);
            ctx.beginPath(); ctx.arc(bp.x, bp.y, 5 * ap, 0, TAU);
            ctx.fillStyle = col.text; ctx.fill();
            ctx.strokeStyle = col.base; ctx.lineWidth = 1.5; ctx.stroke();
        }

        // Q3 — MEDIA // MPRIS: Curved playback progress ring + live radial cava outer bars
        if (st.activeMode === "music") {
            const prog = st.musicProgress !== undefined ? clamp(st.musicProgress, 0, 1) : 0;
            const rProg = rCore + 9 * ap;
            ctx.beginPath(); ctx.arc(cx, cy, rProg, -Math.PI * 0.5, TAU - Math.PI * 0.5, false);
            ctx.strokeStyle = rgba(col.elevated, 0.72); ctx.lineWidth = 3 * ap; ctx.stroke();
            if (prog > 0.005) {
                ctx.beginPath(); ctx.arc(cx, cy, rProg, -Math.PI * 0.5, -Math.PI * 0.5 + TAU * prog, false);
                ctx.strokeStyle = col.signal; ctx.lineWidth = 3 * ap; ctx.stroke();
            }
            const spec = st.spectrum || [];
            if (spec.length > 0 && st.showSpectrum) {
                const n = Math.min(32, spec.length);
                ctx.lineWidth = 2;
                for (let i = 0; i < n; i++) {
                    const v = clamp(Number(spec[i]) || 0, 0, 1);
                    if (v < 0.03) continue;
                    const rad = a0 + (a1 - a0) * (i / Math.max(1, n - 1));
                    const p0 = polarToXY(cx, cy, rCore + 16 * ap, rad);
                    const p1 = polarToXY(cx, cy, rCore + 16 * ap + v * 18 * ap, rad);
                    ctx.strokeStyle = v > 0.68 ? col.signal : col.nominal;
                    ctx.beginPath(); ctx.moveTo(p0.x, p0.y); ctx.lineTo(p1.x, p1.y); ctx.stroke();
                }
            }
        }

        // Q4 — WALL // THEME: 5 live Matugen extracted color dots orbiting the inner track
        if (st.activeMode === "wallpapers-theme" && st.swatches && st.swatches.length > 0) {
            const sw = st.swatches;
            const rDot = (rCore + rInner - 4 * ap) * 0.5;
            const spanSw = Math.min(1.5, (a1 - a0) * 0.68);
            const swStart = aMid - spanSw * 0.5;
            for (let i = 0; i < sw.length; i++) {
                const u = sw.length === 1 ? 0.5 : i / (sw.length - 1);
                const rad = swStart + spanSw * u;
                const pt = polarToXY(cx, cy, rDot, rad);
                ctx.beginPath();
                ctx.arc(pt.x, pt.y, 7.5 * ap, 0, TAU);
                ctx.fillStyle = sw[i];
                ctx.fill();
                ctx.strokeStyle = rgba(col.text, 0.72 * ap);
                ctx.lineWidth = 1.2;
                ctx.stroke();
            }
        }
    }

    // 5. Crisp reticle snap marker on center hub rim
    const retRad = st.reticleAngle !== undefined ? st.reticleAngle : actSpan.mid;
    const rp0 = polarToXY(cx, cy, rCore - 5 * ap, retRad);
    const rp1 = polarToXY(cx, cy, rCore + 9 * ap, retRad);
    ctx.strokeStyle = col.signal;
    ctx.lineWidth = 2;
    ctx.beginPath(); ctx.moveTo(rp0.x, rp0.y); ctx.lineTo(rp1.x, rp1.y); ctx.stroke();

    // 6. Center hub core disc (solid opaque backing; album art sits cleanly on top in MEDIA mode)
    ctx.beginPath();
    ctx.arc(cx, cy, rCore, 0, TAU);
    ctx.fillStyle = rgba(col.base, 0.97 * ap);
    ctx.fill();
    ctx.strokeStyle = search ? col.signal : rgba(col.hairline, 0.88 * ap);
    ctx.lineWidth = search ? 1.5 : 1;
    ctx.stroke();
}
