// Nút viên thuốc nhuộm theo tint
import QtQuick

Rectangle {
    id: button

    property string label
    property color tint: Theme.cyan
    signal clicked

    implicitWidth: caption.implicitWidth + 28
    implicitHeight: 30
    radius: height / 2
    color: Qt.alpha(tint, mouse.containsMouse ? 0.28 : 0.13)
    border.width: 1
    border.color: Qt.alpha(tint, mouse.containsMouse ? 0.8 : 0.35)
    opacity: enabled ? 1 : 0.4
    scale: mouse.pressed ? 0.94 : 1

    Behavior on color {
        ColorAnimation { duration: 120 }
    }
    Behavior on scale {
        NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 3 }
    }

    Label {
        id: caption

        anchors.centerIn: parent
        text: button.label
        color: button.tint
        font.pixelSize: 11
        font.bold: true
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
