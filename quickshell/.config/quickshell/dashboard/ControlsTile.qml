// Âm lượng (PipeWire) và độ sáng (brightnessctl)
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Tile {
    id: tile

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    property real brightness: 0

    function refresh() {
        reader.running = true;
    }

    function setVolume(v) {
        if (sink?.audio) {
            sink.audio.muted = false;
            sink.audio.volume = v;
        }
    }

    function toggleMute() {
        if (sink?.audio)
            sink.audio.muted = !sink.audio.muted;
    }

    PwObjectTracker {
        objects: [tile.sink]
    }

    Process {
        id: reader

        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: tile.brightness = (parseInt(text.split(",")[3]) || 0) / 100
        }
    }

    // Kéo thanh sinh rất nhiều sự kiện: gộp lại, tối đa 25 lần chạy brightnessctl mỗi giây
    Timer {
        id: writer

        interval: 40
        onTriggered: Quickshell.execDetached(["brightnessctl", "-q", "set", Math.max(1, Math.round(tile.brightness * 100)) + "%"])
    }

    Column {
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            margins: 14
        }
        spacing: 12

        LevelBar {
            width: parent.width
            glyph: tile.muted ? 0xF075F : 0xF057E
            tint: tile.muted ? Theme.red : Theme.accent
            value: tile.volume
            onMoved: v => tile.setVolume(v)
            onIconClicked: tile.toggleMute()
        }
        LevelBar {
            width: parent.width
            glyph: 0xF00E0
            tint: Theme.accent2
            value: tile.brightness
            onMoved: v => {
                tile.brightness = Math.max(0.01, v);
                if (!writer.running)
                    writer.start();
            }
        }
    }
}
