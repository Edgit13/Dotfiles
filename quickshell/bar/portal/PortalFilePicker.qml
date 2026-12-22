import "root:/theme"
import "root:/settings"
import "root:/services"
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// ==========================================================================
// PortalFilePicker — нативний FileChooser для xdg-desktop-portal.
//
// edots-portal (D-Bus бекенд) кладе запит у $XDG_RUNTIME_DIR/edots-portal/
// і викликає `qs -c bar ipc call filepicker open <id>`. Тут показується
// діалог у стилі Edots: місця, breadcrumbs, пошук, фільтри, множинний
// вибір і режим збереження. Результат пишеться назад через
// `edots-portal respond <id> <json>`.
// ==========================================================================
Item {
    id: root

    // ── station ──
    property bool active: false
    property bool standalone: false
    signal picked(var data)
    property string requestId: ""
    property string requestPath: ""
    property var req: ({})
    property string currentDir: ""
    property string home: Quickshell.env("HOME") || "/"
    property string runtime: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/edots-portal"
    property string portalBin: "edots-portal"

    // ── listing / navigation ──
    property var entries: []
    property int currentIndex: 0
    property var selected: ({})
    property int anchorIndex: -1
    property var history: []
    property int historyIndex: -1
    property string pendingHistory: ""
    property bool pendingRemember: true
    property bool listing: false
    property string status: ""
    property bool searchMode: false
    property bool virtualRecent: false
    property string searchQuery: ""
    property bool suppressSearch: false

    // ── view options ──
    property bool showHidden: false
    property string sortMode: "name"
    property int activeFilter: -1
    property var places: []
    property var devices: []
    property var choiceValues: ({})

    // ── save / overwrite ──
    property string saveName: ""
    property bool overwriteAsk: false
    property string pendingAcceptPath: ""

    // ── path editing ──
    property bool editingPath: false

    readonly property var activeFilterDef: {
        const f = root.req.filters || []
        return (root.activeFilter >= 0 && root.activeFilter < f.length) ? f[root.activeFilter] : null
    }
    readonly property var crumbs: {
        if (root.virtualRecent) return []
        const out = []
        const parts = String(root.currentDir || "/").split("/")
        let acc = ""
        if (root.currentDir === "/") return [{ label: "/", path: "/" }]
        for (let i = 0; i < parts.length; i++) {
            if (parts[i] === "") continue
            acc += "/" + parts[i]
            out.push({ label: parts[i], path: acc })
        }
        return out
    }
    readonly property var targetScreen: {
        const list = Quickshell.screens
        const name = MangoService.focusedMonitor
        for (let i = 0; i < list.length; i++) if (list[i].name === name) return list[i]
        return list.length > 0 ? list[0] : null
    }
    readonly property bool saveMode: root.req.mode === "save"
    readonly property bool saveFilesMode: root.req.mode === "savefiles"
    readonly property bool directoryMode: root.req.mode === "open" && root.req.directory === true
    readonly property bool multiple: root.req.multiple === true
    readonly property bool hasFilters: (root.req.filters || []).length > 0
    readonly property string appId: String(root.req.app_id || "")
    readonly property var appEntry: {
        if (!root.appId) return null
        try { return DesktopEntries.heuristicLookup(root.appId) } catch (e) { return null }
    }
    readonly property string appName: {
        const custom = String(root.req.app_name || "").trim()
        if (custom.length > 0) return custom
        if (root.appEntry && root.appEntry.name) return root.appEntry.name
        return root.appId || "Edots"
    }
    readonly property string appIcon: {
        const custom = String(root.req.app_icon || "").trim()
        if (custom.length > 0)
            return Quickshell.iconPath(custom, "application-x-executable")
        let name = (root.appEntry && root.appEntry.icon) ? String(root.appEntry.icon) : ""
        name = name.replace(/^image:\/\/icon\//, "").split("?")[0].trim()
        return Quickshell.iconPath(name.length > 0 ? name : "application-x-executable",
                                   "application-x-executable")
    }
    readonly property string modeLabel: {
        if (root.saveMode) return Lang.t("ui.portal.saveTitle")
        if (root.saveFilesMode) return Lang.t("ui.portal.saveFiles")
        if (root.directoryMode) return Lang.t("ui.portal.pickFolder")
        if (root.multiple) return Lang.t("ui.portal.openFiles")
        return Lang.t("ui.portal.openTitle")
    }
    readonly property string title: {
        const t = String(root.req.title || "").replace(/_/g, "").trim()
        return t.length > 0 ? t : root.modeLabel
    }
    readonly property string acceptLabel: {
        const raw = String(root.req.accept_label || "").replace(/_/g, "").trim()
        if (raw.length > 0) return raw
        if (root.saveMode || root.saveFilesMode) return Lang.t("ui.portal.save")
        if (root.directoryMode) return Lang.t("ui.portal.select")
        return Lang.t("ui.portal.open")
    }
    readonly property string selectedSummary: {
        const n = root.selectedPaths().length
        if (n > 0) return Lang.tn("ui.portal.selected", n)
        return Lang.tn("ui.portal.items", root.entries.length)
    }
    readonly property int dpr: root.targetScreen ? (root.targetScreen.devicePixelRatio || 1) : 1

    function d(v) { return Theme.components.dp(v) }

    // ─────────────────────────── request lifecycle ───────────────────────────
    function openRequest(id) {
        // A real portal request always wins over the standalone Edots Picker.
        if (root.standalone) {
            root.standalone = false
            root.active = false
            root.requestId = ""
        }
        if (root.active && root.requestId !== id) {
            // One dialog at a time: cancel the previous one before showing the next.
            root.respond({ response: 1 })
        }
        root.requestId = id
        root.requestPath = root.runtime + "/req-" + id + ".json"
        root.active = false
        root.req = ({})
        root.status = ""
        requestView.reload()
    }

    function dismissRequest(id) {
        if (root.requestId !== id) return
        root.standalone = false
        root.active = false
        root.requestId = ""
        root.req = ({})
        root.entries = []
        root.selected = ({})
        root.overwriteAsk = false
        root.editingPath = false
        root.status = ""
    }

    function applyRequest(text) {
        let data
        try { data = JSON.parse(text) } catch (e) { data = null }
        if (!data || !data.id) { root.respond({ response: 2 }); return }
        root.applyData(data, false)
    }

    // Edots Picker app: same dialog, no D-Bus request. The result is emitted
    // through `picked` so ShellNext can open the chosen file/folder.
    function openStandalone(kind) {
        const folder = String(kind) === "folder"
        root.requestId = "standalone"
        root.requestPath = ""
        root.applyData({
            id: "standalone",
            mode: "open",
            directory: folder,
            multiple: !folder,
            title: folder ? Lang.t("ui.portal.pickFolder") : Lang.t("ui.portal.openFiles"),
            accept_label: folder ? Lang.t("ui.portal.select") : Lang.t("ui.portal.open"),
            current_folder: root.home,
            filters: [],
            choices: [],
            app_name: Lang.t("ui.picker.title"),
            app_icon: "system-file-manager"
        }, true)
    }

    function applyData(data, standalone) {
        root.standalone = standalone === true
        root.req = data
        if (data.helper) root.portalBin = String(data.helper)
        root.saveName = String(data.current_name || "")
        root.activeFilter = -1
        const filters = data.filters || []
        if (filters.length > 0) {
            let idx = 0
            const cf = String(data.current_filter || "")
            if (cf.length > 0) {
                for (let i = 0; i < filters.length; i++)
                    if (String(filters[i].name || "") === cf) { idx = i; break }
            }
            root.activeFilter = idx
        }
        const cv = ({})
        for (let i = 0; i < (data.choices || []).length; i++) {
            const c = data.choices[i]
            if ((c.options || []).length > 0) {
                let sel = String(c.selected || "")
                let found = false
                for (let j = 0; j < c.options.length; j++) if (String(c.options[j][0]) === sel) found = true
                if (!found) sel = String(c.options[0][0])
                cv[c.id] = sel
            } else {
                cv[c.id] = String(c.selected || "") === "true" ? "true" : "false"
            }
        }
        root.choiceValues = cv
        root.selected = ({})
        root.searchMode = false
        root.virtualRecent = false
        root.searchQuery = ""
        root.suppressSearch = true
        if (searchInput) searchInput.text = ""
        root.suppressSearch = false
        root.showHidden = false
        root.sortMode = "name"
        root.overwriteAsk = false
        root.editingPath = false
        root.status = ""
        let start = String(data.current_folder || root.home)
        if (!start || start.length === 0) start = root.home
        root.history = []
        root.historyIndex = -1
        root.active = true
        root.loadPlaces()
        root.navigate(start, true)
        Qt.callLater(() => {
            if (!root.active) return
            if (root.saveMode) { nameInput.forceActiveFocus(); nameInput.selectAll() }
            else { fileList.forceActiveFocus() }
        })
    }

    function respond(data) {
        if (root.standalone) {
            const result = data || ({})
            root.standalone = false
            root.active = false
            root.requestId = ""
            root.req = ({})
            root.entries = []
            root.selected = ({})
            root.picked(result)
            return
        }
        if (root.requestId.length === 0) return
        Quickshell.execDetached([root.portalBin, "respond", root.requestId, JSON.stringify(data)])
        root.active = false
        root.requestId = ""
        root.req = ({})
        root.entries = []
        root.selected = ({})
    }

    function cancel() {
        if (root.overwriteAsk) { root.overwriteAsk = false; return }
        if (root.editingPath) { root.editingPath = false; return }
        if (root.searchMode || (searchInput && searchInput.text.length > 0)) {
            root.suppressSearch = true
            if (searchInput) searchInput.text = ""
            root.suppressSearch = false
            root.navigate(root.currentDir, false)
            return
        }
        root.respond({ response: 1 })
    }

    // ─────────────────────────── navigation ───────────────────────────
    function expandPath(p) {
        let s = String(p || "").trim()
        if (s.length === 0) return root.currentDir || root.home
        if (s === "~") return root.home
        if (s.indexOf("~/") === 0) s = root.home + s.substring(1)
        if (s.charAt(0) !== "/") s = (root.currentDir || root.home) + "/" + s
        return s
    }

    function loadDir(path, remember) {
        const target = root.expandPath(path)
        root.pendingHistory = target
        root.pendingRemember = remember !== false
        root.virtualRecent = false
        root.searchMode = false
        root.suppressSearch = true
        if (searchInput) searchInput.text = ""
        root.suppressSearch = false
        root.startList(target)
    }

    function navigate(path, remember) { root.loadDir(path, remember !== false) }

    function goBack() {
        if (root.historyIndex <= 0) return
        root.historyIndex--
        root.loadDir(root.history[root.historyIndex], false)
    }

    function goForward() {
        if (root.historyIndex >= root.history.length - 1) return
        root.historyIndex++
        root.loadDir(root.history[root.historyIndex], false)
    }

    function goUp() {
        if (root.virtualRecent) { root.navigate(root.currentDir, false); return }
        const dir = String(root.currentDir || "/")
        if (dir === "/") return
        const p = dir.replace(/\/+$/, "")
        const cut = p.lastIndexOf("/")
        root.navigate(cut <= 0 ? "/" : p.substring(0, cut), true)
    }

    function openRecent() {
        root.virtualRecent = true
        root.searchMode = false
        root.searchQuery = ""
        root.suppressSearch = true
        if (searchInput) searchInput.text = ""
        root.suppressSearch = false
        root.status = ""
        root.pendingHistory = ""
        root.listing = true
        recentProc.command = [root.portalBin, "recent", "--limit", "200"]
        recentProc.running = true
    }

    function loadPlaces() {
        placesProc.command = [root.portalBin, "places"]
        placesProc.running = true
    }

    // ─────────────────────────── list / search ───────────────────────────
    function filterArgs() {
        const out = []
        const f = root.activeFilterDef
        if (!f) return out
        const patterns = f.patterns || []
        for (let i = 0; i < patterns.length; i++) {
            if (Number(patterns[i][0]) === 0) out.push("--glob", String(patterns[i][1]))
            else out.push("--mime", String(patterns[i][1]))
        }
        return out
    }

    function startList(path) {
        const cmd = [root.portalBin, "list", path, "--sort", root.sortMode]
        if (root.showHidden) cmd.push("--hidden")
        cmd.push.apply(cmd, root.filterArgs())
        root.runProcess(cmd)
    }

    function startSearch(now) {
        const q = searchInput ? searchInput.text.trim() : ""
        if (q.length === 0) {
            if (root.searchMode) root.navigate(root.currentDir, false)
            return
        }
        if (q.length < 2 && !now) return
        root.searchQuery = q
        root.searchMode = true
        root.virtualRecent = false
        root.pendingHistory = ""
        const cmd = [root.portalBin, "search", root.currentDir, q,
                     "--limit", "500", "--sort", "name"]
        if (root.showHidden) cmd.push("--hidden")
        cmd.push.apply(cmd, root.filterArgs())
        root.runProcess(cmd)
    }

    function runProcess(cmd) {
        if (listProc.running) listProc.running = false
        root.listing = true
        root.status = ""
        listProc.command = cmd
        listProc.running = true
    }

    function applyListing(text) {
        let data
        try { data = JSON.parse(text) } catch (e) {
            root.listing = false
            root.status = Lang.t("ui.portal.error")
            return
        }
        root.listing = false
        if (!data || data.ok !== true) {
            root.status = (data && data.error) ? String(data.error) : Lang.t("ui.portal.error")
            return
        }
        root.entries = data.entries || []
        root.currentIndex = root.entries.length > 0 ? 0 : -1
        root.selected = ({})
        root.anchorIndex = -1
        // Portal's current_file arrives as current_name; preselect it once so
        // "Open with <file>" starts on the right row.
        if (!root.saveMode && !root.saveFilesMode && !root.directoryMode
                && root.saveName.length > 0) {
            for (let i = 0; i < root.entries.length; i++) {
                const e = root.entries[i]
                if (!e.dir && String(e.name) === root.saveName) {
                    root.currentIndex = i
                    const only = ({})
                    only[e.path] = true
                    root.selected = only
                    break
                }
            }
            root.saveName = ""
        }
        root.status = data.truncated ? Lang.t("ui.portal.truncated") : ""
        if (data.virtual === "search") {
            root.searchMode = true
            root.virtualRecent = false
            if (data.path) root.currentDir = String(data.path)
        } else if (data.virtual === "recent") {
            root.virtualRecent = true
            root.searchMode = false
        } else {
            root.searchMode = false
            root.virtualRecent = false
            root.currentDir = String(data.path || root.currentDir)
            if (root.pendingHistory.length > 0) {
                // Only fresh navigation extends/truncates history; Back, Forward
                // and reloads keep the forward stack intact.
                if (root.pendingRemember) {
                    const h = root.history.slice(0, root.historyIndex + 1)
                    if (h.length === 0 || h[h.length - 1] !== root.currentDir) h.push(root.currentDir)
                    root.history = h
                    root.historyIndex = h.length - 1
                }
                root.pendingHistory = ""
            }
        }
        if (fileList) {
            fileList.currentIndex = root.currentIndex
            if (root.currentIndex >= 0) fileList.positionViewAtBeginning()
        }
        Qt.callLater(() => { if (crumbFlick) crumbFlick.contentX = Math.max(0, crumbFlick.contentWidth - crumbFlick.width) })
    }

    function applyPlaces(text) {
        try {
            const data = JSON.parse(text)
            if (!data || data.ok !== true) return
            root.places = data.places || []
            root.devices = data.devices || []
        } catch (e) {}
    }

    // ─────────────────────────── selection / activation ───────────────────────────
    function selectedPaths() {
        const out = []
        for (let i = 0; i < root.entries.length; i++) {
            const e = root.entries[i]
            if (root.selected[e.path] === true) out.push(e.path)
        }
        return out
    }

    function clickRow(index, mods) {
        const e = root.entries[index]
        if (!e) return
        root.currentIndex = index
        fileList.currentIndex = index
        fileList.forceActiveFocus()
        if (!root.multiple) {
            const only = ({})
            only[e.path] = true
            root.selected = only
            root.anchorIndex = index
            return
        }
        if (mods & Qt.ShiftModifier && root.anchorIndex >= 0) {
            const s = ({})
            const a = Math.min(root.anchorIndex, index)
            const b = Math.max(root.anchorIndex, index)
            for (let i = a; i <= b; i++) s[root.entries[i].path] = true
            root.selected = s
            return
        }
        if (mods & Qt.ControlModifier) {
            const s = Object.assign({}, root.selected)
            if (s[e.path]) delete s[e.path]
            else s[e.path] = true
            root.selected = s
            root.anchorIndex = index
            return
        }
        const s = ({})
        s[e.path] = true
        root.selected = s
        root.anchorIndex = index
    }

    function moveCursor(delta, shift) {
        if (root.entries.length === 0) return
        let i = root.currentIndex + delta
        if (i < 0) i = 0
        if (i >= root.entries.length) i = root.entries.length - 1
        root.currentIndex = i
        fileList.currentIndex = i
        fileList.positionViewAtIndex(i, ListView.Contain)
        if (shift && root.multiple && root.anchorIndex >= 0) {
            const s = ({})
            const a = Math.min(root.anchorIndex, i)
            const b = Math.max(root.anchorIndex, i)
            for (let k = a; k <= b; k++) s[root.entries[k].path] = true
            root.selected = s
        } else {
            const s = ({})
            s[root.entries[i].path] = true
            root.selected = s
        }
    }

    function selectAll() {
        if (!root.multiple) return
        const s = ({})
        for (let i = 0; i < root.entries.length; i++) {
            const e = root.entries[i]
            if (!e.dir || root.directoryMode) s[e.path] = true
        }
        root.selected = s
    }

    function activate(entry) {
        if (!entry) return
        if (entry.dir) {
            // Folders always navigate, including in save mode.
            root.navigate(entry.path, true)
            return
        }
        if (root.saveMode) {
            root.saveName = entry.name
            if (nameInput) { nameInput.forceActiveFocus(); nameInput.selectAll() }
            return
        }
        if (root.directoryMode) return
        if (!root.multiple) {
            const only = ({})
            only[entry.path] = true
            root.selected = only
        } else {
            const s = Object.assign({}, root.selected)
            s[entry.path] = true
            root.selected = s
        }
        root.accept()
    }

    function canAccept() {
        if (root.overwriteAsk) return false
        if (root.saveMode) return root.saveName.trim().length > 0
        if (root.saveFilesMode || root.directoryMode) return true
        const paths = root.selectedPaths()
        if (paths.length > 0) {
            for (let i = 0; i < paths.length; i++) {
                for (let k = 0; k < root.entries.length; k++)
                    if (root.entries[k].path === paths[i] && !root.entries[k].dir) return true
            }
        }
        const cur = root.entries[root.currentIndex]
        return !!(cur && !cur.dir)
    }

    function accept() {
        if (root.overwriteAsk) {
            root.overwriteAsk = false
            root.finishSave(root.pendingAcceptPath)
            return
        }
        if (!root.canAccept()) {
            root.status = Lang.t("ui.portal.selectFile")
            return
        }
        if (root.saveFilesMode || root.directoryMode) {
            let dir = root.currentDir
            const paths = root.selectedPaths()
            for (let i = 0; i < paths.length; i++) {
                for (let k = 0; k < root.entries.length; k++) {
                    if (root.entries[k].path === paths[i] && root.entries[k].dir) dir = paths[i]
                }
            }
            root.respond({ response: 0, folderDir: dir, uris: [root.toUri(dir)],
                           choices: root.choicesResult() })
            return
        }
        if (root.saveMode) {
            const name = root.saveName.trim()
            if (name.length === 0 || name.indexOf("/") >= 0) {
                root.status = Lang.t("ui.portal.selectFile")
                return
            }
            const path = root.currentDir.replace(/\/+$/, "") + "/" + name
            root.pendingAcceptPath = path
            if (root.pathExists(path)) {
                root.overwriteAsk = true
                return
            }
            // The typed name may not be visible in the current listing (hidden or
            // filtered), so ask the file system before closing the dialog.
            saveCheck.targetPath = path
            saveCheck.command = ["sh", "-c", "test -e \"$1\"", "sh", path]
            saveCheck.running = true
            return
        }
        let paths = root.selectedPaths()
        if (paths.length === 0) {
            const cur = root.entries[root.currentIndex]
            if (cur && !cur.dir) paths = [cur.path]
        }
        paths = paths.filter(p => {
            for (let i = 0; i < root.entries.length; i++)
                if (root.entries[i].path === p) return !root.entries[i].dir
            return true
        })
        if (paths.length === 0) {
            root.status = Lang.t("ui.portal.selectFile")
            return
        }
        if (!root.multiple) paths = [paths[0]]
        root.respond({ response: 0, uris: paths.map(root.toUri), writable: true,
                       choices: root.choicesResult() })
    }

    function finishSave(path) {
        root.respond({ response: 0, uris: [root.toUri(path)], writable: true,
                       choices: root.choicesResult() })
    }

    function choicesResult() {
        const out = []
        const defs = root.req.choices || []
        for (let i = 0; i < defs.length; i++) {
            const id = defs[i].id
            if (root.choiceValues[id] !== undefined) out.push([id, String(root.choiceValues[id])])
        }
        return out
    }

    function pathExists(path) {
        for (let i = 0; i < root.entries.length; i++)
            if (root.entries[i].path === path) return true
        return false
    }

    function toUri(path) {
        const p = String(path || "")
        if (p.length === 0) return ""
        const parts = p.split("/")
        for (let i = 0; i < parts.length; i++) parts[i] = encodeURIComponent(parts[i])
        return "file://" + parts.join("/")
    }

    function toggleHidden() {
        root.showHidden = !root.showHidden
        if (root.virtualRecent) root.openRecent()
        else if (root.searchMode) root.startSearch(true)
        else root.startList(root.currentDir)
    }

    function toggleSort() {
        root.sortMode = root.sortMode === "name" ? "modified"
            : root.sortMode === "modified" ? "size" : "name"
        if (root.searchMode) root.startSearch(true)
        else root.startList(root.currentDir)
    }

    function cycleFilter() {
        const n = (root.req.filters || []).length
        if (n === 0) return
        root.activeFilter = root.activeFilter + 1
        if (root.activeFilter >= n) root.activeFilter = -1
        if (root.activeFilter < 0 && n > 0) root.activeFilter = n > 1 ? 0 : -1
        // allow "all files" only when there are multiple filters
        if (n === 1) root.activeFilter = 0
        if (root.searchMode) root.startSearch(true)
        else root.startList(root.currentDir)
    }

    function beginPathEdit() {
        if (root.virtualRecent) return
        root.editingPath = true
        Qt.callLater(() => { if (pathInput) { pathInput.text = root.currentDir; pathInput.forceActiveFocus(); pathInput.selectAll() } })
    }

    function finishPathEdit() {
        const p = pathInput.text
        root.editingPath = false
        root.navigate(p, true)
    }

    function formatSize(bytes) {
        const b = Number(bytes) || 0
        if (b < 1024) return b + " B"
        if (b < 1024 * 1024) return (b / 1024).toFixed(b < 10240 ? 1 : 0) + " KB"
        if (b < 1024 * 1024 * 1024) return (b / 1048576).toFixed(1) + " MB"
        return (b / 1073741824).toFixed(1) + " GB"
    }

    function formatDate(sec) {
        const d = new Date((Number(sec) || 0) * 1000)
        const now = new Date()
        if (d.toDateString() === now.toDateString()) return Qt.formatDateTime(d, "HH:mm")
        if (d.getFullYear() === now.getFullYear()) return Qt.formatDateTime(d, "d MMM")
        return Qt.formatDateTime(d, "d MMM yyyy")
    }

    function placeName(p) {
        if (!p) return ""
        if (p.kind === "recent") return Lang.t("ui.portal.recent")
        if (String(p.path) === root.home) return Lang.t("ui.portal.home")
        if (String(p.path) === "/") return Lang.t("ui.portal.root")
        return String(p.name || p.path)
    }

    // ─────────────────────────── file request reader ───────────────────────────
    FileView {
        id: requestView
        path: root.requestPath
        watchChanges: false
        printErrors: false
        onLoaded: if (root.requestId.length > 0) root.applyRequest(text())
    }

    // ─────────────────────────── helper processes ───────────────────────────
    Process {
        id: listProc
        command: []
        stdout: StdioCollector { onStreamFinished: root.applyListing(text) }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim().length > 0) root.status = text.trim()
        }
    }
    Process {
        id: placesProc
        command: [root.portalBin, "places"]
        stdout: StdioCollector { onStreamFinished: root.applyPlaces(text) }
    }
    Process {
        id: recentProc
        command: [root.portalBin, "recent", "--limit", "200"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.listing = false
                try {
                    const data = JSON.parse(text)
                    if (data && data.ok === true) {
                        root.entries = data.entries || []
                        root.currentIndex = root.entries.length > 0 ? 0 : -1
                        root.selected = ({})
                        root.virtualRecent = true
                        root.searchMode = false
                    }
                } catch (e) { root.status = Lang.t("ui.portal.error") }
            }
        }
    }
    Process {
        id: saveCheck
        property string targetPath: ""
        command: []
        onExited: (exitCode) => {
            if (!root.saveMode || root.pendingAcceptPath.length === 0) return
            if (exitCode === 0) root.overwriteAsk = true
            else root.finishSave(root.pendingAcceptPath)
        }
    }
    Timer {
        id: searchTimer
        interval: 380
        onTriggered: if (!root.suppressSearch) root.startSearch(false)
    }

    // ─────────────────────────── window ───────────────────────────
    PanelWindow {
        id: win
        screen: root.targetScreen
        visible: root.active
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        anchors { top: true; bottom: true; left: true; right: true }
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "edots-portal"
        WlrLayershell.keyboardFocus: root.active
            ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Shortcut { sequence: "Escape"; onActivated: root.cancel() }
        Shortcut { sequence: "Ctrl+Return"; onActivated: root.accept() }
        Shortcut { sequence: "Ctrl+Enter"; onActivated: root.accept() }
        Shortcut { sequence: "Ctrl+L"; onActivated: root.beginPathEdit() }
        Shortcut {
            sequence: "Ctrl+F"
            onActivated: Qt.callLater(() => { if (searchInput) searchInput.forceActiveFocus() })
        }
        Shortcut { sequence: "Ctrl+H"; onActivated: root.toggleHidden() }
        Shortcut { sequence: "Alt+Left"; onActivated: root.goBack() }
        Shortcut { sequence: "Alt+Right"; onActivated: root.goForward() }

        Rectangle {
            anchors.fill: parent
            color: Theme.color.scrim
            opacity: 0.62
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }
        MouseArea { anchors.fill: parent }

        FocusScope {
            id: keyRoot
            anchors.fill: parent
            focus: true
            Keys.onPressed: e => {
                if (e.key === Qt.Key_F5) { root.startList(root.currentDir); e.accepted = true }
            }

            // card
            ElevationShadow {
                id: card
                level: 5
                radius: Theme.shape.dialog
                color: Theme.color.surfaceContainerLow
                width: Math.min(win.width - root.d(92), root.d(1140))
                height: Math.min(win.height - root.d(84), root.d(780))
                anchors.centerIn: parent
                opacity: root.active ? 1 : 0
                scale: root.active ? 1 : 0.975
                Behavior on opacity { NumberAnimation { duration: 160 } }
                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: root.d(20)
                    spacing: root.d(12)

                    // ── header ──
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.d(52)
                        spacing: root.d(12)

                        Rectangle {
                            Layout.alignment: Qt.AlignVCenter
                            width: root.d(40); height: root.d(40)
                            radius: Theme.shape.card
                            color: Theme.color.surfaceContainerHigh
                            Image {
                                anchors.centerIn: parent
                                width: root.d(26); height: root.d(26)
                                source: root.appIcon
                                sourceSize.width: root.d(26) * root.dpr
                                sourceSize.height: root.d(26) * root.dpr
                                fillMode: Image.PreserveAspectFit
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            ThemedText {
                                Layout.fillWidth: true
                                text: root.title
                                style: Theme.type.titleMedium
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                            ThemedText {
                                Layout.fillWidth: true
                                text: root.appName + "  ·  " + root.modeLabel
                                style: Theme.type.bodySmall
                                color: Theme.color.fgSurfaceVariant
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                        }
                        IconBtn {
                            icon: "close"
                            tip: Lang.t("ui.portal.cancel")
                            onClicked: root.cancel()
                        }
                    }

                    // ── toolbar ──
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: root.d(6)

                        IconBtn {
                            icon: "arrow_back"
                            tip: Lang.t("ui.portal.back")
                            enabled: root.historyIndex > 0
                            onClicked: root.goBack()
                        }
                        IconBtn {
                            icon: "arrow_forward"
                            tip: Lang.t("ui.portal.forward")
                            enabled: root.historyIndex >= 0 && root.historyIndex < root.history.length - 1
                            onClicked: root.goForward()
                        }
                        IconBtn {
                            icon: "arrow_upward"
                            tip: Lang.t("ui.portal.up")
                            enabled: !root.virtualRecent && root.currentDir !== "/"
                            onClicked: root.goUp()
                        }

                        // location / breadcrumbs
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.d(38)
                            radius: Theme.shape.field
                            color: Theme.color.surfaceContainerHigh
                            border.width: 1
                            border.color: root.editingPath ? Theme.color.primary : Theme.color.outlineVariant
                            clip: true

                            Flickable {
                                id: crumbFlick
                                anchors.fill: parent
                                anchors.leftMargin: root.d(10)
                                anchors.rightMargin: root.d(10)
                                visible: !root.editingPath
                                contentWidth: crumbRow.width
                                contentHeight: height
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                Row {
                                    id: crumbRow
                                    height: crumbFlick.height
                                    spacing: root.d(2)
                                    ThemedText {
                                        visible: root.virtualRecent
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: Lang.t("ui.portal.recent")
                                        style: Theme.type.bodyMedium
                                        color: Theme.color.primary
                                    }
                                    Repeater {
                                        model: root.crumbs
                                        delegate: Row {
                                            required property var modelData
                                            required property int index
                                            height: crumbFlick.height
                                            spacing: root.d(2)
                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                visible: index > 0
                                                text: "chevron_right"
                                                font.family: Theme.type.icons
                                                font.pixelSize: root.d(15)
                                                color: Theme.color.fgSurfaceVariant
                                            }
                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                height: root.d(26)
                                                width: crumbText.implicitWidth + root.d(12)
                                                radius: root.d(7)
                                                color: crumbHover.hovered ? Theme.color.surfaceContainerHighest : "transparent"
                                                ThemedText {
                                                    id: crumbText
                                                    anchors.centerIn: parent
                                                    text: String(modelData.label)
                                                    style: Theme.type.bodyMedium
                                                    color: index === root.crumbs.length - 1
                                                        ? Theme.color.fgSurface : Theme.color.fgSurfaceVariant
                                                }
                                                HoverHandler { id: crumbHover }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.navigate(String(modelData.path), true)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            TextInput {
                                id: pathInput
                                anchors.fill: parent
                                anchors.leftMargin: root.d(12)
                                anchors.rightMargin: root.d(12)
                                visible: root.editingPath
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.color.fgSurface
                                selectionColor: Theme.color.primary
                                selectedTextColor: Theme.color.fgPrimary
                                font.family: Theme.type.bodyMedium.family
                                font.pixelSize: Theme.type.bodyMedium.size
                                clip: true
                                onAccepted: root.finishPathEdit()
                                Keys.onPressed: e => {
                                    if (e.key === Qt.Key_Escape) { root.editingPath = false; e.accepted = true }
                                }
                            }
                        }
                        IconBtn {
                            icon: "edit_location"
                            tip: Lang.t("ui.portal.location")
                            onClicked: root.beginPathEdit()
                        }

                        // search
                        Rectangle {
                            Layout.preferredWidth: root.d(238)
                            Layout.preferredHeight: root.d(38)
                            radius: Theme.shape.field
                            color: Theme.color.surfaceContainerHigh
                            border.width: 1
                            border.color: searchInput.activeFocus ? Theme.color.primary : Theme.color.outlineVariant
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: root.d(10)
                                anchors.rightMargin: root.d(10)
                                spacing: root.d(6)
                                Text {
                                    text: "search"
                                    font.family: Theme.type.icons
                                    font.pixelSize: root.d(18)
                                    color: Theme.color.fgSurfaceVariant
                                }
                                TextInput {
                                    id: searchInput
                                    Layout.fillWidth: true
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: Theme.color.fgSurface
                                    selectionColor: Theme.color.primary
                                    selectedTextColor: Theme.color.fgPrimary
                                    font.family: Theme.type.bodyMedium.family
                                    font.pixelSize: Theme.type.bodyMedium.size
                                    clip: true
                                    onTextChanged: {
                                        if (root.suppressSearch) return
                                        root.searchQuery = text
                                        searchTimer.restart()
                                    }
                                    onAccepted: root.startSearch(true)
                                    Keys.onPressed: e => {
                                        if (e.key === Qt.Key_Escape) {
                                            root.suppressSearch = true
                                            text = ""
                                            root.suppressSearch = false
                                            root.navigate(root.currentDir, false)
                                            e.accepted = true
                                        } else if (e.key === Qt.Key_Down) {
                                            fileList.forceActiveFocus()
                                            e.accepted = true
                                        }
                                    }
                                }
                                Text {
                                    visible: searchInput.text.length === 0
                                    text: Lang.t("ui.portal.search")
                                    color: Theme.color.fgSurfaceVariant
                                    font.family: Theme.type.bodyMedium.family
                                    font.pixelSize: Theme.type.bodyMedium.size
                                }
                            }
                        }
                        IconBtn {
                            icon: root.showHidden ? "visibility" : "visibility_off"
                            tip: Lang.t("ui.portal.hidden")
                            active: root.showHidden
                            onClicked: root.toggleHidden()
                        }
                        IconBtn {
                            icon: "refresh"
                            tip: Lang.t("ui.portal.refresh")
                            onClicked: {
                                if (root.virtualRecent) root.openRecent()
                                else if (root.searchMode) root.startSearch(true)
                                else root.startList(root.currentDir)
                            }
                        }
                    }

                    // ── body ──
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: root.d(14)

                        // sidebar
                        Rectangle {
                            Layout.preferredWidth: root.d(214)
                            Layout.fillHeight: true
                            radius: Theme.shape.card
                            color: Theme.color.surfaceContainer

                            Flickable {
                                id: sideFlick
                                anchors.fill: parent
                                anchors.margins: root.d(8)
                                contentHeight: sideCol.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                Column {
                                    id: sideCol
                                    width: sideFlick.width
                                    spacing: root.d(2)

                                    ThemedText {
                                        height: root.d(30)
                                        width: parent.width
                                        leftPadding: root.d(10)
                                        verticalAlignment: Text.AlignBottom
                                        text: Lang.t("ui.portal.places")
                                        style: Theme.type.labelSmall
                                        color: Theme.color.fgSurfaceVariant
                                    }
                                    Repeater {
                                        model: root.places
                                        delegate: SideRow {
                                            required property var modelData
                                            width: sideCol.width
                                            label: root.placeName(modelData)
                                            icon: String(modelData.icon || "folder")
                                            current: modelData.kind === "recent"
                                                ? root.virtualRecent
                                                : (!root.virtualRecent && !root.searchMode
                                                   && String(modelData.path) === root.currentDir)
                                            onClicked: {
                                                if (modelData.kind === "recent") root.openRecent()
                                                else root.navigate(String(modelData.path), true)
                                            }
                                        }
                                    }

                                    ThemedText {
                                        visible: root.devices.length > 0
                                        height: visible ? root.d(34) : 0
                                        width: parent.width
                                        leftPadding: root.d(10)
                                        topPadding: root.d(10)
                                        verticalAlignment: Text.AlignBottom
                                        text: Lang.t("ui.portal.devices")
                                        style: Theme.type.labelSmall
                                        color: Theme.color.fgSurfaceVariant
                                    }
                                    Repeater {
                                        model: root.devices
                                        delegate: SideRow {
                                            required property var modelData
                                            width: sideCol.width
                                            label: root.placeName(modelData)
                                            icon: String(modelData.icon || "drive-harddisk")
                                            current: !root.virtualRecent && !root.searchMode
                                                     && String(modelData.path) === root.currentDir
                                            onClicked: root.navigate(String(modelData.path), true)
                                        }
                                    }
                                }
                            }
                        }

                        // file column
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: root.d(4)

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: root.d(12)
                                Layout.rightMargin: root.d(38)
                                Layout.preferredHeight: root.d(24)
                                ThemedText {
                                    Layout.fillWidth: true
                                    text: Lang.t("ui.portal.name")
                                    style: Theme.type.labelSmall
                                    color: Theme.color.fgSurfaceVariant
                                }
                                ThemedText {
                                    Layout.preferredWidth: root.d(84)
                                    horizontalAlignment: Text.AlignRight
                                    text: Lang.t("ui.portal.size")
                                    style: Theme.type.labelSmall
                                    color: Theme.color.fgSurfaceVariant
                                }
                                ThemedText {
                                    Layout.preferredWidth: root.d(132)
                                    horizontalAlignment: Text.AlignRight
                                    text: Lang.t("ui.portal.modified")
                                    style: Theme.type.labelSmall
                                    color: Theme.color.fgSurfaceVariant
                                }
                                Item { Layout.preferredWidth: root.d(18) }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: Theme.color.outlineVariant
                                opacity: 0.6
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                ListView {
                                    id: fileList
                                    anchors.fill: parent
                                    clip: true
                                    spacing: root.d(2)
                                    boundsBehavior: Flickable.StopAtBounds
                                    focus: root.active
                                    model: root.entries
                                    currentIndex: root.currentIndex
                                    onCurrentIndexChanged: {
                                        if (root.currentIndex !== currentIndex) root.currentIndex = currentIndex
                                    }
                                    Keys.onDownPressed: root.moveCursor(1, false)
                                    Keys.onUpPressed: root.moveCursor(-1, false)
                                    Keys.onLeftPressed: root.goUp()
                                    Keys.onRightPressed: if (root.entries[root.currentIndex] && root.entries[root.currentIndex].dir) root.activate(root.entries[root.currentIndex])
                                    Keys.onReturnPressed: root.activate(root.entries[root.currentIndex])
                                    Keys.onEnterPressed: root.activate(root.entries[root.currentIndex])
                                    Keys.onPressed: e => {
                                        if (e.key === Qt.Key_Backspace) { root.goUp(); e.accepted = true }
                                        else if (e.key === Qt.Key_Home) {
                                            root.moveCursor(-root.entries.length, false); e.accepted = true
                                        } else if (e.key === Qt.Key_End) {
                                            root.moveCursor(root.entries.length, false); e.accepted = true
                                        } else if (e.key === Qt.Key_A && (e.modifiers & Qt.ControlModifier)) {
                                            root.selectAll(); e.accepted = true
                                        } else if (e.key === Qt.Key_Space) {
                                            const cur = root.entries[root.currentIndex]
                                            if (cur && root.multiple) {
                                                const s = Object.assign({}, root.selected)
                                                if (s[cur.path]) delete s[cur.path]
                                                else s[cur.path] = true
                                                root.selected = s
                                            }
                                            e.accepted = true
                                        } else if (e.key === Qt.Key_L && (e.modifiers & Qt.ControlModifier)) {
                                            root.beginPathEdit(); e.accepted = true
                                        } else if (e.key === Qt.Key_F && (e.modifiers & Qt.ControlModifier)) {
                                            searchInput.forceActiveFocus(); e.accepted = true
                                        } else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter)
                                                   && (e.modifiers & Qt.ControlModifier)) {
                                            root.accept(); e.accepted = true
                                        }
                                    }

                                    delegate: Rectangle {
                                        id: row
                                        required property var modelData
                                        required property int index
                                        width: fileList.width
                                        height: root.d(52)
                                        radius: root.d(10)
                                        readonly property bool isSelected: root.selected[modelData.path] === true
                                        readonly property bool isCurrent: fileList.currentIndex === index
                                        color: isSelected ? Theme.color.secondaryContainer
                                             : (hover.hovered ? Theme.stateLayer(Theme.color.surfaceContainer,
                                                                                  Theme.color.fgSurface, 0.07)
                                                              : "transparent")
                                        border.width: isCurrent && !isSelected ? 1 : 0
                                        border.color: Theme.color.outlineVariant
                                        Behavior on color { ColorAnimation { duration: 90 } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: root.d(12)
                                            anchors.rightMargin: root.d(12)
                                            spacing: root.d(12)

                                            Rectangle {
                                                Layout.alignment: Qt.AlignVCenter
                                                width: root.d(34); height: root.d(34)
                                                radius: root.d(8)
                                                color: row.isSelected ? Qt.rgba(Theme.color.fgSecondaryContainer.r,
                                                                                Theme.color.fgSecondaryContainer.g,
                                                                                Theme.color.fgSecondaryContainer.b, 0.10)
                                                                     : Theme.color.surfaceContainerHigh
                                                clip: true

                                                Image {
                                                    id: thumb
                                                    anchors.fill: parent
                                                    visible: modelData.thumb === true && status !== Image.Error
                                                    source: visible ? root.toUri(modelData.path) : ""
                                                    sourceSize.width: root.d(34) * root.dpr
                                                    sourceSize.height: root.d(34) * root.dpr
                                                    fillMode: Image.PreserveAspectCrop
                                                    asynchronous: true
                                                    cache: false
                                                }
                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: !(modelData.thumb === true && thumb.status !== Image.Error)
                                                    text: modelData.dir ? "folder" : String(modelData.icon || "text-x-generic")
                                                    font.family: Theme.type.icons
                                                    font.pixelSize: root.d(20)
                                                    color: row.isSelected ? Theme.color.fgSecondaryContainer
                                                                         : Theme.color.fgSurfaceVariant
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 0
                                                ThemedText {
                                                    Layout.fillWidth: true
                                                    text: String(modelData.name || modelData.file || "")
                                                    style: Theme.type.bodyMedium
                                                    color: row.isSelected ? Theme.color.fgSecondaryContainer
                                                                          : Theme.color.fgSurface
                                                    elide: Text.ElideMiddle
                                                    maximumLineCount: 1
                                                }
                                                ThemedText {
                                                    Layout.fillWidth: true
                                                    visible: root.searchMode || root.virtualRecent
                                                    text: String(modelData.parent || "")
                                                    style: Theme.type.bodySmall
                                                    color: row.isSelected ? Theme.color.fgSecondaryContainer
                                                                          : Theme.color.fgSurfaceVariant
                                                    elide: Text.ElideMiddle
                                                    maximumLineCount: 1
                                                }
                                            }

                                            ThemedText {
                                                Layout.preferredWidth: root.d(84)
                                                horizontalAlignment: Text.AlignRight
                                                text: modelData.dir ? "—" : root.formatSize(modelData.size)
                                                style: Theme.type.bodySmall
                                                color: row.isSelected ? Theme.color.fgSecondaryContainer
                                                                      : Theme.color.fgSurfaceVariant
                                            }
                                            ThemedText {
                                                Layout.preferredWidth: root.d(132)
                                                horizontalAlignment: Text.AlignRight
                                                text: root.formatDate(modelData.mtime)
                                                style: Theme.type.bodySmall
                                                color: row.isSelected ? Theme.color.fgSecondaryContainer
                                                                      : Theme.color.fgSurfaceVariant
                                            }
                                            Item {
                                                Layout.preferredWidth: root.d(18)
                                                Layout.preferredHeight: root.d(18)
                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: row.isSelected
                                                    text: "check"
                                                    font.family: Theme.type.icons
                                                    font.pixelSize: root.d(18)
                                                    color: Theme.color.fgSecondaryContainer
                                                }
                                            }
                                        }

                                        HoverHandler { id: hover }
                                        MouseArea {
                                            anchors.fill: parent
                                            acceptedButtons: Qt.LeftButton
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: mouse => root.clickRow(index, mouse.modifiers)
                                            onDoubleClicked: root.activate(root.entries[index])
                                        }
                                    }
                                }

                                Column {
                                    anchors.centerIn: parent
                                    spacing: root.d(10)
                                    visible: !root.listing && root.entries.length === 0
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: root.searchMode ? "search_off" : "folder_open"
                                        font.family: Theme.type.icons
                                        font.pixelSize: root.d(48)
                                        color: Theme.color.fgSurfaceVariant
                                        opacity: 0.7
                                    }
                                    ThemedText {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: root.searchMode ? Lang.t("ui.portal.noResults")
                                                              : Lang.t("ui.portal.empty")
                                        style: Theme.type.bodyMedium
                                        color: Theme.color.fgSurfaceVariant
                                    }
                                }
                                ThemedText {
                                    anchors.centerIn: parent
                                    visible: root.listing
                                    text: Lang.t("ui.portal.loading")
                                    style: Theme.type.bodyMedium
                                    color: Theme.color.fgSurfaceVariant
                                }
                            }
                        }
                    }

                    // ── overwrite prompt ──
                    Rectangle {
                        visible: root.overwriteAsk
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.d(54)
                        radius: Theme.shape.card
                        color: Theme.color.errorContainer
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: root.d(16)
                            anchors.rightMargin: root.d(10)
                            spacing: root.d(10)
                            Text {
                                text: "warning"
                                font.family: Theme.type.icons
                                font.pixelSize: root.d(20)
                                color: Theme.color.fgErrorContainer
                            }
                            ThemedText {
                                Layout.fillWidth: true
                                text: Lang.t("ui.portal.overwrite")
                                style: Theme.type.bodyMedium
                                color: Theme.color.fgErrorContainer
                                elide: Text.ElideRight
                            }
                            DialogButton {
                                label: Lang.t("ui.portal.cancel")
                                onClicked: root.overwriteAsk = false
                            }
                            DialogButton {
                                label: Lang.t("ui.portal.replace")
                                primary: true
                                onClicked: {
                                    root.overwriteAsk = false
                                    root.finishSave(root.pendingAcceptPath)
                                }
                            }
                        }
                    }

                    // ── save name / choices ──
                    RowLayout {
                        visible: root.saveMode || root.saveFilesMode || root.directoryMode
                        Layout.fillWidth: true
                        spacing: root.d(10)

                        ThemedText {
                            visible: root.saveMode
                            text: Lang.t("ui.portal.name")
                            style: Theme.type.labelMedium
                            color: Theme.color.fgSurfaceVariant
                        }
                        Rectangle {
                            visible: root.saveMode
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.d(42)
                            radius: Theme.shape.field
                            color: Theme.color.surfaceContainerHigh
                            border.width: nameInput.activeFocus ? 2 : 1
                            border.color: nameInput.activeFocus ? Theme.color.primary
                                 : (root.saveName.trim().length === 0 ? Theme.color.error : Theme.color.outlineVariant)

                            TextInput {
                                id: nameInput
                                anchors.fill: parent
                                anchors.leftMargin: root.d(12)
                                anchors.rightMargin: root.d(12)
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.color.fgSurface
                                selectionColor: Theme.color.primary
                                selectedTextColor: Theme.color.fgPrimary
                                font.family: Theme.type.bodyMedium.family
                                font.pixelSize: Theme.type.bodyMedium.size
                                clip: true
                                text: root.saveName
                                onTextChanged: if (root.saveName !== text) root.saveName = text
                                onAccepted: root.accept()
                                Keys.onPressed: e => {
                                    if (e.key === Qt.Key_Escape) { root.cancel(); e.accepted = true }
                                }
                            }
                        }
                        ThemedText {
                            visible: root.saveFilesMode || root.directoryMode
                            Layout.fillWidth: true
                            text: root.saveFilesMode
                                ? Lang.tn("ui.portal.saveNFiles", (root.req.files || []).length)
                                  + "  ·  " + (root.req.files || []).join(", ")
                                : Lang.t("ui.portal.folder") + ":  " + root.currentDir
                            style: Theme.type.bodyMedium
                            color: Theme.color.fgSurfaceVariant
                            elide: Text.ElideMiddle
                            maximumLineCount: 1
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        visible: (root.req.choices || []).length > 0
                        spacing: root.d(8)
                        Repeater {
                            model: root.req.choices || []
                            delegate: Rectangle {
                                required property var modelData
                                readonly property var opts: modelData.options || []
                                readonly property bool isCombo: opts.length > 0
                                readonly property string value: String(root.choiceValues[modelData.id] || "")
                                readonly property string valueLabel: {
                                    if (!isCombo) return value === "true" ? "✓" : "—"
                                    for (let i = 0; i < opts.length; i++)
                                        if (String(opts[i][0]) === value) return String(opts[i][1])
                                    return value
                                }
                                height: root.d(34)
                                width: chipRow.implicitWidth + root.d(24)
                                radius: Theme.shape.chip
                                color: chipHover.hovered ? Theme.color.surfaceContainerHighest
                                                         : Theme.color.surfaceContainerHigh
                                Row {
                                    id: chipRow
                                    anchors.centerIn: parent
                                    spacing: root.d(6)
                                    ThemedText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: String(modelData.label || modelData.id)
                                        style: Theme.type.labelMedium
                                        color: Theme.color.fgSurfaceVariant
                                    }
                                    ThemedText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: valueLabel
                                        style: Theme.type.labelMedium
                                        emphasized: true
                                        color: Theme.color.fgSurface
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: isCombo
                                        text: "expand_more"
                                        font.family: Theme.type.icons
                                        font.pixelSize: root.d(16)
                                        color: Theme.color.fgSurfaceVariant
                                    }
                                }
                                HoverHandler { id: chipHover }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const cv = Object.assign({}, root.choiceValues)
                                        if (isCombo) {
                                            let idx = 0
                                            for (let i = 0; i < opts.length; i++)
                                                if (String(opts[i][0]) === value) idx = i
                                            idx = (idx + 1) % opts.length
                                            cv[modelData.id] = String(opts[idx][0])
                                        } else {
                                            cv[modelData.id] = value === "true" ? "false" : "true"
                                        }
                                        root.choiceValues = cv
                                    }
                                }
                            }
                        }
                    }

                    // ── footer ──
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.d(46)
                        spacing: root.d(8)

                        Rectangle {
                            visible: root.hasFilters
                            height: root.d(32)
                            width: filterText.implicitWidth + root.d(26)
                            radius: Theme.shape.chip
                            color: filterHover.hovered ? Theme.color.surfaceContainerHighest
                                                       : Theme.color.surfaceContainerHigh
                            ThemedText {
                                id: filterText
                                anchors.centerIn: parent
                                text: root.activeFilterDef ? String(root.activeFilterDef.name)
                                    : ((root.req.filters && root.req.filters.length > 0)
                                        ? String(root.req.filters[0].name || Lang.t("ui.portal.allFiles"))
                                        : Lang.t("ui.portal.allFiles"))
                                style: Theme.type.labelMedium
                                color: Theme.color.fgSurface
                            }
                            HoverHandler { id: filterHover }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.cycleFilter()
                            }
                        }
                        Rectangle {
                            height: root.d(32)
                            width: sortText.implicitWidth + root.d(22)
                            radius: Theme.shape.chip
                            color: sortHover.hovered ? Theme.color.surfaceContainerHighest : "transparent"
                            ThemedText {
                                id: sortText
                                anchors.centerIn: parent
                                text: Lang.t("ui.portal.sort") + ": " + (root.sortMode === "name"
                                    ? Lang.t("ui.portal.sortName")
                                    : root.sortMode === "modified" ? Lang.t("ui.portal.sortModified")
                                    : Lang.t("ui.portal.sortSize"))
                                style: Theme.type.labelMedium
                                color: Theme.color.fgSurfaceVariant
                            }
                            HoverHandler { id: sortHover }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleSort()
                            }
                        }
                        ThemedText {
                            text: root.selectedSummary
                            style: Theme.type.labelMedium
                            color: Theme.color.fgSurfaceVariant
                        }
                        ThemedText {
                            Layout.fillWidth: true
                            text: root.status
                            style: Theme.type.bodySmall
                            color: Theme.color.error
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                        DialogButton {
                            label: Lang.t("ui.portal.cancel")
                            onClicked: root.cancel()
                        }
                        DialogButton {
                            label: root.acceptLabel
                            primary: true
                            enabled: root.canAccept()
                            onClicked: root.accept()
                        }
                    }
                }
            }
        }
    }

    // ─────────────────────────── small components ───────────────────────────
    component IconBtn: Rectangle {
        id: btn
        property string icon: ""
        property string tip: ""
        property bool active: false
        signal clicked()

        width: root.d(38)
        height: root.d(38)
        radius: Theme.shape.iconButton
        color: btn.active ? Theme.color.primaryContainer
             : (hover.hovered ? Theme.stateLayer(Theme.color.surfaceContainer,
                                                  Theme.color.fgSurface, 0.08)
                              : "transparent")
        opacity: btn.enabled ? 1 : 0.36

        Text {
            anchors.centerIn: parent
            text: btn.icon
            font.family: Theme.type.icons
            font.pixelSize: root.d(20)
            color: btn.active ? Theme.color.fgPrimaryContainer : Theme.color.fgSurface
        }
        HoverHandler { id: hover }
        MouseArea {
            anchors.fill: parent
            enabled: btn.enabled
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    component DialogButton: Rectangle {
        id: btn
        property string label: ""
        property bool primary: false
        signal clicked()

        implicitWidth: btnText.implicitWidth + root.d(40)
        implicitHeight: root.d(40)
        radius: Theme.shape.button
        opacity: btn.enabled ? 1 : 0.38
        color: btn.primary
            ? (hover.hovered ? Theme.mix(Theme.color.primary, Theme.color.fgSurface, 0.08)
                             : Theme.color.primary)
            : (hover.hovered ? Theme.stateLayer(Theme.color.surfaceContainer,
                                                Theme.color.fgSurface, 0.08) : "transparent")
        border.width: btn.primary ? 0 : 1
        border.color: Theme.color.outline

        ThemedText {
            id: btnText
            anchors.centerIn: parent
            text: btn.label
            style: Theme.type.labelLarge
            emphasized: true
            color: btn.primary ? Theme.color.fgPrimary : Theme.color.fgSurface
        }
        HoverHandler { id: hover }
        MouseArea {
            anchors.fill: parent
            enabled: btn.enabled
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    component SideRow: Rectangle {
        id: row
        property string label: ""
        property string icon: "folder"
        property bool current: false
        signal clicked()

        height: root.d(38)
        radius: root.d(9)
        color: row.current ? Theme.color.secondaryContainer
             : (hover.hovered ? Theme.stateLayer(Theme.color.surfaceContainer,
                                                  Theme.color.fgSurface, 0.07)
                              : "transparent")

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: root.d(10)
            anchors.rightMargin: root.d(8)
            spacing: root.d(10)
            Item {
                Layout.preferredWidth: root.d(22)
                Layout.preferredHeight: root.d(22)
                Image {
                    anchors.fill: parent
                    visible: source !== ""
                    source: Quickshell.iconPath(row.icon, "")
                    sourceSize.width: root.d(22) * root.dpr
                    sourceSize.height: root.d(22) * root.dpr
                    fillMode: Image.PreserveAspectFit
                }
                Text {
                    anchors.centerIn: parent
                    visible: !parent.children[0].visible
                    text: row.icon.length > 0 ? row.icon : "folder"
                    font.family: Theme.type.icons
                    font.pixelSize: root.d(19)
                    color: row.current ? Theme.color.fgSecondaryContainer : Theme.color.fgSurfaceVariant
                }
            }
            ThemedText {
                Layout.fillWidth: true
                text: row.label
                style: Theme.type.bodyMedium
                color: row.current ? Theme.color.fgSecondaryContainer : Theme.color.fgSurface
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }
        HoverHandler { id: hover }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: row.clicked()
        }
    }
}
