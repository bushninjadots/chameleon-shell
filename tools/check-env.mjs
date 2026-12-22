// check-env — what the tools/*-check.mjs scripts share about the machine they run on.
//
// A check ends one of three ways: exit 0 = pass, exit 77 = skipped (it printed "SKIP <reason>"), anything else = fail.
// Skip only when the machine lacks something (a running Hyprland, a GPU, a program). Never skip on a wrong result.
import { spawnSync } from "node:child_process"

export const SKIPPED = 77

export function skip(reason) {
    console.log("SKIP " + reason)
    process.exit(SKIPPED)
}

// true when `cmd` can be started at all; its exit code does not matter
export const hasProgram = (cmd, args = ["--version"]) => !spawnSync(cmd, args, { stdio: "ignore", timeout: 10000 }).error

// Lines Quickshell itself logs when no session bus, UPower, PipeWire or Hyprland is running. They describe the machine, never
// the QML under test, so an offscreen run ignores exactly these and still fails on every other warning.
const NO_DESKTOP = [
    /quickshell\.service\.[\w.]+\S*: Could not connect to DBus\./,
    // a system bus without UPower on it (GitHub's runners)
    /quickshell\.dbus\S*: Could not launch service org\.freedesktop\.UPower: .*ServiceUnknown/,
    /quickshell\.service\.upower\S*: Could not start UPower\./,
    /quickshell\.service\.pipewire\.loop\S*: Failed to connect pipewire context\./,
    /\$HYPRLAND_INSTANCE_SIGNATURE is unset\. Cannot connect to hyprland\./
]
export const isNoDesktopWarning = line => NO_DESKTOP.some(re => re.test(line))
