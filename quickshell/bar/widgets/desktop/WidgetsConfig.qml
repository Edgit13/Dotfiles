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
    readonly property var kinds: ["clock", "weather", "media", "resources", "calendar", "todo", "timer"]
    // без фону віджет лежить прямо на шпалерах — кольори ролей контейнера були б нечитні
    readonly property bool plain: bgStyle === "none" || bgStyle === "outline"

    function enabledOf(kind) {
        if (kind === "clock") return clockEnabled
        if (kind === "weather") return weatherEnabled
        if (kind === "media") return mediaEnabled
        if (kind === "resources") return resourcesEnabled
        if (kind === "calendar") return calendarEnabled
        if (kind === "todo") return todoEnabled
        if (kind === "timer") return timerEnabled
        return false
    }
    function setEnabled(kind, on) { Settings.set("widgets", kind + "Enabled", !!on) }
    function lockedOf(kind) { return _g(kind + "Locked") === true }
    function setLocked(kind, on) { Settings.set("widgets", kind + "Locked", !!on) }
    function toggleLocked(kind) { setLocked(kind, !lockedOf(kind)) }
    function scaleOf(kind) {
        const v = Number(_g(kind + "Scale"))
        return isNaN(v) ? 1 : Math.max(0.5, Math.min(2.5, v))
    }
    function setScale(kind, v) {
        const s = Math.round(Math.max(0.5, Math.min(2.5, Number(v) || 1)) * 100) / 100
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
        const o = {}
        const d = _freeDefaults[kind]
        if (d) { o[kind + "Placement"] = "free"; o[kind + "X"] = d[0]; o[kind + "Y"] = d[1] }
        else o[kind + "Placement"] = "auto"
        Settings.setMany("widgets", o)
    }

    function placementOf(kind) { return _g(kind + "Placement") === "free" ? "free" : "auto" }

    function fxOf(kind) { const v = Number(_g(kind + "X")); return isNaN(v) ? 0.5 : v }
    function fyOf(kind) { const v = Number(_g(kind + "Y")); return isNaN(v) ? 0.5 : v }
    function setFree(kind, fx, fy) {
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
    function startEdit() { Settings.setMany("widgets", { enabled: true, edit: true }) }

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
        return kind === "clock" ? clockShape : kind === "weather" ? weatherShape
             : kind === "media" ? mediaShape : kind === "resources" ? resourcesShape
             : kind === "calendar" ? calendarShape : kind === "todo" ? todoShape : timerShape
    }
}
