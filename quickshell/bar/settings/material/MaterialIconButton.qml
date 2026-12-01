pragma ComponentBehavior: Bound
import "root:/theme"
import "root:/linear"
import QtQuick

// M3 Expressive IconButton: standard | filled | tonal | outlined.
// Linear: квадратна кнопка з 1px рамкою, акцентною засічкою знизу.
Item {
    id: ib

    property string icon: ""
    property string style: "standard"
    property bool selected: false
    property bool enabled_: true
    property string tooltip: ""
    // Optional icon color override (transparent = use theme default)
    property color color: "transparent"
    readonly property bool _hasColor: color.a > 0
    signal clicked()

    implicitWidth: Theme.components.buttonS
    implicitHeight: Theme.components.buttonS
    opacity: enabled_ ? 1 : Theme.components.disabledContent

    LinearIconButton {
        id: lin
        visible: Theme.linear
        anchors.fill: parent
        icon: ib.icon
        color: ib.color
        selected: ib.selected || ib.style === "filled"
        enabled_: ib.enabled_
        onClicked: ib.clicked()
    }

    Rectangle {
        id: m3
        visible: !Theme.linear
        anchors.fill: parent
        radius: ma.pressed ? Theme.shape.iconButtonPressed
              : ib.selected ? Theme.shape.radius("lg", height)
              : Theme.shape.radius("full", height)
        color: ib._bg
        border.width: (ib.style === "outlined" && !ib.selected) || (Theme.settings.nothing && (ib.style === "tonal" || (ib.style === "filled" && !ib.selected))) ? 1 : 0
        border.color: Theme.settings.nothing
            ? Qt.rgba(Theme.color.fgSurface.r, Theme.color.fgSurface.g, Theme.color.fgSurface.b, ib.selected ? 0.7 : 0.28)
            : Theme.color.outline
        Behavior on radius { MotionAnimation { role: "morph" } }
        Behavior on color { MotionColorAnimation { role: "hover" } }

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: ib._fg
            opacity: ma.pressed ? Theme.components.statePressed
                   : ma.containsMouse ? Theme.components.stateHover : 0
            Behavior on opacity { MotionAnimation { role: "hover" } }
        }

        Text {
            anchors.centerIn: parent
            text: ib.icon
            color: ib._fg
            font { family: Theme.type.icons; pixelSize: Theme.type.iconS }
            Behavior on color { MotionColorAnimation { role: "hover" } }
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            enabled: ib.enabled_
            hoverEnabled: true
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: ib.clicked()
        }
    }

    readonly property color _bg: {
        switch (style) {
        case "filled":   return ib.selected ? Theme.color.primary : (Theme.settings.nothing ? "transparent" : Theme.color.surfaceContainerHighest)
        case "tonal":    return Theme.settings.nothing ? (ib.selected ? Qt.rgba(Theme.color.fgSurface.r, Theme.color.fgSurface.g, Theme.color.fgSurface.b, 0.10) : "transparent")
                                                      : (ib.selected ? Theme.color.secondaryContainer : Theme.color.surfaceContainerHighest)
        case "outlined": return ib.selected ? Theme.color.inverseSurface : "transparent"
        default:         return "transparent"
        }
    }
    readonly property color _fg: {
        if (_hasColor) return color
        switch (style) {
        case "filled":   return ib.selected ? Theme.color.fgPrimary : Theme.color.primary
        case "tonal":    return Theme.settings.nothing ? Theme.color.fgSurface : Theme.color.fgSecondaryContainer
        case "outlined": return ib.selected ? Theme.color.inverseOnSurface : Theme.color.fgSurfaceVariant
        default:         return ib.selected ? Theme.color.primary : Theme.color.fgSurfaceVariant
        }
    }

    Rectangle {
        visible: ib.tooltip.length > 0 && (Theme.linear ? lin.hot : ma.containsMouse)
        anchors.top: parent.bottom
        anchors.topMargin: Theme.space.xs
        anchors.horizontalCenter: parent.horizontalCenter
        implicitWidth: tipTxt.implicitWidth + Theme.space.md * 2
        implicitHeight: Theme.components.tooltipHeight
        radius: Theme.shape.tooltip
        color: Theme.linear ? ThemeLinear.inverse : Theme.color.inverseSurface
        z: 99
        ThemedText {
            id: tipTxt
            anchors.centerIn: parent
            text: ib.tooltip
            style: Theme.linear ? Theme.type.micro : Theme.type.labelSmall
            color: Theme.linear ? ThemeLinear.onInverse : Theme.color.inverseOnSurface
        }
    }
}
