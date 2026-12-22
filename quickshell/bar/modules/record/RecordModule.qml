import "root:/theme"
import "root:/services"
import "root:/settings"
import "root:/modules/common"
import QtQuick

// RecordModule — у барі лише під час запису: червона крапка, що пульсує, і таймер 00:12.
// При наведенні крапка стає квадратом «стоп»; клік зупиняє запис.
BarModule {
    id: root

    readonly property bool active: RecordService.recording

    shown: active
    animate: true
    contentW: row.implicitWidth + BarTheme.space.md * 2
    contentH: col.implicitHeight + BarTheme.space.sm * 2

    BarButton {
        id: btn
        anchors.fill: parent
        accent: true
        accentColor: Theme.color.errorContainer
        stateColor: Theme.color.fgErrorContainer
        onClicked: RecordService.stop()

        Row {
            id: row
            visible: !root.vertical
            anchors.centerIn: parent
            spacing: BarTheme.space.sm
            RecDot { anchors.verticalCenter: parent.verticalCenter; hovered: btn.hovered; pulsing: root.active && !btn.hovered }
            ThemedText {
                anchors.verticalCenter: parent.verticalCenter
                text: RecordService.elapsedText
                style: BarTheme.type.monoMedium
                emphasized: true
                color: Theme.color.fgErrorContainer
            }
        }

        Column {
            id: col
            visible: root.vertical
            anchors.centerIn: parent
            spacing: BarTheme.space.xxs
            RecDot { anchors.horizontalCenter: parent.horizontalCenter; hovered: btn.hovered; pulsing: root.active && !btn.hovered }
            ThemedText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: RecordService.elapsedText.split(":").slice(-2).join("\n")
                style: BarTheme.type.labelSmall
                color: Theme.color.fgErrorContainer
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
