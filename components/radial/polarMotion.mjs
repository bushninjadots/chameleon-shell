// polarMotion.mjs — precision mechanical motion curves for RadialHub:
//   • OutQuint heavy angular friction (zero bounce) for wheel spin
//   • OutCubic (95ms) reticle snap
//   • OutCubic (110ms) active quadrant bloom
//   • OutExpo  (180ms) radial aperture reveal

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
    return { angle: 0, startAngle: 0, targetAngle: 0, elapsed: 1, duration: 0.34, active: false };
}

export function kickWheel(state, deltaAngle) {
    return {
        angle: state.angle,
        startAngle: state.angle,
        targetAngle: state.targetAngle + deltaAngle,
        elapsed: 0,
        duration: 0.34,
        active: true
    };
}

export function stepWheel(state, dt) {
    if (!state.active) return state;
    const elapsed = state.elapsed + dt;
    const u = clamp(elapsed / state.duration, 0, 1);
    const angle = state.startAngle + (state.targetAngle - state.startAngle) * easeOutQuint(u);
    const done = u >= 1;
    return { angle: done ? state.targetAngle : angle, startAngle: state.startAngle, targetAngle: state.targetAngle, elapsed: elapsed, duration: state.duration, active: !done };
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

// 110ms OutCubic quadrant bloom (0 -> 1 whenever active quadrant changes)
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
