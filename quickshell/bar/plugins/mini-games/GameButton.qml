import qs.theme
import QtQuick
import QtQuick.Layouts

// Compact theme-aware button used inside the mini-games plugin. It follows the
// shared Theme tokens automatically in Material, Nothing and Linear.
Item {
    id: root

    property string text: ""
    property string icon: ""
    property bool primary: false
    property bool enabled_: true
    signal clicked()

    readonly property bool hovered: ma.containsMouse
    readonly property bool pressed: ma.pressed
    readonly property color fg: primary ? Theme.color.fgPrimary
        : Theme.linear ? Theme.color.primary
        : Theme.color.fgSurface
    readonly property color bg: primary ? Theme.color.primary
        : hovered ? (Theme.settings.nothing
                    ? Qt.rgba(Theme.color.fgSurface.r, Theme.color.fgSurface.g, Theme.color.fgSurface.b, 0.10)
                    : Theme.color.surfaceContainerHighest)
        : (Theme.settings.nothing ? "transparent" : Theme.color.surfaceContainerHigh)

    implicitWidth: Math.max(Theme.components.dp(icon.length > 0 && text.length === 0 ? 34 : 92),
                            content.implicitWidth + Theme.space.lg * 2)
    implicitHeight: Theme.components.buttonS
    opacity: enabled_ ? 1 : Theme.components.disabledContent

    Rectangle {
        anchors.fill: parent
        radius: Theme.linear ? Theme.shape.xs : Theme.shape.radius("full", height)
        color: root.bg
        border.width: root.primary ? 0 : ((Theme.settings.nothing || Theme.linear || root.hovered) ? 1 : 0)
        border.color: Theme.linear ? ThemeLinear.accentLine : Theme.color.outlineVariant
        Behavior on color { MotionColorAnimation { role: "hover" } }
    }

    RowLayout {
        id: content
        anchors.centerIn: parent
        spacing: Theme.space.xs

        Text {
            visible: root.icon.length > 0
            text: root.icon
            color: root.fg
            font { family: Theme.type.icons; pixelSize: Theme.type.iconXS }
        }
        ThemedText {
            visible: root.text.length > 0
            text: root.text
            style: Theme.type.labelLarge
            color: root.fg
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        enabled: root.enabled_
        hoverEnabled: true
        cursorShape: root.enabled_ ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
