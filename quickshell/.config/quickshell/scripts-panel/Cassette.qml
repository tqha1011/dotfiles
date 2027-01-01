// Một cuộn băng = một script. Vẽ ở cỡ gốc 600x380, bên ngoài tự phóng. Đang chạy thì bánh băng quay.
import QtQuick
import QtQuick.Shapes

Item {
    id: tape

    required property var theme // shell.qml: bg, bgDark, surface, fg, mono và các hàm tint/mark
    property var item: null
    property color tone: theme.accent
    property bool selected: false

    readonly property color ink: Qt.darker(theme.bgDark, 1.1)
    readonly property bool running: item?.status === "running"

    width: 600
    height: 380

    component Reel: Rectangle {
        id: reel

        width: 72
        height: 72
        radius: 36
        color: tape.theme.fg

        Rectangle {
            anchors.centerIn: parent
            width: 48
            height: 48
            radius: 24
            color: tape.ink
        }
        Repeater {
            model: 6

            Rectangle {
                required property int index

                x: 32
                y: 11
                width: 8
                height: 12
                color: tape.theme.fg
                antialiasing: true
                transform: Rotation {
                    origin.x: 4
                    origin.y: 25
                    angle: index * 60
                }
            }
        }
        RotationAnimation on rotation {
            running: tape.running
            loops: Animation.Infinite
            from: 0
            to: 360
            duration: 2600
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 26
        color: Qt.darker(tape.theme.surface, 1.25)
        border.width: tape.selected ? 4 : 2
        border.color: tape.selected ? tape.tone : Qt.alpha(tape.theme.fg, 0.25)
    }
    Repeater {
        model: [[20, 20], [566, 20], [20, 346], [566, 346]]

        Rectangle {
            required property var modelData

            x: modelData[0]
            y: modelData[1]
            width: 14
            height: 14
            radius: 7
            color: tape.ink
            border.width: 1
            border.color: Qt.alpha(tape.theme.fg, 0.2)
        }
    }

    // Nhãn giấy
    Rectangle {
        x: 46
        y: 34
        width: 508
        height: 250
        radius: 14
        color: tape.theme.fg

        Rectangle {
            y: 84
            width: parent.width
            height: parent.height - 84
            bottomLeftRadius: 14
            bottomRightRadius: 14
            color: tape.tone
        }
        Repeater {
            model: [[84, 12], [104, 6]]

            Rectangle {
                required property var modelData

                y: modelData[0]
                width: parent.width
                height: modelData[1]
                color: Qt.darker(tape.tone, 1.35)
            }
        }
        // Kết quả lần chạy gần nhất
        Rectangle {
            x: 18
            y: 18
            width: 50
            height: 50
            radius: 8
            color: tape.ink

            Text {
                anchors.centerIn: parent
                text: tape.theme.mark(tape.item?.status)
                color: tape.item?.status === "never" ? tape.theme.fg : tape.theme.tint(tape.item?.status)
                font.family: tape.theme.mono
                font.pixelSize: 28
                font.bold: true
            }
        }
        Text {
            x: 84
            y: 15
            width: parent.width - 102
            text: tape.item?.name ?? ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 20
            color: tape.ink
            font.family: tape.theme.mono
            font.pixelSize: 29
            font.bold: true
        }
        Text {
            x: 84
            y: 52
            width: parent.width - 102
            text: {
                const i = tape.item;
                if (!i)
                    return "";
                const when = i.schedule === "" ? "manual" : i.on ? i.schedule : i.schedule + " (off)";
                return i.status === "never" ? when : when + ", " + i.last;
            }
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Qt.alpha(tape.ink, 0.75)
            font.family: tape.theme.mono
            font.pixelSize: 17
        }
    }

    // Ô kính có hai bánh băng
    Rectangle {
        x: 130
        y: 158
        width: 340
        height: 100
        radius: 50
        color: tape.ink

        Rectangle {
            x: 112
            y: 20
            width: 116
            height: 60
            radius: 6
            color: Qt.lighter(tape.theme.surface, 1.1)

            Rectangle {
                width: 58
                height: 60
                radius: 6
                color: Qt.darker(tape.theme.surface, 1.6)
            }
        }
        Reel {
            x: 14
            y: 14
        }
        Reel {
            x: 254
            y: 14
        }
    }

    Shape {
        x: 110
        y: 300
        width: 380
        height: 78
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: -1
            fillColor: Qt.darker(tape.theme.surface, 1.6)
            startX: 22
            startY: 0
            PathLine { x: 358; y: 0 }
            PathLine { x: 380; y: tape.selected ? 76 : 78 }
            PathLine { x: 0; y: tape.selected ? 76 : 78 }
        }
    }
    Repeater {
        model: [180, 240, 360, 420]

        Rectangle {
            required property int modelData

            x: modelData - 11
            y: 335
            width: 22
            height: 22
            radius: 11
            color: tape.ink
        }
    }
}
