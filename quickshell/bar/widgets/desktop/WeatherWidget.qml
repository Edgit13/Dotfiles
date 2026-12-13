import "root:/theme"
import "root:/services"
import "root:/settings"
import QtQuick
import Quickshell

// WeatherWidget — значок, температура, опис, місто (WeatherService).
WidgetFrame {
    id: root
    kind: "weather"

    property real unit: 200
    readonly property bool ready: !WeatherService.loading && !WeatherService.error
    readonly property string style: WidgetsConfig.weatherStyle
    SystemClock { id: sc; precision: SystemClock.Minutes }

    // ---- glance (Pixel «At a glance»): дата, під нею значок · температура · опис ----
    Column {
        anchors.centerIn: parent
        width: parent.width
        visible: root.style === "glance"
        spacing: root.unit * 0.015
        ThemedText {
            width: parent.width
            elide: Text.ElideRight
            text: Qt.formatDateTime(sc.date, "ddd, d MMM")
            style: Theme.type.titleLarge
            font.pixelSize: root.unit * 0.11
            emphasized: true
            color: root.onColor
        }
        Row {
            spacing: root.unit * 0.03
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.ready ? WeatherService.iconGlyph : "\ue9e3"
                font { family: Theme.type.icons; pixelSize: root.unit * 0.11 }
                color: root.onColor
                opacity: root.ready ? 1 : 0.4
            }
            ThemedText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.ready ? (isNaN(WeatherService.temperatureC) ? "—" : Math.round(WeatherService.temperatureC) + "°") : "—"
                style: Theme.type.titleMedium
                font.pixelSize: root.unit * 0.1
                emphasized: true
                color: root.onColor
            }
            ThemedText {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.ready
                text: WeatherService.description
                style: Theme.type.bodyMedium
                font.pixelSize: root.unit * 0.07
                color: Theme.alpha(root.onColor, 0.75)
            }
        }
    }

    // ---- compact: значок + температура ----
    Row {
        anchors.centerIn: parent
        visible: root.style === "compact"
        spacing: root.unit * 0.04
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.ready ? WeatherService.iconGlyph : "\ue9e3"
            font { family: Theme.type.icons; pixelSize: root.unit * 0.2 }
            color: root.onColor
            opacity: root.ready ? 1 : 0.4
        }
        ThemedText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.ready ? (isNaN(WeatherService.temperatureC) ? "—" : Math.round(WeatherService.temperatureC) + "°") : "—"
            style: Theme.type.displayMedium
            font.pixelSize: root.unit * 0.19
            emphasized: true
            color: root.onColor
        }
    }

    // ---- card (за замовчуванням) ----
    Column {
        anchors.centerIn: parent
        width: parent.width
        visible: root.style === "card"
        spacing: 0

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.ready ? WeatherService.iconGlyph : "\ue9e3"
            font { family: Theme.type.icons; pixelSize: root.unit * 0.24 }
            color: root.onColor
            opacity: root.ready ? 1 : 0.4
        }
        ThemedText {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.ready
            text: isNaN(WeatherService.temperatureC) ? "—" : Math.round(WeatherService.temperatureC) + "°"
            style: Theme.type.displayMedium
            font.pixelSize: root.unit * 0.2
            emphasized: true
            color: root.onColor
        }
        ThemedText {
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: WeatherService.loading ? Lang.t("ui.weather.loading")
                : WeatherService.error ? Lang.t("ui.weather.error") : WeatherService.description
            style: Theme.type.titleSmall
            font.pixelSize: root.unit * 0.07
            color: Theme.alpha(root.onColor, 0.8)
        }
        ThemedText {
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            visible: root.ready && WeatherService.city.length > 0
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: WeatherService.city
            style: Theme.type.labelSmall
            font.pixelSize: root.unit * 0.055
            color: Theme.alpha(root.onColor, 0.6)
        }
    }
}
