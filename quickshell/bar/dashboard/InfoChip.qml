import "root:/theme"
import "root:/linear"
import QtQuick

Rectangle {
    id: chip
    property string icon: ""
    property string label: ""
    property string text: ""          // псевдонім label (використовується як InfoChip { text: ... })
    property bool accent: false
    implicitHeight: Theme.linear ? Theme.components.dp(24) : Theme.components.dp(28)
    implicitWidth: chipRow.implicitWidth + (Theme.linear ? Theme.space.sm : Theme.space.md) * 2
    radius: Theme.linear ? 0 : height / 2
    color: Theme.linear ? (chip.accent ? ThemeLinear.accentWash : "transparent")
         : Theme.settings.nothing ? "transparent"
         : chip.accent ? Theme.color.primaryContainer
         : Theme.color.surfaceContainerHighest
    border.width: (Theme.linear || Theme.settings.nothing) ? 1 : 0
    border.color: Theme.linear ? (chip.accent ? ThemeLinear.accentLine : ThemeLinear.rule)
                : Qt.rgba(Theme.color.fgSurface.r, Theme.color.fgSurface.g, Theme.color.fgSurface.b, 0.28)
    Row {
        id: chipRow
        anchors.centerIn: parent
        spacing: Theme.space.xs
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: chip.icon
            font { family: Theme.type.icons; pixelSize: Theme.linear ? Theme.components.dp(12) : Theme.type.iconXS }
            color: Theme.linear ? (chip.accent ? ThemeLinear.accent : ThemeLinear.muted)
                 : Theme.settings.nothing ? ThemeNothing.red : Theme.color.primary
        }
        ThemedText {
            anchors.verticalCenter: parent.verticalCenter
            text: chip.text.length > 0 ? chip.text : chip.label
            style: Theme.linear ? Theme.type.micro : Theme.type.labelMedium
            color: Theme.linear ? (chip.accent ? ThemeLinear.accent : ThemeLinear.muted)
                 : chip.accent ? Theme.color.fgPrimaryContainer : Theme.color.fgSurfaceVariant
            font.capitalization: Theme.linear ? Font.AllUppercase : Font.MixedCase
        }
    }
}
