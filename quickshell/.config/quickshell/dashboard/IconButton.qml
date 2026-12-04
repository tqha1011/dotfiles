import QtQuick

Rectangle {
    id: button

    property int glyph: 0
    property bool primary: false
    property real size: 36

    signal clicked

    width: size
    height: size
    radius: size / 2
    color: primary ? Theme.accent : area.containsMouse ? Qt.alpha(Theme.fg, 0.12) : "transparent"
    opacity: enabled ? 1 : 0.35
    scale: area.pressed ? 0.9 : 1

    Behavior on scale {
        NumberAnimation {
            duration: 160
            easing.type: Easing.OutBack
        }
    }

    Text {
        anchors.centerIn: parent
        text: Theme.glyph(button.glyph)
        color: button.primary ? Theme.bg : Theme.fg
        font.family: Theme.iconFont
        font.pixelSize: button.size * 0.5
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
