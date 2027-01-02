#!/usr/bin/env bash
# milkdrop.sh — the real MilkDrop presets of the visualiser screen (modules/visuals). An extra: nothing of it is in the shell.
#   setup    install the engine (projectM; asks for your password on Arch), build the small program that draws them
#            (tools/milkdrop/milkdrop.c) and download the presets: 9,795 of them, 15 MB to download, about 130 MB on disk
#   build    only the program
#   run …    start the program with these arguments; built again first when the shell or projectM brought a new one
#   covers DIR   an empty folder for the covers of the songs that play, for the presets that show them
#   remove   take it all away again (the engine stays: sudo pacman -Rs libprojectm)
# The presets come from the projectM project, sorted by ISOSCELES ("Cream of the Crop"). They were shared freely over twenty
# years, almost all without a licence, so the shell does not carry them. Everything lies in $XDG_DATA_HOME/chameleon/milkdrop.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIR="${XDG_DATA_HOME:-$HOME/.local/share}/chameleon/milkdrop"
SOURCE="$HERE/milkdrop/milkdrop.c"
PRESETS="${MILKDROP_PRESETS:-https://github.com/projectM-visualizer/presets-cream-of-the-crop/archive/0180df21f5e0bd39b9060cc5de420ed2f1f9e509.tar.gz}"
TEXTURES="${MILKDROP_TEXTURES:-https://github.com/projectM-visualizer/presets-milkdrop-texture-pack/archive/6368812f27bc747b517218fbf89d21d59afce4d9.tar.gz}"
# What the archives must be once unpacked from gzip (GitHub may pack the same files another way); not for addresses of your own.
PRESETS_SUM=9cc95ccd906605c136f82b64f81f5fe8c6be3df84c1b29ede1d6d7c68f52576a; [[ -z "${MILKDROP_PRESETS:-}" ]] || PRESETS_SUM=""
TEXTURES_SUM=2a919289f5c3adabc8e62fc77d27c2abbd85c97e7c60f96a75782e98cc4bf1cd; [[ -z "${MILKDROP_TEXTURES:-}" ]] || TEXTURES_SUM=""
LIBS=(projectM-4 libpipewire-0.3 wayland-client wayland-egl egl opengl)
PACKAGES=(libprojectm libpipewire wayland libglvnd gcc pkgconf)

die() { printf '[!] %s\n' "$*" >&2; exit 1; }
can_build() { command -v gcc >/dev/null && command -v pkg-config >/dev/null && pkg-config --exists "${LIBS[@]}" 2>/dev/null; }
# what the program was built from: another source or another projectM means another program
stamp() { { sha256sum < "$SOURCE"; pkg-config --modversion projectM-4 2>/dev/null || true; } | sha256sum | cut -d' ' -f1; }
build() {
    can_build || die "The engine or the compiler is missing. Run: $HERE/milkdrop.sh setup"
    mkdir -p -- "$DIR"
    local flags new="$DIR/milkdrop.new"
    read -ra flags <<< "$(pkg-config --cflags --libs "${LIBS[@]}")"
    gcc -std=gnu11 -O2 -o "$new" "$SOURCE" "${flags[@]}" -lm || { rm -f -- "$new"; die "The program could not be built."; }
    mv -f -- "$new" "$DIR/milkdrop"
    stamp > "$DIR/built"
}
fresh() { [[ -x "$DIR/milkdrop" ]] && { ! can_build || [[ "$(cat "$DIR/built" 2>/dev/null)" == "$(stamp)" ]]; }; }
# fetch URL FOLDER PATTERN SUM: the files that match, out of the archive, into a folder that is swapped in when all is there
fetch() {
    local new="$DIR/$2.new"
    rm -rf -- "$new"; mkdir -p -- "$new"
    curl -fsSL --proto "=https" --max-filesize 100M --retry 2 --max-time 600 -- "$1" > "$DIR/part.tar.gz" || { rm -rf -- "$new" "$DIR/part.tar.gz"; die "The download failed. Check the internet connection, then try again."; }
    [[ -z "$4" || "$(gzip -dc < "$DIR/part.tar.gz" 2>/dev/null | sha256sum | cut -d' ' -f1)" == "$4" ]] \
        || { rm -rf -- "$new" "$DIR/part.tar.gz"; die "The download is not the one this version of the shell expects. Nothing was installed."; }
    tar -xzf "$DIR/part.tar.gz" -C "$new" --strip-components=1 --no-same-owner --no-same-permissions --wildcards --no-anchored "$3" \
        || { rm -rf -- "$new" "$DIR/part.tar.gz"; die "The download is damaged. Nothing was changed."; }
    rm -rf -- "$DIR/part.tar.gz" "${DIR:?}/$2"
    mv -- "$new" "$DIR/$2"
}

case "${1:-}" in
    setup)
        [[ "$(id -u)" != 0 || "${CHAMELEON_INSTALL_AS_ROOT:-}" == 1 ]] || die "Run this as your own user, not as root."
        command -v curl >/dev/null || die "Needs curl."
        mkdir -p -- "$DIR"
        exec 9> "$DIR/.lock"; flock -n 9 || die "It is being set up already."
        if ! can_build; then
            command -v pacman >/dev/null || die "Install these with your package manager, with their development files, then run this again: projectM 4 (libprojectM), PipeWire, Wayland, EGL, gcc and pkg-config."
            echo "Installing the engine…"
            sudo pacman -S --needed "${PACKAGES[@]}" || die "The engine was not installed. If pacman could not find or download a file, update the system first (sudo pacman -Syu), then run this again."
            can_build || die "projectM 4 was not found after installing it."
        fi
        echo "Building the program…"; build
        [[ -d "$DIR/textures" ]] || { echo "Downloading the pictures some presets use…"; fetch "$TEXTURES" textures '*.jpg' "$TEXTURES_SUM"; }
        [[ -d "$DIR/presets" ]] || { echo "Downloading the presets (11 MB)…"; fetch "$PRESETS" presets '*.milk' "$PRESETS_SUM"; }
        # the list comes last: with it in place, the presets count as installed
        find "$DIR/presets" -type f -name '*.milk' -printf '%P\n' | LC_ALL=C sort > "$DIR/list.new"
        [[ -s "$DIR/list.new" ]] || die "There are no presets in the download."
        mv -f -- "$DIR/list.new" "$DIR/list"
        echo "Ready: $(wc -l < "$DIR/list") presets. Open the visualiser screen and choose MilkDrop." ;;
    build) build ;;
    run)
        shift
        fresh || build >&2
        exec "$DIR/milkdrop" "$@" ;;
    covers)
        [[ "${2:-}" == /*/chameleon-covers ]] || die "Not a folder for covers: ${2:-none}"
        mkdir -p -m 700 -- "$2"
        find "$2" -maxdepth 1 -type f -name 'cover*.png' -delete ;;
    remove) rm -rf -- "$DIR"; echo "Removed." ;;
    *) sed -n '2,12s/^# \{0,1\}//p' "${BASH_SOURCE[0]}"; exit 2 ;;
esac
