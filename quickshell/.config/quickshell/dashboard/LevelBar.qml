// Thanh kéo: icon (bấm được) + rãnh + phần trăm. Giá trị 0..1, chỉ báo ra ngoài qua moved().
import QtQuick

Item {
    id: bar

    property int glyph: 0
    property real value: 0
    property color tint: Theme.accent

    signal moved(real value)
    signal iconClicked

    height: 30

    Text {
        id: icon

        width: 24
        anchors.verticalCenter: parent.verticalCenter
        text: Theme.glyph(bar.glyph)
        color: bar.tint
        font.family: Theme.iconFont
        font.pixelSize: 17

        MouseArea {
            anchors.fill: parent
            anchors.margins: -6
            cursorShape: Qt.PointingHandCursor
            onClicked: bar.iconClicked()
        }
    }

    Item {
        id: track

        anchors {
            left: icon.right
            leftMargin: 6
            right: percent.left
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        height: 8

        Rectangle {
            anchors.fill: parent
            radius: 4
            color: Qt.alpha(Theme.fg, 0.1)
        }
        Rectangle {
            width: Math.max(height, parent.width * Math.min(1, bar.value))
            height: parent.height
            radius: 4
            color: bar.tint
        }

        MouseArea {
            function pick(x) {
                bar.moved(Math.max(0, Math.min(1, x / track.width)));
            }

            anchors.fill: parent
            anchors.margins: -9
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => pick(mouse.x - 9)
            onPositionChanged: mouse => pick(mouse.x - 9)
            onWheel: wheel => bar.moved(Math.max(0, Math.min(1, bar.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))))
        }
    }

    Label {
        id: percent

        width: 34
        anchors {
            right: parent.right
            verticalCenter: parent.verticalCenter
        }
        horizontalAlignment: Text.AlignRight
        text: Math.round(bar.value * 100) + "%"
        color: Theme.dim
        font.pixelSize: 11
    }
}
