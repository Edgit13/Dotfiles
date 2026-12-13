pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// AppsService — the Settings side of edots/bin/apps.py.
//
// The script is the single source of truth: it scans desktop entries, writes
// apps.json, mirrors the legacy general.json keys, registers MIME defaults and
// generates the environment files. QML only asks it questions and shows the
// answers, so the Settings page and the command line can never disagree.
Singleton {
    id: root

    // Installed desktop entries: { id, name, icon, exec, binary, categories... }
    property var apps: []
    // Best app for every role when the user has not chosen one.
    property var detected: ({})
    // Apps for the role currently open in the picker.
    property var roleApps: []
    property string roleAppsRole: ""
    property bool roleAppsLoading: false
    property bool roleAppsAll: false

    property bool scanning: false
    property bool busy: false
    property string error: ""
    property string status: ""
    property string pendingRole: ""

    signal roleAppsLoaded()
    signal scanned()
    signal applied(string role)

    Component.onCompleted: scan()

    // The shell is started by the compositor, whose PATH often lacks the user
    // bin dirs where `edots` is installed. Run it through sh with them added.
    function _cmd(args) {
        return ["sh", "-c",
                'PATH="$HOME/.local/bin:$HOME/bin:$HOME/.cargo/bin:$PATH" exec edots "$@"',
                "edots"].concat(args)
    }

    // A process that exits non-zero never produced JSON: reset the busy flags
    // and say why instead of leaving the page stuck on "scanning".
    function _failed(what, code) {
        root.scanning = false
        root.busy = false
        root.pendingRole = ""
        root.roleAppsLoading = false
        root.error = "edots apps " + what + " failed (exit " + code + "). Is the edots command installed and in PATH?"
    }

    function scan() {
        if (root.scanning) return
        root.error = ""
        root.scanning = true
        scanProc.running = false
        scanProc.running = true
    }

    function _json(text, fallback) {
        if (!text || !text.trim()) return fallback
        try { return JSON.parse(text) } catch (e) {
            root.error = String(e)
            return fallback
        }
    }

    function _afterScan(text) {
        root.scanning = false
        const data = root._json(text, null)
        if (!data || !Array.isArray(data.apps)) {
            if (root.error.length === 0) root.error = "apps.py scan returned no apps"
            return
        }
        root.apps = data.apps
        root.scanned()
        detectProc.running = false
        detectProc.running = true
    }

    function _afterDetect(text) {
        const data = root._json(text, null)
        if (data && typeof data === "object") root.detected = data
    }

    // value: desktop id, a full command for a custom app, or "" for automatic.
    function setRole(role, value) {
        if (!role || root.busy) return
        root.busy = true
        root.pendingRole = role
        root.error = ""
        const text = String(value || "").trim()
        if (text.length === 0) {
            setProc.command = root._cmd(["apps", "unset", role, "--quiet", "--json"])
        } else {
            setProc.command = root._cmd(["apps", "set", role, text, "--quiet", "--json"])
        }
        setProc.running = false
        setProc.running = true
    }

    function _afterSet(text) {
        root.busy = false
        const role = root.pendingRole
        root.pendingRole = ""
        const data = root._json(text, null)
        if (data && data.entry) {
            root.status = data.entry.name || data.entry.exec || role
        } else {
            root.status = role
        }
        Settings.refresh()
        root.applied(role)
    }

    function applyAll() {
        if (root.busy) return
        root.busy = true
        root.error = ""
        applyProc.running = false
        applyProc.running = true
    }

    function _afterApply(text) {
        root.busy = false
        const data = root._json(text, null)
        if (!data) return
        const warnings = data.warnings || []
        root.error = warnings.length > 0 ? warnings.join("\n") : ""
        root.status = (data.changed || []).length > 0 ? "applied" : "unchanged"
        Settings.refresh()
    }

    function loadRoleApps(role, all) {
        if (!role) return
        root.roleAppsRole = role
        root.roleAppsAll = !!all
        root.roleAppsLoading = true
        root.roleApps = []
        roleListProc.command = root._cmd(all
            ? ["apps", "list", "--role", role, "--all", "--json"]
            : ["apps", "list", "--role", role, "--json"])
        roleListProc.running = false
        roleListProc.running = true
    }

    function _afterRoleApps(text) {
        const data = root._json(text, [])
        root.roleAppsLoading = false
        root.roleApps = Array.isArray(data) ? data : []
        root.roleAppsLoaded()
    }

    // StdioCollector.text is only complete once streamFinished fires; reading it
    // in onExited can see a half-empty buffer, which showed up as "no apps".
    Process {
        id: scanProc
        command: root._cmd(["apps", "scan", "--json"])
        stdout: StdioCollector { onStreamFinished: root._afterScan(text) }
        onExited: (code, status) => { if (code !== 0) root._failed("scan", code) }
    }
    Process {
        id: detectProc
        command: root._cmd(["apps", "detect", "--json"])
        stdout: StdioCollector { onStreamFinished: root._afterDetect(text) }
    }
    Process {
        id: setProc
        stdout: StdioCollector { onStreamFinished: root._afterSet(text) }
        onExited: (code, status) => { if (code !== 0) root._failed("set", code) }
    }
    Process {
        id: applyProc
        command: root._cmd(["apps", "apply", "--json"])
        stdout: StdioCollector { onStreamFinished: root._afterApply(text) }
        onExited: (code, status) => { if (code !== 0) root._failed("apply", code) }
    }
    Process {
        id: roleListProc
        stdout: StdioCollector { onStreamFinished: root._afterRoleApps(text) }
        onExited: (code, status) => { if (code !== 0) root._failed("list", code) }
    }
}
