// polarMotion.mjs — CHAM-20 multi-force kinetic solver:
//   • Rotary scroll inertia (OutQuint heavy angular friction)
//   • Spring-damper physical quadrant dislocation (stiffness=180, damping=15, mass=1)
//   • Counter-rotating optical CD & orbital gear ring motion
//   • OutCubic reticle snap + OutCubic bloom + OutExpo aperture reveal

import { clamp, angleDiff } from "./polarMath.mjs";

export function easeOutQuint(t) {
    const u = 1 - clamp(t, 0, 1);
    return 1 - u * u * u * u * u;
}

export function easeOutCubic(t) {
    const u = 1 - clamp(t, 0, 1);
    return 1 - u * u * u;
}

export function easeOutExpo(t) {
    const c = clamp(t, 0, 1);
    return c >= 1 ? 1 : 1 - Math.pow(2, -10 * c);
}

export function createWheelState() {
    return { angle: 0, startAngle: 0, targetAngle: 0, elapsed: 1, duration: 0.36, velocity: 0, active: false };
}

export function kickWheel(state, deltaAngle) {
    return {
        angle: state.angle,
        startAngle: state.angle,
        targetAngle: state.targetAngle + deltaAngle,
        elapsed: 0,
        duration: 0.36,
        velocity: deltaAngle * 4.2,
        active: true
    };
}

export function stepWheel(state, dt) {
    if (!state.active) return state;
    const elapsed = state.elapsed + dt;
    const u = clamp(elapsed / state.duration, 0, 1);
    const prev = state.angle;
    const angle = state.startAngle + (state.targetAngle - state.startAngle) * easeOutQuint(u);
    const vel = dt > 0 ? (angle - prev) / dt : 0;
    const done = u >= 1;
    return {
        angle: done ? state.targetAngle : angle,
        startAngle: state.startAngle,
        targetAngle: state.targetAngle,
        elapsed: elapsed,
        duration: state.duration,
        velocity: done ? 0 : vel,
        active: !done
    };
}

export function createReticle(initialAngle) {
    return { angle: initialAngle, startAngle: initialAngle, targetAngle: initialAngle, elapsed: 1, duration: 0.095, active: false };
}

export function snapReticle(state, targetAngle) {
    const diff = angleDiff(state.angle, targetAngle);
    return {
        angle: state.angle,
        startAngle: state.angle,
        targetAngle: state.angle + diff,
        elapsed: 0,
        duration: 0.095,
        active: Math.abs(diff) > 0.002
    };
}

export function stepReticle(state, dt) {
    if (!state.active) return state;
    const elapsed = state.elapsed + dt;
    const u = clamp(elapsed / state.duration, 0, 1);
    const angle = state.startAngle + (state.targetAngle - state.startAngle) * easeOutCubic(u);
    const done = u >= 1;
    return { angle: done ? state.targetAngle : angle, startAngle: state.startAngle, targetAngle: state.targetAngle, elapsed: elapsed, duration: state.duration, active: !done };
}

// 110ms OutCubic quadrant bloom
export function createBloom() {
    return { raw: 1, eased: 1, active: false };
}

export function triggerBloom() {
    return { raw: 0.15, eased: easeOutCubic(0.15), active: true };
}

export function stepBloom(state, dt) {
    if (!state.active) return state;
    const raw = clamp(state.raw + dt / 0.11, 0, 1);
    const done = raw >= 1;
    return { raw: raw, eased: easeOutCubic(raw), active: !done };
}

// 180ms OutExpo radial aperture reveal
export function stepAperture(t, opening, dt) {
    const next = clamp(t + (opening ? dt : -dt) / 0.18, 0, 1);
    return { raw: next, eased: easeOutExpo(next), active: opening ? next < 1 : next > 0 };
}

// Spring-damper physical quadrant dislocation (stiffness=180, damping=15, mass=1)
export function createDislocation() {
    return { offsets: [0, 0, 0, 0], velocities: [0, 0, 0, 0], active: false };
}

export function stepDislocation(state, activeQ, targetPx, dt, searchActive) {
    const k = 180.0;
    const c = 15.0;
    const stepDt = Math.min(dt, 0.032);
    const nextOff = [0, 0, 0, 0];
    const nextVel = [0, 0, 0, 0];
    let anyActive = false;

    for (let q = 0; q < 4; q++) {
        const tgt = (!searchActive && q === activeQ) ? targetPx : 0;
        const x = state.offsets[q] || 0;
        const v = state.velocities[q] || 0;
        const acc = k * (tgt - x) - c * v;
        let v1 = v + acc * stepDt;
        let x1 = x + v1 * stepDt;
        if (Math.abs(tgt - x1) < 0.12 && Math.abs(v1) < 0.25) {
            x1 = tgt;
            v1 = 0;
        } else {
            anyActive = true;
        }
        nextOff[q] = x1;
        nextVel[q] = v1;
    }
    return { offsets: nextOff, velocities: nextVel, active: anyActive };
}

// Counter-rotating optical CD & outer mechanical gear angles
export function createOrbitState() {
    return { gearA: 0, cdA: 0, cdB: 0, pulse: 0 };
}

export function stepOrbit(state, playing, wheelVel, dt) {
    const w = wheelVel || 0;
    const spin = playing ? 0.55 : 0;
    return {
        gearA: state.gearA + (w * 0.22 + spin * 0.18) * dt,
        cdA: state.cdA + (spin * 1.15 + w * 0.35) * dt,
        cdB: state.cdB - (spin * 0.85 + w * 0.25) * dt,
        pulse: (state.pulse + dt * 2.4) % (Math.PI * 2)
    };
}
