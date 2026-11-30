// Static-only wallpaper policy shared by the Zen integration.
// Animated images and video are intentionally unsupported: they cost decode/CPU, loop forever behind text,
// and break the "dimmed still plate" readability model.
export const STATIC_IMAGE = /\.(?:avif|bmp|jpe?g|png|webp)$/i;
export const ANIMATED_OR_VIDEO = /\.(?:gif|apng|mp4|m4v|webm|mkv|mov|avi|ogv|wmv|flv)$/i;

export function isStaticWallpaper(path) {
    return typeof path === "string" && STATIC_IMAGE.test(path) && !ANIMATED_OR_VIDEO.test(path);
}
