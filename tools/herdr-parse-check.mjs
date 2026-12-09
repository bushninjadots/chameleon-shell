import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { runInNewContext } from "node:vm";

function load(name) {
    const source = readFileSync(new URL(`../services/herdr/${name}.js`, import.meta.url), "utf8");
    return runInNewContext(source.replace(/^\.pragma library\s*/m, "") + "\nthis");
}
const P = load("HerdrParse"), H = load("HerdrHistory");
let checks = 0;
function eq(actual, expected) {
    assert.deepEqual(JSON.parse(JSON.stringify(actual)), expected);
    checks++;
}
const now = 1700000000000;
const terminal = (address, state, fields = {}) => ({
    address, state: "live", status: { state, app: "claude-code" }, status_ms: now - 20000, ...fields
});
const agents = P.snapshot(JSON.stringify({ terminals: [
    terminal("t1", "blocked", { cwd: "/src/project/", title: " Refactor | project ", labels: { "herdr.summary": "Auth" } }),
    terminal("t2", "done", { cwd: "/src/project", parent: "t1" }),
    terminal("t3", "idle", { cwd: "/src/idle" }),
    terminal("remote/t4", "done", { labels: { "herdr.space": "sp", where: "Other / Tab" }, status: { state: "done", app: "codex" } }),
    terminal("t5", "error", { state: "dead" })
] }));
eq(Object.keys(agents).length, 4);
eq(agents.t1.title, "Refactor");
eq(agents.t1.rawSpaceId, "project");
eq(agents.t1.summary, "Auth");
eq(agents.t1.appName, "Claude Code");
eq(agents["remote/t4"].appName, "Codex");
eq(agents["remote/t4"].spaceId, "remote/sp");
eq(P.appName("antigravity"), "Antigravity");
eq(P.offlineMachines('{"machines":[{"name":"a","state":"connected"},{"name":"b","state":"offline"}]}'), ["b"]);
eq(P.offlineMachines("invalid"), null);
const model = P.model(agents, null, now, now - 30000, "", false);
eq(model.machineIDs, ["", "remote"]);
eq(model.machineGroups[0].hiddenIdleCount, 1);
eq(model.workspaces.map(w => w.top.address), ["t1", "remote/t4"]);
eq(model.doneCount, 2);
eq(model.unseenFinishedCount, 1);
eq(model.oldestWaitSeconds, 20);
const queueAgents = {
    needsOld: { address: "needs-old", rawSpaceId: "alpha", spaceId: "alpha", spaceName: "Alpha", appName: "Claude Code", summary: "Old request", state: "needs", waitS: 90, sinceMs: now - 90000, ageText: "1m", isChild: false },
    needsChild: { address: "needs-child", rawSpaceId: "beta", spaceId: "beta", spaceName: "Beta", appName: "Codex", summary: "Child request", state: "needs", waitS: 60, sinceMs: now - 60000, ageText: "1m", isChild: true },
    needsYoung: { address: "needs-young", rawSpaceId: "gamma", spaceId: "gamma", spaceName: "Gamma", appName: "Claude Code", summary: "Young request", state: "needs", waitS: 10, sinceMs: now - 10000, ageText: "now", isChild: false },
    faultOld: { address: "fault-old", rawSpaceId: "delta", spaceId: "delta", spaceName: "Delta", appName: "Antigravity", summary: "Fault", state: "fault", waitS: 120, sinceMs: now - 120000, ageText: "2m", isChild: false },
    working: { address: "working", state: "working", waitS: 200, sinceMs: now - 200000 }
};
eq(P.queue(queueAgents, {}).map(a => a.address), ["needs-old", "needs-child", "needs-young", "fault-old"]);
eq(P.queue(queueAgents, { "needs-old": now }).map(a => a.address), ["needs-child", "needs-young", "fault-old"]);
eq(P.queue(queueAgents, { "needs-old": now - 100000 }).map(a => a.address), ["needs-old", "needs-child", "needs-young", "fault-old"]);
eq(P.queue({ needsChild: queueAgents.needsChild }, {}).map(a => [a.app, a.isChild]), [["Codex", true]]);
eq(P.queue({}, {}), []);
eq(P.model(agents, null, now, 0, "remote", false).needsYouCount, 0);
eq(P.model(agents, null, now, 0, "missing", true).workspaces.length, 3);
eq(P.transitions({}, agents).map(a => a.address), ["t1", "remote/t4"]);
eq(P.announcementFor(P.transitions({}, agents)).text, "project needs you and 1 more");
eq(P.cleanRead("╭────╮\n● \x1b[32mThe changes are ready\x1b[0m\n   and verified.\n- Includes a regression test\n● Read 4 files\n⎿ noise\n✻ Worked for 1h 27m\n● recap: The next step is review.\nshift+tab", 2),
   ["The changes are ready and verified.\n–  Includes a regression test", "Recap: The next step is review."]);
const migrated = H.normalizeOnLoad({ agents: { t1: { spans: [[now-90000, now-60000, "working"], [now-60000, now-30000, "working"]] } }, you: [[now-90000, now-60000, "t1"]] }, now, now);
eq(migrated.version, 2);
eq(migrated.spans.t1.length, 1);
eq(migrated.you[0].spaceID, migrated.meta.t1.spaceID);
const history = H.emptyHistory(now-120000);
const worker = { ...agents.t1, sinceMs: now-100000 };
H.recordAgents(history, { t1: worker, t2: { ...agents.t2, state: "working", sinceMs: now-60000 } }, now-50000);
H.recordYou(history, "project", "Project", now-50000);
H.recordYou(history, "", "", now-20000);
const trace = H.buildTrace(history, 120, now, "", 12);
eq(trace.lanes.map(l => [l.id, l.depth]), [["t1", 0], ["t2", 1]]);
eq(trace.lanes[0].waited, 100);
eq(trace.lanes[0].unattended, 70);
eq(trace.lanes[1].ran, 60);
eq(H.miniLanes(history, now, "").map(l => l.id), ["t1"]);
H.recordAgents(history, {}, now);
eq(history.spans.t1.at(-1).end, now);
const reopened = H.normalizeOnLoad({ ...history, spans: { t1: [{ ...history.spans.t1[0], end: null }] } }, now-1000, now);
eq(reopened.spans.t1[0].end, now-1000);
const many = H.emptyHistory(now-120000);
H.recordAgents(many, Object.fromEntries(Array.from({ length: 6 }, (_, i) => ["t" + i, { ...worker, sinceMs: now-20000 + i }])), now-1000);
eq(H.miniLanes(many, now, "").map(l => l.id), ["t0", "t1", "t2", "t3"]);
// demo mode: invented agents go through the real parser; trace carries hover text and the unattended figure
const D = load("HerdrDemo");
const demoSnap = P.snapshot(D.line(now));
const demoModel = P.model(demoSnap, null, now, now - 3600000, "", false);
eq([Object.keys(demoSnap).length, demoModel.needsYouCount, demoModel.workingCount, demoModel.machineIDs], [9, 1, 4, ["", "build-box", "gpu-rig"]]);
const demoTrace = H.buildTrace(D.history(now), 3600, now, "", 12);
eq([demoTrace.lanes.length, demoTrace.you.length, demoTrace.recordingSinceText], [8, 4, ""]);
eq(demoTrace.lanes[0].segments.at(-1).when.endsWith("now · 9m"), true);
eq(typeof demoTrace.lanes[0].unattendedText, "string");
eq(H.buildTrace(D.history(now), 3600, now, "build-box", 12).lanes.every(l => l.meta.machine === "build-box"), true);
// the local machine ("" id) can be filtered on its own through the "@local" token
eq(P.model(demoSnap, null, now, now, "@local", false).workingCount, 1);
eq(P.effectiveFilter(["", "gpu-rig"], "@local"), "@local");
eq(H.buildTrace(D.history(now), 3600, now, "@local", 12).lanes.every(l => l.meta.machine === ""), true);
console.log(`Herdr parser and history: ${checks} assertions passed`);
