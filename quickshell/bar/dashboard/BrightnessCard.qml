import "root:/theme"
import "root:/settings"
import QtQuick

// BrightnessCard — окрема картка з одним повзунком для всіх дисплеїв.
DashCard {
    id: root
    title: Lang.t("ui.dash.brightness")

    BrightnessManager {
        width: parent.width
    }
}
