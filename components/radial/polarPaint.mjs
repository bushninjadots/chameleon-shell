// polarPaint.mjs — CHAM-20 3D Layered Mechanical Orbital Dial Canvas 2D Renderer.
// Layers:
//   1. FULL-360_VIS_RING (120 kinetic radial gear-tooth spectrum bars around outermost perimeter)
//   2. Outer Orbital Gear Ring + mechanical clamps
//   3. 3D Layered Matte Carbon Chassis Bed with depth bevels & recessed dial track
//   4. Physical Dislocation Slide Actuator Rails ("01 // SLIDE_ACTUATOR") behind active sector
//   5. Dislocated Active Deck + 4 purpose-built sector instruments:
//        - Q0 (TL 225°): GIT // REPOS (commit sparkline + dual-bevel cards + CI pulse dots)
//        - Q1 (TR 315°): QUICK // SYS (concentric VOL & BRI radial arc drag-sliders)
//        - Q2 (BL 135°): MEDIA // MPRIS (equalizer fins + progress ring + counter-rotating CD)
//        - Q3 (BR  45°): WALL // THEME (chamfered thumbnail carriage + 5 Matugen palette orbit dots)
//   6. Center Optical CD Hub + 45° Engineering Blueprint Elbow Leaders

import { TAU, DEG, clamp, polarToXY, dynamicQuadrantSpans, quadrantVector, sparklinePoints, resampleSpectrum360 } from "./polarMath.mjs";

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
    const sc = clamp(st.scale || 1.0, 0.72, 1.25);
    const lw = clamp(st.thickness || 1.5, 0.8, 3.5);
    const bgOp = clamp(st.backdropOpacity || 0.88, 0.35, 0.98);
    const S = ap * sc;

    const cx = w * 0.5;
    const cy = h * 0.5;
    const rCore = 80 * S;
    const rTrackIn = 120 * S;
    const rOuter = (120 + 106 * bl) * S;
    const rDisc = 242 * S;
    const rGear = 260 * S;
    const rVis = 276 * S;

    const activeQ = st.activeQuadrant || 0;
    const search = Boolean(st.searchActive);
    const spans = dynamicQuadrantSpans(activeQ);
    const actSpan = spans[activeQ];
    const offsets = st.dislocationOffsets || [0, 0, 0, 0];
    const actOff = search ? 0 : (offsets[activeQ] || 0) * S;
    const actVec = quadrantVector(activeQ);
    const dcx = cx + actVec.x * actOff;
    const dcy = cy + actVec.y * actOff;
    const orbit = st.orbit || { gearA: 0, cdA: 0, cdB: 0, pulse: 0 };

    // ── LAYER 1: 360-DEGREE PERIMETER AUDIO VISUALIZER (120 KINETIC BARS) ───────────────────────
    if (st.visualizer360) {
        const bins = resampleSpectrum360(st.spectrum, 120);
        const n = bins.length;
        ctx.lineCap = "butt";
        for (let i = 0; i < n; i++) {
            const rad = (i / n) * TAU;
            const v = bins[i];
            const isMajor = (i % 5 === 0);
            const barLen = (isMajor ? 5 : 2.5) * S + v * 46 * S;
            const p0 = polarToXY(cx, cy, rVis, rad);
            const p1 = polarToXY(cx, cy, rVis + barLen, rad);

            // Upper hemisphere clusters cool/nominal; lower hemisphere bursts vermilion/signal on bass
            const sinA = Math.sin(rad);
            let barCol = rgba(col.hairline, (isMajor ? 0.42 : 0.22) * ap);
            if (v > 0.04) {
                if (sinA > 0.15) barCol = v > 0.65 ? col.signal : rgba(col.warning, 0.55 + v * 0.45);
                else barCol = v > 0.65 ? col.nominal : rgba(col.textSecondary, 0.45 + v * 0.55);
            }
            ctx.strokeStyle = barCol;
            ctx.lineWidth = (v > 0.08 ? 2.2 : 1.1) * Math.max(0.85, sc);
            ctx.beginPath();
            ctx.moveTo(p0.x, p0.y);
            ctx.lineTo(p1.x, p1.y);
            ctx.stroke();
        }
    }

    // ── LAYER 2: OUTER ORBITAL MECHANICAL GEAR RING ─────────────────────────────────────────────
    ctx.save();
    ctx.strokeStyle = rgba(col.hairline, 0.34 * ap);
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.arc(cx, cy, rGear, 0, TAU);
    ctx.stroke();

    // 36 machined orbital gear teeth rotating subtly with inertia / playback
    const teeth = 36;
    ctx.beginPath();
    for (let i = 0; i < teeth; i++) {
        const rad = orbit.gearA + (i / teeth) * TAU;
        const p0 = polarToXY(cx, cy, rGear - 4 * S, rad);
        const p1 = polarToXY(cx, cy, rGear + (i % 3 === 0 ? 5 : 2.5) * S, rad);
        ctx.moveTo(p0.x, p0.y);
        ctx.lineTo(p1.x, p1.y);
    }
    ctx.strokeStyle = rgba(col.hairline, 0.38 * ap);
    ctx.lineWidth = 1.2;
    ctx.stroke();

    // 4 heavy mechanical clamp arcs on cardinal axes
    for (let k = 0; k < 4; k++) {
        const a = k * Math.PI * 0.5 + orbit.gearA * 0.25;
        ctx.beginPath();
        ctx.arc(cx, cy, rGear + 1.5 * S, a - 0.11, a + 0.11, false);
        ctx.strokeStyle = rgba(col.signal, 0.55 * ap);
        ctx.lineWidth = Math.max(2, lw * 1.4);
        ctx.stroke();
    }
    ctx.restore();

    // ── LAYER 3: 3D LAYERED MATTE CARBON CHASSIS DISC + RECESSED TRACK BED ──────────────────────
    // Subtle outer elevation drop halo
    const halo = ctx.createRadialGradient(cx, cy, rDisc * 0.85, cx, cy, rDisc + 18 * S);
    halo.addColorStop(0, rgba(col.base, 0.55 * ap));
    halo.addColorStop(1, rgba(col.base, 0));
    ctx.beginPath();
    ctx.arc(cx, cy, rDisc + 18 * S, 0, TAU);
    ctx.fillStyle = halo;
    ctx.fill();

    // Main matte carbon chassis disc
    ctx.beginPath();
    ctx.arc(cx, cy, rDisc, 0, TAU);
    ctx.fillStyle = rgba(col.base, bgOp * ap);
    ctx.fill();
    ctx.strokeStyle = rgba(col.hairline, 0.65 * ap);
    ctx.lineWidth = lw;
    ctx.stroke();

    // Inner recessed metallic dial bed (depth step)
    ctx.beginPath();
    ctx.arc(cx, cy, rTrackIn + 56 * S, 0, TAU);
    ctx.fillStyle = rgba(col.surface, 0.26 * ap);
    ctx.fill();
    ctx.strokeStyle = rgba(col.hairline, 0.25 * ap);
    ctx.lineWidth = 1;
    ctx.stroke();

    // Fine 10° vernier ticks around the chassis rim
    ctx.strokeStyle = rgba(col.hairline, 0.24 * ap);
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (let deg = 0; deg < 360; deg += 10) {
        const major = (deg % 30 === 0);
        const rad = deg * DEG;
        const p0 = polarToXY(cx, cy, rDisc - (major ? 8 : 3.5) * S, rad);
        const p1 = polarToXY(cx, cy, rDisc - 1 * S, rad);
        ctx.moveTo(p0.x, p0.y);
        ctx.lineTo(p1.x, p1.y);
    }
    ctx.stroke();

    // ── LAYER 4: PHYSICAL DISLOCATION SLIDE ACTUATOR RAILS ──────────────────────────────────────
    if (!search && actOff > 2) {
        const perpX = -actVec.y;
        const perpY = actVec.x;
        // Twin hydraulic mechanical guide rails under the dislocated deck
        for (const side of [-1, 1]) {
            const ox = perpX * 22 * S * side;
            const oy = perpY * 22 * S * side;
            const p0 = polarToXY(cx + ox, cy + oy, rCore + 6 * S, actVec.rad);
            const p1 = polarToXY(dcx + ox, dcy + oy, rTrackIn + 6 * S, actVec.rad);
            ctx.strokeStyle = rgba(col.signal, 0.72 * ap);
            ctx.lineWidth = Math.max(1.5, lw);
            ctx.beginPath();
            ctx.moveTo(p0.x, p0.y);
            ctx.lineTo(p1.x, p1.y);
            ctx.stroke();
        }
        // Center hydraulic actuator spine + piston notch ticks
        const sp0 = polarToXY(cx, cy, rCore + 4 * S, actVec.rad);
        const sp1 = polarToXY(dcx, dcy, rTrackIn - 2 * S, actVec.rad);
        ctx.strokeStyle = rgba(col.hairline, 0.7 * ap);
        ctx.lineWidth = 1;
        ctx.beginPath();
        ctx.moveTo(sp0.x, sp0.y);
        ctx.lineTo(sp1.x, sp1.y);
        ctx.stroke();
        for (let t = 0.2; t <= 0.85; t += 0.2) {
            const tx = sp0.x + (sp1.x - sp0.x) * t;
            const ty = sp0.y + (sp1.y - sp0.y) * t;
            ctx.strokeStyle = col.signal;
            ctx.beginPath();
            ctx.moveTo(tx - perpX * 6 * S, ty - perpY * 6 * S);
            ctx.lineTo(tx + perpX * 6 * S, ty + perpY * 6 * S);
            ctx.stroke();
        }
    }

    // ── LAYER 5: INACTIVE QUADRANT COMPACT TABS (3 × 70°) ───────────────────────────────────────
    for (let q = 0; q < 4; q++) {
        const sp = spans[q];
        const isAct = !search && q === activeQ;
        const gap = 0.03;
        if (!isAct && !search) {
            const qOff = (offsets[q] || 0) * S;
            const qVec = quadrantVector(q);
            const qx = cx + qVec.x * qOff;
            const qy = cy + qVec.y * qOff;
            ctx.beginPath();
            ctx.arc(qx, qy, rTrackIn - 4 * S, sp.start + gap, sp.end - gap, false);
            ctx.arc(qx, qy, rCore + 8 * S, sp.end - gap, sp.start + gap, true);
            ctx.closePath();
            ctx.fillStyle = rgba(col.surface, 0.44 * ap);
            ctx.fill();
            ctx.strokeStyle = rgba(col.hairline, 0.36 * ap);
            ctx.lineWidth = 1;
            ctx.stroke();

            // Quiet outer perimeter arc for inactive sector
            ctx.beginPath();
            ctx.arc(qx, qy, 166 * S, sp.start + gap, sp.end - gap, false);
            ctx.strokeStyle = rgba(col.hairline, 0.18 * ap);
            ctx.lineWidth = 1;
            ctx.stroke();
        }
    }

    // ── LAYER 6: DISLOCATED ACTIVE DECK + WEDGES + BLUEPRINT LEADERS ────────────────────────────
    if (!search) {
        // Dislocated deck backing shadow & 3D beveled chassis arc
        ctx.beginPath();
        ctx.arc(dcx, dcy, rOuter + 6 * S, actSpan.start - 0.02, actSpan.end + 0.02, false);
        ctx.arc(dcx, dcy, rCore + 6 * S, actSpan.end + 0.02, actSpan.start - 0.02, true);
        ctx.closePath();
        ctx.fillStyle = rgba(col.base, 0.90 * ap);
        ctx.fill();
        ctx.strokeStyle = rgba(col.signal, 0.65 * ap);
        ctx.lineWidth = lw;
        ctx.stroke();

        // Inner bright mechanical rail on dislocated deck
        ctx.beginPath();
        ctx.arc(dcx, dcy, rTrackIn - 4 * S, actSpan.start + 0.02, actSpan.end - 0.02, false);
        ctx.strokeStyle = col.signal;
        ctx.lineWidth = Math.max(1.8, lw * 1.2);
        ctx.stroke();
    }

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
        const wcx = wd.dcx !== undefined ? wd.dcx : dcx;
        const wcy = wd.dcy !== undefined ? wd.dcy : dcy;
        // Active wedge slides +6px further outward on focus for mechanical tactility
        const extrude = isSel ? 7 * S : 0;

        ctx.beginPath();
        ctx.arc(wcx, wcy, rOuter + extrude, wd.start, wd.end, false);
        ctx.arc(wcx, wcy, rTrackIn, wd.end, wd.start, true);
        ctx.closePath();
        ctx.fillStyle = isSel
            ? rgba(accentCol, isWall ? 0.24 * ap : 0.22 * ap)
            : rgba(col.surface, isWall ? 0.48 * ap : 0.72 * ap);
        ctx.fill();
        ctx.strokeStyle = isSel ? rgba(accentCol, 0.95 * ap) : rgba(col.hairline, 0.48 * ap);
        ctx.lineWidth = isSel ? Math.max(1.5, lw) : 1;
        ctx.stroke();

        // Dual-bevel inner inset hairline on selected wedge
        if (isSel) {
            ctx.beginPath();
            ctx.arc(wcx, wcy, rOuter + extrude - 4 * S, wd.start + 0.02, wd.end - 0.02, false);
            ctx.strokeStyle = rgba(accentCol, 0.55 * ap);
            ctx.lineWidth = 1;
            ctx.stroke();

            ctx.beginPath();
            ctx.arc(wcx, wcy, rOuter + extrude + 1.5, wd.start, wd.end, false);
            ctx.strokeStyle = accentCol;
            ctx.lineWidth = Math.max(2.2, lw * 1.5);
            ctx.stroke();
        }

        // CI / active status pulse dot inside inner wedge corner
        if (!search && (item.ciStatus || item.nominal || item.alert)) {
            const dotPt = polarToXY(wcx, wcy, rTrackIn + 10 * S, wd.mid);
            const pulseA = 0.65 + 0.35 * Math.sin(orbit.pulse);
            ctx.beginPath();
            ctx.arc(dotPt.x, dotPt.y, 3.2 * S, 0, TAU);
            ctx.fillStyle = item.alert ? col.warning : (item.nominal ? rgba(col.nominal, pulseA) : col.signal);
            ctx.fill();
        }

        // 45° Engineering Blueprint Elbow Leader (p0 → p1 → p2)
        if (bl > 0.45) {
            const p0 = polarToXY(wcx, wcy, rOuter + extrude + 4 * S, wd.mid);
            ctx.strokeStyle = isSel ? accentCol : rgba(col.hairline, 0.48 * ap);
            ctx.lineWidth = isSel ? Math.max(1.5, lw) : 1;
            ctx.beginPath();
            ctx.moveTo(p0.x, p0.y);
            ctx.lineTo(wd.p1x, wd.p1y);
            ctx.lineTo(wd.p2x, wd.p2y);
            ctx.stroke();

            ctx.fillStyle = isSel ? accentCol : rgba(col.muted, 0.75 * ap);
            ctx.fillRect(p0.x - 1.5, p0.y - 1.5, 3, 3);
        }
    }

    // ── LAYER 7: PURPOSE-BUILT SECTOR INSTRUMENTS ON THE DISLOCATED DECK ────────────────────────
    if (!search && bl > 0.5) {
        const a0 = actSpan.start + 0.10;
        const a1 = actSpan.end - 0.10;
        const aMid = (a0 + a1) * 0.5;

        // Q0 — GIT // REPOS: 14-day commit activity sparkline along the dislocated inner track
        if (st.activeMode === "projects-github" && st.sparkValues && st.sparkValues.length >= 2) {
            const pts = sparklinePoints(dcx, dcy, rCore + 10 * S, 22 * S, a0 + 0.04, a1 - 0.04, st.sparkValues);
            ctx.strokeStyle = col.nominal;
            ctx.lineWidth = Math.max(1.5, lw);
            ctx.beginPath();
            for (let i = 0; i < pts.length; i++) {
                if (i === 0) ctx.moveTo(pts[i].x, pts[i].y);
                else ctx.lineTo(pts[i].x, pts[i].y);
            }
            ctx.stroke();
            for (let i = 0; i < pts.length; i++) {
                if (pts[i].value > 0.08) {
                    ctx.fillStyle = pts[i].value > 0.65 ? col.signal : col.nominal;
                    ctx.fillRect(pts[i].x - 1.8, pts[i].y - 1.8, 3.6, 3.6);
                }
            }
        }

        // Q1 — QUICK // SYS: Concentric Dual Draggable Radial Arc Sliders (VOL outer + BRI inner)
        if (st.activeMode === "quick-settings") {
            const rVol = (rCore + 28 * S);
            const rBri = (rCore + 14 * S);
            const volFrac = clamp(st.volume || 0, 0, 1);
            const briFrac = clamp(st.brightness !== undefined ? st.brightness : 1, 0, 1);

            // Outer concentric arc: VOLUME
            const vThumb = a0 + (a1 - a0) * volFrac;
            ctx.beginPath(); ctx.arc(dcx, dcy, rVol, a0, a1, false);
            ctx.strokeStyle = rgba(col.elevated, 0.95); ctx.lineWidth = 6.5 * S; ctx.stroke();
            ctx.beginPath(); ctx.arc(dcx, dcy, rVol, a0, vThumb, false);
            ctx.strokeStyle = st.muted ? col.warning : col.signal; ctx.lineWidth = 6.5 * S; ctx.stroke();
            const vp = polarToXY(dcx, dcy, rVol, vThumb);
            ctx.beginPath(); ctx.arc(vp.x, vp.y, 5 * S, 0, TAU);
            ctx.fillStyle = col.text; ctx.fill();
            ctx.strokeStyle = col.base; ctx.lineWidth = 1.5; ctx.stroke();

            // Inner concentric arc: BRIGHTNESS
            const bThumb = a0 + (a1 - a0) * briFrac;
            ctx.beginPath(); ctx.arc(dcx, dcy, rBri, a0, a1, false);
            ctx.strokeStyle = rgba(col.elevated, 0.92); ctx.lineWidth = 5.5 * S; ctx.stroke();
            ctx.beginPath(); ctx.arc(dcx, dcy, rBri, a0, bThumb, false);
            ctx.strokeStyle = col.nominal; ctx.lineWidth = 5.5 * S; ctx.stroke();
            const bp = polarToXY(dcx, dcy, rBri, bThumb);
            ctx.beginPath(); ctx.arc(bp.x, bp.y, 4.5 * S, 0, TAU);
            ctx.fillStyle = col.text; ctx.fill();
            ctx.strokeStyle = col.base; ctx.lineWidth = 1.5; ctx.stroke();
        }

        // Q2 — MEDIA // MPRIS: Playback progress ring + multi-segment radial equalizer fins
        if (st.activeMode === "music") {
            const prog = st.musicProgress !== undefined ? clamp(st.musicProgress, 0, 1) : 0;
            const rProg = rCore + 10 * S;
            ctx.beginPath(); ctx.arc(dcx, dcy, rProg, a0, a1, false);
            ctx.strokeStyle = rgba(col.elevated, 0.8); ctx.lineWidth = 3 * S; ctx.stroke();
            if (prog > 0.005) {
                ctx.beginPath(); ctx.arc(dcx, dcy, rProg, a0, a0 + (a1 - a0) * prog, false);
                ctx.strokeStyle = col.signal; ctx.lineWidth = 3 * S; ctx.stroke();
            }
            const spec = st.spectrum || [];
            if (spec.length > 0 && st.showSpectrum) {
                const n = Math.min(28, spec.length);
                for (let i = 0; i < n; i++) {
                    const v = clamp(Number(spec[i]) || 0, 0, 1);
                    if (v < 0.03) continue;
                    const rad = a0 + (a1 - a0) * (i / Math.max(1, n - 1));
                    // Multi-segment equalizer fins pushing outside the dislocated outer rim on transients
                    const segs = Math.max(1, Math.round(v * 6));
                    for (let sg = 0; sg < segs; sg++) {
                        const r0 = rOuter + (8 + sg * 6) * S;
                        const r1 = r0 + 4 * S;
                        const p0 = polarToXY(dcx, dcy, r0, rad);
                        const p1 = polarToXY(dcx, dcy, r1, rad);
                        ctx.strokeStyle = sg >= 4 ? col.signal : (sg >= 2 ? col.warning : col.nominal);
                        ctx.lineWidth = 2.4 * Math.max(0.85, sc);
                        ctx.beginPath(); ctx.moveTo(p0.x, p0.y); ctx.lineTo(p1.x, p1.y); ctx.stroke();
                    }
                }
            }
        }

        // Q3 — WALL // THEME: 5 live Matugen swatch dots orbiting inside the dislocated carriage track
        if (st.activeMode === "wallpapers-theme" && st.swatches && st.swatches.length > 0) {
            const sw = st.swatches;
            const rDot = (rCore + rTrackIn - 4 * S) * 0.5;
            const spanSw = Math.min(1.45, (a1 - a0) * 0.72);
            const swStart = aMid - spanSw * 0.5;
            // Orbital trajectory hairline
            ctx.beginPath();
            ctx.arc(dcx, dcy, rDot, swStart - 0.08, swStart + spanSw + 0.08, false);
            ctx.strokeStyle = rgba(col.hairline, 0.5 * ap);
            ctx.lineWidth = 1;
            ctx.stroke();

            for (let i = 0; i < sw.length; i++) {
                const u = sw.length === 1 ? 0.5 : i / (sw.length - 1);
                const rad = swStart + spanSw * u;
                const pt = polarToXY(dcx, dcy, rDot, rad);
                ctx.beginPath();
                ctx.arc(pt.x, pt.y, 7.5 * S, 0, TAU);
                ctx.fillStyle = sw[i];
                ctx.fill();
                ctx.strokeStyle = rgba(col.text, 0.78 * ap);
                ctx.lineWidth = 1.2;
                ctx.stroke();
            }
        }
    }

    // ── LAYER 8: CENTER OPTICAL CD HUB (COUNTER-ROTATING RINGS + RETICLE) ───────────────────────
    // Counter-rotating optical CD rings around core perimeter
    ctx.strokeStyle = rgba(col.hairline, 0.45 * ap);
    ctx.lineWidth = 1;
    for (let k = 0; k < 3; k++) {
        const a = orbit.cdA + k * (TAU / 3);
        ctx.beginPath();
        ctx.arc(cx, cy, rCore + 4 * S, a, a + 0.65, false);
        ctx.stroke();
    }
    ctx.strokeStyle = rgba(col.signal, 0.48 * ap);
    for (let k = 0; k < 2; k++) {
        const a = orbit.cdB + k * Math.PI;
        ctx.beginPath();
        ctx.arc(cx, cy, rCore + 7 * S, a, a + 0.42, false);
        ctx.stroke();
    }

    // Reticle snap marker
    const retRad = st.reticleAngle !== undefined ? st.reticleAngle : actSpan.mid;
    const rp0 = polarToXY(cx, cy, rCore - 5 * S, retRad);
    const rp1 = polarToXY(cx, cy, rCore + 10 * S, retRad);
    ctx.strokeStyle = col.signal;
    ctx.lineWidth = Math.max(2, lw * 1.3);
    ctx.beginPath(); ctx.moveTo(rp0.x, rp0.y); ctx.lineTo(rp1.x, rp1.y); ctx.stroke();

    // Center hub core disc
    ctx.beginPath();
    ctx.arc(cx, cy, rCore, 0, TAU);
    ctx.fillStyle = rgba(col.base, 0.97 * ap);
    ctx.fill();
    ctx.strokeStyle = search ? col.signal : rgba(col.hairline, 0.9 * ap);
    ctx.lineWidth = search ? Math.max(1.8, lw) : lw;
    ctx.stroke();
}
