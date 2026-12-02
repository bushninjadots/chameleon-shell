.pragma library

// WallOutputs — which outputs are new since the last screen list (chameleon-kmv: a hotplugged output starts on
// awww's empty surface and gets the current picture). Pure; checked by tools/wall-outputs-check.mjs.

// -> names in next that were not in prev, in next's order, deduplicated, empty names dropped
function newOutputs(prev, next) {
    var seen = {}, out = []
    for (var i = 0; i < (prev || []).length; i++) seen[prev[i]] = true
    for (var j = 0; j < (next || []).length; j++) {
        var n = String(next[j] || "")
        if (!n || seen[n]) continue
        seen[n] = true
        out.push(n)
    }
    return out
}
