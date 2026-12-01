pragma ComponentBehavior: Bound
import "root:/theme"
import ".."
import "../material"
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: r
    required property string label
    required property string value

    Layout.fillWidth: true
    spacing: Theme.space.md
    visible: SettingsSearch.matches(label)

    ThemedText {
        Layout.fillWidth: true
        text: Theme.linear ? ThemeLinear.code(r.label) : r.label
        style: Theme.linear ? Theme.type.data : Theme.type.bodyLarge
        color: Theme.linear ? ThemeLinear.ink : Theme.color.fgSurface
    }
    ThemedText {
        text: r.value
        style: Theme.linear ? Theme.type.data : Theme.type.monoMedium
        color: Theme.linear ? ThemeLinear.accent : Theme.color.fgSurfaceVariant
        elide: Text.ElideMiddle
    }
}
