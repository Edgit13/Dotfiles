pragma ComponentBehavior: Bound
import "root:/theme"
import ".."
import "../material"
import QtQuick
import QtQuick.Layouts

// ResetDot — кнопка ↺ збоку опції. Видима лише коли значення != default.
// Linear: квадратна кнопка з 1px контуром, без кіл.
Rectangle {
    id: rd
    required property string cat
    required property string key

    readonly property bool dirty: Settings.isDirty(rd.cat, rd.key)
    visible: rd.dirty
    implicitWidth: Theme.components.dp(32)
    implicitHeight: Theme.components.dp(32)
    radius: Theme.linear ? Theme.shape.iconButton
          : ma.pressed ? Theme.shape.iconButtonPressed : Theme.shape.radius("full", height)
    color: "transparent"
    border.width: Theme.linear ? ThemeLinear.hairline : 0
    border.color: Theme.linear ? (ma.containsMouse ? ThemeLinear.accentLine : ThemeLinear.rule) : "transparent"
    Behavior on radius { MotionAnimation { role: "morph" } }
    Behavior on border.color { MotionColorAnimation { role: "hover" } }

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: Theme.linear ? ThemeLinear.accentWash : Theme.color.primary
        opacity: ma.pressed ? Theme.components.statePressed
               : ma.containsMouse ? (Theme.linear ? 1 : Theme.components.stateHover) : 0
        Behavior on opacity { MotionAnimation { role: "hover" } }
    }
    Text {
        anchors.centerIn: parent
        text: "restart_alt"
        color: Theme.linear ? ThemeLinear.accent : Theme.color.primary
        font { family: Theme.type.icons; pixelSize: Theme.linear ? Theme.type.iconXS : Theme.type.iconS }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Settings.resetKey(rd.cat, rd.key)
    }
}
