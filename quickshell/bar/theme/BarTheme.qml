pragma Singleton
import "root:/theme"
import QtQuick
import Quickshell

// BarTheme — токени виключно для бару: масштаб береться з bar.scale,
// тому глобальний theme.uiScale не змінює розмір бару.
Singleton {
    id: root

    readonly property real k: ThemeSettings.barScale
    readonly property QtObject space: BarSpacing
    readonly property QtObject components: BarComponents
    readonly property QtObject type: BarTypography
    readonly property QtObject shape: BarShapes

    function dp(v) { return BarSpacing.dp(v) }
}
