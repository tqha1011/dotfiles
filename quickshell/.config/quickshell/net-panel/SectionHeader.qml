// Tên mục + nút mở công cụ nâng cao + công tắc, vạch ngăn mảnh bên dưới
import QtQuick

Item {
    id: header

    property string title
    property color tint: Theme.cyan
    property bool checked: false
    signal toggled
    signal advanced

    implicitHeight: 36

    Label {
        x: 10
        anchors.verticalCenter: toggle.verticalCenter
        text: header.title
        color: header.tint
        font.pixelSize: 14
        font.bold: true
    }

    Label {
        anchors.right: toggle.left
        anchors.rightMargin: 14
        anchors.verticalCenter: toggle.verticalCenter
        text: Theme.glyph(0xF0493)
        font.family: Theme.iconFont
        font.pixelSize: 15
        color: gear.containsMouse ? header.tint : Theme.dim

        MouseArea {
            id: gear

            anchors.fill: parent
            anchors.margins: -6
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: header.advanced()
        }
    }

    Rectangle {
        id: toggle

        anchors.right: parent.right
        anchors.rightMargin: 8
        y: 2
        width: 44
        height: 22
        radius: 11
        color: header.checked ? Qt.alpha(header.tint, 0.85) : Theme.inner
        border.width: 1
        border.color: header.checked ? header.tint : Theme.edge

        Behavior on color {
            ColorAnimation { duration: 150 }
        }

        Rectangle {
            x: header.checked ? parent.width - width - 3 : 3
            y: 3
            width: 16
            height: 16
            radius: 8
            color: header.checked ? Theme.bgDark : Theme.dim

            Behavior on x {
                NumberAnimation { duration: 300; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
            }
        }

        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            onClicked: header.toggled()
        }
    }

    Rectangle {
        anchors.bottom: parent.bottom
        x: 8
        width: parent.width - 16
        height: 1
        color: Theme.edge
    }
}
