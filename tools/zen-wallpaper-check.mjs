import assert from "node:assert/strict";
import { isStaticWallpaper } from "../integrations/zen/wallpaper-policy.mjs";

const accepted = ["a.png", "a.JPG", "a.jpeg", "a.webp", "a.avif", "a.bmp", "/x/y/My Wallpaper.png"];
const rejected = ["a.gif", "a.GIF", "a.mp4", "a.webm", "a.mkv", "a.mov", "a.avi", "a.m4v", "a.ogv", "a.apng", "", null, undefined];

for (const path of accepted) assert.equal(isStaticWallpaper(path), true, `should accept ${path}`);
for (const path of rejected) assert.equal(isStaticWallpaper(path), false, `should reject ${path}`);

console.log(`WallpaperPolicy: ${accepted.length + rejected.length} assertions passed`);
