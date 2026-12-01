pragma ComponentBehavior: Bound
import "root:/theme"
import "root:/linear"
import QtQuick
import QtQuick.Layouts

// M3 Outlined TextField: label над полем, у фокусі — 2dp primary.
// Linear: квадратне поле з 1px контуром, `>`-курсор, моно-значення.
ColumnLayout {
    id: tf

    property string label: ""
    property string placeholder: ""
    property string text: input.text
    property bool enabled_: true
    signal accepted()

    function clear() { input.text = "" }
    function focusInput() { input.forceActiveFocus() }

    spacing: Theme.space.xs
    Layout.fillWidth: true

    Text {
        visible: tf.label.length > 0
        text: Theme.linear ? ThemeLinear.code(tf.label) : tf.label
        color: Theme.linear
            ? (input.activeFocus ? ThemeLinear.accent : ThemeLinear.muted)
            : (input.activeFocus && !Theme.settings.nothing ? Theme.color.primary : Theme.color.fgSurfaceVariant)
        font.family: Theme.linear ? Theme.type.micro.family : Theme.type.labelMedium.family
        font.pixelSize: Theme.linear ? Theme.type.micro.size : Theme.type.labelMedium.size
        font.weight: Theme.linear ? 600 : Theme.type.labelMedium.weight
        font.letterSpacing: Theme.linear ? Theme.type.micro.tracking : Theme.type.labelMedium.tracking
        font.capitalization: Theme.settings.nothing ? Font.AllUppercase : Font.MixedCase
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Theme.components.fieldHeight
        radius: Theme.shape.field
        color: "transparent"
        border.width: Theme.settings.nothing ? 1 : (input.activeFocus ? Theme.components.dp(2) : 1)
        border.color: Theme.linear
            ? (input.activeFocus ? ThemeLinear.accent : ThemeLinear.line)
            : Theme.settings.nothing
                ? Qt.rgba(Theme.color.fgSurface.r, Theme.color.fgSurface.g, Theme.color.fgSurface.b, input.activeFocus ? 0.75 : 0.25)
                : (input.activeFocus ? Theme.color.primary : Theme.color.outline)
        opacity: tf.enabled_ ? 1 : Theme.components.disabledContent
        Behavior on border.color { MotionColorAnimation { role: "hover" } }

        Text {
            visible: Theme.linear
            anchors.left: parent.left
            anchors.leftMargin: Theme.space.md
            anchors.verticalCenter: parent.verticalCenter
            text: ">"
            color: input.activeFocus ? ThemeLinear.accent : ThemeLinear.muted
            font.family: Theme.type.data.family
            font.pixelSize: Theme.type.data.size
            font.weight: 700
        }

        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: Theme.linear ? Theme.space.lg + Theme.space.sm : Theme.space.lg
            anchors.rightMargin: Theme.space.lg
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.linear ? ThemeLinear.ink : Theme.color.fgSurface
            font.family: Theme.linear ? Theme.type.data.family : Theme.type.bodyLarge.family
            font.pixelSize: Theme.linear ? Math.round(Theme.type.bodyLarge.size * 0.92) : Theme.type.bodyLarge.size
            font.letterSpacing: Theme.linear ? 0.2 : 0
            selectByMouse: true
            clip: true
            selectionColor: Theme.linear ? ThemeLinear.accent : Theme.settings.nothing ? ThemeNothing.red : Theme.color.primary
            selectedTextColor: Theme.linear ? ThemeLinear.accentInk : Theme.settings.nothing ? "#FFFFFF" : Theme.color.fgPrimary
            cursorDelegate: Theme.settings.nothing ? nothingCaret : (Theme.linear ? linearCaret : null)
            Component { id: nothingCaret; Rectangle { width: 2; color: ThemeNothing.red } }
            Component { id: linearCaret; Rectangle { width: 1; color: ThemeLinear.accent } }

            ThemedText {
                anchors.fill: parent
                visible: input.text.length === 0
                text: tf.placeholder
                style: Theme.linear ? Theme.type.data : Theme.type.bodyLarge
                color: ThemeLinear.muted
            }
            onAccepted: tf.accepted()
        }

        // Linear: акцентна лінія під полем у фокусі
        Rectangle {
            visible: Theme.linear
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 2
            color: ThemeLinear.accent
            opacity: input.activeFocus ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: ThemeLinear.ms("state") } }
        }
    }
}
