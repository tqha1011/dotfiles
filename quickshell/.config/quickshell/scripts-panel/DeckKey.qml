// Một phím trên máy chạy băng: icon, tên việc và phím tắt tương ứng
import QtQuick

Rectangle {
    id: key

    required property var theme
    property int glyph: 0
    property string label: ""
    property string shortcut: ""
    property bool main: false // phím Run
    property bool lit: false  // đang bật (lịch chạy)
    property bool faded: false

    signal clicked

    readonly property color tone: main ? theme.bg : lit ? theme.green : theme.fg

    width: main ? 140 : 92
    height: 170
    radius: 16
    color: main ? theme.accent : Qt.lighter(theme.surface, over.containsMouse ? 1.25 : 1)
    opacity: faded ? 0.5 : 1
    scale: over.pressed ? 0.95 : 1

    Behavior on scale {
        NumberAnimation {
            duration: 90
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: 9

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: String.fromCodePoint(key.glyph)
            color: key.tone
            font.family: key.theme.iconFont
            font.pixelSize: key.main ? 62 : 36
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: key.label
            color: key.tone
            font.family: key.theme.mono
            font.pixelSize: key.main ? 20 : 14
            font.bold: key.main || key.lit
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: key.shortcut
            color: Qt.alpha(key.main ? key.theme.bg : key.theme.fgDim, 0.75)
            font.family: key.theme.mono
            font.pixelSize: 12
        }
    }

    MouseArea {
        id: over

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: key.clicked()
    }
}
