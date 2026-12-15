#!/usr/bin/env python3
"""Print only the active application class, or a blank line."""
import json
import subprocess


def active_app():
    try:
        result = subprocess.run(["hyprctl", "activewindow", "-j"], capture_output=True,
                                text=True, check=True, timeout=3)
        window = json.loads(result.stdout)
        if isinstance(window, dict):
            for field in ("class", "initialClass"):
                value = window.get(field)
                if isinstance(value, str) and value.strip():
                    return " ".join(value.lower().split())
    except (OSError, subprocess.SubprocessError, ValueError):
        pass
    return ""


if __name__ == "__main__":
    print(active_app())
