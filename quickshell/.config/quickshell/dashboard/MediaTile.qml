// Bài đang phát (MPRIS: trình duyệt, Spotify, mpv…). Không có gì phát thì khoe hình nền hiện tại.
import QtQuick
import Quickshell.Widgets
import Quickshell.Services.Mpris

Tile {
    id: tile

    property MprisPlayer player: null
    property url wallpaper
    property string wallpaperName

    readonly property bool hasArt: (player?.trackArtUrl ?? "") !== ""
    readonly property url art: hasArt ? player.trackArtUrl : wallpaper
    readonly property bool seekable: (player?.lengthSupported ?? false) && (player?.positionSupported ?? false) && player.length > 0

    function time(seconds) {
        const s = Math.max(0, Math.floor(seconds));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    // MPRIS không tự báo vị trí thay đổi, phải hỏi lại
    Timer {
        interval: 1000
        repeat: true
        running: tile.shown && (tile.player?.isPlaying ?? false)
        onTriggered: tile.player.positionChanged()
    }

    ClippingRectangle {
        id: cover

        x: 12
        y: 12
        width: parent.width - 24
        height: tile.player ? 228 : parent.height - 76 // không có nút điều khiển thì ảnh chiếm chỗ
        radius: 14
        color: Theme.inner

        Image {
            anchors.fill: parent
            source: tile.art
            sourceSize: Qt.size(width, height)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }

    Column {
        anchors {
            top: cover.bottom
            topMargin: 12
            left: cover.left
            right: cover.right
        }
        spacing: 3

        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: tile.player ? (tile.player.trackTitle || tile.player.identity) : "Không có nhạc đang phát"
            font.pixelSize: 15
            font.bold: true
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: tile.player ? tile.player.trackArtist : tile.wallpaperName
            color: Theme.dim
        }
    }

    Row {
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: progress.top
            bottomMargin: 6
        }
        spacing: 18
        visible: tile.player !== null

        IconButton {
            anchors.verticalCenter: parent.verticalCenter
            glyph: 0xF04AE
            enabled: tile.player?.canGoPrevious ?? false
            onClicked: tile.player.previous()
        }
        IconButton {
            size: 46
            primary: true
            glyph: tile.player?.isPlaying ? 0xF03E4 : 0xF040A
            enabled: tile.player?.canTogglePlaying ?? false
            onClicked: tile.player.togglePlaying()
        }
        IconButton {
            anchors.verticalCenter: parent.verticalCenter
            glyph: 0xF04AD
            enabled: tile.player?.canGoNext ?? false
            onClicked: tile.player.next()
        }
    }

    Item {
        id: progress

        anchors {
            left: cover.left
            right: cover.right
            bottom: parent.bottom
            bottomMargin: 10
        }
        height: 24
        opacity: tile.seekable ? 1 : 0

        Rectangle {
            id: rail

            width: parent.width
            height: 4
            radius: 2
            color: Qt.alpha(Theme.fg, 0.12)

            Rectangle {
                width: tile.seekable ? parent.width * Math.min(1, tile.player.position / tile.player.length) : 0
                height: parent.height
                radius: 2
                color: Theme.accent
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -7
                enabled: tile.seekable && tile.player.canSeek
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => tile.player.position = Math.max(0, Math.min(1, (mouse.x - 7) / rail.width)) * tile.player.length
            }
        }
        Label {
            anchors.bottom: parent.bottom
            text: tile.seekable ? tile.time(tile.player.position) : ""
            color: Theme.dim
            font.pixelSize: 10
        }
        Label {
            anchors {
                right: parent.right
                bottom: parent.bottom
            }
            text: tile.seekable ? tile.time(tile.player.length) : ""
            color: Theme.dim
            font.pixelSize: 10
        }
    }
}
