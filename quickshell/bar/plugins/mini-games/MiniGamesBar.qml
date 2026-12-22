import qs.theme
import qs.shell
import qs.modules.common
import QtQuick

// Mini Games bar entry. The host injects `vertical` and `cross`; BarModule
// supplies defaults so the file also works when previewed alone.
BarModule {
    id: root

    readonly property bool active: ShellState.activeSurface === "plugin:mini-games"
    readonly property color fg: button.hovered || active ? Theme.color.primary : Theme.color.fgSurface

    animate: true
    contentW: row.implicitWidth + BarTheme.space.md * 2
    contentH: Math.max(BarTheme.components.dp(28), cross)

    BarButton {
        id: button
        anchors.fill: parent
        onClicked: ShellState.toggleSurface("plugin:mini-games")

        Row {
            id: row
            anchors.centerIn: parent
            spacing: BarTheme.space.xs

            BarIcon {
                anchors.verticalCenter: parent.verticalCenter
                text: "sports_esports"
                color: root.fg
            }
            ThemedText {
                visible: !root.vertical
                anchors.verticalCenter: parent.verticalCenter
                text: "Play"
                style: BarTheme.type.labelLarge
                emphasized: true
                color: root.fg
            }
        }
    }
}
