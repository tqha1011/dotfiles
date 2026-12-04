// Một ô trong bảng; `delay` làm các ô hiện lên lần lượt khi mở
import QtQuick

Rectangle {
    id: tile

    property bool shown: false
    property int delay: 0
    property real reveal: 0

    radius: 20
    color: Theme.inner
    border.width: 1
    border.color: Qt.alpha(Theme.fg, 0.08)
    opacity: reveal
    transform: Translate {
        y: (1 - tile.reveal) * 22
    }

    states: State {
        name: "in"
        when: tile.shown
        PropertyChanges {
            tile.reveal: 1
        }
    }
    transitions: Transition {
        to: "in"
        SequentialAnimation {
            PauseAnimation {
                duration: tile.delay
            }
            NumberAnimation {
                property: "reveal"
                duration: 340
                easing.type: Easing.OutBack
                easing.overshoot: 1.6
            }
        }
    }
}
