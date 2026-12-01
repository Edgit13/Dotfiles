import "root:/theme"
import QtQuick

// LinearSwitch — мінімалістичний перемикач: тиха доріжка, круглий повзунок.
// OFF — нейтральна рамка, ON — акцентна заливка.
Rectangle {
    id: sw

    property bool checked: false
    property bool enabled_: true
    signal toggled()

    readonly property bool hot: ma.containsMouse || ma.pressed

    implicitWidth: Theme.components.switchTrackW
    implicitHeight: Theme.components.switchTrackH
    radius: height / 2
    color: checked ? ThemeLinear.accent : (hot ? ThemeLinear.ghost : "transparent")
    border.width: checked ? 0 : ThemeLinear.hairline
    border.color: hot ? ThemeLinear.tickColor : ThemeLinear.line
    opacity: enabled_ ? 1 : Theme.components.disabledContent
    Behavior on color { ColorAnimation { duration: ThemeLinear.ms("state") } }
    Behavior on border.color { ColorAnimation { duration: ThemeLinear.ms("hover") } }

    Rectangle {
        id: thumb
        width: sw.height - 8
        height: width
        radius: width / 2
        x: sw.checked ? sw.width - width - 4 : 4
        y: 4
        color: sw.checked ? ThemeLinear.accentInk : (sw.hot ? ThemeLinear.ink : ThemeLinear.muted)
        Behavior on x { NumberAnimation { duration: ThemeLinear.ms("morph"); easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeLinear.curveStd } }
        Behavior on color { ColorAnimation { duration: ThemeLinear.ms("state") } }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        enabled: sw.enabled_
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: sw.toggled()
    }
}
