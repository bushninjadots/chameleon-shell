// validator-source — services/state/StateValidator.js as one plain script for the checks that load it through vm: the rules it
// imports (StateRules.js) come first, as the object R; pragma and import lines are gone.
import { readFileSync } from "node:fs"

const read = name => readFileSync(new URL("../services/state/" + name, import.meta.url), "utf8").replace(/^\.(pragma|import).*$/gm, "")
export function validatorSource() {
    const rules = read("StateRules.js")
    const names = [...rules.matchAll(/^function (\w+)/gm)].map(m => m[1])
    return "var R = (function () {\n" + rules + "\nreturn { " + names.join(", ") + " }\n})()\n" + read("StateValidator.js")
}
