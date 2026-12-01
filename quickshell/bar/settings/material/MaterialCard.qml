pragma ComponentBehavior: Bound
import "root:/theme"
import "root:/linear"
import QtQuick
import QtQuick.Layouts

// M3 Card: filled (surfaceContainerLow) або outlined.
// Linear: плоска панель, 1px контур, кутові засічки, моно-заголовок з індексом.
Rectangle {
    id: card

    property string title: ""
    property bool outlined: false
    property int index: 0
    default property alias content: body.children

    Layout.fillWidth: true
    radius: Theme.linear ? Theme.shape.card : Theme.shape.cardLarge
    color: Theme.linear ? ThemeLinear.panel
         : (card.outlined || Theme.settings.nothing) ? "transparent" : Theme.color.surfaceContainerLow
    border.width: (Theme.linear || card.outlined || Theme.settings.nothing) ? 1 : 0
    border.color: Theme.linear ? ThemeLinear.line
        : Theme.settings.nothing
            ? Qt.rgba(Theme.color.fgSurface.r, Theme.color.fgSurface.g, Theme.color.fgSurface.b, 0.16)
            : Theme.color.outlineVariant
    implicitHeight: body.implicitHeight + Theme.space.lg * 2 + (Theme.linear ? Theme.space.xs : 0)

    LinearBrackets {
        anchors.fill: parent
        visible: Theme.linear
        color: ThemeLinear.accentLine
        inset: -1
    }

    ColumnLayout {
        id: body
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: Theme.space.lg
        }
        spacing: Theme.space.sm

        RowLayout {
            visible: card.title.length > 0
            Layout.fillWidth: true
            spacing: Theme.space.sm

            LinearLabel {
                visible: Theme.linear
                index: card.index > 0 ? card.index : ""
                value: card.title
                accent: true
                strong: true
            }
            ThemedText {
                visible: !Theme.linear
                text: card.title
                style: Theme.type.titleSmall
                emphasized: true
            }
            Rectangle {
                visible: Theme.linear
                Layout.fillWidth: true
                height: ThemeLinear.hairline
                color: ThemeLinear.rule
            }
        }
    }
}
