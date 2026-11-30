// Pure readability policy for the Zen wallpaper plate. Kept free of browser globals so node can test it.
export function clamp(value, min, max) {
    return Math.min(max, Math.max(min, value));
}

export function autoTuning(luma, busy) {
    const l = clamp(Number.isFinite(Number(luma)) ? Number(luma) : 0.5, 0, 1);
    const b = clamp(Number.isFinite(Number(busy)) ? Number(busy) : 0.2, 0, 1);
    return {
        // A dark veil: brighter wallpapers need more of it, busy ones a little more still.
        dim: Math.round(clamp(30 + 40 * l + 12 * b, 30, 80)),
        // Blur is texture control, not contrast: only busy images get much of it.
        blur: Math.round(clamp((b - 0.12) * 70, 0, 18)),
        // Panels stay close to opaque; the scrim does the heavy lifting.
        panel: Math.round(clamp(84 + 12 * l + 4 * b, 84, 96)),
        // Chrome is the thinnest surface and needs the most opaque scrim on bright images.
        chrome: Math.round(clamp(60 + 30 * l + 6 * b, 60, 94))
    };
}
