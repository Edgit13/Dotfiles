import "root:/theme"
import QtQuick

// LockPunktumBand — другий стиль локскріну Punktum: «плакат». Без крапок, без шпалер, без розмиття, без Canvas.
// Дві паралельні діагональні стрічки з рядком, що біжить (улюблений діагональний бігунок Punktum), і тиха заливка.
// Уся рух — це ГПУ-зсув кількох Text; у режимі light стрічки стоять нерухомо. Найлегший стиль для слабкого заліза.
Item {
    id: root

    property real k: 1
    property color ink: Theme.color.fgSurface
    property color paper: Theme.color.surface
    property color accent: ThemePunktum.accent
    property string msgTop: ""
    property string msgBottom: ""
    property string wallpaper: ""
    property bool wallpaperEnabled: true
    property bool animated: ThemePunktum.animated
    property real angle: -7

    clip: true

    // Шпалери за плакатними стрічками. Зображення завантажується лише
    // коли опцію ввімкнено; напівпрозора вуаль зберігає контраст годинника.
    Image {
        anchors.fill: parent
        source: root.wallpaperEnabled ? root.wallpaper : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        sourceSize.width: 1920
        sourceSize.height: 1080
        visible: root.wallpaperEnabled && status === Image.Ready
    }
    Rectangle {
        anchors.fill: parent
        color: root.wallpaperEnabled
            ? Qt.rgba(root.paper.r, root.paper.g, root.paper.b, 0.58)
            : "transparent"
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.wallpaperEnabled
                ? Qt.rgba(root.paper.r, root.paper.g, root.paper.b, 0.66) : root.paper }
            GradientStop { position: 1.0; color: root.wallpaperEnabled
                ? Qt.rgba(root.paper.r, root.paper.g, root.paper.b, 0.74)
                : Qt.tint(root.paper, Theme.alpha(root.ink, 0.08)) }
        }
    }

    component Band: Item {
        id: band
        property real yFrac: 0.12
        property real speed: 60                  // px/с; мінус — у протилежний бік
        property string msg: ""
        property color bg: root.ink
        property color fg: root.paper
        property real size: Math.round(30 * root.k)

        width: root.width * 1.5
        height: Math.round(size * 2.7)
        x: -(width - root.width) / 2
        y: root.height * yFrac - height / 2
        rotation: root.angle
        transformOrigin: Item.Center

        Rectangle { anchors.fill: parent; color: band.bg }
        // акцентна нитка по нижньому краю
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Math.max(2, Math.round(3 * root.k))
            color: root.accent
        }
        Item {
            anchors.fill: parent
            clip: true
            Row {
                id: strip
                height: parent.height
                Repeater {
                    model: Math.ceil(band.width / Math.max(40, measure.width)) + 2
                    Text {
                        height: strip.height
                        verticalAlignment: Text.AlignVCenter
                        text: band.msg
                        color: band.fg
                        font: measure.font
                    }
                }
                NumberAnimation on x {
                    from: band.speed > 0 ? 0 : -measure.width
                    to: band.speed > 0 ? -measure.width : 0
                    duration: Math.max(2000, measure.width / Math.max(1, Math.abs(band.speed)) * 1000)
                    loops: Animation.Infinite
                    running: root.animated && measure.width > 0 && root.visible
                }
            }
        }
        Text {
            id: measure
            visible: false
            text: band.msg
            font { family: ThemePunktum.display; pixelSize: band.size; weight: Font.Black; letterSpacing: -0.5 }
        }
    }

    Band { yFrac: 0.12; speed: 55; msg: root.msgTop }
    Band { yFrac: 0.945; speed: -38; msg: root.msgBottom; bg: Theme.color.surfaceContainerHigh; fg: root.ink }
}
