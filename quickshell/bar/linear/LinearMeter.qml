import "root:/theme"
import QtQuick

// LinearMeter — тонкий індикатор (CPU/RAM/диск/батарея): рейка + заливка.
// Колір можна перевизначити (ok/warn/bad). `segments`/`gap` лишені для сумісності.
Item {
    id: root

    property real value: 0
    property int segments: 16
    property color barColor: ThemeLinear.accent
    property real gap: 2
    property bool vertical: false

    readonly property real clamped: Math.max(0, Math.min(1, value))
    readonly property int lit: Math.round(clamped * segments)

    implicitHeight: vertical ? Theme.space.xl : Theme.components.dp(4)
    implicitWidth: vertical ? Theme.components.dp(4) : Theme.space.xxl

    Rectangle {
        anchors.fill: parent
        radius: Math.min(width, height) / 2
        color: ThemeLinear.alpha(ThemeLinear.ink, 0.10)
    }

    Rectangle {
        radius: Math.min(width, height) / 2
        color: root.barColor
        x: 0
        y: root.vertical ? root.height - height : 0
        width: root.vertical ? root.width : root.width * root.clamped
        height: root.vertical ? root.height * root.clamped : root.height
        Behavior on width { NumberAnimation { duration: ThemeLinear.ms("state"); easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeLinear.curveStd } }
        Behavior on height { NumberAnimation { duration: ThemeLinear.ms("state"); easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeLinear.curveStd } }
        Behavior on color { ColorAnimation { duration: ThemeLinear.ms("state") } }
    }
}
