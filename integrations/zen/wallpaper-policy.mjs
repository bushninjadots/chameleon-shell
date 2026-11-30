// Static-only wallpaper policy shared by the Zen integration.
// Animated images and video are intentionally unsupported: they cost decode/CPU, loop forever behind text,
// and break the "dimmed still plate" readability model.
export const STATIC_IMAGE = /\.(?:avif|bmp|jpe?g|png|webp)$/i;
export const ANIMATED_OR_VIDEO = /\.(?:gif|apng|mp4|m4v|webm|mkv|mov|avi|ogv|wmv|flv)$/i;

export function isStaticWallpaper(path) {
    return typeof path === "string" && STATIC_IMAGE.test(path) && !ANIMATED_OR_VIDEO.test(path);
}

// Content check for still extensions that can hide animation (APNG, animated WebP, animated AVIF, GIF).
// `bytes` is a Uint8Array; only the header/chunk table is inspected.
export function isStaticImageBytes(bytes) {
    if (!bytes || bytes.length < 12) return false;
    const b = bytes;
    if (b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return true; // JPEG
    if (b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4e && b[3] === 0x47) return true; // PNG/APNG
    if (b[0] === 0x42 && b[1] === 0x4d) return true; // BMP
    if (b[0] === 0x52 && b[1] === 0x49 && b[2] === 0x46 && b[3] === 0x46 &&
        b[8] === 0x57 && b[9] === 0x45 && b[10] === 0x42 && b[11] === 0x50) return true; // WebP
    if (b[4] === 0x66 && b[5] === 0x74 && b[6] === 0x79 && b[7] === 0x70) {
        const brand = String.fromCharCode(b[8], b[9], b[10], b[11]);
        return brand === "avif" || brand === "avis"; // AVIF still or sequence
    }
    return false;
}

export function isAnimatedImage(bytes) {
    if (!bytes || bytes.length < 12) return false;
    const b = bytes;

    if (b[0] === 0x47 && b[1] === 0x49 && b[2] === 0x46) return true; // GIF8

    // PNG: an acTL chunk before IDAT means APNG.
    if (b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4e && b[3] === 0x47) {
        let i = 8;
        while (i + 8 <= b.length) {
            const len = ((b[i] << 24) | (b[i + 1] << 16) | (b[i + 2] << 8) | b[i + 3]) >>> 0;
            const type = String.fromCharCode(b[i + 4], b[i + 5], b[i + 6], b[i + 7]);
            if (type === "acTL") return true;
            if (type === "IDAT") return false;
            if (len > b.length) break;
            i += 12 + len;
        }
        return false;
    }

    // WebP: ANIM chunk, or the VP8X animation flag.
    if (b[0] === 0x52 && b[1] === 0x49 && b[2] === 0x46 && b[3] === 0x46 &&
        b[8] === 0x57 && b[9] === 0x45 && b[10] === 0x42 && b[11] === 0x50) {
        let i = 12;
        while (i + 8 <= b.length) {
            const type = String.fromCharCode(b[i], b[i + 1], b[i + 2], b[i + 3]);
            const len = b[i + 4] | (b[i + 5] << 8) | (b[i + 6] << 16) | (b[i + 7] << 24);
            if (type === "ANIM") return true;
            if (type === "VP8X" && i + 8 < b.length && (b[i + 8] & 0x02)) return true;
            if (len < 0) break;
            i += 8 + len + (len & 1);
        }
        return false;
    }

    // ISO BMFF: `avis` is the animated AVIF major/compatible brand.
    if (b[4] === 0x66 && b[5] === 0x74 && b[6] === 0x79 && b[7] === 0x70) {
        const size = Math.min(b.length, ((b[0] << 24) | (b[1] << 16) | (b[2] << 8) | b[3]) >>> 0 || b.length);
        for (let i = 8; i + 4 <= size; i += 4) {
            if (String.fromCharCode(b[i], b[i + 1], b[i + 2], b[i + 3]) === "avis") return true;
        }
    }
    return false;
}
