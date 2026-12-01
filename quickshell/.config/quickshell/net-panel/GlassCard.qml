// Khối kính bo tròn: bóng mềm, nền trong mờ, vệt sáng mép trên, viền mảnh
import QtQuick
import QtQuick.Effects

Item {
    id: card

    property real radius: 26

    RectangularShadow {
        anchors.fill: parent
        offset.y: 5
        radius: card.radius
        blur: 16
        color: Qt.alpha("black", 0.2) // dưới ignore_alpha của layer rule nên không bị blur
    }

    Rectangle {
        anchors.fill: parent
        radius: card.radius
        color: Theme.fill
    }

    Rectangle {
        anchors.fill: parent
        radius: card.radius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.shine }
            GradientStop { position: 0.3; color: "transparent" }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: card.radius
        color: "transparent"
        border.width: 1
        border.color: Theme.edge
    }
}
