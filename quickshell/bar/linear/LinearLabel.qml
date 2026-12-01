import "root:/theme"
import QtQuick

// LinearLabel — підпис приладової панелі: моно, верхній регістр, широкий трекінг.
//   LinearLabel { index: 1; value: "clock" }   →   01 / CLOCK
Item {
    id: root

    property string value: ""
    property string index: ""
    property var style: ThemeLinear.micro
    property color tone: ThemeLinear.muted
    property bool accent: false
    property bool strong: false
    property int elide: Text.ElideRight

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight

    Text {
        id: label
        anchors.fill: parent
        text: (root.index.length > 0 ? root.index + "  " : "") + ThemeLinear.code(root.value)
        color: root.accent ? ThemeLinear.accent : root.tone
        font.family: root.style.family
        font.pixelSize: root.style.size
        font.weight: root.strong ? root.style.emphasizedWeight : root.style.weight
        font.letterSpacing: root.style.tracking
        font.capitalization: Font.AllUppercase
        verticalAlignment: Text.AlignVCenter
        elide: root.elide
    }
}
