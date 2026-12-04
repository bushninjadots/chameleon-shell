.pragma library
// PenWheel — notch accounting for the pen surfaces' wheel handlers (HubSlider, ReactorDialHit, RelayBanks, RelaySlider,
// RelayRailBanks). A mouse notch is 120 units of angleDelta; touchpads and hi-res wheels send many small deltas, and
// pixel-only events carry 0. Without this, one swipe fires a step per event and a 0 delta read as "down".
//   const r = PenWheel.take(area.acc, wheel); area.acc = r.acc; if (r.steps) …   (steps > 0 = wheel up / away)
function delta(wheel) {
    var d = wheel && wheel.angleDelta ? (wheel.angleDelta.y || wheel.angleDelta.x) : 0
    return Number(d) || 0
}
function take(acc, wheel) {
    var a = (Number(acc) || 0) + delta(wheel)
    var n = a >= 120 ? Math.floor(a / 120) : a <= -120 ? -Math.floor(-a / 120) : 0
    return { acc: a - n * 120, steps: n }
}
