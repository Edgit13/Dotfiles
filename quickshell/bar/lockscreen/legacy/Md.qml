pragma Singleton
import "."
import Quickshell
import Quickshell.Io
import QtQuick

// Md.qml — Material 3 style layer ПОВЕРХ Colors (одне джерело: colors.json).
// Семантика M3 (containers, state layers, shape, type) без другої колірної системи.
Singleton {
    id: md

    // Власне читання colors.json (не залежить від внутрішностей Colors.qml)
    property var data: ({})
    FileView {
        id: colorsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/config/colors.json"
        watchChanges: true
        onFileChanged: reload()
        onTextChanged: md.parse()
        Component.onCompleted: md.parse()
    }
    function parse() {
        try { md.data = JSON.parse(colorsFile.text()) } catch (e) { md.data = {} }
    }
    function hexToColor(hex) {
        if (typeof hex !== "string" || hex.charAt(0) !== "#")
            return Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 1)
        let h = hex.slice(1)
        if (h.length === 3) h = h.split("").map(function(ch) { return ch + ch }).join("")
        const n = parseInt(h, 16)
        if (isNaN(n)) return Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 1)
        return Qt.rgba(((n >> 16) & 255) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255, 1)
    }
    function c(k) {
        if (md.data[k] !== undefined && md.data[k] !== null) return hexToColor(md.data[k])
        return Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 1)
    }

    function mix(a, b, f) {
        if (typeof a === "string") a = hexToColor(a)
        if (typeof b === "string") b = hexToColor(b)
        if (a === undefined || a === null) a = Colors.accent
        if (b === undefined || b === null) b = Colors.accent
        return Qt.tint(a, Qt.rgba(b.r, b.g, b.b, f))
    }
    function hoverOf(c)   { return Qt.rgba(c.r, c.g, c.b, 0.08) }
    function focusOf(c)   { return Qt.rgba(c.r, c.g, c.b, 0.12) }
    function pressedOf(c) { return Qt.rgba(c.r, c.g, c.b, 0.12) }

    // Повні M3-токени — якщо colors.json згенеровано новим шаблоном (md3:true);
    // інакше fallback на евристику + WCAG-контраст нижче.
    readonly property bool hasMd3: md.data.md3 === true
    readonly property bool nothing: Colors.nothing
    function _n(d, l) { return Colors._dark ? d : l }
    readonly property color primary:          nothing ? _n("#FFFFFF", "#0A0A0A") : hasMd3 ? md.c("primary")          : Colors.accent
    readonly property color onPrimary:        nothing ? _n("#000000", "#FFFFFF") : hasMd3 ? md.c("on_primary")        : Colors.bg0
    readonly property color primaryContainer: nothing ? _n("#262626", "#E3E3E3") : hasMd3 ? md.c("primary_container") : mix(Colors.bg2, Colors.accent, 0.30)
    readonly property color onPrimaryContainer: nothing ? _n("#FFFFFF", "#0A0A0A") : hasMd3 ? md.c("on_primary_container") : mix(Colors.accent, Colors.fg, 0.65)
    readonly property color secondaryContainer: nothing ? _n("#1A1A1A", "#ECECEC") : hasMd3 ? md.c("secondary_container") : mix(Colors.bg2, Colors.accent, 0.16)
    readonly property color onSecondaryContainer: nothing ? _n("#E6E6E6", "#1A1A1A") : hasMd3 ? md.c("on_secondary_container") : mix(Colors.accent, Colors.fg, 0.65)
    readonly property color tertiary:         nothing ? "#D71921" : hasMd3 ? md.c("tertiary")         : Colors.accent
    readonly property color error:            nothing ? "#D71921" : hasMd3 ? md.c("error")            : Colors.red
    readonly property color onError:          nothing ? "#FFFFFF" : hasMd3 ? md.c("on_error")          : Colors.bg0
    readonly property color errorContainer:   nothing ? _n("#3A0D10", "#FFDADB") : hasMd3 ? md.c("error_container")   : mix(Colors.bg2, Colors.red, 0.30)
    readonly property color surface:                 nothing ? _n("#000000", "#F2F2F2") : hasMd3 ? md.c("surface")                  : Colors.bg0
    readonly property color surfaceContainerLow:     nothing ? _n("#0B0B0B", "#F8F8F8") : hasMd3 ? md.c("surface_container_low")    : Colors.bg1
    readonly property color surfaceContainer:        nothing ? _n("#121212", "#EFEFEF") : hasMd3 ? md.c("surface_container")        : Colors.bg2
    readonly property color surfaceContainerHigh:    nothing ? _n("#1A1A1A", "#E8E8E8") : hasMd3 ? md.c("surface_container_high")   : Colors.bg3
    readonly property color surfaceContainerHighest: nothing ? _n("#242424", "#E0E0E0") : hasMd3 ? md.c("surface_container_highest"): Colors.bg4
    readonly property color outline:        nothing ? _n("#5C5C5C", "#8A8A8A") : hasMd3 ? md.c("outline")         : Colors.grey1
    readonly property color outlineVariant: nothing ? _n("#2B2B2B", "#CFCFCF") : hasMd3 ? md.c("outline_variant") : mix(Colors.grey1, Colors.fg, 0.25)


    // WCAG-контраст: якщо fg/grey2 контрастні з bg0 — читабельність гарантовано
    function _lin(c) { return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4) }
    function _lum(c) { return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b) }
    function _contrast(a, b) {
        const la = _lum(a), lb = _lum(b)
        return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05)
    }
    // Статичний білий текст (без адаптації — за рішенням користувача).
    // Через парсер-QML (onSurface: "x" трактується як signal handler) — через функції.
    function _textMain() { return nothing ? _n("#FFFFFF", "#0A0A0A") : "#e8eae6" }
    function _textDim() { return nothing ? _n("#A3A3A3", "#5E5E5E") : "#aab3ab" }
    readonly property color onSurface: _textMain()
    readonly property color onSurfaceVariant: _textDim()
    readonly property color m3OnSurface: _textMain()
    readonly property color m3OnSurfaceVariant: _textDim()
    readonly property color m3OnPrimary: onPrimary
    readonly property color tertiaryContainer: nothing ? _n("#3A0D10", "#FFDADB") : hasMd3 ? md.c("tertiary_container") : mix(Colors.bg2, Colors.accent, 0.22)

    readonly property real rS: nothing ? 6 : 8
    readonly property real rM: nothing ? 10 : 12
    readonly property real rL: 16
    readonly property real rXL: nothing ? 30 : 28
    readonly property real rFull: 999
    readonly property int durFast: 120
    readonly property int durMed: 200
}
