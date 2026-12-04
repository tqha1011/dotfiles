import QtQuick
import Quickshell

Tile {
    id: tile

    readonly property var weekdays: ["Chủ Nhật", "Thứ Hai", "Thứ Ba", "Thứ Tư", "Thứ Năm", "Thứ Sáu", "Thứ Bảy"]

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Column {
        anchors.centerIn: parent
        spacing: 0

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "HH")
            font.pixelSize: 92
            font.weight: Font.ExtraBold
            height: 98
            verticalAlignment: Text.AlignVCenter
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "mm")
            color: Theme.accent
            font.pixelSize: 92
            font.weight: Font.ExtraBold
            height: 98
            verticalAlignment: Text.AlignVCenter
        }
        Item {
            width: 1
            height: 8
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: tile.weekdays[clock.date.getDay()]
            font.pixelSize: 15
            font.bold: true
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: `${clock.date.getDate()} tháng ${clock.date.getMonth() + 1}, ${clock.date.getFullYear()}`
            color: Theme.dim
        }
    }
}
