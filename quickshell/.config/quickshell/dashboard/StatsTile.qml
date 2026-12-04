// CPU, RAM, pin. Chỉ đọc /proc khi bảng đang mở.
import QtQuick
import Quickshell.Io
import Quickshell.Services.UPower

Tile {
    id: tile

    property real cpu: 0
    property real ram: 0
    property var lastCpu: null

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false

    Timer {
        interval: 1500
        repeat: true
        triggeredOnStart: true
        running: tile.shown
        onTriggered: reader.running = true
    }

    Process {
        id: reader

        command: ["cat", "/proc/stat", "/proc/meminfo"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.slice(0, text.indexOf("\n")).trim().split(/\s+/).slice(1).map(Number);
                const total = f.slice(0, 8).reduce((a, b) => a + b, 0);
                const idle = f[3] + f[4];
                if (tile.lastCpu && total > tile.lastCpu.total)
                    tile.cpu = 1 - (idle - tile.lastCpu.idle) / (total - tile.lastCpu.total);
                tile.lastCpu = {
                    total: total,
                    idle: idle
                };
                const kb = key => Number(text.match(new RegExp(key + ":\\s+(\\d+)"))?.[1] ?? 0);
                tile.ram = 1 - kb("MemAvailable") / kb("MemTotal");
            }
        }
    }

    component Meter: Item {
        id: meter

        property string name
        property real value
        property color tint

        height: 16

        Label {
            width: 34
            anchors.verticalCenter: parent.verticalCenter
            text: meter.name
            color: Theme.dim
            font.pixelSize: 11
        }
        Rectangle {
            x: 40
            width: parent.width - 80
            height: 6
            radius: 3
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.alpha(Theme.fg, 0.1)

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, meter.value))
                height: parent.height
                radius: 3
                color: meter.tint

                Behavior on width {
                    NumberAnimation {
                        duration: 400
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
        Label {
            width: 34
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            horizontalAlignment: Text.AlignRight
            text: Math.round(meter.value * 100) + "%"
            font.pixelSize: 11
        }
    }

    Column {
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            margins: 14
        }
        spacing: 10

        Meter {
            width: parent.width
            name: "CPU"
            value: tile.cpu
            tint: Theme.cyan
        }
        Meter {
            width: parent.width
            name: "RAM"
            value: tile.ram
            tint: Theme.accent2
        }
        Meter {
            width: parent.width
            visible: tile.hasBattery
            name: "Pin"
            value: tile.battery?.percentage ?? 0
            tint: value <= 0.15 ? Theme.red : Theme.green
        }
    }
}
