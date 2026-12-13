import "root:/states"
import QtQuick
import QtQuick.Effects
import Quickshell
import "root:/theme"
import "root:/settings"
import "root:/services"
import "material"

// LockPixel — локскрін у стилі Pixel (Android 14/15):
//   • величезний двоколірний годинник, стовпчиком (годинник — onSurface, хвилини — primary)
//   • «At a glance»: дата · погода, під ним картка плеєра й сповіщення
//   • замок угорі по центру (струшується при помилці, відкривається при успіху)
//   • знизу — підказка «свайп вгору»; будь-яка клавіша / клік піднімає «bouncer»:
//     плаваюча картка з аватаром / Face ID, полем пароля й круглою кнопкою «→»
//   • Esc / клік повз картку ховає bouncer, якщо поле порожнє
// Стан і дії — з LockScreen.qml (ctl). Налаштування — Settings → Локскрін (layout:
// center → годинник по центру, left → вліво, як на Pixel 14).
Item {
    id: scene

    required property var ctl
    property bool preview: false                 // живий прев'ю в Settings (без фокусу / анімацій входу)
    property bool editable: false                // сумісність з LockPreview; Pixel-розкладка фіксована
    readonly property string widgetsKey: "widgets"
    readonly property string selectedId: ""
    function select(id) {}
    function saveWidget(id, props) {}

    // ── кастомізація (Settings → Локскрін) ───────────────
    function cfg(key) { return Settings.get("lockscreen", key) }
    readonly property bool leftAlign: cfg("layout") === "left"
    readonly property string clockStyle: cfg("clockStyle")
    readonly property int clockWeight: cfg("clockWeight")
    readonly property real clockPx: cfg("clockSize") * k
    readonly property bool clock24h: cfg("clock24h") !== false
    readonly property bool showDate: cfg("showDate") !== false
    readonly property bool showGreeting: cfg("greeting") !== false
    readonly property bool showUser: cfg("showUser") !== false
    readonly property bool weatherWidget: cfg("weatherWidget") === true
    readonly property bool mediaWidget: cfg("mediaWidget") === true
    readonly property string passStyle: cfg("passwordStyle")
    readonly property bool powerButtons: cfg("powerButtons") !== false
    readonly property bool kenBurns: cfg("kenBurns") !== false && !preview
    readonly property bool parallax: cfg("parallax") !== false && !preview
    readonly property string fillMode: cfg("fillMode")
    readonly property bool notifShown: scene.editable || (String(cfg("notifMode") || "count") !== "off"
                                                          && NotificationService.count > 0)

    // є сповіщення → годинник стискається (як на Pixel); у редакторі / прев'ю — завжди великий
    readonly property bool compact: !editable && notifShown && NotificationService.count > 0
    // цифри Pixel ніколи не «волосинкові»: тонкі значення з налаштувань підтягуємо до 500+
    readonly property int pxWeight: Math.max(clockWeight, 500)
    readonly property real k: Math.max(0.75, height / 1080)
    readonly property real margin: 72 * k
    readonly property bool faceShown: scene.ctl.faceEnabled === true && scene.ctl.faceEnrolled === true
    readonly property string user: Quickshell.env("USER") || "user"

    // ── стан ─────────────────────────────────────────────
    property real intro: 0
    property real parX: 0
    property real parY: 0
    property var now: new Date()
    property bool userOpen: false                // bouncer відкрито кліком / клавішею
    property bool unlocked: false                // успішний вхід → відкритий замок
    readonly property bool open: !preview && (userOpen || scene.ctl.passText.length > 0
                                              || scene.ctl.statusWorking || scene.ctl.statusError)
    property real dim: open ? 0.22 : 1.0
    Behavior on dim { NumberAnimation { duration: M3.durMed; easing.type: Easing.OutCubic } }

    function clamp01(v) { return v < 0 ? 0 : (v > 1 ? 1 : v) }
    function stage(from, span) { return clamp01((intro - from) / span) }
    function focusInput() { if (!preview) passField.forceActiveFocus() }
    function ax(w) { return scene.leftAlign ? 0 : Math.round((glance.width - w) / 2) }

    Keys.onPressed: ev => { if (!scene.preview && scene.ctl.devKeys) scene.ctl.devKeys.handle(ev) }

    LockDevBadge { ctl: scene.ctl; anchors.left: parent.left; anchors.top: parent.top; anchors.margins: 24 * scene.k }

    Component.onCompleted: {
        if (preview) { intro = 1; return }
        focusInput(); introAnim.start()
    }
    NumberAnimation { id: introAnim; target: scene; property: "intro"; from: 0; to: 1; duration: 1100; easing.type: Easing.OutCubic }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: scene.now = new Date() }

    Connections {
        target: scene.ctl
        function onShakeTickChanged() { lockShake.restart(); pillShake.restart(); errFlash.restart() }
        function onSuccessTickChanged() { scene.unlocked = true }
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
            // Pixel тримає шпалери чіткішими, ніж M3-сцена: блюр лише відкритого bouncer
            blur: scene.cfg("blurStrength") * (scene.open ? 1.0 : 0.45)
            blurMax: scene.cfg("blurRadius")
            visible: wp.status === Image.Ready
            Behavior on blur { NumberAnimation { duration: M3.durMed * 1.5 } }
        }
    }

    // вуаль: легка зверху (під годинником) і густіша знизу (під bouncer)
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
            GradientStop { position: 0.65; color: "transparent" }
            GradientStop { position: 1.0;  color: Qt.rgba(M3.surface.r, M3.surface.g, M3.surface.b, scene.open ? 0.82 : 0.62) }
        }
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        enabled: !scene.preview
        hoverEnabled: true
        onClicked: {
            if (scene.open && scene.ctl.passText.length === 0 && !scene.ctl.statusWorking) scene.userOpen = false
            else scene.userOpen = true
            scene.focusInput()
        }
        onPositionChanged: { scene.parX = (mouseX / width - 0.5) * 2; scene.parY = (mouseY / height - 0.5) * 2 }
        onExited: { scene.parX = 0; scene.parY = 0 }
    }

    // ================================================== замок угорі
    Item {
        id: lockIcon
        anchors.horizontalCenter: parent.horizontalCenter
        y: 34 * scene.k
        width: 44 * scene.k; height: width
        opacity: scene.stage(0.0, 0.4)

        SequentialAnimation {
            id: lockShake
            NumberAnimation { target: lockIcon; property: "anchors.horizontalCenterOffset"; to: -9; duration: 45 }
            NumberAnimation { target: lockIcon; property: "anchors.horizontalCenterOffset"; to: 9; duration: 60 }
            NumberAnimation { target: lockIcon; property: "anchors.horizontalCenterOffset"; to: -5; duration: 50 }
            NumberAnimation { target: lockIcon; property: "anchors.horizontalCenterOffset"; to: 0; duration: 60 }
        }
        Text {
            anchors.centerIn: parent
            text: scene.unlocked ? "lock_open" : "lock"
            color: scene.ctl.statusError ? M3.error : M3.m3OnSurface
            font { family: "Material Symbols Rounded"; pixelSize: 28 * scene.k }
            Behavior on color { ColorAnimation { duration: M3.durFast } }
            SequentialAnimation on opacity {
                running: scene.ctl.statusWorking
                loops: Animation.Infinite
                NumberAnimation { to: 0.35; duration: 500; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0;  duration: 500; easing.type: Easing.InOutSine }
            }
        }
    }

    // ================================================== годинник + glance + картки
    Column {
        id: glance
        x: scene.margin
        y: Math.round(scene.height * 0.085) + (1 - scene.stage(0.0, 0.6)) * 24 * scene.k
        width: scene.width - scene.margin * 2
        spacing: 10 * scene.k
        opacity: scene.stage(0.0, 0.6) * scene.dim
        scale: scene.open ? 0.94 : 1.0
        transformOrigin: scene.leftAlign ? Item.TopLeft : Item.Top
        Behavior on scale { NumberAnimation { duration: M3.durMed; easing.type: Easing.OutCubic } }

        // ── шапка: великий годинник; зі сповіщеннями стискається, а дата/погода — праворуч від нього ──
        Item {
            id: head
            readonly property real bigPx: scene.clockPx * 1.3
            readonly property real smallPx: scene.clockPx * 0.5
            readonly property string dateStr: Qt.formatDateTime(scene.now, "ddd, d MMM")
            readonly property string tempStr: isNaN(WeatherService.temperatureC) ? "—" : Math.round(WeatherService.temperatureC) + "°"
            width: parent.width
            height: scene.compact ? smallBox.height : bigBox.height
            Behavior on height { NumberAnimation { duration: M3.durMed * 1.3; easing.type: Easing.OutCubic } }

            // ─ великий (за замовчуванням) ─
            Column {
                id: bigBox
                width: Math.max(bigClock.width, bigGlance.implicitWidth)
                x: scene.leftAlign ? 0 : Math.round((head.width - width) / 2)
                spacing: 8 * scene.k
                opacity: scene.compact ? 0 : 1
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: M3.durMed } }

                Item {
                    id: bigClock
                    x: scene.leftAlign ? 0 : Math.round((bigBox.width - width) / 2)
                    width: scene.clockStyle === "solid" ? bigOne.implicitWidth : Math.max(bigHh.implicitWidth, bigMm.implicitWidth)
                    height: scene.clockStyle === "solid" ? bigOne.implicitHeight : head.bigPx * 1.72

                    Text {
                        id: bigOne
                        visible: scene.clockStyle === "solid"
                        text: Qt.formatDateTime(scene.now, scene.clock24h ? "HH:mm" : "hh:mm")
                        color: M3.primary
                        font { family: M3.clockFamily; pixelSize: Math.round(head.bigPx * 0.8); weight: scene.pxWeight }
                    }
                    // Pixel «Dynamic»: дві щільні лінії однієї барви
                    Text {
                        id: bigHh
                        visible: scene.clockStyle !== "solid"
                        text: Qt.formatDateTime(scene.now, scene.clock24h ? "HH" : "hh")
                        color: M3.primary
                        font { family: M3.clockFamily; pixelSize: Math.round(head.bigPx); weight: scene.pxWeight }
                        y: -head.bigPx * 0.12
                    }
                    Text {
                        id: bigMm
                        visible: scene.clockStyle !== "solid"
                        text: Qt.formatDateTime(scene.now, "mm")
                        color: M3.primary
                        font { family: M3.clockFamily; pixelSize: Math.round(head.bigPx); weight: scene.pxWeight }
                        y: head.bigPx * 0.74
                    }
                }

                Column {
                    id: bigGlance
                    x: scene.leftAlign ? 0 : Math.round((bigBox.width - width) / 2)
                    visible: scene.showDate || scene.showGreeting || scene.weatherWidget
                    spacing: 2 * scene.k
                    Text {
                        visible: scene.showGreeting
                        x: scene.leftAlign ? 0 : Math.round((bigGlance.width - width) / 2)
                        text: scene.ctl.greeting
                        color: M3.m3OnSurfaceVariant
                        font { family: M3.fontFamily; pixelSize: Math.round(16 * scene.k); weight: Font.Medium; letterSpacing: 0.4 }
                    }
                    Row {
                        spacing: 10 * scene.k
                        visible: scene.showDate || scene.weatherWidget
                        Text {
                            visible: scene.showDate
                            anchors.verticalCenter: parent.verticalCenter
                            text: head.dateStr
                            color: M3.m3OnSurface
                            font { family: M3.fontFamily; pixelSize: Math.round(26 * scene.k); weight: Font.Medium }
                        }
                        Text {
                            visible: scene.showDate && scene.weatherWidget
                            anchors.verticalCenter: parent.verticalCenter
                            text: "•"
                            color: M3.m3OnSurfaceVariant
                            font { family: M3.fontFamily; pixelSize: Math.round(20 * scene.k) }
                        }
                        Row {
                            visible: scene.weatherWidget
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6 * scene.k
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: WeatherService.iconGlyph
                                color: M3.m3OnSurface
                                font { family: Theme.type.icons; pixelSize: Math.round(26 * scene.k) }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: head.tempStr
                                color: M3.m3OnSurface
                                font { family: M3.fontFamily; pixelSize: Math.round(26 * scene.k); weight: Font.Medium }
                            }
                        }
                    }
                }
            }

            // ─ компактний: «10:45 | дата / погода» ─
            Row {
                id: smallBox
                x: scene.leftAlign ? 0 : Math.round((head.width - width) / 2)
                spacing: 22 * scene.k
                opacity: scene.compact ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: M3.durMed } }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatDateTime(scene.now, scene.clock24h ? "HH:mm" : "hh:mm")
                    color: M3.primary
                    font { family: M3.clockFamily; pixelSize: Math.round(head.smallPx); weight: scene.pxWeight }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: scene.showDate || scene.weatherWidget
                    spacing: 2 * scene.k
                    Text {
                        visible: scene.showDate
                        text: head.dateStr
                        color: M3.m3OnSurface
                        font { family: M3.fontFamily; pixelSize: Math.round(20 * scene.k); weight: Font.Medium }
                    }
                    Row {
                        visible: scene.weatherWidget
                        spacing: 6 * scene.k
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: WeatherService.iconGlyph
                            color: M3.m3OnSurfaceVariant
                            font { family: Theme.type.icons; pixelSize: Math.round(18 * scene.k) }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: head.tempStr
                            color: M3.m3OnSurfaceVariant
                            font { family: M3.fontFamily; pixelSize: Math.round(18 * scene.k); weight: Font.Medium }
                        }
                    }
                }
            }
        }

        Item { width: 1; height: 14 * scene.k; visible: mediaCard.visible || notif.visible }

        // ── плеєр ──
        Rectangle {
            id: mediaCard
            x: scene.ax(width)
            visible: scene.mediaWidget && (MediaService.has || scene.editable)
            width: Math.min(400 * scene.k, scene.width - scene.margin * 2)
            height: 88 * scene.k
            radius: 28 * scene.k
            color: Qt.rgba(M3.surfaceContainerHigh.r, M3.surfaceContainerHigh.g, M3.surfaceContainerHigh.b, 0.86)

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
                    color: M3.m3OnSurface
                    font { family: M3.fontFamily; pixelSize: Math.round(17 * scene.k); weight: Font.DemiBold }
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: MediaService.artist
                    color: M3.m3OnSurfaceVariant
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
                        { glyph: "play", act: "toggle" },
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
                            color: mb.main ? M3.m3OnPrimary : M3.m3OnSurface
                            font { family: "Material Symbols Rounded"; pixelSize: (mb.main ? 26 : 22) * scene.k }
                        }
                        MouseArea {
                            id: mbMa
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !scene.preview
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

        // ── сповіщення ──
        LockNotifWidget {
            id: notif
            x: scene.ax(width)
            visible: scene.notifShown
            host: scene
        }
    }

    // ================================================== низ: підказка «свайп вгору»
    Column {
        id: hint
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 22 * scene.k
        spacing: 10 * scene.k
        opacity: scene.stage(0.5, 0.4) * (scene.open ? 0 : 1)
        visible: opacity > 0.01
        Behavior on opacity { enabled: scene.intro >= 1; NumberAnimation { duration: M3.durMed } }

        FaceIdMark {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: scene.faceShown
            size: 64 * scene.k
            mode: scene.ctl.faceState
            onClicked: scene.ctl.retryFace()
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: scene.faceShown
            text: scene.ctl.faceLabel
            color: scene.ctl.faceState === "fail" ? M3.error : M3.m3OnSurfaceVariant
            font: M3.labelMedium
        }
        Text {
            id: chevron
            anchors.horizontalCenter: parent.horizontalCenter
            text: "keyboard_arrow_up"
            color: M3.m3OnSurfaceVariant
            font { family: "Material Symbols Rounded"; pixelSize: 26 * scene.k }
            SequentialAnimation on y {
                running: !scene.preview && hint.visible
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

    // ================================================== bouncer: пароль
    Rectangle {
        id: sheet
        readonly property real pad: 24 * scene.k
        width: Math.min(460 * scene.k, scene.width - 32)
        height: sheetCol.implicitHeight + pad * 2
        radius: 36 * scene.k
        x: Math.round((scene.width - width) / 2)
        y: scene.open ? scene.height - height - 28 * scene.k : scene.height + 40
        Behavior on y { NumberAnimation { duration: M3.durMed * 1.4; easing.type: Easing.OutCubic } }
        opacity: scene.stage(0.4, 0.4)
        color: Qt.rgba(M3.surfaceContainerHigh.r, M3.surfaceContainerHigh.g, M3.surfaceContainerHigh.b, 0.94)
        border.width: 1
        border.color: M3.outlineVariant

        MouseArea { anchors.fill: parent }          // кліки по картці не закривають її

        Column {
            id: sheetCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: sheet.pad }
            spacing: 14 * scene.k

            // профіль: Face ID / аватар
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 72 * scene.k; height: width

                FaceIdMark {
                    anchors.centerIn: parent
                    visible: scene.faceShown
                    size: parent.width
                    mode: scene.ctl.faceState
                    onClicked: scene.ctl.retryFace()
                }
                Rectangle {
                    anchors.centerIn: parent
                    visible: !scene.faceShown
                    width: parent.width; height: width; radius: width / 2
                    color: M3.primaryContainer
                    Text {
                        anchors.centerIn: parent
                        text: scene.user.substring(0, 1).toUpperCase()
                        color: M3.m3OnPrimaryContainer
                        font { family: M3.fontFamily; pixelSize: Math.round(parent.width * 0.46); weight: Font.DemiBold }
                    }
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: scene.showUser
                text: scene.user
                color: M3.m3OnSurface
                font { family: M3.fontFamily; pixelSize: Math.round(20 * scene.k); weight: Font.Medium }
            }

            // поле пароля
            Rectangle {
                id: pill
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                height: 60 * scene.k
                radius: height / 2
                clip: true
                color: Qt.rgba(M3.surfaceContainerHighest.r, M3.surfaceContainerHighest.g, M3.surfaceContainerHighest.b, 0.95)
                border.width: passField.activeFocus ? 2 : 1
                border.color: scene.ctl.statusError ? M3.error : (passField.activeFocus ? M3.primary : M3.outlineVariant)
                Behavior on border.color { ColorAnimation { duration: M3.durFast } }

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
                    anchors.rightMargin: 56 * scene.k + 40 * scene.k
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
                        // будь-яка інша клавіша «піднімає» bouncer (як свайп вгору)
                        if (ev.key !== Qt.Key_Escape) scene.userOpen = true
                    }
                    Keys.onEscapePressed: {
                        if (scene.ctl.passText.length > 0) { scene.ctl.passText = ""; text = "" }
                        else scene.userOpen = false
                    }
                }

                // індикатор введеного (dots / shapes)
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
                    font { family: M3.fontFamily; pixelSize: 16; weight: Font.Medium }
                }

                // показати / сховати
                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: 8 * scene.k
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
                        onClicked: { scene.ctl.showPassword = !scene.ctl.showPassword; passField.forceActiveFocus() }
                    }
                }

                // круглий «→» як на Pixel
                Rectangle {
                    id: go
                    readonly property bool ready: scene.ctl.passText.length > 0 && !scene.ctl.statusWorking
                    anchors.right: parent.right
                    anchors.rightMargin: 8 * scene.k
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44 * scene.k; height: width
                    radius: goMa.pressed ? 14 * scene.k : width / 2
                    color: ready ? (goMa.pressed ? Qt.darker(M3.primary, 1.15) : M3.primary)
                                 : M3.secondaryContainer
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
                        enabled: !scene.preview
                        cursorShape: go.ready ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: { scene.ctl.tryUnlock(); passField.forceActiveFocus() }
                    }
                }
            }

            // статус
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: M3.s8
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: scene.ctl.statusWorking ? "progress_activity" : scene.ctl.statusError ? "error" : "lock"
                    color: scene.ctl.statusWorking ? M3.primary : scene.ctl.statusError ? M3.error : M3.m3OnSurfaceVariant
                    font { family: "Material Symbols Rounded"; pixelSize: 16 }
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

    // ================================================== ярлики в кутах (як flashlight / camera на Pixel)
    Component {
        id: shortcutBtn
        Rectangle {
            id: pb
            required property var modelData
            readonly property color base: modelData.err ? M3.errorContainer : M3.surfaceContainerHigh
            width: 60 * scene.k; height: width
            radius: pMa.pressed ? 20 * scene.k : width / 2
            color: pMa.pressed ? M3.pressedOf(base) : pMa.containsMouse ? M3.hoverOf(base) : Qt.rgba(base.r, base.g, base.b, 0.88)
            Behavior on radius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: M3.durFast } }
            Text {
                anchors.centerIn: parent
                text: pb.modelData.glyph
                color: pb.modelData.err ? M3.error : M3.m3OnSurface
                font { family: "Material Symbols Rounded"; pixelSize: 26 * scene.k }
            }
            MouseArea {
                id: pMa
                anchors.fill: parent
                hoverEnabled: true
                enabled: !scene.preview
                cursorShape: Qt.PointingHandCursor
                onClicked: scene.ctl.powerExec = pb.modelData.cmd
            }
        }
    }
    Row {
        visible: scene.powerButtons
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 44 * scene.k
        anchors.bottomMargin: 44 * scene.k
        spacing: 12 * scene.k
        opacity: scene.stage(0.7, 0.3) * (scene.open ? 0.0 : 1.0)
        Behavior on opacity { enabled: scene.intro >= 1; NumberAnimation { duration: M3.durMed } }
        Repeater {
            model: [
                { glyph: "bedtime",     cmd: ["systemctl", "suspend"], err: false },
                { glyph: "restart_alt", cmd: ["systemctl", "reboot"],  err: false }
            ]
            delegate: shortcutBtn
        }
    }
    Row {
        visible: scene.powerButtons
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 44 * scene.k
        anchors.bottomMargin: 44 * scene.k
        opacity: scene.stage(0.7, 0.3) * (scene.open ? 0.0 : 1.0)
        Behavior on opacity { enabled: scene.intro >= 1; NumberAnimation { duration: M3.durMed } }
        Repeater {
            model: [ { glyph: "power_settings_new", cmd: ["systemctl", "poweroff"], err: true } ]
            delegate: shortcutBtn
        }
    }
}
