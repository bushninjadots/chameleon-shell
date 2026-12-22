#!/usr/bin/env node
// qsb-same — do two compiled shaders (.qsb) hold the same shader?   tools/qsb-same.mjs A.qsb B.qsb   (exit 0 same, 1 not)
// A .qsb is Qt's qCompress(): a 4-byte big-endian length, then a zlib stream. The compressed bytes depend on which zlib
// Qt was built with (Arch, nixpkgs and Ubuntu differ), so comparing files calls identical shaders stale. Compare the
// unpacked contents instead: every byte of the shader still has to match.
import { readFileSync, realpathSync } from "node:fs"
import { fileURLToPath } from "node:url"
import { inflateSync } from "node:zlib"

function unpack(path) {
    const raw = readFileSync(path), data = inflateSync(raw.subarray(4))
    if (data.length !== raw.readUInt32BE(0)) throw new Error(path + ": length header does not match its contents")
    return data
}
export const sameShader = (a, b) => unpack(a).equals(unpack(b))

if (process.argv[1] && realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) {
    if (process.argv.length !== 4) { console.error("usage: qsb-same.mjs A.qsb B.qsb"); process.exit(2) }
    process.exit(sameShader(process.argv[2], process.argv[3]) ? 0 : 1)
}
