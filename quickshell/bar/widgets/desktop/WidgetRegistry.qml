pragma Singleton
import "root:/settings"
import Quickshell
import Quickshell.Io
import QtQuick

// ==========================================================================
// WidgetRegistry — усі «власні» віджети робочого столу в одному місці.
//
// Джерела (scripts/widgets.py list):
//   1. ~/.config/edots/widgets/<id>/       — ваші віджети (`edots widget new <id>`)
//   2. bar/widgets/library/<id>/           — вбудована бібліотека (той самий API)
//   3. увімкнені плагіни з "widgets": [...] у plugin.json
// Кожен віджет — папка з widget.json і одним QML-файлом, що наслідує CustomWidget.
// Стан кожного (увімкнено, місце, розмір, опції) зберігає WidgetsConfig у widgets.items.
// QML віджета довірений і працює з правами користувача, пісочниці немає.
// ==========================================================================
Singleton {
    id: root

    readonly property string helper: Quickshell.shellPath("scripts/widgets.py")
    property var items: []                 // перевірені описи віджетів
    property var errors: []                // зламані манифести (показуються в Settings)
    property string userDir: Quickshell.env("HOME") + "/.config/edots/widgets"
    property bool loading: false
    property string error: ""
    property string created: ""            // шлях щойно створеного віджета
    readonly property int poolSize: 16     // стільки власних віджетів одночасно можуть бути на столі

    readonly property var ids: (items || []).map(function (w) { return w.id })

    property string _listOut: ""
    property string _newOut: ""
    property string _newErr: ""

    function ensure() {}
    function at(i) { return (items && i >= 0 && i < items.length) ? items[i] : null }
    function byId(id) {
        const list = items || []
        for (let i = 0; i < list.length; i++) if (list[i].id === id) return list[i]
        return null
    }
    function indexOf(id) { return ids.indexOf(id) }

    // Типова позиція: сітка 5×N, щоб нові віджети не лягали один на одного
    function defaultPos(id) {
        const d = byId(id)
        if (d && d.defaultPosition) return d.defaultPosition
        const i = Math.max(0, indexOf(id))
        return [0.14 + (i % 5) * 0.18, 0.18 + Math.floor(i / 5) * 0.24]
    }

    // Значення опцій віджета: типові з widget.json + збережені користувачем
    function optionValues(id) {
        const d = byId(id)
        const out = {}
        if (d) for (const o of (d.options || [])) out[o.key] = o.default
        const saved = WidgetsConfig.optsOf(id)
        for (const k in saved) if (out[k] !== undefined) out[k] = saved[k]
        return out
    }

    function reload() {
        if (loading) return
        loading = true
        error = ""
        _listOut = ""
        listProc.running = true
    }

    function create(id, name, template) {
        if (newProc.running) return false
        _newOut = ""
        _newErr = ""
        const cmd = ["python3", helper, "new", String(id)]
        if (name && String(name).length > 0) cmd.push("--name", String(name))
        cmd.push("--template", template || "basic")
        newProc.command = cmd
        newProc.running = true
        return true
    }
    function openFolder() { Quickshell.execDetached(["python3", helper, "open"]) }

    function _finishList(code) {
        loading = false
        let data = null
        try { data = JSON.parse(_listOut) } catch (e) { data = null }
        if (!data) {
            if (error === "") error = "Widget scan failed"
            return
        }
        items = data.widgets || []
        errors = data.errors || []
        if (typeof data.userDir === "string" && data.userDir.length > 0) userDir = data.userDir
    }

    Component.onCompleted: reload()

    Process {
        id: listProc
        command: ["python3", root.helper, "list"]
        stdout: StdioCollector { onStreamFinished: root._listOut = text }
        stderr: StdioCollector {
            onStreamFinished: { const m = text.trim(); if (m.length > 0) root.error = m }
        }
        onExited: (code, status) => root._finishList(code)
    }

    Process {
        id: newProc
        command: []
        stdout: StdioCollector { onStreamFinished: root._newOut = text }
        stderr: StdioCollector { onStreamFinished: root._newErr = text }
        onExited: (code, status) => {
            if (code === 0) { root.created = root._newOut.trim(); root.error = "" }
            else root.error = root._newErr.trim() || "Could not create the widget"
            root.reload()
        }
    }

    // змінили файли віджета на диску — підхопимо без перезапуску шелу
    FileView {
        path: root.userDir + "/.reload"
        watchChanges: true
        printErrors: false
        onFileChanged: root.reload()
    }
}
