pragma Singleton
import "root:/theme"
import QtQuick
import Quickshell

// BarSpacing — 4dp-сітка бару × bar.scale (незалежно від глобального uiScale).
Singleton {
    id: root

    readonly property real k: ThemeSettings.barScale
    function dp(v) { return Math.round(v * k) }

    readonly property int none: 0
    readonly property int xxs: dp(2)
    readonly property int xs: dp(4)
    readonly property int sm: dp(8)
    readonly property int md: dp(12)
    readonly property int lg: dp(16)
    readonly property int xl: dp(24)
    readonly property int xxl: dp(32)
    readonly property int xxxl: dp(48)

    // ролі
    readonly property int gap: dp(8)
    readonly property int gapTight: dp(4)
    readonly property int listGap: dp(2)
    readonly property int padding: dp(16)
    readonly property int paddingCompact: dp(8)
    readonly property int section: dp(24)
    readonly property int screenMargin: dp(8)
    readonly property int touchTarget: dp(48)
}
