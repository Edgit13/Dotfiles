import "root:/theme"
import QtQuick
import QtQuick.Layouts

// BarGroup — група модулів бару.
// Material/Nothing: тональна капсула. Linear: прозора смуга з 1px розділювачем.
Rectangle {
    id: root

    property bool vertical: false
    property real pad: Theme.linear ? 0 : BarTheme.space.xxs
    default property alias content: grid.data

    readonly property bool hasContent: grid.visibleChildren.length > 0

    color: Theme.linear ? "transparent" : Theme.color.surfaceContainerHigh
    border.width: Theme.settings.nothing ? ThemeNothing.hairline : 0
    border.color: Theme.color.outlineVariant
    radius: Theme.linear ? 0 : BarTheme.shape.radius("full", Math.min(width, height))
    // тримаємо групу «живою», поки її opacity доанімовується до нуля
    visible: hasContent || opacity > 0.01
    clip: true

    implicitWidth: hasContent ? grid.implicitWidth + pad * 2 + (Theme.linear ? 1 : 0) : 0
    implicitHeight: hasContent ? grid.implicitHeight + pad * 2 : 0
    opacity: hasContent ? 1 : 0

    // Linear: вертикальний розділювач між групами
    Rectangle {
        visible: Theme.linear && !root.vertical
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: BarTheme.space.xs
        anchors.bottomMargin: BarTheme.space.xs
        width: ThemeLinear.hairline
        color: ThemeLinear.rule
    }
    Rectangle {
        visible: Theme.linear && root.vertical
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: BarTheme.space.xs
        anchors.rightMargin: BarTheme.space.xs
        height: ThemeLinear.hairline
        color: ThemeLinear.rule
    }

    // Розмір групи навмисно НЕ анімується окремо: діти (BarModule) вже плавно
    // змінюють власну ширину, а GridLayout веде за ними.
    Behavior on opacity { MotionAnimation { role: "fade" } }

    GridLayout {
        id: grid
        x: root.pad
        y: root.pad
        flow: root.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
        columns: root.vertical ? 1 : 999
        rows: root.vertical ? 999 : 1
        rowSpacing: BarTheme.space.xxs
        columnSpacing: BarTheme.space.xxs
    }
}
