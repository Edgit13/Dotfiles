import "root:/theme"
import "root:/linear"
import Quickshell
import QtQuick

// ClockTile — великий годинник. Material: primaryContainer. Nothing: dot-matrix + червоне блимаюче «:».
DashCard {
    id: root
    fill: Theme.color.primaryContainer
    cornerRadius: Theme.shape.radius("xl", height)
    readonly property bool nothing: Theme.settings.nothing
    readonly property bool linear: Theme.linear

    SystemClock { id: clk; precision: SystemClock.Seconds }

    // Material
    Text {
        visible: !root.nothing && !root.linear
        anchors.fill: parent
        anchors.bottomMargin: Theme.components.dp(20)
        text: Qt.formatDateTime(clk.date, "HH:mm")
        color: Theme.color.fgPrimaryContainer
        font.family: Theme.type.sans
        font.weight: Font.Bold
        font.pixelSize: height
        fontSizeMode: Text.Fit
        minimumPixelSize: 24
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    // Linear: моно-годинник із тонкою шкалою
    Text {
        visible: root.linear
        anchors.fill: parent
        anchors.bottomMargin: Theme.components.dp(30)
        text: Qt.formatDateTime(clk.date, "HH:mm")
        color: ThemeLinear.ink
        font.family: Theme.type.data.family
        font.weight: 200
        font.pixelSize: height
        font.letterSpacing: -Math.round(height * 0.02)
        fontSizeMode: Text.Fit
        minimumPixelSize: 24
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    // Nothing
    Row {
        id: dotClock
        visible: root.nothing
        readonly property real fs: Math.min(root.height * 0.62, root.width / 3.3)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -Theme.components.dp(10)
        spacing: 0
        Text { text: Qt.formatDateTime(clk.date, "HH"); font.family: Theme.type.dot; font.pixelSize: dotClock.fs; color: Theme.color.fgSurface }
        Text {
            text: ":"
            font.family: Theme.type.dot; font.pixelSize: dotClock.fs
            color: ThemeNothing.red
            opacity: clk.date.getSeconds() % 2 === 0 ? 1 : 0.15
            Behavior on opacity { NumberAnimation { duration: 180 } }
        }
        Text { text: Qt.formatDateTime(clk.date, "mm"); font.family: Theme.type.dot; font.pixelSize: dotClock.fs; color: Theme.color.fgSurface }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        spacing: Theme.space.xs
        Rectangle {
            visible: root.nothing
            width: 5; height: 5; radius: 2.5
            anchors.verticalCenter: parent.verticalCenter
            color: ThemeNothing.red
        }
        Rectangle {
            visible: root.linear
            width: 4; height: 4
            anchors.verticalCenter: parent.verticalCenter
            color: ThemeLinear.accent
        }
        ThemedText {
            text: Qt.formatDate(clk.date, "dddd, d MMMM")
            style: root.linear ? Theme.type.micro : Theme.type.labelMedium
            color: root.linear ? ThemeLinear.muted
                 : root.nothing ? Theme.color.fgSurfaceVariant : Theme.color.fgPrimaryContainer
            opacity: root.nothing ? 1 : 0.72
            font.letterSpacing: root.linear ? Theme.type.micro.tracking : root.nothing ? 2 : style.tracking
            font.capitalization: (root.linear || root.nothing) ? Font.AllUppercase : Font.MixedCase
        }
    }
}
