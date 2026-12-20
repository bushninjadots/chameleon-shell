#!/usr/bin/env python3
"""Apply the shell's settled OKLCH roles to Chameleon's generated Matugen files."""
import fcntl
import json
import os
from pathlib import Path
import re
import sys
import tempfile
import tomllib

ROOT = Path(__file__).resolve().parents[1]
# Only touch outputs configured to use this checkout's own templates.
TEMPLATES = {
    "kitty": "matugen/kitty.conf", "hyprland": "matugen/hypr-colors.lua",
    "gtk3": "matugen/gtk.css", "gtk4": "matugen/gtk.css",
    "hyprfm": "matugen/hyprfm.toml", "zen": "integrations/zen/matugen-zen.css.tmpl",
}
ROLES = {
    "kitty": {
        "base": "background", "surface": "inactive_tab_background", "text": "foreground",
        "muted": "inactive_tab_foreground", "line": "inactive_border_color",
        "signal": "cursor cursor_trail_color selection_background url_color active_border_color active_tab_background",
        "on": "cursor_text_color selection_foreground active_tab_foreground",
    },
    "hyprland": {
        "signal": "active_border border_active border_locked_active active locked_active",
        "line": "inactive_border border_inactive border_locked_inactive",
        "elevated": "inactive locked_inactive", "on": "text_color", "text": "text_color_inactive",
    },
    "gtk": {
        "surface": "headerbar_bg_color headerbar_backdrop_color dialog_bg_color sidebar_bg_color sidebar_backdrop_color secondary_sidebar_bg_color",
        "elevated": "card_bg_color popover_bg_color",
        "text": "window_fg_color view_fg_color headerbar_fg_color card_fg_color popover_fg_color dialog_fg_color sidebar_fg_color secondary_sidebar_fg_color",
        "signal": "accent_color accent_bg_color", "on": "accent_fg_color",
        "nominal": "success_color success_bg_color", "warning": "warning_color warning_bg_color",
        "base": "window_bg_color view_bg_color success_fg_color warning_fg_color",
    },
    "hyprfm": {
        "base": "base", "surface": "mantle", "elevated": "surface", "text": "text",
        "muted": "subtext muted", "signal": "accent", "nominal": "success", "warning": "warning",
        "secondary": "highlight", "tertiary": "folder",
    },
    "zen": {
        "base": "base", "surface": "surface", "elevated": "elevated", "text": "text",
        "muted": "muted", "signal": "primary", "on": "on-primary", "secondary": "secondary",
        "tertiary": "tertiary", "line": "hairline", "primaryFill": "primary-container",
        "secondaryFill": "secondary-container",
    },
}
PATTERNS = {
    "kitty": r'^(\s*)(\w+)([ \t]+)#([\da-fA-F]{6})\b',
    "hyprland": r'^(\s*)(\w+)(\s*=\s*"rgba\()([\da-fA-F]{6})(?=[\da-fA-F]{2}\))',
    "gtk": r'^(@define-color )(\w+)( +)#([\da-fA-F]{6});',
    "hyprfm": r'^( *)(\w+)( *= *")#([\da-fA-F]{6})(?=")',
    "zen": r'^( *--cham-)([\w-]+)(: *)#([\da-fA-F]{6});',
}


def render(app, source, palette):
    kind = "gtk" if app in ("gtk3", "gtk4") else app
    keys = {key: role for role, names in ROLES[kind].items() for key in names.split()}

    def replace(match):
        role = keys.get(match[2])
        if not role:
            return match[0]
        offset = match.start(4) - match.start()
        return match[0][:offset] + palette[role][1:] + match[0][offset + 6:]

    return re.sub(PATTERNS[kind], replace, source, flags=re.MULTILINE)


def apply(config, palette):
    changed = set()
    for app, template in TEMPLATES.items():
        spec = config.get("templates", {}).get(app, {})
        if Path(spec.get("input_path", "")).expanduser().resolve() != ROOT / template:
            continue
        path = Path(spec["output_path"]).expanduser().resolve()
        if not path.is_file():
            continue
        old = path.read_text()
        new = render(app, old, palette)
        if old == new:
            continue
        with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as tmp:
            tmp.write(new)
        try:
            os.chmod(tmp.name, path.stat().st_mode & 0o777)
            os.replace(tmp.name, path)
        finally:
            Path(tmp.name).unlink(missing_ok=True)
        changed.add(app)
    return changed


def main():
    palette = json.loads(sys.argv[1])
    if not all(re.fullmatch(r"#[0-9a-fA-F]{6}", palette[key]) for roles in ROLES.values() for key in roles):
        raise ValueError("invalid desktop palette")
    home = Path.home()
    cfg = Path(os.environ.get("XDG_CONFIG_HOME") or home / ".config") / "matugen/config.toml"
    if not cfg.is_file():
        return
    state = home / ".local/state/chameleon"
    state.mkdir(parents=True, exist_ok=True)
    with (state / ".wallpaper.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        config = tomllib.loads(cfg.read_text())
        changed = apply(config, palette)
    # Let the shell refresh only apps already opted into live reload.
    for app in ("kitty", "hyprland"):
        if app in changed and config["templates"][app].get("post_hook"):
            print(app)



if __name__ == "__main__":
    main()
