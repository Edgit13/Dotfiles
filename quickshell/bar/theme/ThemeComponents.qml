pragma Singleton
import "root:/theme"
import QtQuick
import Quickshell

// ThemeComponents — токени розмірів компонентів (M3 / M3 Expressive / Linear), × uiScale.
Singleton {
    id: root

    readonly property bool linear: ThemeSettings.linear
    readonly property bool punktum: ThemeSettings.punktum
    function dp(v) { return ThemeSpacing.dp(v) }

    // Buttons / IconButtons: XS S M L XL (M3E). Linear: коротші, «приладові».
    readonly property int buttonXS: dp(linear ? 28 : 32)
    readonly property int buttonS:  dp(linear ? 34 : 40)
    readonly property int buttonM:  dp(linear ? 44 : punktum ? 48 : 56)
    readonly property int buttonL:  dp(linear ? 76 : 96)
    readonly property int buttonXL: dp(linear ? 108 : 136)

    // Switch — Linear: тонка прямокутна доріжка, квадратний повзунок.
    readonly property int switchTrackW: dp(linear ? 42 : 52)
    readonly property int switchTrackH: dp(linear ? 20 : punktum ? 30 : 32)
    readonly property int switchThumbOff: dp(linear ? 10 : punktum ? 14 : 16)
    readonly property int switchThumbOn: dp(linear ? 10 : punktum ? 18 : 24)
    readonly property int switchThumbPressed: dp(linear ? 12 : punktum ? 22 : 28)

    // Slider (M3E track heights)
    readonly property int sliderXS: dp(linear ? 12 : 16)
    readonly property int sliderS:  dp(linear ? 18 : 24)
    readonly property int sliderM:  dp(linear ? 32 : 40)
    readonly property int sliderL:  dp(linear ? 44 : 56)
    readonly property int sliderXL: dp(linear ? 72 : 96)
    readonly property int sliderHandleW: dp(linear ? 3 : 4)

    // List / chip / field
    readonly property int listItemOne: dp(linear ? 46 : 56)
    readonly property int listItemTwo: dp(linear ? 62 : 72)
    readonly property int listItemThree: dp(linear ? 78 : 88)
    readonly property int chipHeight: dp(linear ? 24 : punktum ? 34 : 32)
    readonly property int fieldHeight: dp(linear ? 42 : punktum ? 54 : 56)
    readonly property int tooltipHeight: dp(linear ? 22 : 24)

    // Dialog / navigation
    readonly property int dialogMinW: dp(linear ? 320 : 280)
    readonly property int dialogMaxW: dp(linear ? 600 : 560)
    readonly property int navRail: dp(linear ? 72 : 80)
    readonly property int navBar: dp(linear ? 54 : 64)

    // Shell: висоти bar/island (compact → regular → expressive)
    readonly property int islandCompact: dp(linear ? 24 : 32)
    readonly property int islandRegular: dp(linear ? 30 : 40)
    readonly property int islandExpressive: dp(linear ? 36 : 48)

    // Accessibility: focus ring — Linear: 1 px, без «ореолу».
    readonly property int focusRingWidth: dp(linear ? 1 : 3)
    readonly property int focusRingOffset: dp(2)

    // State layers (M3). Linear: слабші заливки, сильніші лінії.
    readonly property real stateHover: linear ? 0.06 : 0.08
    readonly property real stateFocus: linear ? 0.08 : 0.10
    readonly property real statePressed: linear ? 0.12 : 0.10
    readonly property real stateDragged: linear ? 0.16 : 0.16
    readonly property real disabledContent: 0.38
    readonly property real disabledContainer: 0.12
}
