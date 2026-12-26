import "root:/states"
import "root:/theme"
import "root:/punktum"
import "root:/settings"
import "root:/services"
import QtQuick
import QtQuick.Effects
import Quickshell

// LockPunktum — сцена локскріну в дизайні "Punktum" (обидва варіанти: монохром і extended зі шпалер).
//   • розмите, знебарвлене шпалерне тло під вуаллю + напіврастрове поле з крапок, що йде за курсором
//   • великий dot-matrix годинник (Doto); під ним 60 крапок-секунд зі згасаючим «хвостом»
//   • пароль — капсула з крапками: літера запалює крапку; перевірка — хвиля; помилка — стрясання
//   • Face ID: значок / крапковий лоадер / галочка; клік — спробувати ще раз
//   • кнопки живлення — круглі, з крапковою фактурою
// Стан і дії беруться з LockScreen.qml (ctl): passText, tryUnlock(), statusWorking/Error, powerExec …
Item {
    id: scene

    required property var ctl
    property bool preview: false                  // живий прев'ю в Settings (без фокусу й анімації входу)
    property bool editable: false                 // для сумісності з редактором (віджети тут не тягаються)

    readonly property real k: Math.max(0.6, height / 1080)
    readonly property color ink: Theme.color.fgSurface
    readonly property color dim: Theme.color.fgSurfaceVariant
    readonly property color accent: ThemePunktum.accent
    readonly property color bad: Theme.color.error
    readonly property string dotFont: ThemePunktum.dot
    readonly property int slots: Math.max(14, scene.ctl.passText.length)

    function cfg(key) { return Settings.get("lockscreen", key) }
    readonly property bool clock24h: cfg("clock24h") !== false
    readonly property bool showSeconds: cfg("showSeconds") !== false
    readonly property bool showDate: cfg("showDate") !== false
    readonly property bool showGreeting: cfg("greeting") !== false
    readonly property bool powerButtons: cfg("powerButtons") !== false
    readonly property real blurStrength: cfg("blurStrength") !== undefined ? cfg("blurStrength") : 0.4
    readonly property real blurRadius: cfg("blurRadius") !== undefined ? cfg("blurRadius") : 40
    readonly property real scrimOpacity: cfg("scrimOpacity") !== undefined ? cfg("scrimOpacity") : 0.5
    readonly property real clockScale: (cfg("clockSize") || 160) / 160
    readonly property string fillMode: cfg("fillMode") || "fill"

    property bool errFlash: false
    property real intro: preview ? 1 : 0
    property real sweep: -3

    function focusInput() { if (!scene.preview && !scene.editable) passField.forceActiveFocus() }
    function pad(n) { return (n < 10 ? "0" : "") + n }

    SystemClock { id: clk; precision: SystemClock.Seconds }
    readonly property string timeText: {
        const h = clk.date.getHours()
        const hh = scene.clock24h ? h : ((h + 11) % 12) + 1
        return scene.pad(hh) + ":" + scene.pad(clk.date.getMinutes())
    }
    readonly property string dateText: Qt.formatDate(clk.date, "dddd, d MMMM")
    readonly property int sec: clk.date.getSeconds()

    // стиль локскріну (Settings → Punktum): field — крапкове поле; band — плакатні стрічки без крапок
    readonly property bool band: ThemePunktum.lockBand
    readonly property bool bandWallpaper: ThemeSettings.punktumBandWallpaper && !!scene.ctl.wallpaperUrl
    readonly property string hhText: timeText.split(":")[0]
    readonly property string mmText: timeText.split(":")[1]
    readonly property string bandTop: (scene.ctl.greeting ? String(scene.ctl.greeting).toUpperCase() + "   ●   " : "")
                                      + scene.dateText.toUpperCase() + "   ●   "
    readonly property string bandBottom: "EDOTS   ●   PUNKTUM   ●   " + Lang.t("lock.enter").toUpperCase() + "   ●   "

    Keys.onPressed: ev => {
        if (!scene.preview && scene.ctl.devKeys !== undefined && scene.ctl.devKeys.handle(ev))
            ev.accepted = true
    }
    Component.onCompleted: {
        if (scene.preview || ThemePunktum.lite) { scene.intro = 1; if (!scene.preview) scene.focusInput(); return }
        scene.focusInput()
        introAnim.start()
    }
    NumberAnimation { id: introAnim; target: scene; property: "intro"; from: 0; to: 1
                      duration: Math.max(1, ThemePunktum.ms("enter") * 2); easing.type: Easing.OutCubic }

    // ------------------------------------------------------------ тло
    Rectangle { anchors.fill: parent; color: Theme.color.surface }

    // field: шпалери + напіврастрове поле. band: плакатні стрічки — без крапок, шпалер і розмиття.
    // Loader створює лише потрібний стиль, тож «зайвий» не коштує нічого.
    Loader { anchors.fill: parent; active: !scene.band; sourceComponent: fieldBackdrop }
    Loader { anchors.fill: parent; active: scene.band;  sourceComponent: bandBackdrop }

    Component {
        id: fieldBackdrop
        Item {
            anchors.fill: parent
            Item {
                anchors.fill: parent
                Image {
                    id: wpImg
                    anchors.fill: parent
                    // light: шпалери не вантажимо взагалі; balanced: зменшені, щоб не їсти пам'ять
                    source: ThemePunktum.lite ? "" : scene.ctl.wallpaperUrl
                    sourceSize: ThemePunktum.mid ? Qt.size(1280, 720) : Qt.size(0, 0)
                    fillMode: scene.fillMode === "fit" ? Image.PreserveAspectFit
                            : scene.fillMode === "stretch" ? Image.Stretch : Image.PreserveAspectCrop
                    asynchronous: true
                    visible: false
                }
                MultiEffect {
                    id: wpFx
                    anchors.fill: parent
                    source: wpImg
                    visible: wpImg.status === Image.Ready
                    blurEnabled: ThemePunktum.blur && !ReliefState.effects && scene.blurStrength > 0
                    blur: scene.blurStrength
                    blurMax: scene.blurRadius
                    saturation: ThemePunktum.extended ? -0.15 : -0.85
                    brightness: -0.04
                }
            }
            Rectangle {
                anchors.fill: parent
                color: Theme.color.surface
                opacity: wpFx.visible ? Math.max(scene.scrimOpacity, ThemePunktum.blur ? 0.6 : 0.78) : 1.0
                Behavior on opacity { NumberAnimation { duration: ThemePunktum.ms("fade") } }
            }

            // напіврастрове поле. Малюється один раз; за курсором його «пік» тягне лише ГПУ-зсув
            // (DotField на локскріні перемальовував би Canvas на CPU при кожному русі миші — це й гальмувало)
            DotParallax {
                id: dots
                anchors.fill: parent
                opacity: 0.36 * scene.intro
                cell: Math.max(8, Math.round(18 * scene.k))
                density: 0.42
                colorA: scene.ink
                colorB: ThemePunktum.extended ? scene.accent : Theme.color.outline
                alphaB: 0.8
            }
            MouseArea {
                anchors.fill: parent
                enabled: !scene.preview && !scene.editable
                hoverEnabled: true
                onPositionChanged: m => { if (ThemePunktum.animated) dots.point(m.x, m.y) }
                onExited: dots.release()
                onClicked: scene.focusInput()
            }
        }
    }

    Component {
        id: bandBackdrop
        Item {
            anchors.fill: parent
            LockPunktumBand {
                anchors.fill: parent
                opacity: scene.intro
                k: scene.k
                ink: scene.ink
                accent: scene.accent
                msgTop: scene.bandTop
                msgBottom: scene.bandBottom
                wallpaper: scene.ctl.wallpaperUrl
                wallpaperEnabled: scene.bandWallpaper
            }
            MouseArea {
                anchors.fill: parent
                enabled: !scene.preview && !scene.editable
                onClicked: scene.focusInput()
            }
        }
    }

    LockDevBadge {
        ctl: scene.ctl
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 24 * scene.k
    }

    // ------------------------------------------------------------ вміст
    Column {
        id: stack
        anchors.centerIn: parent
        spacing: Math.round(22 * scene.k)
        opacity: scene.intro
        transform: Translate { y: (1 - scene.intro) * 24 * scene.k }

        Text {
            visible: scene.showGreeting && scene.ctl.greeting !== undefined && !scene.band   // у band привітання на стрічці
            anchors.horizontalCenter: parent.horizontalCenter
            text: scene.ctl.greeting ? String(scene.ctl.greeting).toUpperCase() : ""
            color: scene.dim
            font { family: ThemePunktum.mono; pixelSize: Math.round(15 * scene.k); letterSpacing: 3 * scene.k }
        }

        Text {
            id: clockText
            visible: !scene.band
            anchors.horizontalCenter: parent.horizontalCenter
            text: scene.timeText
            color: scene.ink
            renderType: Text.NativeRendering
            font { family: scene.dotFont; pixelSize: Math.round(200 * scene.k * scene.clockScale); weight: Font.Black; letterSpacing: 4 * scene.k }
        }

        // 60 крапок-секунд зі згасаючим хвостом
        Item {
            visible: scene.showSeconds && !ThemePunktum.lite && !scene.band
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property real pitch: Math.max(6, Math.round(11 * scene.k))
            width: 60 * pitch
            height: Math.max(5, Math.round(7 * scene.k))
            Repeater {
                model: 60
                Rectangle {
                    required property int index
                    readonly property int dist: (scene.sec - index + 60) % 60
                    x: index * parent.pitch
                    width: parent.height
                    height: parent.height
                    radius: width / 2
                    color: index % 5 === 0 && dist >= 14 ? scene.ink : scene.accent
                    opacity: dist < 14 ? 1 - dist / 14 * 0.88 : (index % 5 === 0 ? 0.34 : 0.12)
                    Behavior on opacity { NumberAnimation { duration: ThemePunktum.ms("hover") } }
                }
            }
        }

        // ---- band: великий годинник Unbounded, хвилини акцентом; під ним лінія-секундомір
        Item {
            id: bandClock
            visible: scene.band
            anchors.horizontalCenter: parent.horizontalCenter
            width: bandRow.width
            height: bandRow.height + Math.round(22 * scene.k)
            Row {
                id: bandRow
                spacing: Math.round(6 * scene.k)
                Text {
                    text: scene.hhText
                    color: scene.ink
                    font { family: ThemePunktum.display; pixelSize: Math.round(170 * scene.k * scene.clockScale); weight: Font.Black; letterSpacing: -6 * scene.k }
                }
                Text {
                    text: ":"
                    color: scene.accent
                    opacity: 0.8
                    font { family: ThemePunktum.display; pixelSize: Math.round(170 * scene.k * scene.clockScale); weight: Font.Black }
                }
                Text {
                    text: scene.mmText
                    color: scene.accent
                    font { family: ThemePunktum.display; pixelSize: Math.round(170 * scene.k * scene.clockScale); weight: Font.Black; letterSpacing: -6 * scene.k }
                }
            }
            Rectangle {
                visible: scene.showSeconds
                anchors { left: parent.left; bottom: parent.bottom }
                width: parent.width
                height: Math.max(3, Math.round(4 * scene.k))
                radius: height / 2
                color: scene.ink
                opacity: 0.12
            }
            Rectangle {
                visible: scene.showSeconds
                anchors { left: parent.left; bottom: parent.bottom }
                width: parent.width * (scene.sec + 1) / 60
                height: Math.max(3, Math.round(4 * scene.k))
                radius: height / 2
                color: scene.accent
                Behavior on width { NumberAnimation { duration: ThemePunktum.ms("state") * 2; easing.type: Easing.OutCubic } }
            }
        }

        Text {
            visible: scene.showDate && !scene.band      // у band дата на стрічці
            anchors.horizontalCenter: parent.horizontalCenter
            text: scene.dateText
            color: scene.dim
            font { family: ThemePunktum.sans; pixelSize: Math.round(22 * scene.k); weight: Font.Medium }
        }

        Item { width: 1; height: Math.round(10 * scene.k) }

        // ---- пароль: капсула з крапками
        Rectangle {
            id: capsule
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round(500 * scene.k)
            height: Math.round(68 * scene.k)
            radius: height / 2
            color: Theme.color.surfaceContainerHigh
            border.width: scene.errFlash ? 2 : 0
            border.color: scene.bad
            transform: Translate { id: shake; x: 0 }
            Behavior on color { ColorAnimation { duration: ThemePunktum.ms("hover") } }

            DotBackdrop { anchors.fill: parent; anchors.margins: parent.radius * 0.3 }

            Row {
                id: dotsRow
                visible: !scene.ctl.showPassword
                anchors.centerIn: parent
                spacing: Math.round(9 * scene.k)
                Repeater {
                    model: scene.slots
                    Rectangle {
                        required property int index
                        readonly property bool on: index < scene.ctl.passText.length
                        readonly property bool wave: scene.ctl.statusWorking && Math.abs(index - scene.sweep) < 1.6
                        width: Math.round(11 * scene.k)
                        height: width
                        radius: width / 2
                        color: scene.errFlash ? scene.bad : (wave || on ? scene.ink : scene.dim)
                        opacity: on || wave ? 1.0 : ThemePunktum.dotOff
                        scale: wave ? 1.5 : (on ? 1.0 : 0.8)
                        Behavior on opacity { NumberAnimation { duration: ThemePunktum.ms("press") } }
                        Behavior on scale   { NumberAnimation { duration: ThemePunktum.ms("press"); easing.type: Easing.OutCubic } }
                    }
                }
            }
            Text {
                visible: scene.ctl.showPassword
                anchors.centerIn: parent
                width: parent.width - parent.radius * 2
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideLeft
                text: scene.ctl.passText.length > 0 ? scene.ctl.passText : Lang.t("lock.enter")
                color: scene.errFlash ? scene.bad : scene.ink
                font { family: ThemePunktum.mono; pixelSize: Math.round(22 * scene.k) }
            }
            // показати / сховати
            Text {
                anchors.right: parent.right
                anchors.rightMargin: parent.radius * 0.7
                anchors.verticalCenter: parent.verticalCenter
                text: scene.ctl.showPassword ? "visibility_off" : "visibility"
                color: scene.dim
                font { family: Theme.type.icons; pixelSize: Math.round(22 * scene.k) }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -10
                    enabled: !scene.preview && !scene.editable
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { scene.ctl.showPassword = !scene.ctl.showPassword; scene.focusInput() }
                }
            }
        }

        // ---- статус
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: scene.ctl.statusWorking ? Lang.t("lock.auth")
                : scene.ctl.statusError ? Lang.t("lock.wrong").replace("{n}", scene.ctl.errorCount)
                : Lang.t("lock.enter")
            color: scene.ctl.statusError ? scene.bad : scene.dim
            font { family: ThemePunktum.mono; pixelSize: Math.round(14 * scene.k); letterSpacing: 1.5 * scene.k }
        }

        // ---- Face ID
        Item {
            id: face
            readonly property bool shown: scene.ctl.faceEnabled === true && scene.ctl.faceEnrolled === true
            visible: shown
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round(40 * scene.k)
            height: width
            DotLoader {
                anchors.centerIn: parent
                size: parent.width
                visible: scene.ctl.faceState === "scanning" || scene.ctl.faceState === "busy"
                running: visible
                mode: 0
                color: scene.ink
            }
            Text {
                anchors.centerIn: parent
                visible: scene.ctl.faceState !== "scanning" && scene.ctl.faceState !== "busy"
                text: scene.ctl.faceState === "ok" ? "check_circle" : scene.ctl.faceState === "fail" ? "error" : "face"
                color: scene.ctl.faceState === "fail" ? scene.bad : scene.ink
                font { family: Theme.type.icons; pixelSize: Math.round(30 * scene.k) }
            }
            MouseArea {
                anchors.fill: parent
                enabled: face.shown && !scene.preview && !scene.editable
                cursorShape: Qt.PointingHandCursor
                onClicked: scene.ctl.retryFace()
            }
        }
    }

    // ------------------------------------------------------------ кнопки живлення
    Row {
        visible: scene.powerButtons
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.round((scene.band ? 128 : 48) * scene.k)    // у band кнопки вище нижньої стрічки
        spacing: Math.round(16 * scene.k)
        opacity: scene.intro
        Repeater {
            model: [
                { glyph: "bedtime",            cmd: ["systemctl", "suspend"],  danger: false },
                { glyph: "restart_alt",        cmd: ["systemctl", "reboot"],   danger: false },
                { glyph: "power_settings_new", cmd: ["systemctl", "poweroff"], danger: true  }
            ]
            Rectangle {
                id: pb
                required property var modelData
                width: Math.round(52 * scene.k)
                height: width
                radius: width / 2
                color: pMa.containsMouse ? (pb.modelData.danger ? scene.bad : Theme.color.surfaceContainerHighest)
                                         : Theme.color.surfaceContainerHigh
                scale: pMa.pressed ? 0.92 : (pMa.containsMouse ? 1.06 : 1.0)
                Behavior on color { ColorAnimation { duration: ThemePunktum.ms("hover") } }
                Behavior on scale { NumberAnimation { duration: ThemePunktum.ms("press") } }
                Text {
                    anchors.centerIn: parent
                    text: pb.modelData.glyph
                    color: pMa.containsMouse && pb.modelData.danger ? Theme.color.fgError : scene.ink
                    font { family: Theme.type.icons; pixelSize: Math.round(22 * scene.k) }
                }
                MouseArea {
                    id: pMa
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !scene.preview && !scene.editable
                    cursorShape: Qt.PointingHandCursor
                    onClicked: scene.ctl.powerExec = pb.modelData.cmd
                }
            }
        }
    }

    // ------------------------------------------------------------ ввід (невидимий, лише фокус)
    TextInput {
        id: passField
        width: 1; height: 1
        opacity: 0
        focus: true
        echoMode: TextInput.Normal
        text: scene.ctl.passText
        onTextChanged: if (text !== scene.ctl.passText) scene.ctl.passText = text
        onAccepted: {
            if (scene.preview || scene.editable) return
            if (scene.ctl.authenticating) return
            scene.ctl.tryUnlock()
            text = ""
        }
        Keys.onPressed: ev => {
            if (!scene.preview && scene.ctl.devKeys !== undefined && scene.ctl.devKeys.handle(ev)) ev.accepted = true
        }
        Keys.onEscapePressed: { if (scene.ctl.passText.length > 0) { scene.ctl.passText = ""; text = "" } }
    }

    // ------------------------------------------------------------ події
    SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: shake; property: "x"; to: -12; duration: 50; easing.type: Easing.OutQuad }
        NumberAnimation { target: shake; property: "x"; to:  10; duration: 70; easing.type: Easing.InOutQuad }
        NumberAnimation { target: shake; property: "x"; to:  -6; duration: 60; easing.type: Easing.InOutQuad }
        NumberAnimation { target: shake; property: "x"; to:   3; duration: 50; easing.type: Easing.InOutQuad }
        NumberAnimation { target: shake; property: "x"; to:   0; duration: 70; easing.type: Easing.OutQuad }
    }
    Timer { id: errTimer; interval: 700; onTriggered: scene.errFlash = false }
    Connections {
        target: scene.ctl
        function onStatusErrorChanged() {
            if (scene.ctl.statusError && !scene.preview) {
                scene.errFlash = true
                errTimer.restart()
                shakeAnim.restart()
            }
        }
    }
    // хвиля «перевіряю»: сканує крапки пароля
    NumberAnimation {
        target: scene; property: "sweep"; from: -3; to: scene.slots + 3
        duration: 900; loops: Animation.Infinite
        running: scene.ctl.statusWorking && ThemeMotion.enabled && !ThemeMotion.reduced
    }
}
