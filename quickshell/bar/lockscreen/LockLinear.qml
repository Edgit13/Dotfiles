pragma ComponentBehavior: Bound
import "root:/states"
import "root:/theme"
import "root:/linear"
import "root:/settings"
import Quickshell
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts

// LockLinear — локскрін у мові Linear: креслярський аркуш поверх шпалер.
//   • 1px рамка, кутові засічки, blueprint-сітка
//   • моно-годинник із секундною шкалою, індекси 01/02
//   • пароль — командний рядок `>_`, квадратні клітинки замість крапок
//   • живлення — таблиця команд, підтвердження — у LockScreen
// Стан і дії — з LockScreen.qml / LockPreview.qml (ctl).
Item {
    id: scene

    required property var ctl
    property bool preview: false
    property bool editable: false
    readonly property string widgetsKey: "widgets"
    readonly property string selectedId: scene.ctl.selected !== undefined ? scene.ctl.selected : ""

    readonly property real k: Math.max(0.75, height / 1080)
    readonly property bool interactive: !scene.preview && !scene.editable
    readonly property bool faceShown: scene.ctl.faceEnabled === true && scene.ctl.faceEnrolled === true
    readonly property string host: Quickshell.env("HOSTNAME") || Quickshell.env("USER") || "edots"
    readonly property string user: Quickshell.env("USER") || "user"

    property var now: new Date()
    property real intro: 0
    property bool userOpen: false
    readonly property bool open: interactive && (userOpen || scene.ctl.passText.length > 0
                                                 || scene.ctl.statusWorking || scene.ctl.statusError)
    readonly property real reveal: interactive ? (open ? 1 : 0) : 1

    function cfg(key) { return Settings.get("lockscreen", key) }
    function clamp01(v) { return v < 0 ? 0 : (v > 1 ? 1 : v) }
    function stage(from, span) { return clamp01((intro - from) / span) }
    function focusInput() { if (scene.interactive) passField.forceActiveFocus() }

    Component.onCompleted: {
        if (preview) { intro = 1; return }
        focusInput()
        introAnim.start()
    }
    NumberAnimation { id: introAnim; target: scene; property: "intro"; from: 0; to: 1; duration: 700; easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeLinear.curveOut }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: scene.now = new Date() }

    Connections {
        target: scene.ctl
        function onShakeTickChanged() { shakeAnim.restart() }
        function onSuccessTickChanged() { scanAnim.restart() }
    }

    // ── фон ──────────────────────────────────────────────
    Rectangle { anchors.fill: parent; color: ThemeLinear.panel }

    Image {
        id: wp
        anchors.fill: parent
        source: scene.ctl.wallpaperUrl
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: wp
        visible: wp.status === Image.Ready
        blurEnabled: scene.cfg("blurStrength") > 0
        blur: scene.cfg("blurStrength") * 0.55
        blurMax: scene.cfg("blurRadius")
    }
    // затемнення: щоб лінії читались на будь-яких шпалерах
    Rectangle {
        anchors.fill: parent
        color: ThemeLinear.panel
        opacity: wp.status === Image.Ready ? 0.78 : 0.96
    }
    LinearGrid {
        anchors.fill: parent
        opacity: 0.9
    }

    // ── аркуш ────────────────────────────────────────────
    Item {
        id: sheet
        anchors.fill: parent
        anchors.margins: Math.round(30 * scene.k)
        opacity: scene.stage(0.0, 0.35)

        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.width: ThemeLinear.hairline
            border.color: ThemeLinear.line
        }
        LinearBrackets {
            anchors.fill: parent
            color: ThemeLinear.accentLine
            inset: -1
            length: Math.round(14 * scene.k)
        }
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 2
            color: ThemeLinear.accent
        }

        // ── верхня рейка ──
        RowLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: Math.round(18 * scene.k)
            anchors.leftMargin: Math.round(22 * scene.k)
            anchors.rightMargin: Math.round(22 * scene.k)
            spacing: Math.round(14 * scene.k)

            Rectangle { width: 5; height: 5; color: ThemeLinear.accent; Layout.alignment: Qt.AlignVCenter }
            Mono { text: "edots"; accent: true; strong: true }
            Mono { text: "/"; tone: ThemeLinear.faint }
            Mono { text: "lock"; tone: ThemeLinear.muted }
            Rectangle { Layout.fillWidth: true; height: ThemeLinear.hairline; color: ThemeLinear.rule; Layout.alignment: Qt.AlignVCenter }
            Mono { text: scene.host; tone: ThemeLinear.muted }
            Mono { text: "session"; tone: ThemeLinear.faint }
            Mono { text: scene.user; tone: ThemeLinear.ink }
            Mono { text: "secure"; accent: true }
        }

        // ── годинник (ліворуч) ──
        Column {
            id: clockCol
            anchors.left: parent.left
            anchors.leftMargin: Math.round(34 * scene.k)
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -Math.round(60 * scene.k)
            spacing: Math.round(8 * scene.k)
            opacity: scene.stage(0.05, 0.45)

            Row {
                spacing: Math.round(12 * scene.k)
                Mono { text: "01"; tone: ThemeLinear.faint; size: 13 }
                Mono { text: "time"; tone: ThemeLinear.muted; size: 13 }
                Rectangle { width: Math.round(120 * scene.k); height: ThemeLinear.hairline; color: ThemeLinear.rule; anchors.verticalCenter: parent.verticalCenter }
            }

            Text {
                text: Qt.formatDateTime(scene.now, "HH:mm")
                color: ThemeLinear.ink
                font.family: Theme.type.data.family
                font.pixelSize: Math.round(150 * scene.k)
                font.weight: 200
                font.letterSpacing: -Math.round(6 * scene.k)
                font.features: ({ "tnum": 1 })
            }

            // секундна шкала: 60 поділок
            Row {
                spacing: Math.round(2 * scene.k)
                Repeater {
                    model: 60
                    Rectangle {
                        required property int index
                        readonly property bool lit: index < scene.now.getSeconds()
                        width: Math.max(1, Math.round((scene.width * 0.28) / 60 - 2 * scene.k))
                        height: index % 5 === 0 ? Math.round(10 * scene.k) : Math.round(5 * scene.k)
                        color: lit ? ThemeLinear.accent : ThemeLinear.tickColor
                        opacity: lit ? 1 : 0.45
                    }
                }
            }

            Row {
                spacing: Math.round(14 * scene.k)
                Mono { text: Qt.formatDateTime(scene.now, "ddd").toUpperCase(); tone: ThemeLinear.muted; size: 13 }
                Mono { text: Qt.formatDateTime(scene.now, "dd.MM.yyyy"); tone: ThemeLinear.ink; size: 13; strong: true }
                Mono { text: "week " + Qt.formatDateTime(scene.now, "ww"); tone: ThemeLinear.faint; size: 13 }
            }

            Text {
                text: scene.ctl.greeting
                color: ThemeLinear.muted
                font.family: Theme.type.data.family
                font.pixelSize: Math.round(22 * scene.k)
                font.weight: 400
                font.letterSpacing: 0.5
            }
        }

        // ── права панель: стан сесії ──
        Column {
            anchors.right: parent.right
            anchors.rightMargin: Math.round(34 * scene.k)
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -Math.round(40 * scene.k)
            spacing: Math.round(10 * scene.k)
            opacity: scene.stage(0.15, 0.45)

            Mono { text: "02 / status"; tone: ThemeLinear.faint; size: 12 }
            Rectangle { width: Math.round(220 * scene.k); height: ThemeLinear.hairline; color: ThemeLinear.rule }

            Repeater {
                model: [
                    { k: "display", v: "session-lock" },
                    { k: "compositor", v: "mango" },
                    { k: "accent", v: ThemeLinear.accentName },
                    { k: "mood", v: ThemeLinear.mood },
                    { k: "variant", v: ThemeLinear.variant }
                ]
                Row {
                    required property var modelData
                    spacing: Math.round(14 * scene.k)
                    Mono { text: modelData.k; tone: ThemeLinear.faint; size: 12; width: Math.round(82 * scene.k) }
                    Mono { text: modelData.v; tone: ThemeLinear.muted; size: 12 }
                }
            }

            Rectangle { width: Math.round(220 * scene.k); height: ThemeLinear.hairline; color: ThemeLinear.rule }
            Row {
                spacing: Math.round(8 * scene.k)
                Rectangle { width: 5; height: 5; color: ThemeLinear.accent; anchors.verticalCenter: parent.verticalCenter }
                Mono { text: "all systems nominal"; tone: ThemeLinear.muted; size: 12 }
            }
        }

        // ── пароль ──
        Column {
            id: authCol
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.round(38 * scene.k)
            spacing: Math.round(8 * scene.k)
            width: Math.min(Math.round(560 * scene.k), sheet.width - Math.round(80 * scene.k))

            Row {
                width: parent.width
                spacing: Math.round(10 * scene.k)
                Mono { text: "03"; tone: ThemeLinear.faint; size: 12 }
                Mono { text: "auth / password"; tone: ThemeLinear.muted; size: 12 }
                Rectangle { width: Math.max(1, parent.width - Math.round(240 * scene.k)); height: ThemeLinear.hairline; color: ThemeLinear.rule; anchors.verticalCenter: parent.verticalCenter }
                Mono {
                    text: scene.ctl.statusWorking ? "checking" : scene.ctl.statusError ? "denied" : "locked"
                    accent: scene.ctl.statusWorking || !scene.ctl.statusError
                    tone: scene.ctl.statusError ? ThemeLinear.bad : ThemeLinear.faint
                    size: 12
                }
            }

            Rectangle {
                id: field
                width: parent.width
                height: Math.round(58 * scene.k)
                radius: Theme.shape.field
                color: ThemeLinear.raised
                border.width: ThemeLinear.hairline
                border.color: scene.ctl.statusError ? ThemeLinear.bad
                            : passField.activeFocus ? ThemeLinear.accent
                            : ThemeLinear.line
                Behavior on border.color { ColorAnimation { duration: ThemeLinear.ms("hover") } }

                // shake при помилці
                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: -Math.round(12 * scene.k); duration: 40 }
                    NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: Math.round(12 * scene.k); duration: 55 }
                    NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: -Math.round(7 * scene.k); duration: 45 }
                    NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: Math.round(7 * scene.k); duration: 45 }
                    NumberAnimation { target: field; property: "anchors.horizontalCenterOffset"; to: 0; duration: 55 }
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: Math.round(16 * scene.k)
                    anchors.verticalCenter: parent.verticalCenter
                    text: ">"
                    color: passField.activeFocus ? ThemeLinear.accent : ThemeLinear.muted
                    font.family: Theme.type.data.family
                    font.pixelSize: Math.round(18 * scene.k)
                    font.weight: 700
                }

                TextInput {
                    id: passField
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: Math.round(38 * scene.k)
                    anchors.rightMargin: Math.round(96 * scene.k)
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: scene.ctl.showPassword ? TextInput.Normal : TextInput.Password
                    color: scene.ctl.showPassword ? ThemeLinear.ink : "transparent"
                    selectedTextColor: "transparent"
                    selectionColor: "transparent"
                    cursorVisible: scene.ctl.showPassword
                    selectByMouse: scene.ctl.showPassword
                    font.family: Theme.type.data.family
                    font.pixelSize: Math.round(18 * scene.k)
                    font.letterSpacing: scene.ctl.showPassword ? 0 : 6
                    focus: !scene.preview && !scene.editable
                    text: scene.ctl.passText
                    onTextChanged: if (text !== scene.ctl.passText) scene.ctl.passText = text
                    onAccepted: { scene.userOpen = true; scene.ctl.tryUnlock() }
                    Keys.onPressed: ev => {
                        if (!scene.preview && scene.ctl.devKeys && scene.ctl.devKeys.handle(ev)) { ev.accepted = true; return }
                        if (scene.interactive && ev.key !== Qt.Key_Escape) scene.userOpen = true
                    }
                    Keys.onEscapePressed: {
                        if (scene.ctl.passText.length > 0) { scene.ctl.passText = ""; text = "" }
                        else scene.userOpen = false
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.IBeamCursor
                        onClicked: { passField.forceActiveFocus(); scene.userOpen = true }
                    }
                }

                // квадратні клітинки замість крапок
                Row {
                    anchors.left: passField.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Math.round(8 * scene.k)
                    visible: !scene.ctl.showPassword
                    Repeater {
                        model: scene.ctl.passText.length
                        Rectangle {
                            required property int index
                            readonly property bool newest: index === scene.ctl.passText.length - 1
                            width: Math.round(9 * scene.k)
                            height: width
                            radius: 0
                            color: newest ? ThemeLinear.accent : ThemeLinear.muted
                            opacity: newest ? 1 : 0.7
                            scale: 0
                            NumberAnimation on scale { from: 0; to: 1; duration: ThemeLinear.ms("enter"); easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeLinear.curveOut }
                        }
                    }
                }

                Text {
                    anchors.left: passField.left
                    anchors.verticalCenter: parent.verticalCenter
                    visible: scene.ctl.passText.length === 0
                    text: ThemeLinear.code(Lang.t("lock.enter"))
                    color: ThemeLinear.faint
                    font.family: Theme.type.data.family
                    font.pixelSize: Math.round(13 * scene.k)
                    font.letterSpacing: 0.5
                }

                // показати пароль
                Rectangle {
                    anchors.right: enterBtn.left
                    anchors.rightMargin: Math.round(8 * scene.k)
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(34 * scene.k)
                    height: width
                    radius: Theme.shape.iconButton
                    color: eyeMa.containsMouse ? ThemeLinear.ghost : "transparent"
                    border.width: ThemeLinear.hairline
                    border.color: eyeMa.containsMouse ? ThemeLinear.line : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: scene.ctl.showPassword ? "visibility_off" : "visibility"
                        color: scene.ctl.showPassword ? ThemeLinear.accent : ThemeLinear.muted
                        font { family: Theme.type.icons; pixelSize: Math.round(16 * scene.k) }
                    }
                    MouseArea {
                        id: eyeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { scene.ctl.showPassword = !scene.ctl.showPassword; scene.focusInput() }
                    }
                }

                // enter
                Rectangle {
                    id: enterBtn
                    readonly property bool ready: scene.ctl.passText.length > 0 && !scene.ctl.statusWorking
                    anchors.right: parent.right
                    anchors.rightMargin: Math.round(6 * scene.k)
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(80 * scene.k)
                    height: Math.round(44 * scene.k)
                    radius: Theme.shape.button
                    color: ready ? (goMa.pressed ? ThemeLinear.accent : ThemeLinear.accentWash)
                         : ThemeLinear.ghost
                    border.width: ThemeLinear.hairline
                    border.color: ready ? ThemeLinear.accent : ThemeLinear.line
                    Text {
                        anchors.centerIn: parent
                        text: scene.ctl.statusWorking ? "…" : ThemeLinear.code("unlock")
                        color: enterBtn.ready ? ThemeLinear.accent : ThemeLinear.faint
                        font.family: Theme.type.micro.family
                        font.pixelSize: Math.round(10 * scene.k)
                        font.weight: 700
                        font.letterSpacing: 1.4
                        font.capitalization: Font.AllUppercase
                    }
                    MouseArea {
                        id: goMa
                        anchors.fill: parent
                        enabled: scene.interactive
                        hoverEnabled: true
                        cursorShape: enterBtn.ready ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: { scene.ctl.tryUnlock(); scene.focusInput() }
                    }
                }
            }

            // статус
            Row {
                width: parent.width
                spacing: Math.round(8 * scene.k)
                Rectangle {
                    width: 5; height: 5
                    color: scene.ctl.statusError ? ThemeLinear.bad
                         : scene.ctl.statusWorking ? ThemeLinear.warn
                         : ThemeLinear.ok
                    anchors.verticalCenter: parent.verticalCenter
                }
                Mono {
                    text: scene.ctl.statusWorking ? Lang.t("lock.auth")
                        : scene.ctl.statusError ? Lang.t("lock.wrong").replace("{n}", scene.ctl.errorCount)
                        : Lang.t("lock.locked")
                    tone: scene.ctl.statusError ? ThemeLinear.bad : ThemeLinear.muted
                    size: 11
                }
                Rectangle { width: Math.max(1, parent.width - Math.round(300 * scene.k)); height: ThemeLinear.hairline; color: ThemeLinear.rule; anchors.verticalCenter: parent.verticalCenter }
                Mono {
                    visible: scene.faceShown
                    text: scene.ctl.faceLabel
                    tone: ThemeLinear.faint
                    size: 11
                }
            }

            // живлення
            Row {
                width: parent.width
                spacing: Math.round(8 * scene.k)
                visible: scene.cfg("powerButtons") !== false

                Mono { text: "04"; tone: ThemeLinear.faint; size: 11; anchors.verticalCenter: parent.verticalCenter }
                Mono { text: "power"; tone: ThemeLinear.muted; size: 11; anchors.verticalCenter: parent.verticalCenter }

                Repeater {
                    model: [
                        { glyph: "bedtime",            cmd: ["systemctl", "suspend"] },
                        { glyph: "restart_alt",        cmd: ["systemctl", "reboot"] },
                        { glyph: "power_settings_new", cmd: ["systemctl", "poweroff"] }
                    ]
                    Rectangle {
                        id: pb
                        required property var modelData
                        readonly property bool danger: modelData.glyph === "power_settings_new"
                        width: Math.round(96 * scene.k)
                        height: Math.round(30 * scene.k)
                        radius: Theme.shape.button
                        color: pMa.containsMouse ? (danger ? ThemeLinear.alpha(ThemeLinear.bad, 0.14) : ThemeLinear.ghost) : "transparent"
                        border.width: ThemeLinear.hairline
                        border.color: pMa.containsMouse ? (danger ? ThemeLinear.bad : ThemeLinear.line) : ThemeLinear.rule
                        Row {
                            anchors.centerIn: parent
                            spacing: Math.round(6 * scene.k)
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: pb.modelData.glyph
                                color: pb.danger ? ThemeLinear.bad : ThemeLinear.muted
                                font { family: Theme.type.icons; pixelSize: Math.round(13 * scene.k) }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: pb.modelData.cmd[pb.modelData.cmd.length - 1]
                                color: pb.danger ? ThemeLinear.bad : ThemeLinear.muted
                                font.family: Theme.type.micro.family
                                font.pixelSize: Math.round(9 * scene.k)
                                font.weight: 600
                                font.letterSpacing: 1.1
                                font.capitalization: Font.AllUppercase
                            }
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

                Rectangle { width: Math.max(1, parent.width - Math.round(440 * scene.k)); height: ThemeLinear.hairline; color: ThemeLinear.rule; anchors.verticalCenter: parent.verticalCenter }

                Rectangle {
                    visible: scene.faceShown
                    width: Math.round(96 * scene.k)
                    height: Math.round(30 * scene.k)
                    radius: Theme.shape.button
                    color: faceMa.containsMouse ? ThemeLinear.ghost : "transparent"
                    border.width: ThemeLinear.hairline
                    border.color: faceMa.containsMouse ? ThemeLinear.accentLine : ThemeLinear.rule
                    Row {
                        anchors.centerIn: parent
                        spacing: Math.round(6 * scene.k)
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "face"
                            color: ThemeLinear.accent
                            font { family: Theme.type.icons; pixelSize: Math.round(13 * scene.k) }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "retry"
                            color: ThemeLinear.muted
                            font.family: Theme.type.micro.family
                            font.pixelSize: Math.round(9 * scene.k)
                            font.weight: 600
                            font.letterSpacing: 1.1
                            font.capitalization: Font.AllUppercase
                        }
                    }
                    MouseArea {
                        id: faceMa
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: scene.interactive
                        cursorShape: Qt.PointingHandCursor
                        onClicked: scene.ctl.retryFace()
                    }
                }
            }
        }

        // ── підказка ──
        Mono {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: authCol.top
            anchors.bottomMargin: Math.round(14 * scene.k)
            visible: scene.interactive && !scene.open
            text: "type to unlock · esc to dismiss"
            tone: ThemeLinear.faint
            size: 11
            opacity: scene.stage(0.5, 0.4)
        }
    }

    // ── scan-wipe при успіху ──
    Rectangle {
        id: scanLine
        anchors.left: parent.left
        anchors.right: parent.right
        height: 2
        y: 0
        color: ThemeLinear.accent
        opacity: 0
        SequentialAnimation {
            id: scanAnim
            ParallelAnimation {
                NumberAnimation { target: scanLine; property: "opacity"; from: 0; to: 0.9; duration: 60 }
                NumberAnimation { target: scanLine; property: "y"; from: 0; to: scene.height; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeLinear.curveStd }
            }
            NumberAnimation { target: scanLine; property: "opacity"; to: 0; duration: 160 }
        }
    }

    LockDevBadge { ctl: scene.ctl; anchors.left: parent.left; anchors.top: parent.top; anchors.margins: Math.round(24 * scene.k) }

    // ── дрібні примітиви сцени ──
    component Mono: Text {
        property bool accent: false
        property bool strong: false
        property color tone: ThemeLinear.muted
        property int size: 12
        color: accent ? ThemeLinear.accent : tone
        font.family: Theme.type.data.family
        font.pixelSize: Math.round(size * scene.k)
        font.weight: strong ? 700 : 500
        font.letterSpacing: 0.8
        font.capitalization: Font.AllUppercase
        verticalAlignment: Text.AlignVCenter
    }
}
