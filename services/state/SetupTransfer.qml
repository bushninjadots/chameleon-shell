import QtQuick
import Quickshell
import Quickshell.Io
import "./Invariants.js" as Inv
import "./StateHelpers.js" as H
import "./StateValidator.js" as V
import "./StateRepair.js" as R
import "./IpcParse.js" as Ipc
import "../hypr/HyprOptions.js" as Options

// SetupTransfer — whole-setup export/import (IPC target chameleon-setup) and restoreDomains(), which StateDoctor uses
// for snapshots too. Limited to the five settings domains; every domain is checked before any is applied. Retired values
// are replaced in both; repair (snapshots, the user's own settings) also resets single unusable values instead of refusing.
QtObject {
    id: xfer
    required property var host

    function restoreDomains(doc, expectedGeneration, repair) {
        if (host.safeMode) return "ERR: recovery startup does not import or restore saved state"
        if (!host.allDomainsReady || host.pendingWrites || host.editGeneration !== expectedGeneration) return "ERR: settings changed or writes are pending"
        const defs = { theme: host.defaultTheme, geometry: host.defaultGeometry, layout: host.defaultLayout, hud: host.defaultHud, hypr: host.defaultHypr }
        const next = {}
        for (const k of Object.keys(defs)) {
            if (!doc || !doc[k]) return "ERR: missing snapshot domain " + k
            if (typeof doc[k] !== "object" || Array.isArray(doc[k])) return "ERR: invalid " + k + " document"
            const raw = H.clone(doc[k]); R.migrateRetired(k, raw)
            const dropped = repair ? R.repairDocument(k, raw, defs[k]) : []
            if (dropped.length) console.warn("chameleon: snapshot values reset in", k + ":", dropped.slice(0, 12).join(", "))
            const version = raw.version; delete raw.version
            if (version !== undefined && (!Number.isInteger(version) || version < 0 || version > host.schemaVersion)) return "ERR: unsupported snapshot version"
            const err = V.checkDocument(k, raw, defs[k]); if (err) return err
            next[k] = H.merge(defs[k], raw)
        }
        H.normalizeLayout(next.layout); H.stripRetiredGeometry(next.geometry)
        for (const k of Object.keys(defs)) { const err = V.checkDocument(k, next[k], defs[k]); if (err) return err }
        const fatal = Inv.fatal(Inv.check(next)); if (fatal.length) return "ERR: " + fatal.map(Inv.line).join("; ")
        for (const k of Object.keys(defs)) { host[k] = next[k]; host.scheduleSave(k) }
        return ""
    }

    property IpcHandler ipc: IpcHandler {
    target: "chameleon-setup"
    function exportJson(): string {
        if (host.safeMode || !host.allDomainsReady) return "ERR: settings not ready"
        return JSON.stringify({ format: "chameleon-setup", version: 1, schemaVersion: host.schemaVersion,
            domains: { theme: host.theme, geometry: host.geometry, layout: host.layout, hud: host.hud, hypr: host.hypr } })
    }
    function importB64(encoded: string): string {
        if (host.safeMode || !host.allDomainsReady || host.pendingWrites) return "ERR: settings not ready or writes pending"
        if (encoded.length > 120000) return "ERR: setup exceeds IPC size limit"
        const parsed = Ipc.parseB64Arg(encoded)
        if (parsed.error) return parsed.error
        const bundle = parsed.value
        if (!bundle || bundle.format !== "chameleon-setup" || bundle.version !== 1 || bundle.schemaVersion !== host.schemaVersion)
            return "ERR: unsupported setup version"
        // a setup can come from anybody: of Hyprland's options it brings only those for the look (HyprOptions.js SHARED)
        const geometry = bundle.domains?.geometry, theirs = geometry?.hyprPersist
        let left = []
        if (geometry && typeof geometry === "object" && (theirs === undefined || (theirs && typeof theirs === "object" && !Array.isArray(theirs)))) {
            const taken = Options.shared(theirs, host.geometry.hyprPersist)
            geometry.hyprPersist = taken.options; left = taken.left
        }
        const error = xfer.restoreDomains(bundle.domains, host.editGeneration)
        return error || "OK: setup applied; settings queued for saving" + (left.length
            ? ". Left out, because they are not about the look: " + left.slice(0, 20).map(k => k.replace(/[^\w:.]/g, "?").slice(0, 60)).join(", ") + (left.length > 20 ? " and " + (left.length - 20) + " more" : "") : "")
    }
    }
}
