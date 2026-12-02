import QtQuick
import Quickshell
import Quickshell.Services.Pam

// LockAuth — the PAM conversation for lock/shell.qml (kept out of it for the 280-line ceiling). Self-contained like
// the rest of lock/: no qs.* imports. State (pass, busy, phase, pamPrompt, …) lives on the lock root; this drives it.
// chameleon-7m7: only the first hidden prompt of an attempt gets the typed password; any further prompt (OTP, second
// factor) or a visible one is shown with its own text and answered by what the user types next; Escape aborts it.
// PAM info lines (e.g. "place your finger") go to the status line.
Item {
    id: auth
    required property var lock

    function submit() {
        if (lock.phase === "ok") return
        if (lock.pamPrompt !== "") {                       // answering a follow-up prompt (an empty answer is allowed)
            const answer = lock.pass
            lock.pamPrompt = ""; lock.pass = ""; lock.busy = true
            if (lock.preview) previewCheck.restart(); else pam.respond(answer)
            return
        }
        if (lock.busy || lock.pass === "") return
        auth.cancelled = false; lock.busy = true; lock.pamAnswers = 0; lock.pamInfo = ""
        if (lock.preview) { previewCheck.restart(); return }
        pam.start()
    }
    // a deliberate Escape is not a failed attempt: abort() can still report completion/error, so ignore the rest
    property bool cancelled: false
    function cancelPrompt() {
        if (!lock.preview && pam.active) { auth.cancelled = true; pam.abort() }
        lock.pamPrompt = ""; lock.pamInfo = ""; lock.pass = ""; lock.busy = false
    }
    function fail(msg) { lock.busy = false; lock.pass = ""; lock.pamPrompt = ""; lock.pamInfo = ""; lock.attempts++; lock.phase = "bad"; lock.failMsg = msg || "" }
    PamContext {
        id: pam
        config: "hyprlock"
        user: lock.user
        onPamMessage: {
            if (!responseRequired) { lock.pamInfo = message || ""; return }
            if (lock.pamAnswers === 0 && !responseVisible) { lock.pamAnswers++; respond(lock.pass); return }
            lock.pamAnswers++
            lock.pamPrompt = (message || "Response").trim()
            lock.pamEcho = responseVisible
            lock.pass = ""; lock.busy = false
        }
        onCompleted: result => {
            if (auth.cancelled) { auth.cancelled = false; return }
            if (result === PamResult.Success) { lock.busy = false; lock.unlock(); return }
            fail(message && messageIsError ? message : "")
        }
        onError: err => {
            if (auth.cancelled) { auth.cancelled = false; return }
            fail("pam error: " + PamError.toString(err))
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
