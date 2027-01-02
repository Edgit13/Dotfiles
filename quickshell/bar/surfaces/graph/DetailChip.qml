import "root:/theme"
import "root:/settings"
import QtQuick

// DetailChip — компактна плашка з іконкою, підписом і значенням
// для кутів фокусного екрана (Wi-Fi / Bluetooth).
Item {
    id: root

    property string icon: ""
    property string label: ""
    property string value: "—"
    property color accent: Theme.color.primary
    property bool wide: false
    property bool dimmed: false
    property bool mono: false

    readonly property bool nothingDesign: Theme.settings.nothing
    readonly property bool linearDesign: Theme.linear

    function dp(v) { return Theme.components.dp(v) }

    implicitWidth: wide ? dp(184) : dp(118)
    implicitHeight: dp(36)
    opacity: dimmed ? 0.55 : 1
    Behavior on opacity { MotionAnimation { role: "fade" } }

    Rectangle {
        anchors.fill: parent
        radius: root.linearDesign || root.nothingDesign ? root.dp(3) : root.dp(10)
        color: Theme.alpha(Theme.color.surfaceContainerHighest,
            root.linearDesign ? 0.42 : root.nothingDesign ? 0.72 : 0.88)
        border.width: 1
        border.color: root.linearDesign
            ? Theme.alpha(root.accent, 0.34)
            : root.nothingDesign
                ? Theme.alpha(Theme.color.fgSurface, 0.20)
                : Theme.alpha(Theme.color.fgSurface, 0.09)
    }

    Text {
        id: iconText
        anchors.left: parent.left
        anchors.leftMargin: root.dp(9)
        anchors.verticalCenter: parent.verticalCenter
        width: root.dp(16)
        horizontalAlignment: Text.AlignHCenter
        text: root.icon
        font {
            family: Theme.type.icons
            pixelSize: root.dp(16)
        }
        color: root.accent
        opacity: root.dimmed ? 0.6 : 1
    }

    Column {
        anchors.left: iconText.right
        anchors.leftMargin: root.dp(6)
        anchors.right: parent.right
        anchors.rightMargin: root.dp(8)
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0

        ThemedText {
            width: parent.width
            text: root.label.toUpperCase()
            style: Theme.type.labelSmall
            color: Theme.color.fgSurfaceVariant
            elide: Text.ElideRight
            maximumLineCount: 1
        }
        ThemedText {
            width: parent.width
            text: root.value
            style: Theme.type.bodySmall
            emphasized: true
            color: root.dimmed ? Theme.color.fgSurfaceVariant : Theme.color.fgSurface
            font.family: (root.mono || root.linearDesign) ? Theme.type.mono : Theme.type.bodySmall.family
            elide: Text.ElideRight
            maximumLineCount: 1
        }
    }
}
