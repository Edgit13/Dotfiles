import "root:/theme"
import QtQuick

// DashButton — M3 Expressive кнопка: коло/пігулка, при натисканні радіус стискається.
// Linear: квадратна кнопка з 1px контуром, акцентною лінією знизу у стані toggled.
// variant: filled | tonal | subtle.  toggled → заливка primary.
Rectangle {
    id: root

    property string icon: ""
    property string label: ""
    property string variant: "tonal"
    property bool toggled: false
    property real size: Theme.components.dp(40)
    signal clicked()

    readonly property bool nothing: Theme.settings.nothing
    readonly property bool linear: Theme.linear
    readonly property bool _filled: variant === "filled" || toggled
    readonly property color base: _filled ? Theme.color.primary
                                : variant === "tonal" ? Theme.color.secondaryContainer
                                : Theme.color.surfaceContainerHighest
    readonly property color fg: _filled ? Theme.color.fgPrimary
                              : variant === "tonal" ? Theme.color.fgSecondaryContainer
                              : Theme.color.fgSurfaceVariant

    implicitHeight: size
    implicitWidth: label.length > 0 ? content.implicitWidth + (linear ? Theme.space.lg * 2 : Theme.space.xl) : size
    radius: linear ? Theme.shape.iconButton
          : ma.pressed ? Theme.shape.radius("md", height) : height / 2
    opacity: enabled ? 1 : 0.38
    color: linear
        ? (toggled ? ThemeLinear.accentWash : (ma.containsMouse ? ThemeLinear.ghost : "transparent"))
        : Theme.stateLayer(base, fg, ma.pressed ? Theme.components.statePressed
                                       : ma.containsMouse ? Theme.components.stateHover : 0)
    border.width: linear ? 1 : nothing ? 1 : 0
    border.color: linear
        ? (toggled ? ThemeLinear.accentLine : ma.containsMouse ? ThemeLinear.line : ThemeLinear.rule)
        : Qt.rgba(fg.r, fg.g, fg.b, 0.28)

    Behavior on radius { MotionAnimation { role: "morph" } }
    Behavior on color  { MotionColorAnimation { role: "hover" } }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: Theme.space.xs
        Text {
            visible: root.icon.length > 0
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon
            font { family: Theme.type.icons; pixelSize: Theme.type.iconS }
            color: root.linear
                ? (root.toggled ? ThemeLinear.accent : ma.containsMouse ? ThemeLinear.ink : ThemeLinear.muted)
                : root.fg
        }
        Text {
            visible: root.label.length > 0
            anchors.verticalCenter: parent.verticalCenter
            text: root.linear ? ThemeLinear.code(root.label) : root.label
            font.family: root.linear ? Theme.type.micro.family : Theme.type.labelLarge.family
            font.pixelSize: root.linear ? Theme.type.micro.size : Theme.type.labelLarge.size
            font.weight: root.linear ? 600 : Theme.type.labelLarge.weight
            font.letterSpacing: root.linear ? Theme.type.micro.tracking : Theme.type.labelLarge.tracking
            font.capitalization: root.linear ? Font.AllUppercase : Font.MixedCase
            color: root.linear
                ? (root.toggled ? ThemeLinear.accent : ma.containsMouse ? ThemeLinear.ink : ThemeLinear.muted)
                : root.fg
        }
    }

    // Linear: акцентна лінія знизу
    Rectangle {
        visible: root.linear && root.toggled
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        width: Math.round(parent.width * 0.42)
        height: 1
        color: ThemeLinear.accent
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
