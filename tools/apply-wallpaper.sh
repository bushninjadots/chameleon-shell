#!/usr/bin/env bash
set -euo pipefail
IMG="$1"
SCHEME="${2:-scheme-tonal-spot}"
RUN_MATUGEN="${3:-0}"
# 4-6: awww transition (none|simple|fade|wipe|wave|grow|outer|left|right|top|bottom|random), its position
# (center | cursor = the pointer, for grow / outer) and length in seconds (services/wallpaper/WallTransition.js)
# 7-8: optional awww --resize mode (crop|fit|no|stretch) and comma-separated -o output list
TTYPE="${4:-wipe}"
TPOS="${5:-center}"
TDUR="${6:-0.7}"
RESIZE="${7:-crop}"
OUTPUT="${8:-}"
SOURCE="${9:-native}"
[[ "$TTYPE" =~ ^(none|simple|fade|wipe|wave|grow|outer|left|right|top|bottom|random)$ ]] || TTYPE=wipe
[[ "$TDUR" =~ ^[0-9]+([.][0-9]+)?$ ]] || TDUR=0.7
[[ "$RESIZE" =~ ^(crop|fit|no|stretch)$ ]] || RESIZE=crop
if [[ -n "$OUTPUT" ]] && [[ ! "$OUTPUT" =~ ^[A-Za-z0-9_.-]+(,[A-Za-z0-9_.-]+)*$ ]]; then
  echo "[!] apply-wallpaper: bad output name: $OUTPUT" >&2
  exit 2
fi
STATE_DIR="$HOME/.local/state/chameleon"

[[ -f "$IMG" ]] || { echo "[!] apply-wallpaper: not a file: $IMG" >&2; exit 2; }
IMG="$(readlink -f -- "$IMG")"

case "${IMG,,}" in
  *.gif|*.apng|*.mp4|*.m4v|*.webm|*.mkv|*.mov|*.avi|*.ogv|*.wmv|*.flv)
    echo "[!] apply-wallpaper: animated images and video are not supported" >&2
    exit 2
    ;;
esac

# Content validation and frame count check: a renamed video, unsupported container, or APNG must not reach awww.
id_out=$(magick identify -format '%m|%n\n' "$IMG" 2>/dev/null || true)
fmt=$(printf '%s\n' "$id_out" | head -n1 | cut -d'|' -f1)
case "${fmt^^}" in
  PNG|JPEG|WEBP|AVIF|BMP) ;;
  *)
    echo "[!] apply-wallpaper: unsupported image format ${fmt:-unknown}" >&2
    exit 2
    ;;
esac

frames=$(printf '%s\n' "$id_out" | cut -d'|' -f2 | sort -nr | head -n1 || true)
if [[ "$frames" =~ ^[0-9]+$ ]] && (( frames > 1 )); then
  echo "[!] apply-wallpaper: animated images are not supported" >&2
  exit 2
fi

mkdir -p "$STATE_DIR"
if command -v flock >/dev/null 2>&1; then
  exec 9>"$STATE_DIR/.wallpaper.lock"
  flock 9
fi

pos=center
if [[ "$TPOS" == "cursor" ]] && command -v jq >/dev/null 2>&1; then
  # awww counts pixels from the output's bottom-left; hyprctl gives the global top-left pointer
  if cur=$(hyprctl cursorpos -j 2>/dev/null) && mons=$(hyprctl monitors -j 2>/dev/null); then
    pos=$(jq -rn --argjson c "$cur" --argjson m "$mons" '
      ($m | map(select($c.x >= .x and $c.x < .x + .width / .scale and $c.y >= .y and $c.y < .y + .height / .scale)) | first) as $o
      | if $o == null then "center"
        else "\((($c.x - $o.x) * $o.scale) | floor),\(($o.height - ($c.y - $o.y) * $o.scale) | floor)" end' 2>/dev/null) || pos=center
    [[ "$pos" =~ ^([0-9]+,[0-9]+|center)$ ]] || pos=center
  fi
fi
awww_args=(img "$IMG" --resize "$RESIZE" --transition-type "$TTYPE" --transition-angle 30 --transition-pos "$pos" --transition-duration "$TDUR" --transition-fps 60)
[[ -n "$OUTPUT" ]] && awww_args+=(-o "$OUTPUT")
case "$SOURCE" in
  skwd) ;; # The daemon has already displayed this image.
  skwd-apply)
    PATH="$HOME/.local/bin:$PATH"
    skwd_args=(apply "$IMG")
    [[ -n "$OUTPUT" ]] && skwd_args+=(-o "$OUTPUT")
    skwd-helm "${skwd_args[@]}"
    ;;
  native) awww "${awww_args[@]}" ;;
  *) exit 2 ;;
esac

# Publish the path first: even if optional metadata generation fails, the browser can fall back to it.
stamp=$(date +%s%3N)
tmp=$(mktemp "$STATE_DIR/.wallpaper.XXXXXX")
meta=$(mktemp "$STATE_DIR/.wallpaper-meta.XXXXXX")
gen=$(mktemp "$STATE_DIR/.wallpaper-gen.XXXXXX")
chrome_tmp=$(mktemp "$STATE_DIR/.wallpaper-chrome.XXXXXX")
trap 'rm -f "$tmp" "$meta" "$gen" "$chrome_tmp"' EXIT
printf '%s' "$IMG" > "$tmp"
printf '%s\t%s' "$stamp" "$IMG" > "$gen"
mv -f "$tmp" "$STATE_DIR/wallpaper"
mv -f "$gen" "$STATE_DIR/wallpaper.gen"

# Readability metrics for the browser plate: mean luminance and busyness (std deviation) of the first frame.
metrics=$(magick "$IMG" -delete 1--1 -resize 64x64! -colorspace Gray -format '%[fx:mean]|%[fx:standard_deviation]\n' info: 2>/dev/null) || metrics=""
luma="${metrics%%|*}"
busy="${metrics#*|}"
[[ "$metrics" == *"|"* ]] || busy=""
[[ "$luma" =~ ^[0-9]+([.][0-9]+)?$ ]] || luma=0.5
[[ "$busy" =~ ^[0-9]+([.][0-9]+)?$ ]] || busy=0.2

# A pre-blurred, display-sized plate for browser chrome: CSS cannot blur a background-image without blurring
# the UI text with it, and chrome only needs a soft plate behind a scrim.
chrome="$STATE_DIR/wallpaper-blur-$stamp.jpg"
if magick "$IMG" -delete 1--1 -resize '1600x900^' -gravity center -extent 1600x900 -blur 0x14 -quality 82 "jpg:$chrome_tmp" 2>/dev/null; then
  mv -f "$chrome_tmp" "$chrome"
else
  rm -f "$chrome_tmp"
  chrome=""
fi

if jq -n --arg path "$IMG" --arg chrome "$chrome" --argjson luma "$luma" --argjson busy "$busy" --argjson updated "$stamp" \
  '{ path: $path, chrome: $chrome, luma: $luma, busy: $busy, updated: $updated }' > "$meta"; then
  mv -f "$meta" "$STATE_DIR/wallpaper.json"
  find "$STATE_DIR" -maxdepth 1 -type f \( -name 'wallpaper-blur-*.jpg' -o -name 'wallpaper-blur.jpg' \) \
    ! -name "$(basename "$chrome")" -delete 2>/dev/null || true
else
  rm -f "$meta"
fi

if [[ "$RUN_MATUGEN" == "1" ]]; then
  if ! command -v matugen >/dev/null 2>&1; then
    echo "CHAMELEON_MATUGEN=unavailable"
  elif matugen image "$IMG" --source-color-index 0 -m dark -t "$SCHEME" >/dev/null 2>&1; then
    echo "CHAMELEON_MATUGEN=ok"
  else
    echo "CHAMELEON_MATUGEN=failed"
  fi
else
  echo "CHAMELEON_MATUGEN=not-requested"
fi
