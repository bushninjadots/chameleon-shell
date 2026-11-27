// polarMotion.mjs — mechanical motion curves for RadialHub (mirrors circuitMotion.mjs style).
//   • OutQuint heavy angular friction (zero bounce) for wheel spin
//   • OutCubic (95ms) reticle snap for selections
//   • OutExpo (180ms) radial aperture reveal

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

// Create an angular inertia state for wheel spinning (heavy OutQuint damping, zero overshoot)
export function createWheelState() {
    return { angle: 0, startAngle: 0, targetAngle: 0, elapsed: 1, duration: 0.36, active: false };
}

export function kickWheel(state, deltaAngle) {
    const target = state.targetAngle + deltaAngle;
    return {
        angle: state.angle,
        startAngle: state.angle,
        targetAngle: target,
        elapsed: 0,
        duration: 0.34,
        active: true
    };
}

export function stepWheel(state, dt) {
    if (!state.active) return state;
    const elapsed = state.elapsed + dt;
    const u = clamp(elapsed / state.duration, 0, 1);
    const e = easeOutQuint(u);
    const angle = state.startAngle + (state.targetAngle - state.startAngle) * e;
    const done = u >= 1;
    return {
        angle: done ? state.targetAngle : angle,
        startAngle: state.startAngle,
        targetAngle: state.targetAngle,
        elapsed: elapsed,
        duration: state.duration,
        active: !done
    };
}

// 95ms OutCubic reticle snap toward target angle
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
    return {
        angle: done ? state.targetAngle : angle,
        startAngle: state.startAngle,
        targetAngle: state.targetAngle,
        elapsed: elapsed,
        duration: state.duration,
        active: !done
    };
}

// 180ms OutExpo aperture progress (0..1)
export function stepAperture(t, opening, dt) {
    const dur = 0.18;
    const next = clamp(t + (opening ? dt : -dt) / dur, 0, 1);
    return { raw: next, eased: easeOutExpo(next), active: opening ? next < 1 : next > 0 };
}
