import "root:/theme"
import "root:/settings"
import QtQuick

// SignalBloom — окремий екран Wi-Fi: у центрі поточна мережа (SSID + стан),
// навколо — плашки з каналом, сигналом, IP і захистом. Інші мережі не
// змішуються з цим екраном; для оновлення списку є дія «Сканувати».
Item {
    id: root

    property bool active: true
    property bool wifiEnabled: true
    property bool connected: false
    property bool scanning: false
    property string ssid: ""
    property real signalPercent: 0
    property string security: ""
    property int channel: 0
    property string ipAddress: ""

    signal scanRequested()

    readonly property bool nothingDesign: Theme.settings.nothing
    readonly property bool linearDesign: Theme.linear

    function dp(v) { return Theme.components.dp(v) }

    readonly property color signalAccent: {
        if (!root.connected) return Theme.color.outline
        if (root.signalPercent < 30) return Theme.color.error
        if (root.signalPercent < 55) return Theme.color.tertiary
        return Theme.color.primary
    }
    readonly property color hubAccent: root.connected
        ? root.signalAccent
        : root.wifiEnabled ? Theme.color.fgSurfaceVariant : Theme.color.outline

    readonly property string hubTitle: {
        if (!root.connected) {
            if (!root.wifiEnabled) return Lang.t("ui.res.graph.wifiOff")
            if (root.scanning) return Lang.t("ui.res.graph.wifiScan")
            return Lang.t("ui.res.graph.wifiNone")
        }
        return root.ssid.length > 0 ? root.ssid : "—"
    }
    readonly property string hubSubtitle: root.connected ? Lang.t("ui.res.graph.connected") : ""
    readonly property string channelText: {
        if (!root.connected || root.channel <= 0) return "—"
        const band = root.channel <= 14 ? "2.4G" : root.channel <= 177 ? "5G" : "6G"
        return root.channel + " · " + band
    }

    Item {
        anchors.fill: parent

        ConnectionHub {
            anchors.centerIn: parent
            z: 1
            icon: root.connected ? "wifi" : (root.wifiEnabled ? "wifi" : "wifi_off")
            title: root.hubTitle
            subtitle: root.hubSubtitle
            accent: root.hubAccent
            alert: root.connected && root.signalPercent < 30
            active: root.active
            hubSize: root.dp(108)
        }

        HubAction {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            z: 2
            icon: root.scanning ? "sync" : "search"
            label: root.scanning ? Lang.t("ui.res.graph.wifiScan") : Lang.t("ui.res.graph.scan")
            accent: root.connected ? root.signalAccent : Theme.color.primary
            enabled: root.wifiEnabled
            busy: root.scanning
            onClicked: root.scanRequested()
        }

        DetailChip {
            anchors.left: parent.left
            anchors.top: parent.top
            z: 2
            icon: "settings_ethernet"
            label: Lang.t("ui.res.graph.channel")
            value: root.channelText
            accent: root.connected ? Theme.color.secondary : Theme.color.outline
            dimmed: !root.connected
        }

        DetailChip {
            anchors.right: parent.right
            anchors.top: parent.top
            z: 2
            icon: "signal_cellular_alt"
            label: Lang.t("ui.res.graph.signal")
            value: root.connected ? Math.round(root.signalPercent) + "%" : "—"
            accent: root.connected ? root.signalAccent : Theme.color.outline
            dimmed: !root.connected
        }

        DetailChip {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            z: 2
            wide: true
            mono: true
            icon: "lan"
            label: Lang.t("ui.res.graph.ip")
            value: root.connected && root.ipAddress.length > 0 ? root.ipAddress : "—"
            accent: root.connected ? Theme.color.secondary : Theme.color.outline
            dimmed: !root.connected
        }

        DetailChip {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            z: 2
            wide: true
            icon: "lock"
            label: Lang.t("ui.res.graph.security")
            value: root.connected && root.security.length > 0 ? root.security : "—"
            accent: root.connected ? Theme.color.primary : Theme.color.outline
            dimmed: !root.connected
        }
    }
}
