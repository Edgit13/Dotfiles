import "root:/theme"
import QtQuick

// LinearIconButton — квадратна іконка-кнопка. Без кіл і пігулок:
// hover/selected додають 1px рамку та акцентну засічку знизу.
Item {
    id: root

    property string icon: ""
    property bool selected: false
    property bool enabled_: true
    property string tooltip: ""
    // Optional icon color override (transparent = use theme default)
    property color color: "transparent"
    signal clicked()

    implicitWidth: Theme.components.buttonS
    implicitHeight: Theme.components.buttonS
    opacity: enabled_ ? 1 : Theme.components.disabledContent

    readonly property bool hot: ma.containsMouse || ma.pressed || selected

    Rectangle {
        anchors.fill: parent
        radius: Theme.shape.iconButton
        color: root.selected ? ThemeLinear.accentWash
             : ma.pressed ? ThemeLinear.accentWash
             : ma.containsMouse ? ThemeLinear.ghost
             : "transparent"
        border.width: ThemeLinear.hairline
        border.color: root.selected ? ThemeLinear.accentLine : "transparent"
        Behavior on color { ColorAnimation { duration: ThemeLinear.ms("hover") } }
        Behavior on border.color { ColorAnimation { duration: ThemeLinear.ms("hover") } }
    }

    Text {
        anchors.centerIn: parent
        text: root.icon
        color: root.color.a > 0 ? root.color
             : root.selected ? ThemeLinear.accent
             : ma.pressed ? ThemeLinear.accent
             : ma.containsMouse ? ThemeLinear.ink
             : ThemeLinear.muted
        font.family: Theme.type.icons
        font.pixelSize: Theme.type.iconS
        Behavior on color { ColorAnimation { duration: ThemeLinear.ms("hover") } }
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
