import "root:/theme"
import "root:/modules/common"
import QtQuick

// LauncherModule — кругла tonal-кнопка (як лівий край бару в end-4); при натисканні форма морфиться.
BarModule {
    id: root

    signal activated()

    animate: true

    BarButton {
        anchors.fill: parent
        fillColor: Theme.color.primaryContainer
        stateColor: Theme.color.fgPrimaryContainer
        onClicked: root.activated()

        BarDotIcon {
            anchors.centerIn: parent
            name: "launcher"
            color: Theme.color.fgPrimaryContainer
        }
    }
}
