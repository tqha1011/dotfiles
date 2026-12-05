// Một thẻ thông báo, dùng cho cả popup lẫn bảng lịch sử. Mọi chữ là PlainText: nội dung đến từ bên ngoài.
import QtQuick
import Quickshell.Widgets

Rectangle {
    id: card

    required property var palette // Notifications (lấy màu)
    property string app
    property string summary
    property string body
    property string picture
    property int glyph: 0xF009A
    property int progress: -1 // 0..100, âm = không có thanh
    property color tint: palette.accent
    property color edge: Qt.alpha(palette.fg, 0.14)
    property string stamp
    property var actions: []
    property bool closable: false

    signal clicked
    signal closed
    signal actionPicked(var action)

    implicitHeight: content.implicitHeight + 28
    radius: 20
    color: Qt.alpha(palette.bg, 0.82)
    border.width: 1
    border.color: edge

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => mouse.button === Qt.RightButton ? card.closed() : card.clicked()
    }

    ClippingRectangle {
        id: thumb

        readonly property bool large: card.app === "Hyprshot" // icon chính là ảnh vừa chụp

        x: 16
        y: 16
        width: card.picture === "" ? 0 : large ? 96 : 40
        height: large ? 60 : 40
        radius: 10
        color: "transparent"
        visible: card.picture !== ""

        Image {
            anchors.fill: parent
            source: card.picture
            sourceSize: Qt.size(192, 192)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false // colorpick ghi đè cùng một file
        }
    }

    Column {
        id: content

        x: thumb.visible ? thumb.x + thumb.width + 12 : 18
        y: 14
        width: card.width - x - 18
        spacing: 3

        Item {
            width: parent.width
            height: 15
            visible: card.app !== ""

            Text {
                width: parent.width - 100
                text: String.fromCodePoint(card.glyph) + "  " + card.app
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: card.palette.muted
                font.family: card.palette.mono
                font.pixelSize: 11
            }
            Text {
                anchors.right: parent.right
                visible: !(card.closable && area.containsMouse)
                text: card.stamp
                color: card.palette.muted
                font.family: card.palette.mono
                font.pixelSize: 11
            }
        }
        Text {
            width: parent.width
            text: card.summary
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            color: card.palette.fg
            font.family: card.palette.mono
            font.pixelSize: 13
            font.bold: true
        }
        Text {
            width: parent.width
            visible: text !== ""
            text: card.body
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            color: card.palette.fgDim
            font.family: card.palette.mono
            font.pixelSize: 12
        }
        Item {
            width: parent.width
            height: 14
            visible: card.progress >= 0

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 8
                radius: 4
                color: Qt.alpha(card.palette.fg, 0.12)

                Rectangle {
                    width: parent.width * Math.min(100, Math.max(0, card.progress)) / 100
                    height: parent.height
                    radius: 4
                    color: card.tint

                    Behavior on width {
                        NumberAnimation {
                            duration: 160
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }
        }
        Row {
            spacing: 8
            topPadding: 5
            visible: card.actions.length > 0

            Repeater {
                model: card.actions

                Rectangle {
                    id: button

                    required property var modelData

                    width: label.implicitWidth + 22
                    height: 26
                    radius: 13
                    color: Qt.alpha(card.palette.fg, press.containsMouse ? 0.18 : 0.09)

                    Text {
                        id: label

                        anchors.centerIn: parent
                        text: button.modelData.text
                        textFormat: Text.PlainText
                        color: card.palette.fg
                        font.family: card.palette.mono
                        font.pixelSize: 11
                    }
                    MouseArea {
                        id: press

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: card.actionPicked(button.modelData)
                    }
                }
            }
        }
    }

    Text {
        anchors {
            right: parent.right
            rightMargin: 16
            top: parent.top
            topMargin: 10
        }
        visible: card.closable && area.containsMouse
        text: String.fromCodePoint(0xF0156)
        color: card.palette.fg
        font.family: "JetBrainsMono Nerd Font Propo"
        font.pixelSize: 15

        MouseArea {
            anchors.fill: parent
            anchors.margins: -8
            cursorShape: Qt.PointingHandCursor
            onClicked: card.closed()
        }
    }
}
