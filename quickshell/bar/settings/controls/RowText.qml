pragma ComponentBehavior: Bound
import "root:/theme"
import ".."
import "../material"
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: r
    required property string cat
    required property string key
    required property var field

    Layout.fillWidth: true
    spacing: Theme.space.sm
    visible: SettingsSearch.matches(Lang.searchText(r.cat, r.key, r.field))

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.space.sm
        ThemedText {
            Layout.fillWidth: true
            text: Theme.linear ? ThemeLinear.code(Lang.label(r.cat, r.key, r.field)) : Lang.label(r.cat, r.key, r.field)
            style: Theme.linear ? Theme.type.data : Theme.type.bodyLarge
            color: Theme.linear ? ThemeLinear.ink : Theme.color.fgSurface
        }
        ResetDot { cat: r.cat; key: r.key }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Theme.components.dp(Theme.linear ? 42 : 48)
        radius: Theme.linear ? Theme.shape.field : Theme.shape.field
        color: Theme.linear ? "transparent"
             : Theme.settings.nothing ? "transparent" : Theme.color.surfaceContainerHighest
        border.width: Theme.linear ? ThemeLinear.hairline
                    : Theme.settings.nothing ? 1 : (input.activeFocus ? Theme.components.dp(2) : 0)
        border.color: Theme.linear
            ? (input.activeFocus ? ThemeLinear.accent : ThemeLinear.line)
            : Theme.settings.nothing ? Qt.rgba(Theme.color.fgSurface.r, Theme.color.fgSurface.g, Theme.color.fgSurface.b, input.activeFocus ? 0.75 : 0.25) : Theme.color.primary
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
            font.pixelSize: Theme.linear ? Theme.type.data.size : Theme.type.bodyLarge.size
            selectByMouse: true
            clip: true
            selectionColor: Theme.linear ? ThemeLinear.accent : Theme.settings.nothing ? ThemeNothing.red : Theme.color.primary
            selectedTextColor: Theme.linear ? ThemeLinear.accentInk : Theme.settings.nothing ? "#FFFFFF" : Theme.color.fgPrimary
            cursorDelegate: Theme.linear ? linearCaret : null
            Component { id: linearCaret; Rectangle { width: 1; color: ThemeLinear.accent } }
            text: String(Settings.get(r.cat, r.key) ?? "")
            onEditingFinished: Settings.set(r.cat, r.key, text)
            Keys.onReturnPressed: { Settings.set(r.cat, r.key, text); focus = false }
        }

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

    ThemedText {
        visible: Lang.desc(r.cat, r.key, r.field).length > 0
        Layout.fillWidth: true
        text: Lang.desc(r.cat, r.key, r.field)
        style: Theme.type.bodySmall
        color: Theme.color.fgSurfaceVariant
        wrapMode: Text.Wrap
    }
}
