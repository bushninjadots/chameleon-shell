.pragma library

// Touched — attributes the ShellState writes made while a settings control emits its change signal.
// A control does begin(this) → emits → end(); ShellState.set calls note(file, path) in between, so the
// control learns exactly which state path it owns without hard-coding a path at every call site.

var control = null
var last = null

function begin(c) { control = c; last = null }
function note(file, path) { if (control) last = { file: file, path: path } }
function end() { control = null }
