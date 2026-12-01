import "root:/theme"
import QtQuick
import QtQuick.Layouts

// LinearButton — прямокутна кнопка з 1px контуром і моно-підписом.
// style: solid | outline | ghost | accent.  Натискання — інверсія в акцент,
// hover — підкреслення, що «проводиться» зліва направо.
Item {
    id: root

    property string text: ""
    property string icon: ""
    property string style: "outline"
    property bool enabled_: true
    property string tooltip: ""
    property bool compact: false
    signal clicked()

    readonly property bool solid: style === "solid"
    readonly property bool accentStyle: style === "accent"
    readonly property bool hovered: ma.containsMouse
    readonly property bool pressed: ma.pressed
    readonly property bool hot: hovered || pressed || accentStyle

    implicitWidth: Math.max(Theme.components.dp(compact ? 48 : 64),
                            row.implicitWidth + Theme.space.lg * 2)
    implicitHeight: Theme.components.buttonS
    opacity: enabled_ ? 1 : Theme.components.disabledContent

    Rectangle {
        id: frame
        anchors.fill: parent
        radius: Theme.shape.button
        color: root.pressed || root.solid ? ThemeLinear.accent
             : root.accentStyle ? ThemeLinear.accentWash
             : root.hovered ? ThemeLinear.ghost
             : "transparent"
        border.width: ThemeLinear.hairline
        border.color: root.pressed || root.solid ? ThemeLinear.accent
                    : root.accentStyle ? ThemeLinear.accentLine
                    : root.style === "ghost" ? "transparent"
                    : ThemeLinear.line
        Behavior on color { ColorAnimation { duration: ThemeLinear.ms("hover"); easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeLinear.curveStd } }
        Behavior on border.color { ColorAnimation { duration: ThemeLinear.ms("hover"); easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeLinear.curveStd } }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: Theme.space.xs

        Text {
            visible: root.icon.length > 0
            text: root.icon
            color: root.pressed || root.solid ? ThemeLinear.accentInk
                 : root.accentStyle ? ThemeLinear.accent : ThemeLinear.ink
            font.family: Theme.type.icons
            font.pixelSize: Theme.type.iconXS
        }
        Text {
            visible: root.text.length > 0
            text: ThemeLinear.code(root.text)
            color: root.pressed || root.solid ? ThemeLinear.accentInk
                 : root.accentStyle ? ThemeLinear.accent : ThemeLinear.ink
            font.family: Theme.type.micro.family
            font.pixelSize: Theme.type.micro.size
            font.weight: 500
            font.letterSpacing: Theme.type.micro.tracking
            font.capitalization: Font.AllUppercase
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        enabled: root.enabled_
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }

    Rectangle {
        visible: root.tooltip.length > 0 && ma.containsMouse
        anchors.top: parent.bottom
        anchors.topMargin: Theme.space.xs
        anchors.horizontalCenter: parent.horizontalCenter
        implicitWidth: tip.implicitWidth + Theme.space.md * 2
        implicitHeight: Theme.components.tooltipHeight
        radius: Theme.shape.tooltip
        color: ThemeLinear.inverse
        border.width: ThemeLinear.hairline
        border.color: ThemeLinear.line
        z: 99
        Text {
            id: tip
            anchors.centerIn: parent
            text: ThemeLinear.code(root.tooltip)
            color: ThemeLinear.onInverse
            font.family: Theme.type.micro.family
            font.pixelSize: Theme.type.micro.size
            font.letterSpacing: Theme.type.micro.tracking
            font.capitalization: Font.AllUppercase
        }
    }
}
