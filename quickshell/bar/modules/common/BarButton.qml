import "root:/theme"
import QtQuick

// BarButton — ЄДИНА реалізація «кнопки бару»: заливка + hover/press state layer + морф форми.
// Linear: прямокутна зона, hover = легка заливка + 1px акцентна лінія знизу.
//   fillColor     — колір плашки у спокої (за замовчуванням прозорий; accent → accentColor)
//   stateColor    — колір hover/press-шару (зазвичай «on»-колір до fillColor)
//   stateLayer    — false: без шару (коли hover сам змінює fillColor, як у Power)
//   pressScale    — легке стискання при натисканні (1 = вимкнено; типово 0.96)
// Контент кладеться всередину (default property → holder).
Item {
    id: root

    property bool accent: false                    // тональна підсвітка (напр. є непрочитані)
    property color accentColor: Theme.linear ? ThemeLinear.accentWash
        : Theme.settings.nothing ? Theme.color.surfaceContainerHighest : Theme.color.secondaryContainer
    property color fillColor: accent ? accentColor : "transparent"
    property color stateColor: Theme.color.fgSurface
    property bool stateLayer: true
    property real pressScale: Theme.linear ? 1.0 : 0.96
    property int acceptedButtons: Qt.LeftButton
    default property alias content: holder.data

    readonly property bool hovered: ma.containsMouse
    readonly property bool pressed: ma.pressed
    readonly property real cornerRadius: shape.radius

    signal clicked(var mouse)
    signal wheeled(var event)

    scale: pressed ? pressScale : 1.0
    Behavior on scale { MotionAnimation { role: "press" } }

    Rectangle {
        id: shape
        anchors.fill: parent
        radius: Theme.linear ? BarTheme.shape.radius("xs", height)
              : root.pressed ? BarTheme.shape.radius("md", height) : BarTheme.shape.radius("full", height)
        color: root.fillColor
        border.width: Theme.linear && root.hovered ? 1 : 0
        border.color: ThemeLinear.rule
        Behavior on radius { MotionAnimation { role: "morph" } }
        Behavior on color { MotionColorAnimation { role: "hover" } }

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Theme.linear ? ThemeLinear.ghost : root.stateColor
            opacity: !root.stateLayer ? 0
                   : root.pressed ? BarTheme.components.statePressed
                   : root.hovered ? (Theme.linear ? 1 : BarTheme.components.stateHover) : 0
            Behavior on opacity { MotionAnimation { role: "hover" } }
        }

        // Linear: акцентна лінія знизу
        Rectangle {
            visible: Theme.linear
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: root.hovered || root.pressed || root.accent ? parent.width : 0
            height: 1
            color: ThemeLinear.accent
            Behavior on width { NumberAnimation { duration: ThemeLinear.ms("wipe"); easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeLinear.curveOut } }
        }
    }

    Item { id: holder; anchors.fill: parent; clip: true }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: root.acceptedButtons
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => root.clicked(mouse)
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => root.wheeled(e)
    }
}
