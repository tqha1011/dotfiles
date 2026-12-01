import QtQuick

Rectangle {
    id: button

    property string label
    property color tint: Theme.cyan
    signal clicked

    implicitWidth: caption.implicitWidth + 22
    implicitHeight: 28
    color: mouse.containsMouse ? Qt.alpha(tint, 0.16) : "transparent"
    border.width: 1
    border.color: mouse.containsMouse ? tint : Theme.border
    opacity: enabled ? 1 : 0.4

    Behavior on color {
        ColorAnimation { duration: 150 }
    }

    HudText {
        id: caption

        anchors.centerIn: parent
        text: button.label
        color: button.tint
        font.pixelSize: 11
        font.bold: true
        font.letterSpacing: 1
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
