pragma Singleton
import "root:/settings"
import "root:/theme"
import Quickshell
import QtQuick

// HolidayState — a tiny seasonal layer for the bar.
//
// The trim is local, layout-neutral and follows the active design.  It is on
// from 1 December to 7 January, and can be switched off in
// Settings → Appearance → New Year trim (`theme.holiday` in theme.json).
Singleton {
    id: root

    readonly property bool enabled: Settings.get("theme", "holiday") !== false
    property date now: new Date()

    // Re-evaluate once an hour so the trim appears and disappears on its own
    // without a busy timer.
    Timer {
        interval: 60 * 60 * 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    function _inSeason(d) {
        if (!d) return false
        const month = d.getMonth()
        const day = d.getDate()
        return (month === 11 && day >= 1) || (month === 0 && day <= 7)
    }

    readonly property bool active: enabled && _inSeason(now)

    // Which design the trim is drawn in: material | nothing | linear.
    readonly property string look: Theme.settings.nothing ? "nothing"
                                 : Theme.linear ? "linear" : "material"

    // Twinkling is motion: it stops with Animations off, Reduce Motion and
    // Game mode (ThemeMotion.reduced already covers the last one).
    readonly property bool animated: Theme.motion.enabled && !Theme.motion.reduced

    // Colours come from brand/newyear (red, gold, cream, lavender, purple).
    // Light mode swaps the pale tones for deeper ones so the lights stay
    // visible on a light bar; Nothing keeps to its red + ink and Linear to
    // its accent + muted ink.
    readonly property var palette: {
        if (look === "nothing") return [ThemeNothing.red, Theme.color.fgSurface]
        if (look === "linear")  return [ThemeLinear.accent, "#E8C9A0"]
        return Theme.dark
            ? ["#E01B24", "#E8C9A0", "#FFF8EC", "#CDBFF0", "#6B4EBA"]
            : ["#E01B24", "#C9923F", "#6B4EBA", "#8E74D6", "#B8201F"]
    }

    function colorFor(index) {
        return palette[Math.abs(index) % palette.length]
    }

    readonly property color accent: look === "nothing" ? ThemeNothing.red
                                  : look === "linear"  ? ThemeLinear.accent
                                  : Theme.color.primary
}
