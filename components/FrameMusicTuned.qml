import QtQuick

// FrameMusicTuned — the swell with your settings (geometry.frameMusic) and the frame's own line and fill. The screen's frame
// (FrameMusicLayer) and the picture of it in Settings (FramePicture) are both one of these, so they cannot differ.
FrameMusicSwell {
    id: root
    required property var cfg
    required property BezelPaint frame
    fx.cfg: root.cfg
    lineColor: root.frame.rimColor
    lineWidth: root.frame.finish.borderWidth
    lineGlow: root.frame.finish.border === "glow"
    keyline: root.frame.keyline
    lineDepth: root.frame.lineDepth
    plateTop: root.frame.plateTop
    plateBottom: root.frame.plateBottom
    edges: Array.isArray(root.cfg.edges) && root.cfg.edges.length > 0 ? root.cfg.edges : ["top", "right", "bottom", "left"]
    depth: Number(root.cfg.depth ?? 142)
    span: Number(root.cfg.span ?? 1.0)
    position: Number(root.cfg.position ?? 0.5)
    taper: Number(root.cfg.taper ?? 0.0)
    join: String(root.cfg.join || "auto")
    cornerBlend: Number(root.cfg.cornerBlend ?? 0.62)
    flow: String(root.cfg.flow || "clockwise")
    material: String(root.cfg.material || "silk")
    shape: String(root.cfg.shape || "flow")
    effect: String(root.cfg.effect || "clean")
    effectStrength: Number(root.cfg.effectStrength ?? 0.38)
    colorMode: String(root.cfg.colorMode || "flow")
    colorSpeed: Number(root.cfg.colorSpeed ?? 0.35)
    profile: String(root.cfg.profile || "flat")
    accentStrength: Number(root.cfg.accentStrength ?? 0.7)
    bodyOpacity: Number(root.cfg.bodyOpacity ?? 0.32)
    crestStrength: Number(root.cfg.crestStrength ?? 0.9)
    glow: Number(root.cfg.glow ?? 0.52)
    glowSpread: Number(root.cfg.glowSpread ?? 0.48)
    audioRange: Number(root.cfg.audioRange ?? 0.78)
    thickness: Number(root.cfg.thickness ?? 0.22)
    detail: Number(root.cfg.detail ?? 0.42)
    bassDrive: Number(root.cfg.bassDrive ?? 0.88)
    trebleDrive: Number(root.cfg.trebleDrive ?? 0.68)
    transientStrength: Number(root.cfg.transientStrength ?? 0.9)
    beatGlow: Number(root.cfg.beatGlow ?? 0.64)
    compression: Number(root.cfg.compression ?? 0.12)
    sensitivity: Number(root.cfg.sensitivity ?? 1.0)
    idleMotion: Number(root.cfg.idleMotion ?? 0.14)
    idleMode: String(root.cfg.idleMode || "ambient")
    restPresence: Number(root.cfg.restPresence ?? 0.58)
    motionSpeed: Number(root.cfg.motionSpeed ?? 1.0)
    attack: Number(root.cfg.attack ?? 1.05)
    release: Number(root.cfg.release ?? 0.82)
    smoothing: Number(root.cfg.smoothing ?? 2)
    strength: Number(root.cfg.opacity ?? 0.92)
}
