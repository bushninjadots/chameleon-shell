import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import "Seal.js" as Seal

// LockAuth — the PAM conversation for lock/shell.qml (kept out of it for the 280-line ceiling). Self-contained like
// the rest of lock/: no qs.* imports. State (pass, busy, phase, pamPrompt, …) lives on the lock root; this drives it.
// chameleon-7m7: only the first hidden prompt of an attempt gets the typed password; any further prompt (OTP, second
// factor) or a visible one is shown with its own text and answered by what the user types next; Escape aborts it.
// PAM info lines (e.g. "place your finger") go to the status line.
Item {
    id: auth
    required property var lock

    property string clockFormat: "hh:mm AP"
    property string inkLevel: "full"     // layout.inkLevel, for the whole shell: full | light | off
    function ready() { layoutIn.waitForJob() }
    FileView {
        id: layoutIn
        path: Quickshell.shellDir + "/../state/layout.json"
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                const layout = JSON.parse(text()), value = layout.clockFormat
                if (layout.inkLevel === "light" || layout.inkLevel === "off") auth.inkLevel = layout.inkLevel
                if (typeof value === "string" && /^[A-Za-z0-9 :./,'-]{1,32}$/.test(value)) auth.clockFormat = Seal.timeOnly(value)      // the date has a line of its own
            } catch (e) {}
        }
    }
    function submit() {
        if (lock.phase === "ok" || auth.cancelled) return
        if (lock.pamPrompt !== "") {                       // answering a follow-up prompt (an empty answer is allowed)
            const answer = lock.pass
            lock.pamPrompt = ""; lock.pass = ""; lock.busy = true
            if (lock.preview) previewCheck.restart(); else pam.respond(answer)
            return
        }
        if (lock.busy || (!lock.preview && pam.active) || lock.pass === "") return
        terminalHandled = false
        lock.busy = true; lock.pamAnswers = 0; lock.pamInfo = ""
        if (lock.preview) { previewCheck.restart(); return }
        if (!pam.start() && !terminalHandled) fail("PAM could not start")
    }
    // a deliberate Escape is not a failed attempt: abort() can still report completion/error, so ignore the rest
    property bool cancelled: false
    property bool terminalHandled: false
    function settleCancel() {
        Qt.callLater(() => {
            if (!auth.cancelled || pam.active) return
            auth.cancelled = false
            lock.busy = false
        })
    }
    function cancelPrompt() {
        auth.cancelled = !lock.preview && pam.active
        lock.pamPrompt = ""; lock.pamInfo = ""; lock.pass = ""; lock.busy = auth.cancelled
        if (auth.cancelled) { pam.abort(); settleCancel() }
    }
    function fail(msg) { lock.busy = false; lock.pass = ""; lock.pamPrompt = ""; lock.pamInfo = ""; lock.attempts++; lock.phase = "bad"; lock.failMsg = msg || "" }
    PamContext {
        id: pam
        config: Quickshell.env("LOCK_PAM") || "hyprlock"      // tools/lock.sh picks one that is there
        user: lock.user
        onActiveChanged: if (!active && auth.cancelled) auth.settleCancel()
        onPamMessage: {
            if (auth.cancelled) return
            if (!responseRequired) { lock.pamInfo = message || ""; return }
            if (lock.pamAnswers === 0 && !responseVisible) { lock.pamAnswers++; respond(lock.pass); return }
            lock.pamAnswers++
            lock.pamPrompt = (message || "Response").trim()
            lock.pamEcho = responseVisible
            lock.pass = ""; lock.busy = false
        }
        onCompleted: result => {
            if (auth.cancelled) { auth.settleCancel(); return }
            if (auth.terminalHandled) return
            auth.terminalHandled = true
            if (result === PamResult.Success) { lock.busy = false; lock.unlock(); return }
            fail(message && messageIsError ? message : "")
        }
        onError: err => {
            if (auth.cancelled) { auth.settleCancel(); return }
            if (auth.terminalHandled) return
            auth.terminalHandled = true
            fail("The password check failed: " + PamError.toString(err))
        }
    }
    // preview: LOCK_PREVIEW_PROMPT="Verification code:" stages one follow-up prompt before the fake unlock
    Timer { id: previewCheck; interval: 500
        onTriggered: {
            const p = Quickshell.env("LOCK_PREVIEW_PROMPT") || ""
            if (p && !lock.previewAsked) { lock.previewAsked = true; lock.pamPrompt = p; lock.pamEcho = false; lock.pass = ""; lock.busy = false; return }
            lock.busy = false; lock.unlock()
        } }
}
