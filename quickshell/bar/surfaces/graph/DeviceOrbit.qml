import "root:/theme"
import "root:/settings"
import QtQuick

// DeviceOrbit — окремий екран Bluetooth: у центрі активний пристрій
// (підключений або спарений) з іконкою та станом, навколо — плашки
// зі станом, зарядом, MAC і довірою. Низький заряд підсвічується error.
Item {
    id: root

    property bool active: true
    property bool btEnabled: true
    property var device: null

    signal refreshRequested()

    readonly property bool nothingDesign: Theme.settings.nothing
    readonly property bool linearDesign: Theme.linear
    readonly property bool hasDev: device !== null && device !== undefined
    readonly property bool isConn: hasDev && device.connected === true
    readonly property bool trusted: hasDev && device.trusted === true

    function dp(v) { return Theme.components.dp(v) }

    function _bat(dev) {
        if (!dev || dev.battery === undefined || dev.battery === null) return -1
        const n = Number(dev.battery)
        return isFinite(n) && n >= 0 ? Math.min(100, n) : -1
    }

    function _glyph(dev) {
        if (!dev) return "bluetooth"
        const i = String(dev.icon || "").toLowerCase()
        const n = String(dev.name || "").toLowerCase()
        if (i.indexOf("headset") >= 0 || i.indexOf("headphones") >= 0
                || n.indexOf("jbl") >= 0 || n.indexOf("buds") >= 0 || n.indexOf("airpod") >= 0
                || n.indexOf("head") >= 0) return "headphones"
        if (i.indexOf("audio") >= 0 || i.indexOf("speaker") >= 0 || n.indexOf("speaker") >= 0 || n.indexOf("sound") >= 0) return "speaker"
        if (i.indexOf("phone") >= 0 || n.indexOf("phone") >= 0 || n.indexOf("note") >= 0 || n.indexOf("galaxy") >= 0) return "smartphone"
        if (i.indexOf("keyboard") >= 0 || n.indexOf("keyboard") >= 0 || n.indexOf("kb") >= 0) return "keyboard"
        if (i.indexOf("mouse") >= 0 || n.indexOf("mouse") >= 0) return "mouse"
        if (i.indexOf("gamepad") >= 0 || i.indexOf("gaming") >= 0 || n.indexOf("controller") >= 0) return "sports_esports"
        if (i.indexOf("computer") >= 0 || i.indexOf("laptop") >= 0) return "computer"
        return "bluetooth"
    }

    readonly property real bat: root.hasDev ? root._bat(root.device) : -1
    readonly property bool lowBat: root.isConn && root.bat >= 0 && root.bat <= 15
    readonly property bool midBat: root.isConn && root.bat > 15 && root.bat <= 35
    readonly property color batAccent: root.bat < 0 ? Theme.color.outline
        : root.lowBat ? Theme.color.error
        : root.midBat ? Theme.color.warning
        : Theme.color.primary

    readonly property color accent: {
        if (!root.btEnabled) return Theme.color.outline
        if (!root.hasDev) return Theme.color.fgSurfaceVariant
        if (!root.isConn) return Theme.color.tertiary
        if (root.lowBat) return Theme.color.error
        if (root.midBat) return Theme.color.tertiary
        return Theme.color.primary
    }

    readonly property string hubTitle: {
        if (!root.btEnabled) return Lang.t("ui.res.graph.btOff")
        if (!root.hasDev) return Lang.t("ui.res.graph.btNone")
        return String(root.device.name || root.device.mac || "—")
    }
    readonly property string hubSubtitle: {
        if (!root.btEnabled || !root.hasDev) return ""
        return root.isConn ? Lang.t("ui.res.graph.connected") : Lang.t("ui.res.graph.paired")
    }

    Item {
        anchors.fill: parent

        ConnectionHub {
            anchors.centerIn: parent
            z: 1
            icon: !root.btEnabled ? "bluetooth_disabled"
                : !root.hasDev ? "bluetooth"
                : root._glyph(root.device)
            title: root.hubTitle
            subtitle: root.hubSubtitle
            accent: root.accent
            alert: root.lowBat
            active: root.active
            hubSize: root.dp(108)
        }

        HubAction {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            z: 2
            icon: "sync"
            label: Lang.t("ui.res.graph.refresh")
            accent: root.btEnabled ? root.accent : Theme.color.outline
            enabled: root.btEnabled
            onClicked: root.refreshRequested()
        }

        DetailChip {
            anchors.left: parent.left
            anchors.top: parent.top
            z: 2
            icon: "link"
            label: Lang.t("ui.res.graph.state")
            value: !root.btEnabled || !root.hasDev ? "—"
                : root.isConn ? Lang.t("ui.res.graph.connected")
                : Lang.t("ui.res.graph.paired")
            accent: root.accent
            dimmed: !root.btEnabled || !root.hasDev
        }

        DetailChip {
            anchors.right: parent.right
            anchors.top: parent.top
            z: 2
            icon: root.lowBat ? "battery_alert" : "battery_full"
            label: Lang.t("ui.res.graph.battery")
            value: root.hasDev && root.bat >= 0 ? Math.round(root.bat) + "%" : "—"
            accent: root.bat >= 0 ? root.batAccent : Theme.color.outline
            dimmed: !root.btEnabled || !root.hasDev || root.bat < 0
        }

        DetailChip {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            z: 2
            wide: true
            mono: true
            icon: "fingerprint"
            label: Lang.t("ui.res.graph.mac")
            value: root.hasDev && root.device.mac ? String(root.device.mac) : "—"
            accent: root.isConn ? Theme.color.secondary : Theme.color.outline
            dimmed: !root.btEnabled || !root.hasDev
        }

        DetailChip {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            z: 2
            wide: true
            icon: "verified_user"
            label: Lang.t("ui.res.graph.trust")
            value: root.hasDev ? (root.trusted ? Lang.t("ui.res.graph.yes") : Lang.t("ui.res.graph.no")) : "—"
            accent: root.hasDev && root.trusted ? Theme.color.success : Theme.color.outline
            dimmed: !root.btEnabled || !root.hasDev
        }
    }
}
