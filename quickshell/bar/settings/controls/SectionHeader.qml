pragma ComponentBehavior: Bound
import "root:/theme"
import ".."
import "../material"
import QtQuick
import QtQuick.Layouts

ThemedText {
    required property string label
    Layout.fillWidth: true
    Layout.topMargin: Theme.space.lg
    text: Theme.linear ? ThemeLinear.code(label) : label.toUpperCase()
    style: Theme.linear ? Theme.type.microStrong : Theme.type.labelMedium
    emphasized: true
    color: Theme.linear ? ThemeLinear.muted : Theme.settings.nothing ? Theme.color.fgSurfaceVariant : Theme.color.primary
    font.letterSpacing: Theme.linear ? Theme.type.microStrong.tracking : (Theme.settings.nothing ? 2.5 : 1.2) * Theme.space.k
    font.capitalization: Font.AllUppercase
}
