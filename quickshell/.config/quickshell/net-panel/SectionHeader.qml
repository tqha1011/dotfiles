// "// TÊN" + nút mở công cụ nâng cao + công tắc vuông, gạch đứt bên dưới
import QtQuick
import QtQuick.Shapes

Item {
    id: header

    property string title
    property color tint: Theme.cyan
    property bool checked: false
    signal toggled
    signal advanced

    implicitHeight: 32

    HudText {
        x: 4
        y: 3
        text: "// " + header.title
        color: header.tint
        font.pixelSize: 13
        font.bold: true
        font.letterSpacing: 2
    }

    HudText {
        anchors.right: toggle.left
        anchors.rightMargin: 12
        anchors.verticalCenter: toggle.verticalCenter
        text: Theme.glyph(0xF0493)
        font.family: Theme.iconFont
        font.pixelSize: 15
        color: gear.containsMouse ? header.tint : Theme.muted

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
        anchors.rightMargin: 4
        y: 1
        width: 44
        height: 20
        color: "transparent"
        border.width: 1
        border.color: header.checked ? header.tint : Theme.muted

        Rectangle {
            x: header.checked ? 22 : 2
            y: 2
            width: 20
            height: 16
            color: header.checked ? header.tint : Theme.muted

            Behavior on x {
                NumberAnimation { duration: 300; easing.type: Easing.OutQuint }
            }
        }

        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            onClicked: header.toggled()
        }
    }

    Shape {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1

        ShapePath {
            strokeColor: Theme.border
            strokeWidth: 1
            strokeStyle: ShapePath.DashLine
            dashPattern: [4, 3]
            fillColor: "transparent"
            startX: 0
            startY: 0.5

            PathLine { x: header.width; y: 0.5 }
        }
    }
}
