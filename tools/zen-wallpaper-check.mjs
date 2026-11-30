import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { isAnimatedImage, isStaticImageBytes, isStaticWallpaper } from "../integrations/zen/wallpaper-policy.mjs";
import { autoTuning } from "../integrations/zen/wallpaper-tune.mjs";

const accepted = ["a.png", "a.JPG", "a.jpeg", "a.webp", "a.avif", "a.bmp", "/x/y/My Wallpaper.png"];
const rejected = ["a.gif", "a.GIF", "a.mp4", "a.webm", "a.mkv", "a.mov", "a.avi", "a.m4v", "a.ogv", "a.apng", "", null, undefined];

for (const path of accepted) assert.equal(isStaticWallpaper(path), true, `should accept ${path}`);
for (const path of rejected) assert.equal(isStaticWallpaper(path), false, `should reject ${path}`);

const dark = autoTuning(0.1, 0.05);
const bright = autoTuning(0.9, 0.8);
assert.ok(bright.dim > dark.dim, "bright wallpapers need more scrim");
assert.ok(bright.chrome >= dark.chrome, "bright wallpapers need at least as opaque chrome");
assert.ok(bright.blur > dark.blur, "busy wallpapers need more blur");
assert.ok(bright.panel >= 84 && bright.panel <= 96, "panel alpha stays in range");
assert.ok(dark.blur >= 0 && dark.blur <= 18, "blur stays in range");
assert.deepEqual(autoTuning(NaN, NaN), autoTuning(0.5, 0.2), "invalid metrics use the neutral default");

const ascii = text => [...text].map(ch => ch.charCodeAt(0));
const idat = [0, 0, 0, 0, ...ascii("IDAT"), 0, 0, 0, 0];
const actl = [0, 0, 0, 0, ...ascii("acTL"), 0, 0, 0, 0];
assert.equal(isAnimatedImage(Uint8Array.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, ...idat])), false);
assert.equal(isAnimatedImage(Uint8Array.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, ...actl, ...idat])), true);
assert.equal(isAnimatedImage(Uint8Array.from([0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 0, 0, 0, 0, 0, 0])), true);
const webp = (flags) => Uint8Array.from([...ascii("RIFF"), 0, 0, 0, 0, ...ascii("WEBP"), ...ascii("VP8X"), 10, 0, 0, 0, flags, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
assert.equal(isAnimatedImage(webp(0x02)), true);
assert.equal(isAnimatedImage(webp(0x00)), false);
assert.equal(isAnimatedImage(Uint8Array.from([0, 0, 0, 24, ...ascii("ftyp"), ...ascii("avis"), 0, 0, 0, 0])), true);
assert.equal(isAnimatedImage(Uint8Array.from([0, 0, 0, 24, ...ascii("ftyp"), ...ascii("avif"), 0, 0, 0, 0])), false);
assert.equal(isAnimatedImage(null), false);

assert.equal(isStaticImageBytes(Uint8Array.from([0xff, 0xd8, 0xff, 0, 0, 0, 0, 0, 0, 0, 0, 0])), true);
assert.equal(isStaticImageBytes(Uint8Array.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 0])), true);
assert.equal(isStaticImageBytes(webp(0x00)), true);
assert.equal(isStaticImageBytes(Uint8Array.from([0, 0, 0, 24, ...ascii("ftyp"), ...ascii("avif"), 0, 0, 0, 0])), true);
assert.equal(isStaticImageBytes(Uint8Array.from([0, 0, 0, 24, ...ascii("ftyp"), ...ascii("isom"), 0, 0, 0, 0])), false);
assert.equal(isStaticImageBytes(Uint8Array.from(ascii("not an image"))), false);

// Module-link guard: every named import the picker takes from wallpaper.sys must be exported.
const sys = readFileSync(new URL("../integrations/zen/wallpaper.sys.mjs", import.meta.url), "utf8");
const picker = readFileSync(new URL("../integrations/zen/wallpaper-picker.sys.mjs", import.meta.url), "utf8");
const exported = new Set([...sys.matchAll(/export (?:async )?function (\w+)/g)].map(m => m[1]));
const block = picker.match(/import \{([\s\S]*?)\} from "\.\/wallpaper\.sys\.mjs"/);
assert.ok(block, "picker imports wallpaper.sys");
for (const name of block[1].split(",").map(s => s.trim()).filter(Boolean))
  assert.ok(exported.has(name), `wallpaper.sys exports ${name}`);
assert.ok(sys.includes("export function installChromePlate"), "statusbar import is exported");
assert.ok(sys.includes("export async function wallpapers"), "picker library import is exported");

console.log(`WallpaperPolicy: ${accepted.length + rejected.length + 24} assertions passed`);
