// Radar quét Bluetooth: chỉ trượt ra khi đang quét, chấm sáng là thiết bị mới tìm thấy
import QtQuick
import QtQuick.Shapes

Item {
    id: radar

    property bool scanning: false
    property var devices: []

    // Vị trí cố định theo địa chỉ để chấm không nhảy khi danh sách đổi
    function seed(address: string): int {
        let h = 0;
        for (let i = 0; i < address.length; i++)
            h = (h * 31 + address.charCodeAt(i)) % 100003;
        return h;
    }

    height: scanning ? 150 : 0
    visible: height > 0
    clip: true

    Behavior on height {
        NumberAnimation { duration: 300; easing.type: Easing.OutQuint }
    }

    Item {
        id: disc

        anchors.horizontalCenter: parent.horizontalCenter
        y: 5
        width: 140
        height: 140

        Repeater {
            model: [140, 94, 48]

            Rectangle {
                required property int modelData

                anchors.centerIn: parent
                width: modelData
                height: modelData
                radius: modelData / 2
                color: "transparent"
                border.width: 1
                border.color: Qt.alpha(Theme.accent2, modelData === 140 ? 0.9 : 0.35)
            }
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: -1
                fillGradient: ConicalGradient {
                    centerX: 70
                    centerY: 70
                    angle: 0

                    GradientStop { position: 0.0; color: Qt.alpha(Theme.accent2, 0.55) }
                    GradientStop { position: 0.25; color: "transparent" }
                    GradientStop { position: 1.0; color: "transparent" }
                }

                PathAngleArc {
                    centerX: 70
                    centerY: 70
                    radiusX: 69
                    radiusY: 69
                    startAngle: 0
                    sweepAngle: 360
                }
            }

            RotationAnimator on rotation {
                from: 0
                to: 360
                duration: 2800
                loops: Animation.Infinite
                running: radar.scanning
            }
        }

        Repeater {
            model: radar.devices.slice(0, 6)

            HudText {
                id: blip

                required property var modelData
                readonly property int hash: radar.seed(modelData.address)
                readonly property real theta: (hash % 360) * Math.PI / 180
                readonly property real distance: 20 + hash % 38

                x: 70 + Math.cos(theta) * distance - width / 2
                y: 70 + Math.sin(theta) * distance - height / 2
                text: Theme.deviceGlyph(modelData.icon)
                font.family: Theme.iconFont
                font.pixelSize: 16

                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    running: radar.scanning

                    NumberAnimation { to: 0.4; duration: 1400; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 1400; easing.type: Easing.InOutSine }
                }
            }
        }
    }
}
