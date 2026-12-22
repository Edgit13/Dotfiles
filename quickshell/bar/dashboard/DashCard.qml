import "root:/theme"
import "root:/linear"
import "root:/punktum"
import QtQuick
import QtQuick.Layouts

// DashCard — плоска тональна M3 Expressive картка (без тіні, як у dux-shell).
// Linear: нейтральна панель, 1px контур, кутові засічки, моно-заголовок з індексом,
// а колір картки лишається лише сигнальною смугою зверху (fill).
// DashCard { title: "Погода"; fill: Theme.color.tertiaryContainer; content: [ ... ] }
Item {
    id: root
    default property alias content: body.data
    property string title: ""
    property string meta: ""
    property int order: 0
    property bool grid: false
    property color fill: Theme.color.surfaceContainerHigh
    property real cornerRadius: Theme.shape.cardLarge
    property real pad: Theme.space.lg
    property int level: 0                       // лишено для сумісності зі старим API

    implicitHeight: Math.max(72, col.implicitHeight + pad * 2)

    Rectangle {
        id: panel
        anchors.fill: parent
        radius: Theme.linear ? Theme.shape.card : root.cornerRadius
        color: Theme.linear ? ThemeLinear.panel
             : Theme.settings.nothing ? Theme.color.surfaceContainerLow : root.fill
        border.width: (Theme.linear || Theme.settings.nothing) ? 1 : 0
        border.color: Theme.linear ? ThemeLinear.line
            : Qt.rgba(Theme.color.fgSurface.r, Theme.color.fgSurface.g, Theme.color.fgSurface.b, 0.22)
        Behavior on color { MotionColorAnimation { role: "hover" } }
    }

    // Punktum: фактура з крапок усередині картки
    DotBackdrop {
        visible: Theme.punktum
        anchors.fill: parent
        anchors.margins: root.cornerRadius * 0.35
    }

    // Linear: колір картки — лише 2px сигнальна смуга зверху
    Rectangle {
        visible: Theme.linear
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 2
        color: root.fill
    }

    LinearGrid {
        visible: Theme.linear && root.grid
        anchors.fill: parent
        opacity: 0.55
    }

    LinearBrackets {
        anchors.fill: parent
        visible: Theme.linear
        color: ThemeLinear.accentLine
        inset: -1
    }

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: root.pad
        spacing: Theme.space.sm

        RowLayout {
            visible: root.title.length > 0
            Layout.fillWidth: true
            spacing: Theme.space.sm

            Rectangle {
                visible: Theme.linear
                width: 4
                height: 4
                color: ThemeLinear.accent
                Layout.alignment: Qt.AlignVCenter
            }
            Rectangle {
                visible: Theme.punktum
                width: 6
                height: 6
                radius: 3
                color: ThemePunktum.accent
                Layout.alignment: Qt.AlignVCenter
            }
            Rectangle {
                visible: Theme.settings.nothing && !Theme.linear
                width: 5
                height: 5
                radius: 2.5
                color: ThemeNothing.red
                Layout.alignment: Qt.AlignVCenter
            }
            LinearLabel {
                visible: Theme.linear
                index: root.order > 0 ? root.order : ""
                value: root.title
                tone: ThemeLinear.ink
                strong: true
            }
            ThemedText {
                visible: !Theme.linear
                Layout.alignment: Qt.AlignVCenter
                text: Theme.settings.nothing ? root.title.toUpperCase() : root.title
                style: Theme.settings.nothing ? Theme.type.labelMedium : Theme.type.titleSmall
                color: Theme.color.fgSurfaceVariant
                font.letterSpacing: Theme.settings.nothing ? 2 : style.tracking
            }
            Rectangle {
                visible: Theme.linear
                Layout.fillWidth: true
                height: ThemeLinear.hairline
                color: ThemeLinear.rule
            }
            LinearLabel {
                visible: Theme.linear && root.meta.length > 0
                value: root.meta
                tone: ThemeLinear.faint
            }
        }

        Item {
            id: body
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitWidth: childrenRect.width
            implicitHeight: childrenRect.height
        }
    }
}
