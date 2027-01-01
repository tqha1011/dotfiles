// Dock chọn app ở mép dưới màn hình (SUPER+Space): icon đang chọn phóng to, mấy icon kế bên to theo.
// Chỉ lo phần hình. Danh sách, con trỏ và việc mở app nằm ở Launcher.qml.
import QtQuick
import QtQuick.Effects
import Quickshell

Item {
    id: dock

    required property var theme // Launcher: bg, fg, fgDim, accent, mono
    property var rows: []
    property int current: 0
    property bool opened: false
    property bool searching: false // đang gõ thì thanh mới mọc thêm ô tìm
    property string message: "" // hiện thay tên app khi không có gì để chọn
    property alias searchBox: searchBox

    signal pointed(int index)
    signal stepped(int by)
    signal picked(int index, bool fresh)

    readonly property real u: Math.max(0.7, height / 1440) // vẽ theo màn 1440p, màn nhỏ thì thu lại
    readonly property real gap: 24 * u
    readonly property var sizes: [188, 140, 110, 94]
    readonly property int pace: 150
    readonly property real total: rows.length === 0 ? 0 : leftOf(rows.length) - gap
    readonly property real searchWidth: searching || rows.length === 0 ? 300 * u : 0
    readonly property var row: rows[current] ?? null
    property point lastMouse: Qt.point(-1, -1)

    function sizeAt(i) {
        return u * (sizes[Math.abs(i - current)] ?? 88);
    }

    function leftOf(i) {
        let x = 0;
        for (let k = 0; k < i; k++)
            x += sizeAt(k) + gap;
        return x;
    }

    opacity: 0
    onOpenedChanged: lastMouse = Qt.point(-1, -1)

    states: State {
        name: "open"
        when: dock.opened
        PropertyChanges {
            dock.opacity: 1
            slide.y: 0
        }
    }
    transitions: [
        Transition {
            to: "open"
            NumberAnimation {
                property: "opacity"
                duration: 140
            }
            NumberAnimation {
                property: "y"
                duration: 340
                easing.type: Easing.OutBack
                easing.overshoot: 1.3
            }
        },
        Transition {
            from: "open"
            NumberAnimation {
                properties: "opacity,y"
                duration: 150
                easing.type: Easing.InQuart
            }
        }
    ]

    component Glide: NumberAnimation {
        duration: dock.pace
        easing.type: Easing.OutCubic
    }

    WheelHandler {
        property real turned: 0

        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            turned += event.angleDelta.y || event.angleDelta.x;
            if (Math.abs(turned) >= 120) {
                dock.stepped(turned > 0 ? -1 : 1);
                turned = 0;
            }
        }
    }

    Item {
        id: slide

        width: parent.width
        height: parent.height
        y: 180 * dock.u

        Rectangle {
            id: bar

            readonly property real pad: 32 * dock.u

            property real room: dock.searchWidth // ô tìm mọc ra, thụt vào

            width: room + strip.width + 2 * pad
            height: 136 * dock.u
            x: (parent.width - width) / 2
            y: parent.height - height - 28 * dock.u
            radius: 40 * dock.u
            color: Qt.alpha(dock.theme.bg, 0.78) // Hyprland blur phía sau (layer rule launcher)
            border.width: 1
            border.color: Qt.alpha(dock.theme.fg, 0.16)

            Behavior on room {
                enabled: dock.opened
                Glide {}
            }

            RectangularShadow {
                z: -1
                anchors.fill: parent
                offset.y: 8
                radius: parent.radius
                blur: 22
                color: Qt.alpha("black", 0.12) // cộng với lớp tối vẫn dưới ignore_alpha
            }

            MouseArea {
                anchors.fill: parent // bấm vào thanh không đóng
            }

            Item {
                id: searchBox

                x: bar.pad - 6 * dock.u
                width: 300 * dock.u - 24 * dock.u
                height: parent.height
                opacity: dock.searchWidth > 0 ? 1 : 0

                Behavior on opacity {
                    Glide {}
                }

                Text {
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: String.fromCodePoint(0xF0349)
                    color: dock.theme.accent
                    font.family: "JetBrainsMono Nerd Font Propo"
                    font.pixelSize: 30 * dock.u
                }
                Rectangle {
                    visible: dock.row !== null
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    width: 1
                    height: parent.height * 0.5
                    color: Qt.alpha(dock.theme.fg, 0.16)
                }
            }
        }

        Row {
            id: strip

            x: bar.x + bar.pad + bar.room
            y: bar.y - 120 * dock.u
            height: bar.height + 120 * dock.u
            spacing: dock.gap

            Repeater {
                // So theo key: gõ thêm chữ thì icon còn lại đứng nguyên, không nháy
                model: ScriptModel {
                    values: dock.rows
                    objectProp: "key"
                }

                Item {
                    id: cell

                    required property int index
                    required property var modelData
                    readonly property var row: dock.rows[index] ?? modelData // modelData có thể đã cũ
                    readonly property bool selected: index === dock.current
                    readonly property string icon: row.entry?.icon ?? ""

                    width: dock.sizeAt(index)
                    height: strip.height

                    Behavior on width {
                        enabled: dock.opened
                        Glide {}
                    }

                    Image {
                        y: parent.height - 28 * dock.u - height
                        width: parent.width
                        height: width
                        // cỡ cố định: phóng to không phải nạp lại icon từng khung hình
                        sourceSize: Qt.size(188 * dock.u, 188 * dock.u)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        mipmap: true
                        source: cell.row.kind !== "app" ? "" : cell.icon.startsWith("/") ? "file://" + cell.icon : Quickshell.iconPath(cell.icon, "application-x-executable")
                    }
                    // phép tính và lệnh không có icon app
                    Rectangle {
                        visible: cell.row.kind !== "app"
                        y: parent.height - 28 * dock.u - height
                        width: parent.width
                        height: width
                        radius: width * 0.24
                        color: dock.theme.accent

                        Text {
                            anchors.centerIn: parent
                            text: String.fromCodePoint(cell.row.glyph ?? 0x20)
                            color: dock.theme.bg
                            font.family: "JetBrainsMono Nerd Font Propo"
                            font.pixelSize: Math.round(94 * dock.u)
                        }
                    }
                    Rectangle {
                        visible: Boolean(cell.row.client) // app đang mở
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - 17 * dock.u
                        width: 8 * dock.u
                        height: width
                        radius: width / 2
                        color: dock.theme.accent
                    }

                    MouseArea {
                        anchors {
                            fill: parent
                            topMargin: parent.height - 28 * dock.u - parent.width
                            leftMargin: -dock.gap / 2
                            rightMargin: -dock.gap / 2
                        }
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // Icon trôi dưới con chuột đứng yên thì không tính là trỏ vào
                        onPositionChanged: mouse => {
                            const at = mapToItem(dock, mouse.x, mouse.y);
                            const moved = Math.abs(at.x - dock.lastMouse.x) + Math.abs(at.y - dock.lastMouse.y) > 1;
                            const first = dock.lastMouse.x < 0;
                            dock.lastMouse = Qt.point(at.x, at.y);
                            if (moved && !first)
                                dock.pointed(cell.index);
                        }
                        onClicked: mouse => dock.picked(cell.index, Boolean(mouse.modifiers & Qt.ShiftModifier))
                    }
                }
            }
        }

        // Bong bóng tên app, đi theo icon đang chọn
        Item {
            id: bubble

            readonly property real middle: dock.row ? (dock.width + dock.searchWidth - dock.total) / 2 + dock.leftOf(dock.current) + dock.sizeAt(dock.current) / 2 : dock.width / 2

            x: middle
            y: bar.y - (dock.row ? 104 : 24) * dock.u

            Behavior on x {
                enabled: dock.opened
                Glide {}
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: -height / 2 - 18 * dock.u
                width: 22 * dock.u
                height: width
                rotation: 45
                radius: 4 * dock.u
                color: dock.theme.bg
                antialiasing: true
            }
            Rectangle {
                width: label.width + 56 * dock.u
                height: label.height + 30 * dock.u
                x: Math.max(20 - bubble.x, Math.min(-width / 2, dock.width - 20 - width - bubble.x))
                y: -height - 18 * dock.u
                radius: 24 * dock.u
                color: dock.theme.bg

                Column {
                    id: label

                    anchors.centerIn: parent
                    spacing: 4 * dock.u

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(implicitWidth, 900 * dock.u)
                        text: dock.row?.title ?? dock.message
                        textFormat: Text.PlainText // tên app / lệnh là dữ liệu bên ngoài
                        elide: Text.ElideRight
                        color: dock.theme.fg
                        font.family: dock.theme.mono
                        font.pixelSize: Math.round((dock.row ? 30 : 20) * dock.u)
                        font.bold: dock.row !== null
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: text !== ""
                        text: dock.row?.note ?? ""
                        textFormat: Text.PlainText
                        color: dock.row?.client ? dock.theme.accent : dock.theme.fgDim
                        font.family: dock.theme.mono
                        font.pixelSize: Math.round(17 * dock.u)
                    }
                }
            }
        }
    }
}
