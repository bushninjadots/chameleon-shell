import assert from "node:assert/strict"
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("../", import.meta.url))
const script = join(root, "tools/upgrade-system.sh")
const service = readFileSync(join(root, "services/UpdatesService.qml"), "utf8")
assert.match(service, /tools\/upgrade-system\.sh/)
assert.match(service, /function upgradeFinished\(\)[\s\S]*?recheck\.stop\(\)[\s\S]*?refresh\(\)/)
assert.match(service, /target: "chameleon-updates"[\s\S]*?function upgradeFinished\(\): void \{ root\.upgradeFinished\(\) \}/)

for (const upgradeExit of [0, 7]) {
    const fixture = mkdtempSync(join(tmpdir(), "chameleon-upgrade-refresh-"))
    try {
        const bin = join(fixture, "bin")
        mkdirSync(bin)
        const log = join(fixture, "calls")
        const yay = `#!/bin/sh\nprintf 'yay %s\\n' "$*" >> "$CALL_LOG"\nexit ${upgradeExit}\n`
        const qs = '#!/bin/sh\nprintf \'qs %s\\n\' "$*" >> "$CALL_LOG"\n'
        writeFileSync(join(bin, "yay"), yay, { mode: 0o700 })
        writeFileSync(join(bin, "qs"), qs, { mode: 0o700 })

        const result = spawnSync(script, [], {
            env: { ...process.env, PATH: `${bin}:${process.env.PATH}`, CALL_LOG: log },
            encoding: "utf8"
        })
        assert.equal(result.status, upgradeExit, result.stderr || result.stdout)
        assert.equal(readFileSync(log, "utf8"), "yay -Syu\nqs ipc call chameleon-updates upgradeFinished\n")
    } finally {
        rmSync(fixture, { recursive: true, force: true })
    }
}

console.log("PASS upgrade completion requests an immediate refresh and preserves yay's exit status")
