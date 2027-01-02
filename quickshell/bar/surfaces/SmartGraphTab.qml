pragma ComponentBehavior: Bound
import "root:/theme"
import "root:/services"
import "root:/settings"
import "root:/surfaces/graph"
import Quickshell
import Quickshell.Networking
import QtQuick
import QtQuick.Layouts

// SmartGraphTab — третя вкладка «Графік»: живий дашборд Smart Pulse.
// Секції (Ресурси / Wi-Fi / Bluetooth) самі шикуються за важливістю:
// навантаження, критичні стани, активні з'єднання. Історія та анімації
// працюють лише коли вкладка активна.
Item {
    id: root

    property bool active: true

    readonly property bool linearDesign: Theme.linear
    readonly property bool nothingDesign: Theme.settings.nothing

    function dp(v) { return Theme.components.dp(v) }
    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }
    function clamp01(v) { return clamp(v, 0, 1) }

    // ───────── історія (60 точок, 1 Гц, лише на активній вкладці) ─────────
    property var cpuHist: []
    property var ramHist: []

    Timer {
        interval: 1000
        repeat: true
        running: root.active
        triggeredOnStart: true
        onTriggered: {
            const cpu = Number(PerformanceService.cpuPercent) || 0
            const ram = Number(PerformanceService.ramPercent) || 0
            let c = root.cpuHist
            let r = root.ramHist
            if (c.length === 0) {
                c = []
                r = []
                for (let i = 0; i < 60; i++) {
                    c.push(cpu)
                    r.push(ram)
                }
            } else {
                c = c.concat([cpu])
                r = r.concat([ram])
                if (c.length > 60) c = c.slice(c.length - 60)
                if (r.length > 60) r = r.slice(r.length - 60)
            }
            root.cpuHist = c
            root.ramHist = r
        }
    }

    // ───────── Bluetooth: підписка лише поки вкладка активна ─────────
    property bool _btSubscribed: false
    function syncBluetooth() {
        const want = root.active
        if (want && !root._btSubscribed) {
            root._btSubscribed = true
            BluetoothService.subscribe()
        } else if (!want && root._btSubscribed) {
            root._btSubscribed = false
            BluetoothService.unsubscribe()
        }
    }
    function onActivated() {
        root.syncBluetooth()
        if (root.active && root.wifiOn) {
            WifiService.scan()
            WifiService.refreshInfo(false)
        }
    }
    onActiveChanged: root.onActivated()
    Component.onCompleted: root.onActivated()
    Component.onDestruction: {
        if (root._btSubscribed) {
            root._btSubscribed = false
            BluetoothService.unsubscribe()
        }
    }

    // ───────── системні метрики ─────────
    readonly property real cpu: Number(PerformanceService.cpuPercent) || 0
    readonly property real ram: Number(PerformanceService.ramPercent) || 0
    readonly property real disk: Number(PerformanceService.diskPercent) || 0
    readonly property real swap: Number(PerformanceService.swapPercent) || 0
    readonly property real temp: Number(PerformanceService.cpuTemp) || 0
    readonly property real swapTotal: Number(PerformanceService.swapTotalGiB) || 0
    readonly property real loadPercent: clamp(root.cpu * 0.5 + root.ram * 0.35 + root.disk * 0.15, 0, 100)

    readonly property bool sysCritical: root.cpu >= 85 || root.ram >= 85 || root.disk >= 90 || root.temp >= 80
    readonly property bool sysBusy: !root.sysCritical
        && (root.cpu >= 60 || root.ram >= 70 || root.disk >= 75 || root.temp >= 65)

    // ───────── Wi-Fi ─────────
    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property var wifiNet: root.wifiConnected ? WifiService.currentNetwork : null
    readonly property bool wifiConnected: root.wifiOn && WifiService.currentNetwork !== null
    readonly property real wifiSignal: root.wifiNet
        ? clamp(Number(root.wifiNet.signal) || 0, 0, 100) : 0
    readonly property string wifiSsid: root.wifiNet
        ? String(root.wifiNet.ssid || "") : ""
    readonly property string wifiSecurity: root.wifiNet
        ? String(root.wifiNet.security || "") : ""
    readonly property int wifiChannel: root.wifiNet
        ? (Number(root.wifiNet.channel) || 0) : 0
    readonly property string wifiIp: {
        const d = WifiService.ipDetails
        if (!d || !d.ip) return ""
        return String(d.ip).split("/")[0]
    }

    Timer {
        interval: 15000
        repeat: true
        running: root.active && root.wifiOn
        onTriggered: WifiService.refreshInfo(false)
    }

    // ───────── Bluetooth ─────────
    readonly property int btConnectedCount: {
        let n = 0
        for (const d of (BluetoothService.devices || []))
            if (d && d.connected) n++
        return n
    }
    readonly property int btPairedCount: {
        let n = 0
        for (const d of (BluetoothService.devices || []))
            if (d && d.paired && !d.connected) n++
        return n
    }
    function batteryOf(dev) {
        if (!dev || dev.battery === undefined || dev.battery === null) return -1
        const n = Number(dev.battery)
        return isFinite(n) && n >= 0 ? Math.min(100, n) : -1
    }
    readonly property real btLowestBattery: {
        let min = 999
        for (const d of (BluetoothService.devices || [])) {
            if (!d || !d.connected) continue
            const b = root.batteryOf(d)
            if (b >= 0 && b < min) min = b
        }
        return min === 999 ? -1 : min
    }
    readonly property var btPrimary: {
        const list = BluetoothService.devices || []
        const conn = []
        const paired = []
        for (const d of list) {
            if (!d) continue
            if (d.connected) conn.push(d)
            else if (d.paired) paired.push(d)
        }
        function rank(a, b) {
            const ba = root.batteryOf(a)
            const bb = root.batteryOf(b)
            const va = ba >= 0 ? ba : 999
            const vb = bb >= 0 ? bb : 999
            if (va !== vb) return va - vb
            return String(a.name || a.mac || "").localeCompare(String(b.name || b.mac || ""))
        }
        if (conn.length > 0) {
            conn.sort(rank)
            return conn[0]
        }
        if (paired.length > 0) {
            paired.sort(rank)
            return paired[0]
        }
        return null
    }
    readonly property real btPrimaryBattery: root.btPrimary
        ? root.batteryOf(root.btPrimary) : -1

    // ───────── стани секцій ─────────
    readonly property string resState: root.sysCritical ? "critical" : root.sysBusy ? "active" : "calm"
    readonly property string wifiState: {
        if (!root.wifiOn) return "off"
        if (!root.wifiConnected) return "critical"
        if (root.wifiSignal < 30) return "critical"
        if (root.wifiSignal < 55 || WifiService.scanning) return "active"
        return "calm"
    }
    readonly property string btState: {
        if (!BluetoothService.enabled) return "off"
        if (root.btConnectedCount <= 0) return root.btPairedCount > 0 ? "active" : "calm"
        const b = root.btLowestBattery
        if (b >= 0 && b <= 15) return "critical"
        if (b >= 0 && b <= 35) return "active"
        return "calm"
    }

    function stateColor(state) {
        if (state === "critical") return Theme.color.error
        if (state === "active") return Theme.color.tertiary
        if (state === "off") return Theme.color.fgSurfaceVariant
        return Theme.color.primary
    }
    function stateLabel(state) {
        if (state === "critical") return Lang.t("ui.res.graph.stateCritical")
        if (state === "active") return Lang.t("ui.res.graph.stateActive")
        if (state === "off") return Lang.t("ui.res.graph.stateOff")
        return Lang.t("ui.res.graph.stateCalm")
    }

    // ───────── оцінка важливості секцій ─────────
    function scoreResources() {
        const cpu = root.cpu, ram = root.ram, disk = root.disk, temp = root.temp
        const sw = root.swapTotal > 0 ? root.swap : 0
        const sCpu = root.clamp01(cpu / 100) * 45 + (cpu >= 85 ? 35 : 0)
        const sRam = root.clamp01(ram / 100) * 45 + (ram >= 85 ? 35 : 0)
        const sDisk = root.clamp01(disk / 100) * 35 + (disk >= 90 ? 45 : 0)
        const sSwap = root.swapTotal > 0
            ? root.clamp01(sw / 100) * 25 + (sw >= 85 ? 35 : 0) : 0
        const sTemp = temp >= 80 ? 55 + root.clamp01((temp - 80) / 20) * 35
                    : temp >= 65 ? 30 + (temp - 65) * 1.0
                    : temp * 0.25
        return root.clamp(Math.max(sCpu, sRam, sDisk, sSwap, sTemp), 0, 100)
    }
    function calcWifiScore() {
        if (!root.wifiOn) return 0
        const cur = WifiService.currentNetwork
        let best = 28
        if (!cur) {
            best = 68
        } else {
            const sig = root.clamp(Number(cur.signal) || 0, 0, 100)
            let s = 44 + (100 - sig) * 0.42
            if (sig < 35) s += 26
            best = Math.max(best, s)
        }
        for (const n of (WifiService.networks || [])) {
            if (!n) continue
            const sig = root.clamp(Number(n.signal) || 0, 0, 100)
            const s = root.clamp01(sig / 100) * 32 + (n.inUse ? 26 : 0) + (n.secured ? 4 : 0)
            if (s > best) best = s
        }
        if (WifiService.scanning) best += 6
        return root.clamp(best, 0, 100)
    }
    function scoreBluetooth() {
        if (!BluetoothService.enabled) return 0
        let best = 14
        let connected = 0
        let paired = 0
        for (const d of (BluetoothService.devices || [])) {
            if (!d) continue
            if (d.connected) {
                connected++
                let s = 35
                const b = root.batteryOf(d)
                if (b >= 0) {
                    if (b <= 15) s += 45
                    else if (b <= 35) s += 25
                    else s += root.clamp((100 - b) * 0.14, 0, 12)
                } else {
                    s += 8
                }
                if (s > best) best = s
            } else if (d.paired) {
                paired++
            }
        }
        if (connected > 1) best += Math.min(12, (connected - 1) * 4)
        if (connected === 0 && paired > 0) best = Math.max(best, 20)
        return root.clamp(best, 0, 100)
    }

    readonly property real scoreRes: root.scoreResources()
    readonly property real scoreWifi: root.calcWifiScore()
    readonly property real scoreBt: root.scoreBluetooth()

    function scoreOf(id) {
        if (id === "resources") return root.scoreRes
        if (id === "network") return Math.max(root.scoreWifi, root.scoreBt)
        return 0
    }
    function scoreOfConn(id) {
        if (id === "wifi") return root.scoreWifi
        if (id === "bluetooth") return root.scoreBt
        return 0
    }

    // ───────── фокусний екран з'єднань: Wi-Fi ↔ Bluetooth ─────────
    property string connScreen: "wifi"
    property bool _connInit: false
    property bool _connManual: false

    readonly property string connState: root.connScreen === "wifi" ? root.wifiState : root.btState
    readonly property color connAccent: root.stateColor(root.connState)
    readonly property string connRightText: {
        if (root.connScreen === "wifi")
            return root.wifiConnected
                ? root.wifiSsid + " · " + Math.round(root.wifiSignal) + "%" : ""
        if (!root.btPrimary) return ""
        const b = root.btPrimaryBattery
        const nm = String(root.btPrimary.name || root.btPrimary.mac || "")
        return b >= 0 ? nm + " · " + Math.round(b) + "%" : nm
    }

    function considerConnScreen() {
        if (!root._connInit) {
            root.connScreen = root.scoreWifi >= root.scoreBt ? "wifi" : "bluetooth"
            root._connInit = true
            return
        }
        if (!root._connManual) {
            const preferred = root.scoreWifi >= root.scoreBt ? "wifi" : "bluetooth"
            if (preferred !== root.connScreen
                    && root.scoreOfConn(preferred) > root.scoreOfConn(root.connScreen) + 10)
                root.connScreen = preferred
        } else {
            const other = root.connScreen === "wifi" ? "bluetooth" : "wifi"
            const curState = root.connScreen === "wifi" ? root.wifiState : root.btState
            const otherState = other === "wifi" ? root.wifiState : root.btState
            if (otherState === "critical" && curState !== "critical")
                root.connScreen = other
        }
    }
    function selectConn(screen) {
        if (screen !== "wifi" && screen !== "bluetooth") return
        root._connManual = true
        root.connScreen = screen
    }

    // ───────── автосортування з гістерезисом і не частіше 1 разу/с ─────────
    property var sectionOrder: ["resources", "network"]
    property bool _sortReady: false

    function reorderSections() {
        const ids = ["resources", "network"]
        ids.sort(function (a, b) { return root.scoreOf(b) - root.scoreOf(a) })
        const cur = root.sectionOrder.slice()
        for (let i = 0; i < cur.length; i++) {
            if (cur[i] !== ids[i]) {
                const margin = root._sortReady ? 10 : 0
                if (root.scoreOf(ids[i]) > root.scoreOf(cur[i]) + margin)
                    root.sectionOrder = ids
                break
            }
        }
        root._sortReady = true
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.active
        triggeredOnStart: true
        onTriggered: {
            root.reorderSections()
            root.considerConnScreen()
        }
    }

    function orderIndex(id) {
        if (id === "pulse") return "00"
        const i = root.sectionOrder.indexOf(id)
        return "0" + (i + 1)
    }

    // ───────── геометрія карток ─────────
    readonly property real gap: Theme.space.md
    readonly property real cardPulseH: dp(190)
    readonly property real cardResH: dp(228)
    readonly property real cardNetH: dp(300)

    function cardHeight(id) {
        if (id === "pulse") return root.cardPulseH
        if (id === "resources") return root.cardResH
        if (id === "network") return root.cardNetH
        return 0
    }
    function slotY(id) {
        if (id === "pulse") return 0
        let y = root.cardPulseH + root.gap
        const order = root.sectionOrder
        for (let i = 0; i < order.length; i++) {
            const k = order[i]
            if (k === id) return y
            y += root.cardHeight(k) + root.gap
        }
        return y
    }

    readonly property real contentHeight:
        cardPulseH + gap + cardResH + gap + cardNetH

    implicitWidth: 100
    implicitHeight: root.contentHeight

    // ======================================================================
    // Дрібні компоненти
    // ======================================================================
    component MetricBar: Item {
        id: bar
        property string label: ""
        property real value: 0
        property color accent: Theme.color.primary
        property string valueText: ""

        readonly property bool nothingDesign: Theme.settings.nothing
        readonly property bool linearDesign: Theme.linear

        function dp(v) { return Theme.components.dp(v) }

        implicitWidth: 100
        implicitHeight: dp(23)

        ThemedText {
            anchors.left: parent.left
            anchors.top: parent.top
            width: Math.min(implicitWidth, parent.width * 0.62)
            text: bar.label.toUpperCase()
            style: Theme.type.labelSmall
            color: Theme.color.fgSurfaceVariant
            elide: Text.ElideRight
        }
        ThemedText {
            anchors.right: parent.right
            anchors.top: parent.top
            text: bar.valueText
            style: Theme.type.labelSmall
            emphasized: true
            color: bar.accent
        }

        Rectangle {
            visible: !bar.nothingDesign
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: bar.dp(5)
            radius: bar.linearDesign ? 0 : height / 2
            color: Theme.alpha(Theme.color.fgSurface, 0.10)

            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                height: parent.height
                radius: parent.radius
                width: bar.value <= 0 ? 0
                    : Math.max(parent.height, Math.min(1, bar.value / 100) * parent.width)
                color: bar.accent
                Behavior on width { MotionAnimation { role: "morph" } }
                Behavior on color { MotionColorAnimation { role: "stateChange" } }
            }
        }

        Row {
            id: segRow
            visible: bar.nothingDesign
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: bar.dp(5)
            spacing: bar.dp(2)

            Repeater {
                model: 16
                Rectangle {
                    required property int index
                    width: (segRow.width - segRow.spacing * 15) / 16
                    height: segRow.height
                    radius: 1
                    color: (index + 0.5) / 16 <= bar.value / 100
                        ? bar.accent
                        : Theme.alpha(Theme.color.fgSurface, 0.15)
                }
            }
        }
    }

    component MiniRing: Item {
        id: ring
        property real value: 0
        property color accent: Theme.color.primary

        readonly property bool nothingDesign: Theme.settings.nothing
        readonly property bool linearDesign: Theme.linear

        function dp(v) { return Theme.components.dp(v) }

        implicitWidth: dp(30)
        implicitHeight: dp(30)

        onValueChanged: canvas.requestPaint()
        onAccentChanged: canvas.requestPaint()
        onWidthChanged: canvas.requestPaint()
        onHeightChanged: canvas.requestPaint()
        onNothingDesignChanged: canvas.requestPaint()

        Canvas {
            id: canvas
            anchors.fill: parent

            onPaint: {
                const ctx = getContext("2d")
                const w = width, h = height
                if (w <= 0 || h <= 0) return
                ctx.clearRect(0, 0, w, h)

                const cx = w / 2, cy = h / 2
                const v = Math.max(0, Math.min(1, ring.value))
                const lw = ring.linearDesign ? 1.4 : ring.dp(3)
                const r = Math.max(1, Math.min(w, h) / 2 - lw - ring.dp(1))
                function rgba(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

                if (ring.nothingDesign) {
                    const n = 14
                    for (let i = 0; i < n; i++) {
                        const a = -Math.PI / 2 + i / n * Math.PI * 2
                        const lit = (i + 0.5) / n <= v
                        ctx.beginPath()
                        ctx.arc(cx + Math.cos(a) * r, cy + Math.sin(a) * r,
                            lit ? lw * 0.65 : lw * 0.42, 0, Math.PI * 2)
                        ctx.fillStyle = lit ? rgba(ring.accent, 0.95) : rgba(ring.accent, 0.16)
                        ctx.fill()
                    }
                    return
                }

                ctx.beginPath()
                ctx.arc(cx, cy, r, 0, Math.PI * 2)
                ctx.strokeStyle = rgba(ring.accent, 0.16)
                ctx.lineWidth = lw
                ctx.stroke()

                if (v > 0.004) {
                    ctx.beginPath()
                    ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * v)
                    ctx.strokeStyle = rgba(ring.accent, 0.95)
                    ctx.lineWidth = lw
                    ctx.lineCap = "round"
                    ctx.stroke()
                }

                ctx.beginPath()
                ctx.arc(cx, cy, ring.linearDesign ? 1.2 : ring.dp(2), 0, Math.PI * 2)
                ctx.fillStyle = rgba(ring.accent, 0.35 + 0.5 * v)
                ctx.fill()
            }
        }
    }

    component GraphCard: Rectangle {
        id: card
        property string indexText: ""
        property string title: ""
        property string stateLabelText: ""
        property color stateColor: Theme.color.fgSurfaceVariant
        property string rightText: ""
        property color accent: Theme.color.primary

        readonly property bool nothingDesign: Theme.settings.nothing
        readonly property bool linearDesign: Theme.linear

        function dp(v) { return Theme.components.dp(v) }

        default property alias content: body.data

        width: parent ? parent.width : 0
        radius: Theme.shape.card
        color: Theme.color.surfaceContainer
        border.width: (linearDesign || nothingDesign) ? 1 : 0
        border.color: linearDesign
            ? Theme.alpha(Theme.color.primary, 0.30)
            : Theme.alpha(Theme.color.fgSurface, 0.18)
        clip: true

        // м'який акцентний градієнт (у Nothing — плаский фон)
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            visible: !card.nothingDesign
            opacity: card.linearDesign ? 0.5 : 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.alpha(card.accent, Theme.dark ? 0.10 : 0.06) }
                GradientStop { position: 0.52; color: Theme.alpha(card.accent, 0.0) }
                GradientStop { position: 1.0; color: Theme.alpha(card.accent, Theme.dark ? 0.03 : 0.015) }
            }
        }

        Item {
            id: head
            x: card.dp(14)
            y: card.dp(11)
            width: parent.width - card.dp(28)
            height: card.dp(24)

            RowLayout {
                anchors.fill: parent
                spacing: card.dp(7)

                ThemedText {
                    visible: card.linearDesign
                    text: card.indexText
                    style: Theme.type.labelSmall
                    color: Theme.alpha(card.accent, 0.9)
                    font.family: Theme.type.mono
                }

                Rectangle {
                    Layout.preferredWidth: card.dp(8)
                    Layout.preferredHeight: card.dp(8)
                    radius: (card.nothingDesign || card.linearDesign) ? 2 : width / 2
                    color: card.accent
                }

                ThemedText {
                    text: card.title.toUpperCase()
                    style: Theme.type.labelMedium
                    emphasized: true
                    color: Theme.color.fgSurface
                    font.letterSpacing: 1.15 * Theme.space.k
                }

                Rectangle {
                    implicitWidth: stateLbl.implicitWidth + card.dp(14)
                    implicitHeight: card.dp(20)
                    radius: (card.nothingDesign || card.linearDesign) ? card.dp(2) : height / 2
                    color: Theme.alpha(card.stateColor, 0.14)
                    border.width: 1
                    border.color: Theme.alpha(card.stateColor, 0.35)

                    ThemedText {
                        id: stateLbl
                        anchors.centerIn: parent
                        text: card.stateLabelText
                        style: Theme.type.labelSmall
                        color: card.stateColor
                    }
                }

                Item { Layout.fillWidth: true }

                ThemedText {
                    Layout.maximumWidth: card.dp(150)
                    text: card.rightText
                    style: Theme.type.labelSmall
                    color: Theme.color.fgSurfaceVariant
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignRight
                }
            }
        }

        Item {
            id: body
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: head.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: card.dp(14)
            anchors.rightMargin: card.dp(14)
            anchors.topMargin: card.dp(4)
            anchors.bottomMargin: card.dp(10)
        }
    }

    // ======================================================================
    // Полотно дашборду
    // ======================================================================
    Item {
        id: host
        width: root.width
        height: root.contentHeight

        // ───────── 00 · Пульс системи ─────────
        GraphCard {
            id: pulseCard
            x: 0
            y: root.slotY("pulse")
            height: root.cardPulseH
            indexText: root.orderIndex("pulse")
            title: Lang.t("ui.res.graph.pulse")
            stateLabelText: root.stateLabel(root.resState)
            stateColor: root.stateColor(root.resState)
            accent: root.stateColor(root.resState)
            rightText: PerformanceService.uptime.length > 0 ? PerformanceService.uptime : ""

            Behavior on y { MotionAnimation { role: "move" } }

            RowLayout {
                anchors.fill: parent
                spacing: root.dp(10)

                Item {
                    Layout.preferredWidth: root.dp(136)
                    Layout.preferredHeight: root.dp(136)
                    Layout.alignment: Qt.AlignVCenter

                    PulseBlob {
                        anchors.fill: parent
                        cpu: root.cpu
                        ram: root.ram
                        disk: root.disk
                        temp: root.temp
                        active: root.active
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: root.dp(4)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: root.dp(8)

                        ColumnLayout {
                            spacing: 0
                            ThemedText {
                                text: Math.round(root.loadPercent) + "%"
                                style: Theme.type.headlineMedium
                                emphasized: true
                                color: root.stateColor(root.resState)
                            }
                            ThemedText {
                                text: Lang.t("ui.res.graph.load")
                                style: Theme.type.labelSmall
                                color: Theme.color.fgSurfaceVariant
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            Layout.alignment: Qt.AlignVCenter
                            implicitWidth: tempRow.implicitWidth + root.dp(16)
                            implicitHeight: root.dp(26)
                            radius: (root.nothingDesign || root.linearDesign) ? root.dp(3) : height / 2
                            color: root.temp >= 80
                                ? Theme.color.errorContainer
                                : Theme.color.surfaceContainerHighest
                            border.width: root.linearDesign ? 1 : 0
                            border.color: Theme.alpha(root.temp >= 80 ? Theme.color.error : Theme.color.outline, 0.4)

                            Row {
                                id: tempRow
                                anchors.centerIn: parent
                                spacing: root.dp(3)

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "thermostat"
                                    font {
                                        family: Theme.type.icons
                                        pixelSize: root.dp(14)
                                    }
                                    color: root.temp >= 80
                                        ? Theme.color.fgErrorContainer
                                        : Theme.color.fgSurfaceVariant
                                }
                                ThemedText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.temp > 0 ? Math.round(root.temp) + "°C" : "—"
                                    style: Theme.type.labelSmall
                                    emphasized: true
                                    color: root.temp >= 80
                                        ? Theme.color.fgErrorContainer
                                        : Theme.color.fgSurface
                                }
                            }
                        }
                    }

                    MetricBar {
                        Layout.fillWidth: true
                        label: Lang.t("ui.res.cpu")
                        value: root.cpu
                        accent: root.cpu >= 85 ? Theme.color.error : Theme.color.primary
                        valueText: Math.round(root.cpu) + "%"
                    }
                    MetricBar {
                        Layout.fillWidth: true
                        label: Lang.t("ui.res.ram")
                        value: root.ram
                        accent: root.ram >= 85 ? Theme.color.error : Theme.color.tertiary
                        valueText: Math.round(root.ram) + "%"
                    }
                    MetricBar {
                        Layout.fillWidth: true
                        label: Lang.t("ui.res.graph.disk")
                        value: root.disk
                        accent: root.disk >= 90 ? Theme.color.error : Theme.color.secondary
                        valueText: Math.round(root.disk) + "%"
                    }
                }
            }
        }

        // ───────── Ресурси · AuroraWave ─────────
        GraphCard {
            id: resCard
            x: 0
            y: root.slotY("resources")
            height: root.cardResH
            indexText: root.orderIndex("resources")
            title: Lang.t("ui.res.graph.resources")
            stateLabelText: root.stateLabel(root.resState)
            stateColor: root.stateColor(root.resState)
            accent: root.stateColor(root.resState)
            rightText: Lang.t("ui.res.graph.window")

            Behavior on y { MotionAnimation { role: "move" } }

            ColumnLayout {
                anchors.fill: parent
                spacing: root.dp(5)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.dp(7)

                    Rectangle {
                        Layout.preferredWidth: root.dp(7)
                        Layout.preferredHeight: root.dp(7)
                        radius: (root.nothingDesign || root.linearDesign) ? 1 : width / 2
                        color: root.cpu >= 85 ? Theme.color.error : Theme.color.primary
                    }
                    ThemedText {
                        text: "CPU " + Math.round(root.cpu) + "%"
                        style: Theme.type.labelSmall
                        emphasized: true
                        color: Theme.color.fgSurface
                    }
                    Rectangle {
                        Layout.preferredWidth: root.dp(7)
                        Layout.preferredHeight: root.dp(7)
                        radius: (root.nothingDesign || root.linearDesign) ? 1 : width / 2
                        color: root.ram >= 85 ? Theme.color.error : Theme.color.tertiary
                    }
                    ThemedText {
                        text: "RAM " + Math.round(root.ram) + "%"
                        style: Theme.type.labelSmall
                        emphasized: true
                        color: Theme.color.fgSurface
                    }
                    Item { Layout.fillWidth: true }
                    ThemedText {
                        text: Lang.t("ui.res.graph.window")
                        style: Theme.type.labelSmall
                        color: Theme.color.fgSurfaceVariant
                        font.family: Theme.type.mono
                    }
                }

                AuroraWave {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: root.dp(90)
                    cpuHist: root.cpuHist
                    ramHist: root.ramHist
                    active: root.active
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.dp(12)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: root.dp(7)

                        MiniRing {
                            Layout.preferredWidth: root.dp(30)
                            Layout.preferredHeight: root.dp(30)
                            value: root.disk / 100
                            accent: root.disk >= 90 ? Theme.color.error : Theme.color.secondary
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            ThemedText {
                                Layout.fillWidth: true
                                text: Lang.t("ui.res.graph.disk").toUpperCase()
                                style: Theme.type.labelSmall
                                color: Theme.color.fgSurfaceVariant
                                elide: Text.ElideRight
                            }
                            ThemedText {
                                Layout.fillWidth: true
                                text: PerformanceService.diskUsedGiB.toFixed(0) + " / "
                                    + PerformanceService.diskTotalGiB.toFixed(0) + " GB"
                                style: Theme.type.labelSmall
                                emphasized: true
                                color: Theme.color.fgSurface
                                elide: Text.ElideRight
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: root.dp(24)
                        color: Theme.alpha(Theme.color.fgSurface, 0.12)
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: root.dp(7)

                        MiniRing {
                            Layout.preferredWidth: root.dp(30)
                            Layout.preferredHeight: root.dp(30)
                            value: root.swapTotal > 0 ? root.swap / 100 : 0
                            accent: root.swap >= 85 ? Theme.color.error : Theme.color.tertiary
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            ThemedText {
                                Layout.fillWidth: true
                                text: Lang.t("ui.res.graph.swap").toUpperCase()
                                style: Theme.type.labelSmall
                                color: Theme.color.fgSurfaceVariant
                                elide: Text.ElideRight
                            }
                            ThemedText {
                                Layout.fillWidth: true
                                text: root.swapTotal > 0
                                    ? PerformanceService.swapUsedGiB.toFixed(1) + " / "
                                      + root.swapTotal.toFixed(1) + " GB"
                                    : "0 GB"
                                style: Theme.type.labelSmall
                                emphasized: true
                                color: Theme.color.fgSurface
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }

        // ───────── З'єднання: окремі екрани Wi-Fi ↔ Bluetooth ─────────
        GraphCard {
            id: netCard
            x: 0
            y: root.slotY("network")
            height: root.cardNetH
            indexText: root.orderIndex("network")
            title: root.connScreen === "wifi"
                ? Lang.t("ui.res.graph.wifi") : Lang.t("ui.res.graph.bluetooth")
            stateLabelText: root.stateLabel(root.connState)
            stateColor: root.connAccent
            accent: root.connAccent
            rightText: root.connRightText

            Behavior on y { MotionAnimation { role: "move" } }

            ColumnLayout {
                anchors.fill: parent
                spacing: root.dp(4)

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    SignalBloom {
                        anchors.fill: parent
                        z: root.connScreen === "wifi" ? 2 : 0
                        opacity: root.connScreen === "wifi" ? 1 : 0
                        visible: opacity > 0.01
                        enabled: root.connScreen === "wifi"
                        active: root.active && root.connScreen === "wifi"
                        wifiEnabled: root.wifiOn
                        connected: root.wifiConnected
                        scanning: WifiService.scanning
                        ssid: root.wifiSsid
                        signalPercent: root.wifiSignal
                        security: root.wifiSecurity
                        channel: root.wifiChannel
                        ipAddress: root.wifiIp
                        onScanRequested: WifiService.scan()
                        Behavior on opacity { MotionAnimation { role: "fade" } }
                    }

                    DeviceOrbit {
                        anchors.fill: parent
                        z: root.connScreen === "bluetooth" ? 2 : 0
                        opacity: root.connScreen === "bluetooth" ? 1 : 0
                        visible: opacity > 0.01
                        enabled: root.connScreen === "bluetooth"
                        active: root.active && root.connScreen === "bluetooth"
                        btEnabled: BluetoothService.enabled
                        device: root.btPrimary
                        onRefreshRequested: BluetoothService.refresh()
                        Behavior on opacity { MotionAnimation { role: "fade" } }
                    }
                }

                ConnectionSwitch {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: root.dp(212)
                    Layout.preferredHeight: root.dp(30)
                    current: root.connScreen
                    wifiAccent: root.stateColor(root.wifiState)
                    btAccent: root.stateColor(root.btState)
                    onSelected: (mode) => root.selectConn(mode)
                }
            }
        }
    }
}
