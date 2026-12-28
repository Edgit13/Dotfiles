pragma Singleton
import "root:/settings"
import "root:/theme"
import QtQuick
import Quickshell

// WidgetsConfig — фасад над Settings (категорія "widgets") + кольорові ролі віджетів за темою.
Singleton {
    id: root

    function _g(key) { return Settings.get("widgets", key) }

    readonly property bool enabled:      _g("enabled") !== false
    readonly property string monitor:    String(_g("monitor") || "")
    readonly property string anchor:     _g("anchor") || "top-right"
    readonly property string arrange:    _g("arrange") || "row"
    readonly property real margin:       Number(_g("margin") ?? 48)
    readonly property real spacing:      Number(_g("spacing") ?? 16)
    readonly property real scale:        Number(_g("scale") ?? 1)
    readonly property real opacity:      Number(_g("opacity") ?? 1)
    readonly property string colorStyle: _g("colorStyle") || "mixed"
    readonly property bool grid:         _g("grid") === true
    readonly property real gridSize:     Math.max(16, Math.min(160, Number(_g("gridSize") ?? 40)))
    function setGrid(on) { Settings.set("widgets", "grid", !!on) }
    function setGridSize(v) {
        Settings.set("widgets", "gridSize", Math.max(16, Math.min(160, Math.round(Number(v) || 40))))
    }

    readonly property bool clockEnabled:   _g("clockEnabled") !== false
    readonly property string clockStyle:   _g("clockStyle") || "digital"
    readonly property string clockShape:   _g("clockShape") || "cookie"
    readonly property bool weatherEnabled: _g("weatherEnabled") !== false
    readonly property string weatherShape: _g("weatherShape") || "flower"
    readonly property string weatherStyle: _g("weatherStyle") || "card"
    readonly property bool mediaEnabled:   _g("mediaEnabled") !== false
    readonly property string mediaShape:   _g("mediaShape") || "pill"
    readonly property string mediaStyle:   _g("mediaStyle") || "controls"
    readonly property bool mediaHideIdle:  _g("mediaHideIdle") !== false
    readonly property bool resourcesEnabled: _g("resourcesEnabled") !== false
    readonly property string resourcesShape: _g("resourcesShape") || "sunny"
    readonly property string resourcesStyle: _g("resourcesStyle") || "rings"
    readonly property bool calendarEnabled: _g("calendarEnabled") === true
    readonly property string calendarShape: _g("calendarShape") || "rounded"
    readonly property bool todoEnabled:     _g("todoEnabled") === true
    readonly property string todoShape:     _g("todoShape") || "rounded"
    readonly property bool timerEnabled:    _g("timerEnabled") === true
    readonly property string timerShape:    _g("timerShape") || "rounded"
    readonly property string bgStyle:      _g("bgStyle") || "filled"
    readonly property real bgOpacity:      Number(_g("bgOpacity") ?? 1)

    // режим редагування (не зберігається): перетягування віджетів мишею
    readonly property bool editing: _g("edit") === true
    function setEditing(on) { Settings.set("widgets", "edit", !!on) }
    // огляд/пікер віджетів — тимчасовий стан, не пишеться в JSON
    property bool pickerOpen: false
    property string pickerMonitor: ""
    function openPicker(monitor) {
        // переміщення — тільки в picker; вимикаємо desktop-edit toolbar
        if (_g("edit") === true)
            Settings.set("widgets", "edit", false)
        pickerMonitor = monitor || ""
        pickerOpen = true
    }
    function closePicker() {
        pickerOpen = false
        pickerMonitor = ""
    }
    function togglePicker(monitor) {
        if (pickerOpen) closePicker()
        else openPicker(monitor)
    }
    readonly property var kinds: ["clock", "weather", "media", "resources", "calendar", "todo", "timer"]
    // розмір віджета в одиницях unit (ті самі фактори, що й у DesktopWidgetsWindow)
    function sizeFactors(kind) {
        if (!isBuiltin(kind)) {
            const d = WidgetRegistry.byId(kind)
            return [d ? Math.max(0.1, Number(d.w) || 1) : 1,
                    d ? Math.max(0.1, Number(d.h) || 1) : 1]
        }
        switch (kind) {
        case "clock":     return clockStyle === "bold" ? [1.7, 0.7] : [1, 1]
        case "weather":   return weatherStyle === "glance" ? [1.9, 0.62]
                               : weatherStyle === "compact" ? [1.3, 0.5] : [1, 1]
        case "media":     return mediaStyle === "art" ? [2.0, 0.72] : [1.7, 1]
        case "resources": return resourcesStyle === "bars" ? [1.5, 0.8] : [1, 1]
        case "calendar":  return [1.5, 1.25]
        case "todo":      return [1.45, 1.0]
        case "timer":     return [1.25, 0.85]
        }
        return [1, 1]
    }
    // без фону віджет лежить прямо на шпалерах — кольори ролей контейнера були б нечитні
    readonly property bool plain: bgStyle === "none" || bgStyle === "outline"

    // ===== реєстр: власні віджети (бібліотека / ~/.config/edots/widgets / плагіни) =====
    // Їхній стан живе в одній мапі widgets.items: { id: { enabled, placement, x, y, scale, locked, shape, opts } }.
    function isBuiltin(kind) { return kinds.indexOf(kind) >= 0 }
    function _items() { const v = _g("items"); return (v && typeof v === "object") ? v : ({}) }
    function itemOf(kind) { return _items()[kind] || ({}) }
    function _setItem(kind, patch) {
        const all = Object.assign({}, _items())
        all[kind] = Object.assign({}, all[kind] || {}, patch)
        Settings.set("widgets", "items", all)
    }
    readonly property var customKinds: WidgetRegistry.ids
    readonly property var allKinds: kinds.concat(customKinds)
    // увімкнені власні віджети в порядку реєстру — їх показує пул слотів DesktopWidgetsWindow
    readonly property var activeCustom: (WidgetRegistry.items || []).filter(function (w) { return enabledOf(w.id) })
    function nameOf(kind) {
        if (isBuiltin(kind)) return Lang.t("ui.widgets.name." + kind)
        const d = WidgetRegistry.byId(kind)
        return d ? d.name : kind
    }
    function optsOf(kind) { const v = itemOf(kind).opts; return (v && typeof v === "object") ? v : ({}) }
    function setOpt(kind, key, value) {
        const o = Object.assign({}, optsOf(kind))
        o[key] = value
        _setItem(kind, { opts: o })
    }
    function resetOpts(kind) { _setItem(kind, { opts: ({}) }) }
    function setShape(kind, shape) { if (!isBuiltin(kind)) _setItem(kind, { shape: shape }) }

    function enabledOf(kind) {
        if (!isBuiltin(kind)) {
            const it = itemOf(kind)
            if (it.enabled !== undefined) return it.enabled === true
            const d = WidgetRegistry.byId(kind)
            return !!(d && d.defaultEnabled)
        }
        if (kind === "clock") return clockEnabled
        if (kind === "weather") return weatherEnabled
        if (kind === "media") return mediaEnabled
        if (kind === "resources") return resourcesEnabled
        if (kind === "calendar") return calendarEnabled
        if (kind === "todo") return todoEnabled
        if (kind === "timer") return timerEnabled
        return false
    }
    function setEnabled(kind, on) {
        if (!isBuiltin(kind)) {
            const patch = { enabled: !!on }
            if (on && itemOf(kind).x === undefined) {          // перший показ: ставимо у вільне місце
                const d = WidgetRegistry.defaultPos(kind)
                patch.placement = "free"; patch.x = d[0]; patch.y = d[1]
            }
            _setItem(kind, patch)
            return
        }
        Settings.set("widgets", kind + "Enabled", !!on)
    }
    function lockedOf(kind) { return isBuiltin(kind) ? _g(kind + "Locked") === true : itemOf(kind).locked === true }
    function setLocked(kind, on) {
        if (!isBuiltin(kind)) { _setItem(kind, { locked: !!on }); return }
        Settings.set("widgets", kind + "Locked", !!on)
    }
    function toggleLocked(kind) { setLocked(kind, !lockedOf(kind)) }
    function scaleOf(kind) {
        const v = Number(isBuiltin(kind) ? _g(kind + "Scale") : itemOf(kind).scale)
        return isNaN(v) ? 1 : Math.max(0.5, Math.min(2.5, v))
    }
    function setScale(kind, v) {
        const s = Math.round(Math.max(0.5, Math.min(2.5, Number(v) || 1)) * 100) / 100
        if (!isBuiltin(kind)) { _setItem(kind, { scale: s }); return }
        const o = {}
        o[kind + "Scale"] = s
        Settings.setMany("widgets", o)
    }
    function resetSize(kind) { setScale(kind, 1) }
    function resetSizes() {
        const o = {}
        for (const k of kinds) o[k + "Scale"] = 1
        Settings.setMany("widgets", o)
    }
    // типове розміщення: нові віджети живуть вільно, старі — в авто-кластері
    readonly property var _freeDefaults: ({
        calendar: [0.70, 0.08],
        todo:     [0.70, 0.58],
        timer:    [0.42, 0.78]
    })
    function resetPosition(kind) {
        if (!isBuiltin(kind)) {
            const d = WidgetRegistry.defaultPos(kind)
            _setItem(kind, { placement: "free", x: d[0], y: d[1] })
            return
        }
        const o = {}
        const d = _freeDefaults[kind]
        if (d) { o[kind + "Placement"] = "free"; o[kind + "X"] = d[0]; o[kind + "Y"] = d[1] }
        else o[kind + "Placement"] = "auto"
        Settings.setMany("widgets", o)
    }

    function placementOf(kind) {
        if (!isBuiltin(kind)) return itemOf(kind).placement === "auto" ? "auto" : "free"
        return _g(kind + "Placement") === "free" ? "free" : "auto"
    }

    function fxOf(kind) {
        if (!isBuiltin(kind)) { const x = Number(itemOf(kind).x); return isNaN(x) || itemOf(kind).x === undefined ? WidgetRegistry.defaultPos(kind)[0] : x }
        const v = Number(_g(kind + "X")); return isNaN(v) ? 0.5 : v
    }
    function fyOf(kind) {
        if (!isBuiltin(kind)) { const y = Number(itemOf(kind).y); return isNaN(y) || itemOf(kind).y === undefined ? WidgetRegistry.defaultPos(kind)[1] : y }
        const v = Number(_g(kind + "Y")); return isNaN(v) ? 0.5 : v
    }
    function setFree(kind, fx, fy) {
        if (!isBuiltin(kind)) { _setItem(kind, { placement: "free", x: fx, y: fy }); return }
        const v = {}
        v[kind + "X"] = fx; v[kind + "Y"] = fy; v[kind + "Placement"] = "free"
        Settings.setMany("widgets", v)
    }
    function resetPlacement() {
        const v = {}
        for (const k of kinds) {
            const d = _freeDefaults[k]
            v[k + "Placement"] = d ? "free" : "auto"
            if (d) { v[k + "X"] = d[0]; v[k + "Y"] = d[1] }
        }
        v.preset = "custom"
        Settings.setMany("widgets", v)
    }
    // Редагування позицій — тільки в огляді віджетів (picker), не на живому столі.
    function startEdit() {
        Settings.set("widgets", "enabled", true)
        openPicker()
    }

    // ---------- пресети ----------
    readonly property var presetIds: ["corner", "stack", "desk", "centered", "minimal", "outline", "pixel"]
    readonly property var _base: ({
        enabled: true, anchor: "top-right", arrange: "row", margin: 48, spacing: 16, scale: 1,
        colorStyle: "mixed", bgStyle: "filled", bgOpacity: 1,
        clockEnabled: true, clockStyle: "digital", clockShape: "cookie",
        weatherEnabled: true, weatherShape: "flower", weatherStyle: "card",
        mediaEnabled: true, mediaShape: "pill", mediaStyle: "controls", mediaHideIdle: true,
        resourcesEnabled: true, resourcesShape: "sunny", resourcesStyle: "rings",
        calendarShape: "rounded",
        todoShape: "rounded",
        timerShape: "rounded",
        clockPlacement: "auto", weatherPlacement: "auto", mediaPlacement: "auto", resourcesPlacement: "auto",
        clockScale: 1, weatherScale: 1, mediaScale: 1, resourcesScale: 1,
        calendarScale: 1, todoScale: 1, timerScale: 1
    })
    readonly property var presets: ({
        corner:   {},
        stack:    { anchor: "left", arrange: "column", margin: 32, spacing: 14, colorStyle: "primary",
                    clockShape: "squircle", weatherShape: "squircle", mediaShape: "rounded", resourcesShape: "squircle" },
        desk:     { clockPlacement: "free", clockX: 0.03, clockY: 0.06,
                    weatherPlacement: "free", weatherX: 0.97, weatherY: 0.06,
                    mediaPlacement: "free", mediaX: 0.5, mediaY: 0.95,
                    resourcesPlacement: "free", resourcesX: 0.97, resourcesY: 0.55 },
        centered: { anchor: "center", clockStyle: "analog", clockShape: "circle", scale: 1.35, bgStyle: "glass",
                    weatherEnabled: false, mediaEnabled: false, resourcesEnabled: false },
        minimal:  { anchor: "bottom-left", margin: 56, bgStyle: "none", clockShape: "circle", weatherShape: "circle",
                    mediaEnabled: false, resourcesEnabled: false },
        outline:  { anchor: "bottom-right", arrange: "column", margin: 40, bgStyle: "outline",
                    clockShape: "circle", weatherShape: "circle", mediaShape: "squircle", resourcesShape: "circle" },
        // Pixel: два рядки годинника, «At a glance», медіа з обкладинкою, смуги ресурсів; форми — заокруглені
        pixel:    { anchor: "top-left", arrange: "column", margin: 40, spacing: 14, colorStyle: "mixed",
                    clockStyle: "stacked", clockShape: "rounded", weatherStyle: "glance", weatherShape: "rounded",
                    mediaStyle: "art", mediaShape: "rounded", resourcesStyle: "bars", resourcesShape: "rounded" }
    })

    property bool _applying: false
    function applyPreset(id) {
        if (!presets[id]) return
        _applying = true
        const v = Object.assign({}, _base, presets[id])
        v.preset = id
        Settings.setMany("widgets", v)
        _applying = false
    }
    // вибір пресета у налаштуваннях → застосувати
    Connections {
        target: Settings
        function onChanged(cat, key, value) {
            if (cat === "widgets" && key === "preset" && !root._applying && value !== "custom") root.applyPreset(value)
        }
    }


    // ---------- кольори (за темою + стилем фону) ----------
    function _role(kind) {
        if (colorStyle !== "mixed") return colorStyle
        if (!isBuiltin(kind)) {                                  // власні віджети: колір за хешем id
            let h = 0
            for (let i = 0; i < kind.length; i++) h = (h * 31 + kind.charCodeAt(i)) % 97
            return ["surface", "secondary", "tertiary", "primary"][h % 4]
        }
        return kind === "clock" ? "primary" : kind === "weather" ? "tertiary"
             : kind === "media" ? "secondary" : kind === "calendar" ? "secondary"
             : kind === "timer" ? "tertiary" : "surface"
    }
    // базовий (непрозорий) колір контейнера ролі
    function baseFill(kind) {
        switch (_role(kind)) {
        case "primary":   return ThemeColors.primaryContainer
        case "secondary": return ThemeColors.secondaryContainer
        case "tertiary":  return ThemeColors.tertiaryContainer
        }
        return ThemeColors.surfaceContainerHigh
    }
    // те, що реально малюється
    function fill(kind) {
        if (plain) return "transparent"
        const a = bgStyle === "glass" ? 0.55 * bgOpacity : bgOpacity
        return Theme.alpha(baseFill(kind), a)
    }
    function borderWidth() { return bgStyle === "outline" ? 2 : (ThemeSettings.nothing || bgStyle === "glass") ? 1 : 0 }
    // Punktum: пігулкова м'якість — віджет без обводки, але з тихою крапковою фактурою (див. WidgetFrame)
    readonly property bool dotted: ThemeSettings.punktum
    function on(kind) {
        if (plain) return ThemeColors.fgSurface
        switch (_role(kind)) {
        case "primary":   return ThemeColors.fgPrimaryContainer
        case "secondary": return ThemeColors.fgSecondaryContainer
        case "tertiary":  return ThemeColors.fgTertiaryContainer
        }
        return ThemeColors.fgSurface
    }
    function accent(kind) {
        if (ThemeSettings.nothing) return ThemeNothing.red
        if (plain) return ThemeColors.primary
        switch (_role(kind)) {
        case "secondary": return ThemeColors.fgSecondaryContainer
        case "tertiary":  return ThemeColors.fgTertiaryContainer
        }
        return ThemeColors.primary
    }
    function shapeFor(kind) {
        if (!isBuiltin(kind)) {
            const sh = itemOf(kind).shape
            return (typeof sh === "string" && sh.length > 0) ? sh : "rounded"
        }
        return kind === "clock" ? clockShape : kind === "weather" ? weatherShape
             : kind === "media" ? mediaShape : kind === "resources" ? resourcesShape
             : kind === "calendar" ? calendarShape : kind === "todo" ? todoShape : timerShape
    }
}
