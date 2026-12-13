pragma ComponentBehavior: Bound

import "root:/theme"
import Quickshell
import Quickshell.Io
import QtQuick

// FilesController is the only place that talks to filesd.py.  Views render the
// ListModel and call navigate()/openEntry(); they never run os.scandir on the
// GUI thread.
Item {
    id: root

    property string path: ""
    property string parentPath: ""
    property string home: Quickshell.env("HOME") || ""
    property var places: []
    property string query: ""
    property bool showHidden: false
    property string sortBy: "name"
    property bool sortDesc: false
    property bool dirsFirst: true
    property bool loading: false
    property string error: ""
    property int total: 0
    property int shown: 0
    property bool truncated: false
    property string selectedPath: ""
    property string viewMode: "list"
    property var thumbs: ({})
    property var history: []
    property int historyIndex: -1
    property string startPath: ""

    readonly property bool canBack: historyIndex > 0
    readonly property bool canForward: historyIndex >= 0
        && historyIndex < history.length - 1
    readonly property bool canUp: parentPath.length > 0 && parentPath !== path
    readonly property var model: filesModel
    readonly property var selectedEntry: entryAt(indexOf(selectedPath))

    signal selectRequested(int index)

    property int _nextId: 0
    property int _activeId: 0
    property string _pendingSelect: ""
    property var _pendingWrites: []
    property var _pendingThumbs: ({})
    property bool _stopping: false

    ListModel { id: filesModel }

    function _write(message) {
        const line = JSON.stringify(message) + "\n"
        if (backend.running) backend.write(line)
        else root._pendingWrites.push(line)
    }

    function start() {
        root.home = Quickshell.env("HOME") || root.home
        if (!backend.running) backend.running = true
        const target = root.startPath.length > 0 ? root.startPath : root.home
        root.navigate(target, true)
    }

    function navigate(target, push) {
        let value = String(target || "").trim()
        if (value.length === 0) value = root.home
        if (push !== false) {
            const next = root.history.slice(0, root.historyIndex + 1)
            if (next.length > 0 && next[next.length - 1] === value) {
                root.refresh()
                return
            }
            next.push(value)
            root.history = next
            root.historyIndex = next.length - 1
        }
        root._list(value)
    }

    function _list(target) {
        root._nextId += 1
        root._activeId = root._nextId
        root.loading = true
        root.error = ""
        root.selectedPath = ""
        filesModel.clear()
        root._write({
            id: root._activeId,
            cmd: "list",
            path: target,
            showHidden: root.showHidden,
            sort: root.sortBy,
            desc: root.sortDesc,
            dirsFirst: root.dirsFirst,
            query: root.query
        })
    }

    function refresh() {
        if (root.path.length > 0) root._list(root.path)
        else root.navigate(root.home, true)
    }

    function back() {
        if (!root.canBack) return
        root.historyIndex -= 1
        root._list(root.history[root.historyIndex])
    }

    function forward() {
        if (!root.canForward) return
        root.historyIndex += 1
        root._list(root.history[root.historyIndex])
    }

    function up() {
        if (root.canUp) root.navigate(root.parentPath, true)
    }

    function goHome() {
        root.navigate(root.home, true)
    }

    function toggleHidden() {
        root.showHidden = !root.showHidden
        root.refresh()
    }

    function setQuery(value) {
        const next = String(value || "")
        if (next === root.query) return
        root.query = next
        searchTimer.restart()
    }

    function setSort(value) {
        if (value === root.sortBy) {
            root.sortDesc = !root.sortDesc
        } else {
            root.sortBy = String(value)
            root.sortDesc = false
        }
        root.refresh()
    }

    function toggleView() {
        root.viewMode = root.viewMode === "list" ? "grid" : "list"
    }

    function indexOf(target) {
        for (let i = 0; i < filesModel.count; i++) {
            if (filesModel.get(i).path === target) return i
        }
        return -1
    }

    function entryAt(index) {
        if (index < 0 || index >= filesModel.count) return null
        return filesModel.get(index)
    }

    function select(index) {
        const entry = root.entryAt(index)
        root.selectedPath = entry ? entry.path : ""
    }

    function openEntry(entry) {
        if (!entry) return
        if (entry.isDir) root.navigate(entry.path, true)
        else root.openFile(entry.path)
    }

    function openSelected() {
        const entry = root.selectedEntry
        if (entry) root.openEntry(entry)
        else if (filesModel.count > 0) root.openEntry(root.entryAt(0))
    }

    function openFile(target) {
        opener.command = ["sh", "-c",
            'PATH="$HOME/.local/bin:$HOME/bin:$HOME/.cargo/bin:$PATH" exec edots open "$1"',
            "edots", String(target)]
        opener.running = false
        opener.running = true
    }

    function requestThumb(entry) {
        if (!entry || entry.isDir || !entry.path) return
        if (root.thumbs[entry.path] !== undefined) return
        if (root._pendingThumbs[entry.path]) return
        const pending = Object.assign({}, root._pendingThumbs)
        pending[entry.path] = true
        root._pendingThumbs = pending
        root._write({ cmd: "thumb", path: entry.path, size: 320 })
    }

    function thumbFor(target) {
        return root.thumbs[target] !== undefined ? root.thumbs[target] : ""
    }

    function _onStart(message) {
        if (message.id !== root._activeId) return
        root.path = message.path || root.path
        root.parentPath = message.parent || ""
        root.home = message.home || root.home
        root.places = message.places || []
        root._pendingSelect = message.select || ""
        root.loading = true

        // The backend canonicalises symlinks and `..`; keep history in step so
        // Back returns to the real path, not the spelling the user typed.
        if (root.historyIndex >= 0
                && root.history[root.historyIndex] !== root.path) {
            const next = root.history.slice()
            next[root.historyIndex] = root.path
            root.history = next
        }
    }

    function _onDone(message) {
        if (message.id !== root._activeId) return
        root.loading = false
        root.total = Number(message.total || 0)
        root.shown = Number(message.shown || 0)
        root.truncated = !!message.truncated
        const select = root._pendingSelect
        root._pendingSelect = ""
        if (select.length > 0) {
            const index = root.indexOf(select)
            if (index >= 0) {
                root.selectedPath = select
                root.selectRequested(index)
            }
        }
        root._write({ cmd: "watch", path: root.path })
    }

    function _onLine(line) {
        let message
        try {
            message = JSON.parse(line)
        } catch (e) {
            console.warn("files: bad backend line:", line)
            return
        }
        switch (message.event) {
        case "start":
            root._onStart(message)
            break
        case "batch":
            if (message.id !== root._activeId) return
            for (let i = 0; i < message.entries.length; i++)
                filesModel.append(message.entries[i])
            break
        case "done":
            root._onDone(message)
            break
        case "error":
            if (message.id !== undefined && message.id !== root._activeId
                    && message.id !== 0) return
            root.loading = false
            root.error = message.error || "Unknown error"
            break
        case "cancelled":
            if (message.id === root._activeId) root.loading = false
            break
        case "changed":
            if (message.path === root.path) changedTimer.restart()
            break
        case "thumb": {
            const map = Object.assign({}, root.thumbs)
            map[message.path] = message.source || ""
            root.thumbs = map
            const pending = Object.assign({}, root._pendingThumbs)
            delete pending[message.path]
            root._pendingThumbs = pending
            break
        }
        }
    }

    Process {
        id: backend
        command: ["python3",
            Quickshell.env("EDOTS_FILES_DAEMON")
                || (root.home + "/.config/quickshell/files/scripts/filesd.py")]
        stdinEnabled: true
        stdout: SplitParser { onRead: function (line) { root._onLine(line) } }
        stderr: SplitParser {
            onRead: function (line) { console.warn("filesd:", line) }
        }
        onStarted: {
            const queued = root._pendingWrites
            root._pendingWrites = []
            for (let i = 0; i < queued.length; i++) backend.write(queued[i])
        }
        onExited: {
            root.loading = false
            if (!root._stopping) restartTimer.restart()
        }
    }

    Process {
        id: opener
        onExited: function (code, status) {
            if (code !== 0) console.warn("edots open exited with", code)
        }
    }

    Timer {
        id: searchTimer
        interval: 240
        repeat: false
        onTriggered: root.refresh()
    }

    Timer {
        id: changedTimer
        interval: 280
        repeat: false
        onTriggered: root.refresh()
    }

    Timer {
        id: restartTimer
        interval: 1200
        repeat: false
        onTriggered: if (!backend.running) backend.running = true
    }

    Component.onDestruction: {
        root._stopping = true
        backend.running = false
    }
}
