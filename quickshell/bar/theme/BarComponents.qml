pragma Singleton
import "root:/theme"
import QtQuick
import Quickshell

// BarComponents — розміри компонентів бару × bar.scale.
Singleton {
    id: root

    readonly property real k: ThemeSettings.barScale
    readonly property bool linear: ThemeSettings.linear
    function dp(v) { return Math.round(v * k) }

    readonly property int buttonXS: dp(linear ? 28 : 32)
    readonly property int buttonS:  dp(linear ? 34 : 40)
    readonly property int buttonM:  dp(linear ? 44 : 56)
    readonly property int buttonL:  dp(linear ? 76 : 96)
    readonly property int buttonXL: dp(linear ? 108 : 136)

    readonly property int switchTrackW: dp(linear ? 42 : 52)
    readonly property int switchTrackH: dp(linear ? 20 : 32)
    readonly property int switchThumbOff: dp(linear ? 10 : 16)
    readonly property int switchThumbOn: dp(linear ? 10 : 24)
    readonly property int switchThumbPressed: dp(linear ? 12 : 28)

    readonly property int sliderXS: dp(linear ? 12 : 16)
    readonly property int sliderS:  dp(linear ? 18 : 24)
    readonly property int sliderM:  dp(linear ? 32 : 40)
    readonly property int sliderL:  dp(linear ? 44 : 56)
    readonly property int sliderXL: dp(linear ? 72 : 96)
    readonly property int sliderHandleW: dp(linear ? 3 : 4)

    readonly property int listItemOne: dp(linear ? 46 : 56)
    readonly property int listItemTwo: dp(linear ? 62 : 72)
    readonly property int listItemThree: dp(linear ? 78 : 88)
    readonly property int chipHeight: dp(linear ? 24 : 32)
    readonly property int fieldHeight: dp(linear ? 42 : 56)
    readonly property int tooltipHeight: dp(linear ? 22 : 24)

    readonly property int dialogMinW: dp(linear ? 320 : 280)
    readonly property int dialogMaxW: dp(linear ? 600 : 560)
    readonly property int navRail: dp(linear ? 72 : 80)
    readonly property int navBar: dp(linear ? 54 : 64)

    // Shell: висоти bar/island (compact → regular → expressive)
    readonly property int islandCompact: dp(linear ? 24 : 32)
    readonly property int islandRegular: dp(linear ? 30 : 40)
    readonly property int islandExpressive: dp(linear ? 36 : 48)

    readonly property int focusRingWidth: dp(linear ? 1 : 3)
    readonly property int focusRingOffset: dp(2)

    readonly property real stateHover: linear ? 0.06 : 0.08
    readonly property real stateFocus: linear ? 0.08 : 0.10
    readonly property real statePressed: linear ? 0.12 : 0.10
    readonly property real stateDragged: linear ? 0.16 : 0.16
    readonly property real disabledContent: 0.38
    readonly property real disabledContainer: 0.12
}
