pragma ComponentBehavior: Bound
import "root:/theme"
import "root:/linear"
import ".."
import "../material"
import QtQuick
import QtQuick.Layouts

// Секція-картка (рідко використовується напряму: SettingsApp малює connected-list сам).
// Linear: плоский блок із 1px контуром і кутовими засічками.
Rectangle {
    id: c
    property string title: ""
    default property alias content: body.data

    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + Theme.space.lg * 2
    radius: Theme.linear ? Theme.shape.card : Theme.shape.cardLarge
    color: Theme.linear ? ThemeLinear.panel
         : Theme.settings.nothing ? "transparent" : Theme.color.surfaceContainer
    border.width: (Theme.linear || Theme.settings.nothing) ? 1 : 0
    border.color: Theme.linear ? ThemeLinear.line
        : Qt.rgba(Theme.color.fgSurface.r, Theme.color.fgSurface.g, Theme.color.fgSurface.b, 0.16)

    LinearBrackets {
        visible: Theme.linear
        anchors.fill: parent
        color: ThemeLinear.accentLine
        inset: -1
    }

    ColumnLayout {
        id: col
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: Theme.space.lg
        }
        spacing: Theme.space.md

        ThemedText {
            visible: c.title.length > 0
            Layout.fillWidth: true
            text: Theme.linear ? ThemeLinear.code(c.title) : c.title
            style: Theme.linear ? Theme.type.microStrong : Theme.type.labelLarge
            color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
            font.capitalization: Theme.linear ? Font.AllUppercase : Font.MixedCase
        }
        ColumnLayout {
            id: body
            Layout.fillWidth: true
            spacing: Theme.space.sm
        }
    }
}
