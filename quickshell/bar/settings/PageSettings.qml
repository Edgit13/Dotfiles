pragma ComponentBehavior: Bound
import "root:/theme"
import "root:/linear"
import "."
import "material"
import QtQuick
import QtQuick.Layouts

// Settings → Settings → Pages. Visibility and order come from SettingsPages,
// which also drives navigation and search in SettingsApp.
Item {
    id: root

    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + Theme.space.xl

    ColumnLayout {
        id: col
        width: parent.width
        spacing: Theme.space.sm

        // section heading, same rhythm as schema sections in SettingsApp
        RowLayout {
            visible: Theme.linear
            Layout.fillWidth: true
            Layout.topMargin: Theme.space.md
            Layout.leftMargin: Theme.space.md
            spacing: Theme.space.sm

            Text {
                text: ">"
                color: ThemeLinear.faint
                font.family: Theme.type.data.family
                font.pixelSize: Theme.type.data.size
            }
            Text {
                text: ThemeLinear.code(Lang.t("settings.custom.pages"))
                color: ThemeLinear.muted
                font.family: Theme.type.micro.family
                font.pixelSize: Theme.type.micro.size
                font.weight: 600
                font.letterSpacing: Theme.type.micro.tracking
                font.capitalization: Font.AllUppercase
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                height: ThemeLinear.hairline
                color: ThemeLinear.rule
            }
        }
        ThemedText {
            visible: !Theme.linear
            Layout.fillWidth: true
            Layout.topMargin: Theme.space.md
            Layout.leftMargin: Theme.space.md
            text: Lang.t("settings.custom.pages").toUpperCase()
            style: Theme.type.labelMedium
            emphasized: true
            color: Theme.color.primary
            font.letterSpacing: 1.2 * Theme.space.k
        }
        ThemedText {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.space.md
            Layout.rightMargin: Theme.space.md
            Layout.bottomMargin: Theme.space.xs
            text: Lang.t("settings.custom.pagesHint")
            style: Theme.type.bodySmall
            color: Theme.color.fgSurfaceVariant
            wrapMode: Text.Wrap
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.space.listGap

            Repeater {
                model: SettingsPages.editable

                Rectangle {
                    id: pageRow
                    required property var modelData
                    required property int index

                    readonly property string pageName: modelData.name
                    readonly property bool visiblePage: SettingsPages.isVisible(pageName)
                    readonly property bool locked: pageName === "page.settings"

                    Layout.fillWidth: true
                    implicitHeight: rowBox.implicitHeight + Theme.space.md * 2
                    radius: Theme.linear ? 0 : Theme.shape.field
                    color: Theme.linear
                        ? (rowHover.hovered ? ThemeLinear.ghost : "transparent")
                        : rowHover.hovered
                            ? Theme.stateLayer(Theme.color.surfaceContainer, Theme.color.fgSurface, Theme.components.stateHover)
                            : Theme.color.surfaceContainer
                    border.width: (!Theme.linear && Theme.settings.nothing) ? 1 : 0
                    border.color: Qt.rgba(Theme.color.fgSurface.r, Theme.color.fgSurface.g, Theme.color.fgSurface.b, 0.16)
                    Behavior on color { MotionColorAnimation { role: "hover" } }
                    HoverHandler { id: rowHover }

                    Rectangle {
                        visible: Theme.linear && rowHover.hovered
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 2
                        color: ThemeLinear.accent
                    }
                    Rectangle {
                        visible: Theme.linear
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: ThemeLinear.hairline
                        color: ThemeLinear.rule
                    }

                    RowLayout {
                        id: rowBox
                        anchors {
                            left: parent.left
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                            leftMargin: Theme.space.lg
                            rightMargin: Theme.space.lg
                        }
                        spacing: Theme.space.md

                        Rectangle {
                            visible: !Theme.linear
                            Layout.preferredWidth: Theme.components.dp(32)
                            Layout.preferredHeight: Theme.components.dp(32)
                            radius: height / 2
                            color: Theme.settings.nothing ? "transparent" : Theme.color.primaryContainer
                            border.width: Theme.settings.nothing ? 1 : 0
                            border.color: Qt.rgba(Theme.color.fgSurface.r, Theme.color.fgSurface.g, Theme.color.fgSurface.b, 0.28)
                            Text {
                                anchors.centerIn: parent
                                text: pageRow.modelData.icon
                                color: Theme.settings.nothing ? Theme.color.fgSurface : Theme.color.fgPrimaryContainer
                                font { family: Theme.type.icons; pixelSize: Theme.type.iconS }
                            }
                        }
                        Text {
                            visible: Theme.linear
                            text: pageRow.modelData.icon
                            color: ThemeLinear.muted
                            font { family: Theme.type.icons; pixelSize: Theme.type.iconXS }
                        }
                        ThemedText {
                            Layout.fillWidth: true
                            text: Lang.t(pageRow.pageName)
                            style: Theme.linear ? Theme.type.data : Theme.type.bodyLarge
                            color: Theme.linear ? ThemeLinear.ink : Theme.color.fgSurface
                            opacity: pageRow.visiblePage ? 1 : 0.55
                            elide: Text.ElideRight
                        }
                        MaterialIconButton {
                            icon: "arrow_upward"
                            enabled_: pageRow.index > 0
                            tooltip: Lang.t("settings.custom.moveUp")
                            onClicked: SettingsPages.move(pageRow.pageName, -1)
                        }
                        MaterialIconButton {
                            icon: "arrow_downward"
                            enabled_: pageRow.index < SettingsPages.editable.length - 1
                            tooltip: Lang.t("settings.custom.moveDown")
                            onClicked: SettingsPages.move(pageRow.pageName, 1)
                        }
                        ThemedText {
                            visible: pageRow.locked
                            text: Lang.t("settings.custom.locked")
                            style: Theme.linear ? Theme.type.micro : Theme.type.labelSmall
                            color: Theme.linear ? ThemeLinear.faint : Theme.color.fgSurfaceVariant
                        }
                        MaterialSwitch {
                            visible: !pageRow.locked
                            checked: pageRow.visiblePage
                            onToggled: SettingsPages.setVisible(pageRow.pageName, !pageRow.visiblePage)
                        }
                    }
                }
            }
        }

        MaterialButton {
            Layout.leftMargin: Theme.space.md
            Layout.topMargin: Theme.space.sm
            text: Lang.t("settings.custom.resetPages")
            icon: "restart_alt"
            style: "outlined"
            onClicked: SettingsPages.reset()
        }
    }
}
