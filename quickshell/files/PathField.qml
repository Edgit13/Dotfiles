import "root:/theme"
import "root:/linear"
import QtQuick
import "FileUtil.js" as FU

// PathField — the editable location bar.  It is deliberately a plain
// TextInput instead of a form field: the file manager needs one line, a
// visible caret and Ctrl+L focus, not a label and a floating hint.
Rectangle {
    id: root

    property string value: ""
    property string placeholder: "Path"
    signal accepted(string value)

    implicitHeight: Theme.linear ? 34 : 42
    radius: Theme.shape.field
    color: Theme.linear ? "transparent" : Theme.color.surfaceContainerHighest
    border.width: 1
    border.color: input.activeFocus
        ? (Theme.linear ? ThemeLinear.accent : Theme.color.primary)
        : (Theme.linear ? ThemeLinear.line : Theme.color.outlineVariant)

    function focusPath() {
        input.forceActiveFocus()
        input.selectAll()
    }
    function blur() { input.focus = false }

    // Navigation from a place, a parent folder or IPC must update the field
    // even when it currently has focus; typing never changes `value`.
    onValueChanged: {
        if (input.text !== value) input.text = value
    }

    Text {
        id: prefix
        anchors.left: parent.left
        anchors.leftMargin: Theme.space.md
        anchors.verticalCenter: parent.verticalCenter
        text: Theme.linear ? ">" : FU.ICON.folderOpen
        color: input.activeFocus
            ? (Theme.linear ? ThemeLinear.accent : Theme.color.primary)
            : (Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant)
        font.family: Theme.linear ? Theme.type.data.family : Theme.type.icons
        font.pixelSize: Theme.linear ? Theme.type.data.size : Theme.type.iconXS
        font.weight: Theme.linear ? 700 : 400
    }

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: prefix.width + Theme.space.md * 2
        anchors.rightMargin: Theme.space.xl
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.linear ? ThemeLinear.ink : Theme.color.fgSurface
        font.family: Theme.linear ? Theme.type.data.family : Theme.type.bodyLarge.family
        font.pixelSize: Theme.linear ? Theme.type.data.size : Theme.type.bodyLarge.size
        selectByMouse: true
        clip: true
        selectionColor: Theme.linear ? ThemeLinear.accent : Theme.color.primary
        selectedTextColor: Theme.linear ? ThemeLinear.accentInk : Theme.color.fgPrimary
        onAccepted: {
            input.focus = false
            root.accepted(input.text)
        }
        Keys.onEscapePressed: {
            input.text = root.value
            input.focus = false
        }

        Text {
            anchors.fill: parent
            visible: input.text.length === 0
            text: root.placeholder
            color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
            font: input.font
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.IBeamCursor
        onClicked: root.focusPath()
    }

    Rectangle {
        visible: input.activeFocus && input.text.length > 0
        anchors.right: parent.right
        anchors.rightMargin: Theme.space.xs
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.components.dp(24)
        height: width
        radius: Theme.shape.iconButton
        color: clearArea.containsMouse
            ? (Theme.linear ? ThemeLinear.ghost : Theme.color.surfaceContainerHigh)
            : "transparent"
        Text {
            anchors.centerIn: parent
            text: FU.ICON.close
            color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
            font.family: Theme.type.icons
            font.pixelSize: Theme.type.iconXS
        }
        MouseArea {
            id: clearArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                input.text = ""
                root.focusPath()
            }
        }
    }
}
