import "root:/theme"
import "root:/shell"
import "root:/services"
import "root:/states"
import "root:/modules/common"
import Quickshell
import QtQuick

// ClockModule — час жирним + дата світліше (як у end-4), плоский, у BarGroup.
// Клік відкриває Dashboard.
BarModule {
    id: root

    signal clicked()

    animate: true

    SystemClock {
        id: sysClock
        precision: ClockSettings.showSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }
    readonly property date shown: ClockSettings.displayDate(sysClock.date)

    function _timeFormat() {
        const h = ClockSettings.hour12 ? "h:mm" : "HH:mm"
        const s = ClockSettings.showSeconds ? ":ss" : ""
        const ap = ClockSettings.hour12 ? " AP" : ""
        return h + s + ap
    }
    readonly property string timeStr: Qt.formatDateTime(shown, _timeFormat())
    readonly property string timeStrVertical: Qt.formatDateTime(shown, ClockSettings.hour12 ? "h\nmm" : "HH\nmm")
    readonly property string dateStr: Qt.formatDateTime(shown, ClockSettings.dateFormat)

    contentW: contentRow.implicitWidth + BarTheme.space.md * 2
    contentH: contentCol.implicitHeight + BarTheme.space.xs * 2

    BarButton {
        anchors.fill: parent
        onClicked: root.clicked()

        Row {
            id: contentRow
            visible: !root.vertical
            anchors.centerIn: parent
            spacing: BarTheme.space.xs
            TextMetrics {
                id: timeMetrics
                font: timeText.font
                text: root.timeStr.replace(/\d/g, "0")
            }
            ThemedText {
                id: timeText
                anchors.verticalCenter: parent.verticalCenter
                width: Math.ceil(timeMetrics.width)
                horizontalAlignment: Text.AlignHCenter
                text: root.timeStr
                style: BarTheme.type.clockBar
                emphasized: !Theme.settings.nothing && !Theme.punktum
                color: Theme.linear ? ThemeLinear.ink : Theme.color.fgSurface
                font.letterSpacing: Theme.linear ? 0.7 : 0
            }
            Rectangle {
                visible: !HolidayState.active
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.linear ? 1 : 3
                height: Theme.linear ? 12 : 3
                radius: Theme.linear ? 0 : 1.5
                color: Theme.linear ? ThemeLinear.accent
                     : Theme.settings.nothing ? ThemeNothing.red
                     : Theme.punktum ? ThemePunktum.accent : Theme.color.outline
            }
            Text {
                visible: HolidayState.active
                anchors.verticalCenter: parent.verticalCenter
                text: "❄"
                color: HolidayState.accent
                font.pixelSize: 11
                font.weight: Font.DemiBold
                opacity: 0.9
            }
            ThemedText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.dateStr
                style: Theme.linear ? BarTheme.type.micro : BarTheme.type.labelMedium
                color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
                font.capitalization: Theme.linear ? Font.AllUppercase : Font.MixedCase
            }
        }

        Column {
            id: contentCol
            visible: root.vertical
            anchors.centerIn: parent
            ThemedText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.timeStrVertical
                style: BarTheme.type.monoSmall
                emphasized: true
                horizontalAlignment: Text.AlignHCenter
            }
            Text {
                visible: HolidayState.active
                anchors.horizontalCenter: parent.horizontalCenter
                text: "❄"
                color: HolidayState.accent
                font.pixelSize: 9
                opacity: 0.85
            }
        }
    }
}
