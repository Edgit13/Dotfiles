pragma Singleton
import "root:/settings"
import "root:/theme"
import Quickshell
import QtQuick

// HolidayState — a tiny seasonal layer for the bar.
//
// From 1 December to 7 January the clock separator becomes a snowflake.  It is
// switched off in Settings → Appearance → New Year trim (`theme.holiday` in
// theme.json).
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

    // Which design is active: material | nothing | punktum | linear (legacy).
    readonly property string look: Theme.settings.nothing ? "nothing"
                                 : Theme.punktum ? "punktum"
                                 : Theme.linear ? "linear" : "material"

    readonly property color accent: look === "nothing" ? ThemeNothing.red
                                  : look === "linear"  ? ThemeLinear.accent
                                  : look === "punktum" ? ThemePunktum.accent
                                  : Theme.color.primary
}
