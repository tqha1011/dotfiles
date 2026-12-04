import QtQuick

Tile {
    id: tile

    property date today: new Date()
    property int shift: 0 // số tháng lệch so với tháng hiện tại

    readonly property date first: new Date(today.getFullYear(), today.getMonth() + shift, 1)
    readonly property int lead: (first.getDay() + 6) % 7 // tuần bắt đầu từ thứ Hai
    readonly property real cell: (width - 20) / 7

    function reset() {
        today = new Date();
        shift = 0;
    }

    Item {
        id: header

        x: 10
        y: 8
        width: parent.width - 20
        height: 28

        IconButton {
            size: 26
            glyph: 0xF0141
            onClicked: tile.shift--
        }
        Label {
            anchors.centerIn: parent
            text: `Tháng ${tile.first.getMonth() + 1}, ${tile.first.getFullYear()}`
            font.bold: true

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: tile.shift = 0
            }
        }
        IconButton {
            anchors.right: parent.right
            size: 26
            glyph: 0xF0142
            onClicked: tile.shift++
        }
    }

    Grid {
        anchors {
            top: header.bottom
            topMargin: 6
            left: header.left
        }
        columns: 7

        Repeater {
            model: ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]

            Label {
                required property string modelData

                width: tile.cell
                height: 22
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: modelData
                color: Theme.muted
                font.pixelSize: 10
            }
        }

        Repeater {
            model: 42

            Item {
                id: day

                required property int index
                readonly property date value: new Date(tile.first.getFullYear(), tile.first.getMonth(), index - tile.lead + 1)
                readonly property bool inMonth: value.getMonth() === tile.first.getMonth()
                readonly property bool isToday: value.toDateString() === tile.today.toDateString()

                width: tile.cell
                height: 28

                Rectangle {
                    anchors.centerIn: parent
                    width: 25
                    height: 25
                    radius: 13
                    visible: day.isToday && day.inMonth
                    color: Theme.accent
                }
                Label {
                    anchors.centerIn: parent
                    text: day.value.getDate()
                    color: day.isToday && day.inMonth ? Theme.bg : day.inMonth ? Theme.fg : Qt.alpha(Theme.muted, 0.6)
                    font.bold: day.isToday
                    font.pixelSize: 11
                }
            }
        }
    }
}
