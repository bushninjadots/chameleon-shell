pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "ContextLogic.js" as Logic
import "ContextRules.js" as Rules
import "state/StateValidator.js" as Validator
import "./hypr"

// Only the selection is persisted. Automatic changes never write back into the user's preset.
Singleton {
    id: root
    readonly property var hints: ({
        off: qsTr("Use your saved settings."),
        auto: qsTr("Switch after the context stays stable for 0.9 seconds."),
        normal: qsTr("No matching activity. Using your saved settings."),
        gaming: qsTr("Reduce motion, suspend blur/shadows, and hide routine alerts."),
        focus: qsTr("Hide routine notifications, track and workspace changes, and reduce background polling. Critical alerts still show."),
        battery: qsTr("Reduce motion, suspend blur/shadows, throttle polling, and pause live pill lyrics."),
        coding: qsTr("Keep track changes out of the pill and elevate Herdr agent alerts."),
        music: qsTr("Show playback in the dynamic pill when music events are enabled."),
        presentation: qsTr("Hide all toasts, alerts and overlays while screen sharing, and reduce background polling.")
    })

    readonly property var choices: Validator.enums.contextProfile
    readonly property string selection: choices.includes(ShellState.layout.contextProfile) ? ShellState.layout.contextProfile : "off"
    readonly property bool automatic: selection === "auto"
    // layout.batterySaver: without a mode of your own choice, running on battery is one. Automatic knows the battery by itself.
    readonly property bool saving: selection === "off" && (ShellState.layout || {}).batterySaver !== false && BatteryWatch.discharging
    readonly property string kept: saving ? selection : current       // what a saved session remembers: not that it was on battery
    readonly property bool adaptVisuals: (ShellState.layout || {}).contextAdaptVisuals !== false
    readonly property var overrides: (ShellState.layout || {}).contextOverrides || ({})
    readonly property bool screenSharing: PrivacyWatch.screen.length > 0
    readonly property bool focusTimer: TimeService.timers.some(t => t.endsAt > 0 && t.pausedLeft === null)
    readonly property string candidate: automatic ? Logic.detect(Hypr.activeWindow, BatteryWatch.discharging,
        MprisService.playing, NotificationService.dnd, { screenSharing: screenSharing, focusTimer: focusTimer,
        game: GameService.playing || GameService.isGame((Hypr.activeWindow || {}).class) }) : selection
    property string settled: "normal"
    readonly property bool sharing: screenSharing && PrivacyWatch.shareMode      // share mode: a shared screen shows no pop-ups, whatever is chosen
    readonly property string current: sharing ? "presentation" : automatic ? settled : saving ? "battery" : selection
    readonly property var profileFx: Rules.effects(current, overrides, adaptVisuals)
    readonly property var fx: GameService.paused ? Rules.paused(profileFx) : profileFx
    readonly property bool quiet: fx.quietToasts
    readonly property bool hideAllToasts: fx.hideAllToasts
    readonly property bool lowMotion: fx.lowMotion
    readonly property bool suspendInkBackdrop: Boolean(fx.suspendInkBackdrop)
    readonly property string pointerInkOverride: fx.pointerInkOverride || (InkLevel.off ? "off" : "")
    readonly property string effectiveInkBackdrop: fx.inkBackdropOverride || (ShellState.layout || {}).inkBackdrop || "ribbons"
    // Enum order matches the compiled ring shader. Index zero selects Morph.
    readonly property var inkGlyphs: Validator.enums.inkGlyph
    readonly property int inkGlyphIndex: Math.max(0, inkGlyphs.indexOf(effectiveInkGlyph))
    readonly property string effectiveInkGlyph: fx.inkGlyphOverride || (ShellState.layout || {}).inkGlyph || "morph"
    readonly property bool barQuiet: Boolean(fx.barQuiet)
    readonly property real pollScale: fx.pollScale
    readonly property bool suspendOverlays: fx.suspendOverlays
    readonly property bool elevateHerdr: fx.elevateHerdr
    readonly property bool expandMedia: fx.expandMedia
    readonly property bool externalMonitor: Quickshell.screens.length > 1
    // layout.contextAutoPower: the power profile follows the context (battery → power-saver, gaming → performance)
    readonly property bool autoPower: (ShellState.layout || {}).contextAutoPower === true
    function allows(kind, urgency) { return Logic.allows(current, kind, urgency) }
    function fxFor(mode) { return Rules.effects(mode, overrides, adaptVisuals) }
    function profileTag(mode) { return Rules.summaryTag(mode, fxFor(mode)) }
    function setProfileOverride(profile, patch) {
        if (!choices.includes(profile) || profile === "off" || profile === "auto") return ""
        const next = ShellState.clone(overrides || {})
        next[profile] = Object.assign({}, next[profile] || {}, patch || {})
        return ShellState.set("layout", "contextOverrides", next)
    }
    function resetProfileOverride(profile) {
        const next = ShellState.clone(overrides || {})
        if (profile) delete next[profile]
        return ShellState.set("layout", "contextOverrides", profile ? next : ({}))
    }

    property bool _ready: false
    property string _prevCurrent: "normal"
    signal profileTransitioned(string fromProfile, string toProfile)
    Timer {
        interval: 1500; running: true
        onTriggered: { root._prevCurrent = root.current; root._ready = true }
    }
    onCurrentChanged: {
        const previous = _prevCurrent
        _prevCurrent = current
        if (_ready && previous !== current) profileTransitioned(previous, current)
        if (autoPower) _syncPowerProfile(current)
    }
    onAutoPowerChanged: { _powerFor = ""; if (autoPower) _syncPowerProfile(current) }
    // Set once per change of context, so a power mode picked by hand stays until the context asks for another one.
    property string _powerFor: ""          // the mode the context asked for last
    property bool _powerPending: false     // asked while the service was busy or had no profiles yet
    function _syncPowerProfile(mode) {
        const want = mode === "battery" ? "power-saver" : mode === "gaming" ? "performance" : "balanced"
        if (want === _powerFor) return
        _powerFor = want
        _powerPending = true
        if (BentoPowerService.profiles.length === 0) BentoPowerService.refresh()
        else _applyPower()
    }
    function _applyPower() {
        if (!_powerPending || BentoPowerService.busy || BentoPowerService.profiles.length === 0) return
        _powerPending = false
        BentoPowerService.select(_powerFor)
    }
    // never re-probe from here, so a machine without powerprofilesctl doesn't loop
    Connections {
        target: root.autoPower ? BentoPowerService : null
        function onBusyChanged() { root._applyPower() }
    }

    ContextOverrides { suspendFx: root.fx.suspendHyprFx }

    IpcHandler {
        target: "context"
        function set(mode: string): string {
            if (!root.choices.includes(mode)) return "ERR: unknown context '" + mode + "'"
            return ShellState.set("layout", "contextProfile", mode) || "OK"
        }
        function status(): string {
            return JSON.stringify({
                selection: root.selection,
                current: root.current,
                automatic: root.automatic,
                saving: root.saving,
                adaptVisuals: root.adaptVisuals,
                effectiveInkGlyph: root.effectiveInkGlyph,
                effectiveInkBackdrop: root.effectiveInkBackdrop,
                barQuiet: root.barQuiet,
                externalMonitor: root.externalMonitor,
                game: GameService.full,
                gamePaused: GameService.paused,
                fx: root.fx
            })
        }
    }

    property bool held: false
    function syncDemand() {
        if (held === automatic) return
        held = automatic
        Hypr.windowUsers = Math.max(0, Hypr.windowUsers + (held ? 1 : -1))
    }
    onAutomaticChanged: {
        syncDemand()
        if (!automatic) { settle.stop(); settled = "normal" }
        else settle.restart()
    }
    onCandidateChanged: if (automatic) settle.restart()
    Component.onCompleted: {
        syncDemand()
        if (automatic) settle.restart()
    }
    Component.onDestruction: if (held) Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1)
    Timer { id: settle; interval: 900; onTriggered: if (root.automatic) root.settled = root.candidate }
}
