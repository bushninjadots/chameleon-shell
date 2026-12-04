.pragma library
// PhoneSendLogic — pure payload and argv building for the Stash "send to phone" action.
// Kept free of Qt so tools/phone-send-check.mjs can run it under Node.

function filePath(uri) {
    const value = String(uri ?? "")
    const path = value.indexOf("file://") === 0 ? value.slice(7) : value
    try { return decodeURIComponent(path) } catch (_) { return path }
}

function itemPayload(item) {
    if (!item) return { kind: "text", text: "" }
    if (item.kind === "file") return { kind: "files", paths: [filePath(item.value)] }
    return { kind: "text", text: String(item.value ?? "") }
}

function buildCommand(cliPath, target, payload) {
    const command = ["/usr/bin/timeout", "45", cliPath, "send", "--to", target, "--timeout", "45"]
    if (payload.kind === "files") return command.concat(payload.paths || [])
    return command.concat(["--stdin"])
}

function stdinFor(payload) {
    return payload.kind === "text" ? String(payload.text ?? "") : ""
}

function resultForExit(code) {
    if (Number(code) === 0) return "ok"
    if (Number(code) === 124) return "timeout"
    if (Number(code) === 126 || Number(code) === 127) return "missing"
    return "failed"
}
