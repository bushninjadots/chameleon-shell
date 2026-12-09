#!/usr/bin/env bash
# Chameleon · tools/make-panels.sh <strips|shards|slice> <output> <img1> <img2> [img3 ...] [options]
# Composes tall/portrait pictures into a widescreen panel wallpaper at monitor resolution.
# Modes:
#   strips : crisp vertical rectangular panels separated by gaps
#   shards : angled diagonal shard panels separated by slanted seams
#   slice  : stepped/staggered vertical polyptych slices on dark ground
set -uo pipefail

usage() {
  cat << 'EOF'
Usage: make-panels.sh <strips|shards|slice> <output> <img1> <img2> [img3 ...] [options]
Options:
  --size WxH   Canvas size (default: auto from hyprctl monitors, fallback 1920x1080)
  --gap PX     Gap between panels in pixels (default: 12)
  --bg HEX     Background colour (default: #0b0d11)
  --angle DEG  Shard slant angle in degrees for 'shards' mode (default: 10)
  --border HEX|auto Subtle 1px panel frame accent (default: #1e2430; "none" disables)
EOF
}

[[ $# -ge 1 ]] || { usage >&2; exit 2; }
[[ "$1" == "-h" || "$1" == "--help" ]] && { usage; exit 0; }
[[ $# -ge 4 ]] || { usage >&2; exit 2; }

MODE="$1"; shift
OUT="$1"; shift

case "$MODE" in
  strips|shards|slice) ;;
  *) echo "unknown mode '$MODE' (expected strips, shards, or slice)" >&2; exit 2 ;;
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

if out.lower().endswith((".jpg", ".jpeg")):
    composite_cmd += ["-quality", "95"]
composite_cmd.append(out)
magick(composite_cmd)
print(f"Created {mode} panel ({W}x{H}) -> {out}")
PY
