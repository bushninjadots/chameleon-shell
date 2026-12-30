pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// GitActivityService — GitHub contributions (tools/github-activity.py, 15-min cache) and the local repos the
// user works in (tools/git-workspace-info.py). Refcounted: nothing runs while users === 0 (hold it with
// UsersDemand); the first user triggers a refresh. GitHub every 15 min, local repos every 30 s × pollScale.
Singleton {
    id: root

    property int users: 0
    readonly property bool active: users > 0

    // GitHub
    property bool ghOk: false
    property bool ghBusy: false
    property bool ghStale: false
    property string ghError: ""
    readonly property string ghMessage: ghBusy && !ghError ? qsTr("Asking GitHub…") : !ghError ? qsTr("Nothing from GitHub yet")   // for people, not the raw error
        : /not installed/.test(ghError) ? qsTr("This needs GitHub's own program: sudo pacman -S github-cli")
        : /GH_TOKEN|gh auth login/.test(ghError) ? qsTr("Not signed in to GitHub. Run: gh auth login")
        : /dial tcp|resolve|network|timed? ?out|connect/i.test(ghError) ? qsTr("GitHub can't be reached. It tries again by itself.") : qsTr("GitHub gave no answer. It tries again by itself.")
    property string ghLogin: ""
    property int ghOpenPrs: 0
    property int ghTotal: 0
    property int ghToday: 0
    property int ghWeek: 0
    property int ghStreak: 0
    property int ghBestStreak: 0
    property var ghDays: []          // 140 × {date, count, level}, Sunday-aligned (20 weeks)
    property var ghWeeks: []         // 20 × {start, total}

    // local git
    property bool reposBusy: false
    property bool reposStale: false
    property string reposError: ""
    property double ghLastMs: 0
    property double reposLastMs: 0
    property var repos: []           // ≤ 10 × {name, path, branch, ahead, behind, staged, modified, untracked, stashes, dirty, lastCommitTs, commits}
    property int selectedRepoIndex: 0
    readonly property var activeRepo: repos.length > 0 ? repos[Math.max(0, Math.min(repos.length - 1, selectedRepoIndex))] : null
    property var localGitDays: ({})  // {"YYYY-MM-DD": commits} over 140 days, every discovered repo

    readonly property string _tools: Quickshell.shellDir + "/tools/"
    property bool _ghAgain: false
    property bool _ghForceAgain: false
    property bool _reposAgain: false

    function refresh(force) {
        refreshGithub(force === true)
        refreshRepos()
    }
    function refreshGithub(force) {
        if (ghProc.running) { _ghAgain = true; _ghForceAgain = _ghForceAgain || force; return }
        ghBusy = true
        ghProc.command = force ? [_tools + "github-activity.py", "--force"] : [_tools + "github-activity.py"]
        ghProc.running = true
    }
    function refreshRepos() {
        if (repoProc.running) { _reposAgain = true; return }
        reposBusy = true
        repoProc.running = true
    }
    function selectRepo(idx) {
        if (repos.length === 0) { selectedRepoIndex = 0; return }
        selectedRepoIndex = Math.max(0, Math.min(repos.length - 1, Number(idx) | 0))
    }
    function cycleRepo(delta) {
        if (repos.length === 0) return
        selectedRepoIndex = ((selectedRepoIndex + (Number(delta) | 0)) % repos.length + repos.length) % repos.length
    }

    onActiveChanged: {
        if (active) {
            const now = Date.now()
            if (!ghLastMs || now - ghLastMs >= Math.round((ghStale ? 120000 : 900000) * ContextProfile.pollScale)) refreshGithub(false)
            if (!reposLastMs || now - reposLastMs >= Math.round(30000 * ContextProfile.pollScale)) refreshRepos()
        }
        else { _ghAgain = false; _ghForceAgain = false; _reposAgain = false }
    }

    Timer {
        interval: Math.round((root.ghStale || root.ghError ? 120000 : 900000) * ContextProfile.pollScale)
        repeat: true
        running: root.active
        onTriggered: root.refreshGithub(false)
    }
    Timer {
        interval: Math.round(30000 * ContextProfile.pollScale)
        repeat: true
        running: root.active
        onTriggered: root.refreshRepos()
    }

    Process {
        id: ghProc
        stdout: StdioCollector {
            onStreamFinished: {
                let j = null
                try { j = JSON.parse(text) } catch (e) {}
                if (!j || j.ok !== true) {
                    root.ghOk = root.ghDays.length > 0
                    root.ghStale = root.ghOk
                    root.ghLastMs = Date.now()
                    root.ghError = j && j.error ? String(j.error) : qsTr("unreadable result")
                    return
                }
                root.ghLastMs = Date.now()
                root.ghOk = true
                root.ghError = ""
                root.ghStale = j.stale === true
                root.ghLogin = j.login || ""
                root.ghOpenPrs = Number(j.openPrs) || 0
                root.ghTotal = Number(j.total) || 0
                root.ghToday = Number(j.todayCount) || 0
                root.ghWeek = Number(j.weekCount) || 0
                root.ghStreak = Number(j.currentStreak) || 0
                root.ghBestStreak = Number(j.longestStreak) || 0
                root.ghDays = Array.isArray(j.days) ? j.days : []
                root.ghWeeks = Array.isArray(j.weeks) ? j.weeks : []
            }
        }
        onExited: code => {
            root.ghBusy = false
            if (code !== 0 && !root.ghOk) root.ghError = qsTr("github-activity.py exited with %1").arg(code)
            if (root._ghAgain && root.active) {
                const force = root._ghForceAgain
                root._ghAgain = false
                root._ghForceAgain = false
                root.refreshGithub(force)
            }
        }
    }

    Process {
        id: repoProc
        command: [root._tools + "git-workspace-info.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                let j = null
                try { j = JSON.parse(text) } catch (e) {}
                root.reposLastMs = Date.now()
                if (!j || j.ok === false || !Array.isArray(j.repos)) { root.reposStale = true; root.reposError = qsTr("Unreadable repository data"); return }
                root.reposStale = false; root.reposError = ""
                j.repos = j.repos.filter(r => r && typeof r.path === "string" && r.path.length > 0)
                // keep the same repo selected when the order changes
                const was = root.activeRepo ? root.activeRepo.path : ""
                root.repos = j.repos
                root.localGitDays = j.localGitDays || {}
                const at = j.repos.findIndex(r => r.path === was)
                root.selectRepo(at >= 0 ? at : root.selectedRepoIndex)
            }
        }
        onExited: code => {
            if (code !== 0) { root.reposStale = true; root.reposError = qsTr("Repository query failed (%1)").arg(code) }
            root.reposBusy = false
            if (root._reposAgain && root.active) { root._reposAgain = false; root.refreshRepos() }
        }
    }

    IpcHandler {
        target: "git"
        function refresh(): void { root.refresh(true) }
        function nextRepo(): string { root.cycleRepo(1); return root.activeRepo ? root.activeRepo.name : "" }
        function status(): string {
            return JSON.stringify({ users: root.users, ghOk: root.ghOk, ghStale: root.ghStale, ghError: root.ghError,
                                    ghLogin: root.ghLogin, ghTotal: root.ghTotal, ghToday: root.ghToday, ghWeek: root.ghWeek,
                                    ghStreak: root.ghStreak, repos: root.repos.length,
                                    activeRepo: root.activeRepo ? root.activeRepo.name : "" })
        }
    }
}
