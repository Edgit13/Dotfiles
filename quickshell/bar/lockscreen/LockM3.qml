import "root:/states"
import QtQuick
import QtQuick.Effects
import Quickshell
import "root:/theme"
import "root:/settings"
import "root:/services"
import "material"

// LockM3 — Material-сцена локскріну в стилі Pixel (Android 16):
//   • великий годинник стовпчиком; коли є сповіщення — стискається в «10:45», а дата й погода
//     з'їжджають праворуч від нього
//   • дата · погода, картка плеєра, сповіщення
//   • знизу — підказка «свайп вгору»; будь-яка клавіша чи клік «піднімає» профіль / Face ID і поле пароля
//     (Esc або клік повз нього ховає, якщо поле порожнє)
//   • ВСІ модулі тягаються в редакторі (Settings → Локскрін), позиції — lockscreen.widgets
// Стан і дії — з LockScreen.qml (ctl).
Item {
    id: scene

    required property var ctl
    property bool preview: false                 // true → живий прев'ю в Settings (без фокусу/анімації входу)
    property bool editable: false                // true → віджети можна тягнути (редактор у Settings)
    readonly property string selectedId: scene.ctl.selected !== undefined ? scene.ctl.selected : ""

    // ── віджети: позиція / форма / колір / розмір ────────
    readonly property string widgetsKey: "widgets"
    readonly property var wmap: { const m = cfg(widgetsKey); return (m && typeof m === "object") ? m : ({}) }
    readonly property var shapeList: ["default","circle","square","pill","oval","cookie","sunny","burst","star","clover","flower","pentagon","hexagon","blob","pill_diag"]

    // Базові позиції (нормалізовані). Залежать від compact: зі сповіщеннями годинник стискається,
    // а дата / погода стають праворуч. Те, що користувач перетягнув, береться з wmap.
    function basePos(id) {
        const cp = scene.compact
        const hasW = scene.weatherWidget
        const hasD = scene.showDate || scene.showGreeting
        let x = 0.5, y = 0.5
        switch (id) {
        case "clock":    x = cp ? 0.43 : 0.5;                    y = cp ? 0.115 : 0.25; break
        case "date":     x = cp ? 0.545 : (hasW ? 0.47 : 0.5);   y = cp ? (hasW ? 0.098 : 0.115) : 0.465; break
        case "weather":  x = cp ? 0.545 : (hasD ? 0.55 : 0.5);   y = cp ? 0.135 : 0.465; break
        case "media":    x = 0.5;  y = 0.60; break
        case "notif":    x = 0.5;  y = 0.34; break
        case "user":     x = 0.5;  y = 0.74; break
        case "password": x = 0.5;  y = 0.87; break
        case "power":    x = 0.93; y = 0.94; break
        }
        const content = id === "clock" || id === "date" || id === "weather" || id === "media" || id === "notif"
        if (content) {
            if (layoutMode === "top") y = Math.max(0.05, y - 0.05)
            else if (layoutMode === "bottom") y = Math.min(0.88, y + 0.10)
            else if (layoutMode === "left") x = 0.2 + (x - 0.5) * 0.9
        }
        return { x: x, y: y }
    }
    function defColor(id) {
        return { clock: "primary", date: "tertiary", weather: "tertiary", media: "secondary", notif: "surface", user: "primary" }[id] || "surface"
    }
    function wc(id) {
        const o = wmap[id] || {}
        const b = basePos(id)
        return {
            x: o.x !== undefined ? o.x : b.x,
            y: o.y !== undefined ? o.y : b.y,
            shape: (o.shape !== undefined && shapeList.indexOf(o.shape) >= 0) ? o.shape : "default",
            scale: o.scale !== undefined ? o.scale : 1,
            color: o.color !== undefined ? o.color : defColor(id)
        }
    }
    function tintBg(n) {
        return n === "secondary" ? M3.secondaryContainer : n === "tertiary" ? M3.tertiaryContainer
             : n === "surface" ? M3.surfaceContainerHigh : M3.primaryContainer
    }
    function tintFg(n) {
        return n === "secondary" ? Theme.color.fgSecondaryContainer : n === "tertiary" ? Theme.color.fgTertiaryContainer
             : n === "surface" ? Theme.color.fgSurface : Theme.color.fgPrimaryContainer
    }
    function select(id) { if (scene.ctl.select) scene.ctl.select(id) }
    function saveWidget(id, props) { if (scene.ctl.saveWidget) scene.ctl.saveWidget(id, props) }

    // ── кастомізація (Settings → Локскрін) ───────────────
    function cfg(key) { return Settings.get("lockscreen", key) }
    readonly property string layoutMode: cfg("layout")
    readonly property string clockStyle: cfg("clockStyle")
    readonly property int clockWeight: cfg("clockWeight")
    readonly property real clockPx: cfg("clockSize") * k
    readonly property bool clock24h: cfg("clock24h") !== false
    readonly property bool showSeconds: cfg("showSeconds") === true
    readonly property bool showDate: cfg("showDate") !== false
    readonly property bool showGreeting: cfg("greeting") !== false
    readonly property bool showUser: cfg("showUser") !== false
    readonly property bool weatherWidget: cfg("weatherWidget") === true
    readonly property bool mediaWidget: cfg("mediaWidget") === true
    readonly property string passStyle: cfg("passwordStyle")
    readonly property bool powerButtons: cfg("powerButtons") !== false
    readonly property bool floatingShapes: cfg("floatingShapes") !== false
    readonly property bool kenBurns: cfg("kenBurns") !== false && !preview
    readonly property bool parallax: cfg("parallax") !== false && !preview
    readonly property string fillMode: cfg("fillMode")

    readonly property real k: Math.max(0.75, height / 1080)
    readonly property bool faceShown: scene.ctl.faceEnabled === true && scene.ctl.faceEnrolled === true
    readonly property string user: Quickshell.env("USER") || "user"

    // є сповіщення → годинник стискається (у редакторі — завжди великий, щоб було що тягнути)
    readonly property bool notifShown: scene.editable || (String(cfg("notifMode") || "count") !== "off"
                                                          && NotificationService.count > 0)
    readonly property bool compact: !editable && notifShown
    // цифри Pixel ніколи не «волосинкові»
    readonly property int pxWeight: Math.max(clockWeight, 500)

    // ── стан ─────────────────────────────────────────────
    property real intro: 0
    property real parX: 0
    property real parY: 0
    property var now: new Date()
    property bool userOpen: false                // «свайп вгору»: клавіша / клік
    readonly property bool interactive: !preview && !editable
    readonly property bool open: interactive && (userOpen || scene.ctl.passText.length > 0
                                                 || scene.ctl.statusWorking || scene.ctl.statusError)
    // у редакторі / прев'ю пароль і профіль видно завжди — їх треба вміти тягати
    property real reveal: interactive ? (open ? 1 : 0) : 1
    Behavior on reveal { NumberAnimation { duration: M3.durMed * 1.3; easing.type: Easing.OutCubic } }
    property real dim: open ? 0.22 : 1.0
    Behavior on dim { NumberAnimation { duration: M3.durMed; easing.type: Easing.OutCubic } }

    function clamp01(v) { return v < 0 ? 0 : (v > 1 ? 1 : v) }
    function stage(from, span) { return clamp01((intro - from) / span) }
    function focusInput() { if (interactive) passField.forceActiveFocus() }

    Keys.onPressed: ev => { if (!scene.preview && scene.ctl.devKeys) scene.ctl.devKeys.handle(ev) }

    LockDevBadge { ctl: scene.ctl; anchors.left: parent.left; anchors.top: parent.top; anchors.margins: 24 * scene.k }

    Component.onCompleted: {
        if (preview) { intro = 1; return }
        focusInput(); introAnim.start()
    }
    NumberAnimation { id: introAnim; target: scene; property: "intro"; from: 0; to: 1; duration: 1200; easing.type: Easing.OutCubic }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: scene.now = new Date() }

    Connections {
        target: scene.ctl
        function onShakeTickChanged() { pillShake.restart(); errFlash.restart() }
    }

    // ================================================== фон
    Rectangle { anchors.fill: parent; color: M3.surface }

    Item {
        id: wpLayer
        readonly property int overscan: 60
        width: scene.width + overscan * 2
        height: scene.height + overscan * 2
        x: -overscan - (scene.parallax ? scene.parX : 0) * 14
        y: -overscan - (scene.parallax ? scene.parY : 0) * 14
        transformOrigin: Item.Center
        opacity: wpFx.visible ? scene.stage(0.0, 0.6) : 0

        property real kb: 1.0
        scale: kb
        SequentialAnimation on kb {
            running: scene.kenBurns
            alwaysRunToEnd: true
            loops: Animation.Infinite
            NumberAnimation { from: 1.0; to: 1.04; duration: 26000; easing.type: Easing.InOutSine }
            NumberAnimation { from: 1.04; to: 1.0; duration: 26000; easing.type: Easing.InOutSine }
        }

        Image {
            id: wp
            anchors.fill: parent
            source: scene.ctl.wallpaperUrl
            fillMode: scene.fillMode === "fit" ? Image.PreserveAspectFit
                    : scene.fillMode === "stretch" ? Image.Stretch : Image.PreserveAspectCrop
            asynchronous: true
            visible: false
        }
        MultiEffect {
            id: wpFx
            anchors.fill: parent
            source: wp
            blurEnabled: !ReliefState.effects && scene.cfg("blurStrength") > 0
            // Pixel тримає шпалери чіткішими; повний блюр — коли відкрито ввід пароля
            blur: scene.cfg("blurStrength") * (scene.open ? 1.0 : 0.45)
            blurMax: scene.cfg("blurRadius")
            visible: wp.status === Image.Ready
            Behavior on blur { NumberAnimation { duration: M3.durMed * 1.5 } }
        }
    }

    // вуаль: легка зверху (під годинником), густіша знизу (під полем пароля)
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(M3.surface.r, M3.surface.g, M3.surface.b,
                       wp.status === Image.Ready ? scene.cfg("scrimOpacity") * 0.55 : 0.92)
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0;  color: Qt.rgba(M3.surface.r, M3.surface.g, M3.surface.b, 0.55) }
            GradientStop { position: 0.35; color: "transparent" }
            GradientStop { position: 0.60; color: "transparent" }
            GradientStop { position: 1.0;  color: Qt.rgba(M3.surface.r, M3.surface.g, M3.surface.b, scene.open ? 0.82 : 0.62) }
        }
    }

    // плаваючі фігури
    Repeater {
        model: scene.floatingShapes ? scene.ctl.floaters : []
        delegate: Item {
            required property var modelData
            anchors.fill: parent
            readonly property real baseX: scene.width * modelData.x - modelData.size / 2
            readonly property real baseY: scene.height * modelData.y - modelData.size / 2
            ExpressiveDot {
                x: parent.baseX; y: parent.baseY
                dotSize: modelData.size * scene.k
                shape: modelData.shape
                dotColor: M3.primary
                opacity: 0.06
                SequentialAnimation on x {
                    loops: Animation.Infinite
                    NumberAnimation { from: parent.baseX - scene.width * modelData.ax; to: parent.baseX + scene.width * modelData.ax; duration: modelData.dur; easing.type: Easing.InOutSine }
                    NumberAnimation { from: parent.baseX + scene.width * modelData.ax; to: parent.baseX - scene.width * modelData.ax; duration: modelData.dur; easing.type: Easing.InOutSine }
                }
                SequentialAnimation on rotation {
                    loops: Animation.Infinite
                    NumberAnimation { from: 0; to: 360; duration: modelData.dur * 4 }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        enabled: scene.interactive
        hoverEnabled: true
        onClicked: {
            if (scene.open && scene.ctl.passText.length === 0 && !scene.ctl.statusWorking) scene.userOpen = false
            else scene.userOpen = true
            scene.focusInput()
        }
        onPositionChanged: { scene.parX = (mouseX / width - 0.5) * 2; scene.parY = (mouseY / height - 0.5) * 2 }
        onExited: { scene.parX = 0; scene.parY = 0 }
    }

    // ================================================== підказка «свайп вгору»
    Column {
        id: hint
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 22 * scene.k
        spacing: 8 * scene.k
        opacity: scene.stage(0.5, 0.4) * (1 - scene.reveal)
        visible: opacity > 0.01
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "keyboard_arrow_up"
            color: M3.m3OnSurfaceVariant
            font { family: "Material Symbols Rounded"; pixelSize: 26 * scene.k }
            SequentialAnimation on y {
                running: scene.interactive && hint.visible
                loops: Animation.Infinite
                NumberAnimation { to: -5; duration: 900; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0;  duration: 900; easing.type: Easing.InOutSine }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Lang.t("lock.enter")
            color: M3.m3OnSurfaceVariant
            font { family: M3.fontFamily; pixelSize: Math.round(14 * scene.k); weight: Font.Medium; letterSpacing: 0.3 }
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 124 * scene.k; height: 4 * scene.k; radius: height / 2
            color: M3.m3OnSurface
            opacity: 0.75
        }
    }

    // ================================================== віджети
    // ── годинник ──
    LockWidget {
        id: wClock
        host: scene
        wid: "clock"
        opacity: scene.stage(0.0, 0.5) * scene.dim

        Item {
            id: clk
            readonly property real bigPx: scene.clockPx * 1.3
            readonly property real smallPx: scene.clockPx * 0.5
            readonly property bool solid: scene.clockStyle === "solid"
            readonly property color tint: wClock.shaped ? wClock.fg : M3.primary
            readonly property real bigW: solid ? bigOne.implicitWidth : Math.max(bigHh.implicitWidth, bigMm.implicitWidth)
            readonly property real bigH: solid ? bigOne.implicitHeight : bigPx * 1.72

            width: scene.compact ? smallTxt.implicitWidth : bigW
            height: scene.compact ? smallTxt.implicitHeight : bigH
            Behavior on width { NumberAnimation { duration: M3.durMed * 1.3; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: M3.durMed * 1.3; easing.type: Easing.OutCubic } }

            // великий
            Item {
                anchors.centerIn: parent
                width: clk.bigW; height: clk.bigH
                opacity: scene.compact ? 0 : 1
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: M3.durMed } }

                Text {
                    id: bigOne
                    visible: clk.solid
                    text: Qt.formatDateTime(scene.now, scene.clock24h ? "HH:mm" : "hh:mm")
                    color: clk.tint
                    font { family: M3.clockFamily; pixelSize: Math.round(clk.bigPx * 0.8); weight: scene.pxWeight }
                }
                // Pixel «Dynamic»: дві щільні лінії однієї барви
                Text {
                    id: bigHh
                    visible: !clk.solid
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: -clk.bigPx * 0.12
                    text: Qt.formatDateTime(scene.now, scene.clock24h ? "HH" : "hh")
                    color: clk.tint
                    font { family: M3.clockFamily; pixelSize: Math.round(clk.bigPx); weight: scene.pxWeight }
                }
                Text {
                    id: bigMm
                    visible: !clk.solid
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: clk.bigPx * 0.74
                    text: Qt.formatDateTime(scene.now, "mm")
                    color: clk.tint
                    font { family: M3.clockFamily; pixelSize: Math.round(clk.bigPx); weight: scene.pxWeight }
                }
            }
            // компактний
            Text {
                id: smallTxt
                anchors.centerIn: parent
                opacity: scene.compact ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: M3.durMed } }
                text: Qt.formatDateTime(scene.now, scene.clock24h ? "HH:mm" : "hh:mm")
                color: clk.tint
                font { family: M3.clockFamily; pixelSize: Math.round(clk.smallPx); weight: scene.pxWeight }
            }
        }
    }

    // ── привітання / дата ──
    LockWidget {
        id: wDate
        host: scene
        wid: "date"
        shown: scene.showDate || scene.showGreeting
        opacity: scene.stage(0.1, 0.5) * scene.dim

        Column {
            spacing: 2 * scene.k
            Text {
                visible: scene.showGreeting && !scene.compact
                anchors.horizontalCenter: parent.horizontalCenter
                text: scene.ctl.greeting
                color: wDate.shaped ? wDate.fg : M3.m3OnSurfaceVariant
                font { family: M3.fontFamily; pixelSize: Math.round(16 * scene.k); weight: Font.Medium; letterSpacing: 0.4 }
            }
            Text {
                visible: scene.showDate
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(scene.now, "ddd, d MMM")
                color: wDate.shaped ? wDate.fg : M3.m3OnSurface
                font { family: M3.fontFamily; pixelSize: Math.round((scene.compact ? 20 : 26) * scene.k); weight: Font.Medium }
            }
        }
    }

    // ── погода ──
    LockWidget {
        id: wWeather
        host: scene
        wid: "weather"
        shown: scene.weatherWidget
        opacity: scene.stage(0.2, 0.5) * scene.dim

        Row {
            spacing: 6 * scene.k
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: WeatherService.iconGlyph
                color: wWeather.shaped ? wWeather.fg : M3.m3OnSurface
                font { family: Theme.type.icons; pixelSize: Math.round((scene.compact ? 18 : 26) * scene.k) }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: isNaN(WeatherService.temperatureC) ? "—" : Math.round(WeatherService.temperatureC) + "°"
                color: wWeather.shaped ? wWeather.fg : M3.m3OnSurface
                font { family: M3.fontFamily; pixelSize: Math.round((scene.compact ? 18 : 26) * scene.k); weight: Font.Medium }
            }
        }
    }

    // ── «зараз грає» ──
    LockWidget {
        id: wMedia
        host: scene
        wid: "media"
        shown: scene.mediaWidget && (MediaService.has || scene.editable)
        opacity: scene.stage(0.2, 0.5) * scene.dim

        Rectangle {
            id: mediaCard
            width: Math.min(400 * scene.k, scene.width - 48)
            height: 88 * scene.k
            radius: 28 * scene.k
            color: wMedia.shaped ? "transparent"
                 : Qt.rgba(M3.surfaceContainerHigh.r, M3.surfaceContainerHigh.g, M3.surfaceContainerHigh.b, 0.86)

            Item {
                id: art
                anchors.left: parent.left
                anchors.leftMargin: 16 * scene.k
                anchors.verticalCenter: parent.verticalCenter
                width: 56 * scene.k; height: width
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: artMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }
                Rectangle { anchors.fill: parent; color: M3.secondaryContainer }
                Text {
                    anchors.centerIn: parent
                    visible: artImg.status !== Image.Ready
                    text: MediaService.playing ? "graphic_eq" : "music_note"
                    color: M3.m3OnSecondaryContainer
                    font { family: "Material Symbols Rounded"; pixelSize: 26 * scene.k }
                }
                Image {
                    id: artImg
                    anchors.fill: parent
                    source: MediaService.artUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }
            Item {
                id: artMask
                width: art.width; height: art.height
                visible: false
                layer.enabled: true
                Rectangle { anchors.fill: parent; radius: 16 * scene.k }
            }

            Column {
                anchors.left: art.right
                anchors.leftMargin: 14 * scene.k
                anchors.right: mediaControls.left
                anchors.rightMargin: 8 * scene.k
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2 * scene.k
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: MediaService.has ? (MediaService.title || "—") : "—"
                    color: wMedia.shaped ? wMedia.fg : M3.m3OnSurface
                    font { family: M3.fontFamily; pixelSize: Math.round(17 * scene.k); weight: Font.DemiBold }
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: MediaService.artist
                    color: wMedia.shaped ? wMedia.fg : M3.m3OnSurfaceVariant
                    font { family: M3.fontFamily; pixelSize: Math.round(14 * scene.k) }
                }
            }

            Row {
                id: mediaControls
                anchors.right: parent.right
                anchors.rightMargin: 14 * scene.k
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4 * scene.k
                Repeater {
                    model: [
                        { glyph: "skip_previous", act: "prev" },
                        { glyph: "play_arrow", act: "toggle" },
                        { glyph: "skip_next", act: "next" }
                    ]
                    delegate: Rectangle {
                        id: mb
                        required property var modelData
                        readonly property bool main: modelData.act === "toggle"
                        width: (main ? 44 : 34) * scene.k; height: width
                        radius: mbMa.pressed ? 12 * scene.k : width / 2
                        color: main ? (mbMa.pressed ? Qt.darker(M3.primary, 1.15) : M3.primary)
                                    : (mbMa.containsMouse ? M3.hoverOf(M3.m3OnSurface) : "transparent")
                        Behavior on radius { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Text {
                            anchors.centerIn: parent
                            text: mb.main ? (MediaService.playing ? "pause" : "play_arrow") : mb.modelData.glyph
                            color: mb.main ? M3.m3OnPrimary : (wMedia.shaped ? wMedia.fg : M3.m3OnSurface)
                            font { family: "Material Symbols Rounded"; pixelSize: (mb.main ? 26 : 22) * scene.k }
                        }
                        MouseArea {
                            id: mbMa
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: scene.interactive
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (mb.modelData.act === "toggle") MediaService.togglePlay()
                                else if (mb.modelData.act === "prev") MediaService.previous()
                                else MediaService.next()
                            }
                        }
                    }
                }
            }
        }
    }

    // ── сповіщення на локскріні ──
    LockWidget {
        id: wNotif
        host: scene
        wid: "notif"
        shown: scene.notifShown
        opacity: scene.stage(0.3, 0.4) * scene.dim

        LockNotifWidget {
            host: scene
            shaped: wNotif.shaped
            shapeFg: wNotif.fg
        }
    }

    // ── профіль: Face ID / аватар + ім'я ──
    LockWidget {
        id: wUser
        host: scene
        wid: "user"
        opacity: scene.stage(0.25, 0.4) * scene.reveal
        transform: Translate { y: (1 - scene.reveal) * 28 * scene.k }

        Column {
            spacing: M3.s8

            Item {
                id: slot
                anchors.horizontalCenter: parent.horizontalCenter
                width: 92 * scene.k; height: width

                FaceIdMark {
                    anchors.centerIn: parent
                    visible: scene.faceShown
                    size: parent.width
                    mode: scene.ctl.faceState
                    onClicked: scene.ctl.retryFace()
                }
                Item {
                    anchors.fill: parent
                    visible: !scene.faceShown
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width; height: width
                        radius: width / 2
                        color: M3.primaryContainer
                        Text {
                            anchors.centerIn: parent
                            text: scene.user.substring(0, 1).toUpperCase()
                            color: M3.m3OnPrimaryContainer
                            font { family: M3.fontFamily; pixelSize: Math.round(parent.width * 0.46); weight: Font.DemiBold }
                        }
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: scene.showUser
                text: scene.user
                color: wUser.fg
                font { family: M3.fontFamily; pixelSize: Math.round(20 * scene.k); weight: Font.Medium }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: scene.faceShown
                text: scene.ctl.faceLabel
                color: scene.ctl.faceState === "fail" ? M3.error : scene.ctl.faceState === "ok" ? M3.primary : (wUser.shaped ? wUser.fg : M3.m3OnSurfaceVariant)
                font: M3.labelLarge
            }
        }
    }

    // ── пароль + статус ──
    LockWidget {
        id: wPass
        host: scene
        wid: "password"
        shapeable: false
        opacity: scene.stage(0.5, 0.4) * scene.reveal
        transform: Translate { y: (1 - scene.reveal) * 28 * scene.k }

        Column {
            spacing: M3.s8

            Rectangle {
                id: pill
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(360 * scene.k, scene.width - 48)
                height: 58 * scene.k
                radius: height / 2
                clip: true
                color: passField.activeFocus
                     ? Qt.rgba(M3.surfaceContainerHighest.r, M3.surfaceContainerHighest.g, M3.surfaceContainerHighest.b, 0.94)
                     : Qt.rgba(M3.surfaceContainer.r, M3.surfaceContainer.g, M3.surfaceContainer.b, 0.82)
                border.width: passField.activeFocus ? 2 : 1
                border.color: scene.ctl.statusError ? M3.error : (passField.activeFocus ? M3.primary : M3.outlineVariant)
                Behavior on border.color { ColorAnimation { duration: M3.durFast } }
                Behavior on color { ColorAnimation { duration: M3.durFast } }

                SequentialAnimation {
                    id: pillShake
                    NumberAnimation { target: pill; property: "anchors.horizontalCenterOffset"; to: -10; duration: 45 }
                    NumberAnimation { target: pill; property: "anchors.horizontalCenterOffset"; to: 10; duration: 60 }
                    NumberAnimation { target: pill; property: "anchors.horizontalCenterOffset"; to: -6; duration: 50 }
                    NumberAnimation { target: pill; property: "anchors.horizontalCenterOffset"; to: 6; duration: 50 }
                    NumberAnimation { target: pill; property: "anchors.horizontalCenterOffset"; to: 0; duration: 60 }
                }
                Rectangle {
                    id: errHalo
                    anchors.fill: parent
                    radius: parent.radius
                    color: "transparent"
                    border.width: 3
                    border.color: M3.error
                    opacity: 0
                    SequentialAnimation {
                        id: errFlash
                        NumberAnimation { target: errHalo; property: "opacity"; to: 0.9; duration: 90 }
                        NumberAnimation { target: errHalo; property: "opacity"; to: 0.0; duration: 420 }
                    }
                }

                TextInput {
                    id: passField
                    anchors.fill: parent
                    anchors.leftMargin: 56 * scene.k
                    anchors.rightMargin: 56 * scene.k
                    verticalAlignment: TextInput.AlignVCenter
                    horizontalAlignment: TextInput.AlignHCenter
                    echoMode: (scene.passStyle === "text" && !scene.ctl.showPassword) ? TextInput.Password : TextInput.Normal
                    color: (scene.ctl.showPassword || scene.passStyle === "text") ? M3.m3OnSurface : "transparent"
                    selectedTextColor: "transparent"
                    selectionColor: "transparent"
                    cursorVisible: scene.ctl.showPassword
                    selectByMouse: scene.ctl.showPassword
                    font { family: M3.fontFamily; pixelSize: 18; weight: Font.Medium; letterSpacing: (scene.ctl.showPassword || scene.passStyle === "text") ? 0 : 4 }
                    focus: true
                    text: scene.ctl.passText
                    onTextChanged: if (text !== scene.ctl.passText) scene.ctl.passText = text
                    onAccepted: { scene.userOpen = true; scene.ctl.tryUnlock() }
                    Keys.onPressed: ev => {
                        if (!scene.preview && scene.ctl.devKeys && scene.ctl.devKeys.handle(ev)) { ev.accepted = true; return }
                        // будь-яка інша клавіша «піднімає» ввід (як свайп вгору)
                        if (scene.interactive && ev.key !== Qt.Key_Escape) scene.userOpen = true
                    }
                    Keys.onEscapePressed: {
                        if (scene.ctl.passText.length > 0) { scene.ctl.passText = ""; text = "" }
                        else scene.userOpen = false
                    }
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 10
                    visible: !scene.ctl.showPassword && scene.passStyle !== "text"
                    Repeater {
                        model: scene.passStyle === "dots" ? passField.text.length : 0
                        delegate: Rectangle {
                            required property int index
                            width: index === passField.text.length - 1 ? 14 : 12; height: width; radius: width / 2
                            color: index === passField.text.length - 1 ? M3.primary : M3.m3OnSurfaceVariant
                            scale: 0
                            NumberAnimation on scale { from: 0; to: 1; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
                        }
                    }
                    Repeater {
                        model: scene.passStyle === "shapes" ? passField.text.length : 0
                        delegate: ExpressiveDot {
                            required property int index
                            readonly property bool newest: index === passField.text.length - 1
                            readonly property int seed: {
                                var h = (index + 1) * 2654435761
                                h = (h ^ (h >>> 13)) >>> 0
                                h = (h * 2246822519) >>> 0
                                h = (h ^ (h >>> 11)) >>> 0
                                return h
                            }
                            shape: scene.ctl.dotCatalog[seed % scene.ctl.dotCatalog.length]
                            dotSize: newest ? 17 : 14
                            roundness: 0.75
                            spin: -Math.PI / 2
                            dotColor: newest ? M3.primary : M3.m3OnSurfaceVariant
                            Behavior on dotColor { ColorAnimation { duration: M3.durFast } }
                            Behavior on dotSize { NumberAnimation { duration: M3.durMed; easing.type: Easing.OutCubic } }
                            morph: 0.0
                            NumberAnimation on morph { from: 0.0; to: 1.0; duration: 340; easing.type: Easing.OutCubic }
                            scale: 0.0
                            NumberAnimation on scale { from: 0.0; to: 1.0; duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.7 }
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: scene.ctl.passText.length === 0
                    text: Lang.t("lock.enter")
                    color: M3.m3OnSurfaceVariant
                    font { family: M3.fontFamily; pixelSize: 15; weight: Font.Medium }
                }

                // показати / сховати
                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: 7 * scene.k
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44 * scene.k; height: width; radius: width / 2
                    color: eyeMa.containsMouse ? M3.hoverOf(M3.tertiary)
                         : (scene.ctl.showPassword ? M3.tertiaryContainer : "transparent")
                    Behavior on color { ColorAnimation { duration: M3.durFast } }
                    Text {
                        anchors.centerIn: parent
                        text: scene.ctl.showPassword ? "visibility_off" : "visibility"
                        color: M3.m3OnSurfaceVariant
                        font { family: "Material Symbols Rounded"; pixelSize: 20 }
                    }
                    MouseArea {
                        id: eyeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { scene.ctl.showPassword = !scene.ctl.showPassword; scene.focusInput() }
                    }
                }

                // круглий «→» як на Pixel
                Rectangle {
                    id: go
                    readonly property bool ready: scene.ctl.passText.length > 0 && !scene.ctl.statusWorking
                    anchors.right: parent.right
                    anchors.rightMargin: 7 * scene.k
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44 * scene.k; height: width
                    radius: goMa.pressed ? 14 * scene.k : width / 2
                    color: ready ? (goMa.pressed ? Qt.darker(M3.primary, 1.15) : M3.primary) : M3.secondaryContainer
                    opacity: ready ? 1.0 : 0.6
                    Behavior on color { ColorAnimation { duration: M3.durFast } }
                    Behavior on opacity { NumberAnimation { duration: M3.durFast } }
                    Behavior on radius { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    Text {
                        anchors.centerIn: parent
                        text: scene.ctl.statusWorking ? "progress_activity" : "arrow_forward"
                        color: go.ready ? M3.m3OnPrimary : M3.m3OnSecondaryContainer
                        font { family: "Material Symbols Rounded"; pixelSize: 22 }
                        SequentialAnimation on rotation {
                            running: scene.ctl.statusWorking
                            loops: Animation.Infinite
                            NumberAnimation { from: 0; to: 360; duration: 1400 }
                        }
                    }
                    MouseArea {
                        id: goMa
                        anchors.fill: parent
                        enabled: scene.interactive
                        cursorShape: go.ready ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: { scene.ctl.tryUnlock(); scene.focusInput() }
                    }
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: M3.s8
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: scene.ctl.statusWorking ? "progress_activity" : scene.ctl.statusError ? "error" : "lock"
                    color: scene.ctl.statusWorking ? M3.primary : scene.ctl.statusError ? M3.error : M3.m3OnSurfaceVariant
                    font { family: "Material Symbols Rounded"; pixelSize: 16 }
                    SequentialAnimation on rotation {
                        running: scene.ctl.statusWorking
                        loops: Animation.Infinite
                        NumberAnimation { from: 0; to: 360; duration: 1400 }
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: scene.ctl.statusWorking ? Lang.t("lock.auth")
                        : scene.ctl.statusError ? Lang.t("lock.wrong").replace("{n}", scene.ctl.errorCount)
                        : Lang.t("lock.locked")
                    color: scene.ctl.statusWorking ? M3.primary : scene.ctl.statusError ? M3.error : M3.m3OnSurfaceVariant
                    font: M3.labelMedium
                }
            }
        }
    }

    // ── живлення ──
    LockWidget {
        id: wPower
        host: scene
        wid: "power"
        shapeable: false
        shown: scene.powerButtons
        opacity: scene.stage(0.7, 0.3)

        Row {
            spacing: 10 * scene.k
            Repeater {
                model: [
                    { glyph: "bedtime",            cmd: ["systemctl", "suspend"],  err: false },
                    { glyph: "restart_alt",        cmd: ["systemctl", "reboot"],   err: false },
                    { glyph: "power_settings_new", cmd: ["systemctl", "poweroff"], err: true  }
                ]
                delegate: Rectangle {
                    id: pb
                    required property var modelData
                    readonly property color base: modelData.err ? M3.errorContainer : M3.surfaceContainerHigh
                    width: 52 * scene.k; height: width
                    radius: pMa.pressed ? 16 * scene.k : width / 2
                    color: pMa.pressed ? M3.pressedOf(base) : pMa.containsMouse ? M3.hoverOf(base) : Qt.rgba(base.r, base.g, base.b, 0.88)
                    Behavior on radius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: M3.durFast } }
                    Text {
                        anchors.centerIn: parent
                        text: pb.modelData.glyph
                        color: pb.modelData.err ? M3.error : M3.m3OnSurface
                        font { family: "Material Symbols Rounded"; pixelSize: 22 * scene.k }
                    }
                    MouseArea {
                        id: pMa
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: scene.interactive
                        cursorShape: Qt.PointingHandCursor
                        onClicked: scene.ctl.powerExec = pb.modelData.cmd
                    }
                }
            }
        }
    }
}
