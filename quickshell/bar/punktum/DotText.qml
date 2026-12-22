import "root:/theme"
import QtQuick

// DotText — цифри/короткий текст dot-matrix шрифтом Doto (Punktum), з фолбеком на моно.
Text {
    property color tone: Theme.color.fgSurface
    color: tone
    font.family: ThemePunktum.dot
    font.pixelSize: Theme.type.iconL
    font.weight: Font.Black
    font.letterSpacing: 1
    renderType: Text.NativeRendering
}
