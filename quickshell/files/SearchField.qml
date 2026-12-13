import "root:/theme"
import "root:/linear"
import QtQuick
import "FileUtil.js" as FU

Rectangle {
    id: root

    property string value: ""
    property string placeholder: "Filter"
    signal edited(string value)

    implicitHeight: Theme.linear ? 34 : 42
    implicitWidth: Theme.components.dp(190)
    radius: Theme.shape.field
    color: Theme.linear ? "transparent" : Theme.color.surfaceContainerHighest
    border.width: 1
    border.color: input.activeFocus
        ? (Theme.linear ? ThemeLinear.accent : Theme.color.primary)
        : (Theme.linear ? ThemeLinear.line : Theme.color.outlineVariant)

    function focusInput() {
        input.forceActiveFocus()
        input.selectAll()
    }
    function clear() {
        input.text = ""
        root.edited("")
    }

    onValueChanged: {
        if (!input.activeFocus && input.text !== value) input.text = value
    }

    Text {
        id: icon
        anchors.left: parent.left
        anchors.leftMargin: Theme.space.md
        anchors.verticalCenter: parent.verticalCenter
        text: FU.ICON.search
        color: input.activeFocus
            ? (Theme.linear ? ThemeLinear.accent : Theme.color.primary)
            : (Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant)
        font.family: Theme.type.icons
        font.pixelSize: Theme.type.iconXS
    }

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: icon.width + Theme.space.md * 2
        anchors.rightMargin: Theme.space.xl
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.linear ? ThemeLinear.ink : Theme.color.fgSurface
        font.family: Theme.linear ? Theme.type.data.family : Theme.type.bodyMedium.family
        font.pixelSize: Theme.linear ? Theme.type.data.size : Theme.type.bodyMedium.size
        selectByMouse: true
        clip: true
        selectionColor: Theme.linear ? ThemeLinear.accent : Theme.color.primary
        selectedTextColor: Theme.linear ? ThemeLinear.accentInk : Theme.color.fgPrimary
        onTextChanged: root.edited(input.text)
        Keys.onEscapePressed: {
            input.text = ""
            input.focus = false
            root.edited("")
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
        onClicked: root.focusInput()
    }

    Rectangle {
        visible: input.text.length > 0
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
            onClicked: root.clear()
        }
    }
}
