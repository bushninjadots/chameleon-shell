// validator-source — services/state/StateValidator.js as one plain script for the checks that load it through vm: the rules it
// imports (StateRules.js, which needs LayoutNames.js) come first, as objects; pragma and import lines are gone.
import { readFileSync } from "node:fs"

const read = name => readFileSync(new URL("../services/state/" + name, import.meta.url), "utf8").replace(/^\.(pragma|import).*$/gm, "")
export function validatorSource() {
    const wrap = (as, code) => "var " + as + " = (function () {\n" + code + "\nreturn { " + [...code.matchAll(/^function (\w+)/gm)].map(m => m[1]).join(", ") + " }\n})()\n"
    return wrap("LayoutNames", read("LayoutNames.js")) + wrap("R", read("StateRules.js")) + read("StateValidator.js")
}
