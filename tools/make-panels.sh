#!/usr/bin/env bash
# Chameleon · tools/make-panels.sh <layout> <output> <img1> <img2> [img3 ...] [options]
# Composes tall/portrait pictures into a widescreen panel wallpaper at monitor resolution.
# Modes:
#   strips : crisp vertical rectangular panels separated by gaps
#   shards : angled diagonal shard panels separated by slanted seams
#   slice  : stepped/staggered vertical polyptych slices on dark ground
#   portal : crisp inset montage over a softened full-image backdrop
#   rails : staggered Japanese-inspired vertical rails with graphic caps
#   glitch : tall image strips with torn, stepped edges
#   editorial : narrow diagonal image ribbons with generous negative space
#   diamond : central image montage over a full-bleed image with a diamond frame
#   prism : layered, floating diagonal image planes
set -uo pipefail

usage() {
  cat << 'EOF'
Usage: make-panels.sh <layout> <output> <img1> <img2> [img3 ...] [options]
Options:
  --size WxH   Canvas size (default: auto from hyprctl monitors, fallback 1920x1080)
  --gap PX     Gap between panels in pixels (default: 12)
  --bg HEX     Background colour (default: #0b0d11)
  --angle DEG  Diagonal slant in degrees for 'shards', 'editorial', or 'prism' (default: 10)
  --border HEX|auto Subtle 1px panel frame accent (default: #1e2430; "none" disables)
EOF
}

[[ $# -ge 1 ]] || { usage >&2; exit 2; }
[[ "$1" == "-h" || "$1" == "--help" ]] && { usage; exit 0; }
[[ $# -ge 4 ]] || { usage >&2; exit 2; }

MODE="$1"; shift
OUT="$1"; shift

case "$MODE" in
  strips|shards|slice|portal|rails|glitch|editorial|diamond|prism) ;;
  *) echo "unknown mode '$MODE' (expected strips, shards, slice, portal, rails, glitch, editorial, diamond, or prism)" >&2; exit 2 ;;
esac

command -v magick >/dev/null 2>&1 || { echo "magick (ImageMagick) is required" >&2; exit 1; }

W=0; H=0; GAP=12; BG="#0b0d11"; ANGLE=10; BORDER="#1e2430"
INPUTS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --size)
      shift
      [[ "${1:-}" =~ ^([0-9]+)x([0-9]+)$ ]] || { echo "invalid --size WxH: ${1:-}" >&2; exit 2; }
      W="${BASH_REMATCH[1]}"; H="${BASH_REMATCH[2]}" ;;
    --gap) shift; GAP="${1:-12}" ;;
    --bg) shift; BG="${1:-#0b0d11}" ;;
    --angle) shift; ANGLE="${1:-10}" ;;
    --border) shift; BORDER="${1:-#1e2430}"; [[ "$BORDER" == "auto" ]] && BORDER="#1e2430" ;;
    *) INPUTS+=("$1") ;;
  esac
  shift
done

[[ ${#INPUTS[@]} -ge 2 ]] || { echo "need at least 2 input images" >&2; exit 2; }
for img in "${INPUTS[@]}"; do
  [[ -f "$img" ]] || { echo "missing input image: $img" >&2; exit 1; }
done

if [[ "$W" -le 0 || "$H" -le 0 ]]; then
  if command -v hyprctl >/dev/null 2>&1 && command -v python3 >/dev/null 2>&1; then
    read -r W H < <(hyprctl monitors -j 2>/dev/null | python3 -c '
import json, sys
try:
    ms = [m for m in json.load(sys.stdin) if not m.get("disabled")]
    m = next((x for x in ms if x.get("focused")), ms[0] if ms else {})
    print(int(m.get("width", 1920)), int(m.get("height", 1080)))
except Exception:
    print("1920 1080")' 2>/dev/null) || { W=1920; H=1080; }
  else
    W=1920; H=1080
  fi
fi

mkdir -p "$(dirname "$OUT")"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

python3 - "$MODE" "$OUT" "$W" "$H" "$GAP" "$BG" "$ANGLE" "$BORDER" "$TMP" "${INPUTS[@]}" << 'PY'
import math, os, subprocess, sys

mode, out, W, H, gap, bg, angle, border, tmp, *imgs = sys.argv[1:]
W, H, gap = int(W), int(H), max(0, int(gap))
angle = max(-35.0, min(35.0, float(angle)))
n = len(imgs)

def magick(args):
    r = subprocess.run(["magick"] + args, capture_output=True, text=True)
    if r.returncode != 0:
        sys.stderr.write(r.stderr or "magick failed\n")
        sys.exit(r.returncode)

# Base canvas
canvas = os.path.join(tmp, "canvas.png")
magick(["-size", f"{W}x{H}", f"xc:{bg}", canvas])

composite_cmd = [canvas]

if mode == "strips":
    usable = W - gap * (n - 1)
    pw = max(32, usable // n)
    x = max(0, (W - (pw * n + gap * (n - 1))) // 2)
    for idx, src in enumerate(imgs):
        w = pw if idx < n - 1 else (W - x)
        tile = os.path.join(tmp, f"tile_{idx}.png")
        args = [src + "[0]", "-auto-orient", "-resize", f"{w}x{H}^", "-gravity", "center", "-extent", f"{w}x{H}"]
        if border != "none":
            args += ["-shave", "1x1", "-bordercolor", border, "-border", "1"]
        args.append(tile)
        magick(args)
        composite_cmd += [tile, "-geometry", f"+{x}+0", "-composite"]
        x += w + gap

elif mode == "shards":
    skew_px = round(math.tan(math.radians(angle)) * H)
    # Cover left and right slant triangles cleanly across the canvas
    span = W + abs(skew_px)
    step = span / n
    start_x = -abs(skew_px) / 2.0
    half_gap = gap / 2.0
    for idx, src in enumerate(imgs):
        x0_top = start_x + idx * step + (half_gap if idx > 0 else -abs(skew_px))
        x1_top = start_x + (idx + 1) * step - (half_gap if idx < n - 1 else -abs(skew_px))
        x0_bot = x0_top - skew_px
        x1_bot = x1_top - skew_px

        min_x = max(0, math.floor(min(x0_top, x0_bot)))
        max_x = min(W, math.ceil(max(x1_top, x1_bot)))
        bw = max(8, max_x - min_x)

        tile = os.path.join(tmp, f"shard_{idx}.png")
        mask = os.path.join(tmp, f"mask_{idx}.png")
        px = lambda v: round(v - min_x, 2)
        poly = f"polygon {px(x0_top)},0 {px(x1_top)},0 {px(x1_bot)},{H} {px(x0_bot)},{H}"
        magick(["-size", f"{bw}x{H}", "xc:black", "-fill", "white", "-draw", poly, mask])
        args = [
            src + "[0]", "-auto-orient", "-resize", f"{bw}x{H}^", "-gravity", "center", "-extent", f"{bw}x{H}",
            mask, "-alpha", "off", "-compose", "CopyOpacity", "-composite"
        ]
        if border != "none":
            args += [
                "-stroke", border, "-strokewidth", "1", "-fill", "none",
                "-draw", f"line {px(x0_top)},0 {px(x0_bot)},{H}",
                "-draw", f"line {px(x1_top)},0 {px(x1_bot)},{H}",
            ]
        args.append(tile)
        magick(args)
        composite_cmd += [tile, "-geometry", f"+{min_x}+0", "-composite"]

elif mode == "slice":
    pad_y = max(24, round(H * 0.05))
    usable_w = W - gap * (n + 1)
    pw = max(32, usable_w // n)
    ph = H - pad_y * 2
    x = max(gap, (W - (pw * n + gap * (n - 1))) // 2)
    step_span = max(8, min(32, pad_y // 2))
    for idx, src in enumerate(imgs):
        offset = (-1 if idx % 2 == 0 else 1) * step_span
        y = max(8, min(H - ph - 8, (H - ph) // 2 + offset))
        tile = os.path.join(tmp, f"slice_{idx}.png")
        args = [src + "[0]", "-auto-orient", "-resize", f"{pw}x{ph}^", "-gravity", "center", "-extent", f"{pw}x{ph}"]
        if border != "none":
            args += ["-shave", "1x1", "-bordercolor", border, "-border", "1"]
        args.append(tile)
        magick(args)
        composite_cmd += [tile, "-geometry", f"+{x}+{y}", "-composite"]
        x += pw + gap

elif mode == "portal":
    # Keep a soft, full-bleed version of the first image behind a clean inset montage.
    magick([imgs[0] + "[0]", "-auto-orient", "-resize", f"{W}x{H}^", "-gravity", "center", "-extent", f"{W}x{H}",
            "-blur", "0x24", "-brightness-contrast", "-18x-8", canvas])
    inset_w = round(W * 0.54)
    inset_h = round(H * 0.78)
    foregrounds = imgs[1:]
    tile_gap = min(gap, max(0, inset_w // max(1, len(foregrounds) * 3)))
    tile_w = max(24, (inset_w - tile_gap * (len(foregrounds) - 1)) // len(foregrounds))
    group_w = tile_w * len(foregrounds) + tile_gap * (len(foregrounds) - 1)
    x = (W - group_w) // 2
    y = (H - inset_h) // 2
    for idx, src in enumerate(foregrounds):
        tile = os.path.join(tmp, f"portal_{idx}.png")
        args = [src + "[0]", "-auto-orient", "-resize", f"{tile_w}x{inset_h}^", "-gravity", "center", "-extent", f"{tile_w}x{inset_h}"]
        if border != "none": args += ["-shave", "1x1", "-bordercolor", "#e8e5de", "-border", "1"]
        args.append(tile)
        magick(args)
        composite_cmd += [tile, "-geometry", f"+{x}+{y}", "-composite"]
        x += tile_w + tile_gap

elif mode == "rails":
    # Offset, narrow image rails with the hard black and vermilion blocks in the references.
    magick(["-size", f"{W}x{H}", "xc:#eee9df", canvas])
    rail_w = max(34, round(W * 0.105))
    rail_gap = max(5, gap)
    group_w = rail_w * n + rail_gap * (n - 1)
    x = (W - group_w) // 2
    for idx, src in enumerate(imgs):
        ph = round(H * (0.67 if idx % 2 == 0 else 0.59))
        y = max(0, min(H - ph, round((H - ph) / 2 + (0.07 * H if idx % 2 else -0.07 * H))))
        tile = os.path.join(tmp, f"rail_{idx}.png")
        cap_h = round(ph * 0.27)
        red_h = round(ph * 0.18)
        args = [src + "[0]", "-auto-orient", "-resize", f"{rail_w}x{ph}^", "-gravity", "center", "-extent", f"{rail_w}x{ph}",
                "-fill", "#08090b", "-draw", f"rectangle 0,0 {rail_w},{cap_h}",
                "-fill", "#a30e1d", "-draw", f"rectangle 0,{cap_h} {rail_w},{cap_h + red_h}"]
        if border != "none": args += ["-shave", "1x1", "-bordercolor", "#171719", "-border", "1"]
        args.append(tile)
        magick(args)
        composite_cmd += [tile, "-geometry", f"+{x}+{y}", "-composite"]
        x += rail_w + rail_gap

elif mode == "glitch":
    # A centered vertical collage. Each panel gets its own jagged mask and slight stagger.
    panel_h = round(H * 0.84)
    panel_gap = max(0, gap // 2)
    panel_w = max(28, round(W * 0.56 / n) - panel_gap)
    group_w = panel_w * n + panel_gap * (n - 1)
    x = (W - group_w) // 2
    steps = 14
    for idx, src in enumerate(imgs):
        tile = os.path.join(tmp, f"glitch_{idx}.png")
        mask = os.path.join(tmp, f"glitch_mask_{idx}.png")
        jag = max(3, min(12, panel_w // 12))
        pts = [(jag, 0), (panel_w - jag, 0)]
        for s in range(1, steps):
            yy = round(panel_h * s / steps)
            pts.append((panel_w - jag if s % 2 else panel_w, yy))
        pts.append((panel_w - jag, panel_h))
        for s in range(steps - 1, 0, -1):
            yy = round(panel_h * s / steps)
            pts.append((jag if s % 2 else 0, yy))
        pts.append((jag, 0))
        poly = "polygon " + " ".join(f"{px},{py}" for px, py in pts)
        magick(["-size", f"{panel_w}x{panel_h}", "xc:black", "-fill", "white", "-draw", poly, mask])
        magick([src + "[0]", "-auto-orient", "-resize", f"{panel_w}x{panel_h}^", "-gravity", "center", "-extent", f"{panel_w}x{panel_h}",
                mask, "-alpha", "off", "-compose", "CopyOpacity", "-composite", tile])
        y = (H - panel_h) // 2 + (round(H * 0.035) if idx % 2 else -round(H * 0.035))
        composite_cmd += [tile, "-geometry", f"+{x}+{y}", "-composite"]
        x += panel_w + panel_gap

elif mode == "editorial":
    # Sparse, slanted image ribbons; negative space is part of the layout.
    skew_px = round(math.tan(math.radians(angle)) * H * 0.72)
    panel_w = max(44, round(W / (n * 1.65)) - gap)
    for idx, src in enumerate(imgs):
        center = (idx + 0.5) * W / n
        x0_top = center - skew_px / 2 - panel_w / 2
        x1_top = x0_top + panel_w
        x0_bot = x0_top + skew_px
        x1_bot = x1_top + skew_px
        min_x = max(0, math.floor(min(x0_top, x0_bot)))
        max_x = min(W, math.ceil(max(x1_top, x1_bot)))
        bw = max(8, max_x - min_x)
        px = lambda v: round(v - min_x, 2)
        poly = f"polygon {px(x0_top)},0 {px(x1_top)},0 {px(x1_bot)},{H} {px(x0_bot)},{H}"
        tile = os.path.join(tmp, f"editorial_{idx}.png")
        mask = os.path.join(tmp, f"editorial_mask_{idx}.png")
        magick(["-size", f"{bw}x{H}", "xc:black", "-fill", "white", "-draw", poly, mask])
        magick([src + "[0]", "-auto-orient", "-resize", f"{bw}x{H}^", "-gravity", "center", "-extent", f"{bw}x{H}",
                mask, "-alpha", "off", "-compose", "CopyOpacity", "-composite", tile])
        composite_cmd += [tile, "-geometry", f"+{min_x}+0", "-composite"]

elif mode == "diamond":
    # Full-bleed image plus a crisp center montage and a large outlined diamond.
    magick([imgs[0] + "[0]", "-auto-orient", "-resize", f"{W}x{H}^", "-gravity", "center", "-extent", f"{W}x{H}", canvas])
    foregrounds = imgs[1:]
    frame_w = round(W * 0.48)
    frame_h = round(H * 0.68)
    tile_gap = min(gap, max(0, frame_w // max(1, len(foregrounds) * 3)))
    tile_w = max(24, (frame_w - tile_gap * (len(foregrounds) - 1)) // len(foregrounds))
    group_w = tile_w * len(foregrounds) + tile_gap * (len(foregrounds) - 1)
    x = (W - group_w) // 2
    y = (H - frame_h) // 2
    for idx, src in enumerate(foregrounds):
        tile = os.path.join(tmp, f"diamond_panel_{idx}.png")
        magick([src + "[0]", "-auto-orient", "-resize", f"{tile_w}x{frame_h}^", "-gravity", "center", "-extent", f"{tile_w}x{frame_h}", tile])
        composite_cmd += [tile, "-geometry", f"+{x}+{y}", "-composite"]
        x += tile_w + tile_gap
    if border != "none":
        overlay = os.path.join(tmp, "diamond_frame.png")
        cx, cy = W / 2, H * 0.38
        d = min(W * 0.40, H * 0.70)
        poly = f"polygon {cx},{cy-d/2} {cx+d/2},{cy} {cx},{cy+d/2} {cx-d/2},{cy}"
        magick(["-size", f"{W}x{H}", "xc:none", "-stroke", "#f4f1e8", "-strokewidth", str(max(3, round(W / 240))), "-fill", "none", "-draw", poly, overlay])
        composite_cmd += [overlay, "-geometry", "+0+0", "-composite"]

elif mode == "prism":
    # Layered parallelogram planes on a calm paper ground.
    magick(["-size", f"{W}x{H}", "xc:#f4f0e7", canvas])
    panel_w = round(W * 0.66)
    panel_h = round(H * 0.24)
    shear = round(panel_h * min(0.42, max(0.10, math.tan(math.radians(abs(angle))))))
    x_span = max(0, W - panel_w - gap * (n - 1))
    y_span = max(0, H - panel_h - gap * (n - 1))
    for idx, src in enumerate(imgs):
        x = round(x_span * idx / max(1, n - 1)) + gap * idx
        y = round(y_span * idx / max(1, n - 1)) + gap * idx
        tile = os.path.join(tmp, f"prism_{idx}.png")
        mask = os.path.join(tmp, f"prism_mask_{idx}.png")
        poly = f"polygon {shear},0 {panel_w},0 {panel_w-shear},{panel_h} 0,{panel_h}"
        magick(["-size", f"{panel_w}x{panel_h}", "xc:black", "-fill", "white", "-draw", poly, mask])
        magick([src + "[0]", "-auto-orient", "-resize", f"{panel_w}x{panel_h}^", "-gravity", "center", "-extent", f"{panel_w}x{panel_h}",
                mask, "-alpha", "off", "-compose", "CopyOpacity", "-composite", tile])
        composite_cmd += [tile, "-geometry", f"+{x}+{y}", "-composite"]

if out.lower().endswith((".jpg", ".jpeg")):
    composite_cmd += ["-quality", "95"]
composite_cmd.append(out)
magick(composite_cmd)
print(f"Created {mode} panel ({W}x{H}) -> {out}")
PY
