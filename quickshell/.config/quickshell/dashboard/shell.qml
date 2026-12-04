// Bảng điều khiển trung tâm: đồng hồ, nhạc, lịch, âm lượng, độ sáng, máy.
//   đóng/mở:   ~/.config/hypr/scripts/dashboard.sh   (bấm đồng hồ trên waybar, SUPER+D)
// Chạy theo yêu cầu như net-panel: đóng xong là thoát, không chiếm RAM lúc không dùng.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import Quickshell.Services.Mpris

ShellRoot {
    id: root

    property bool opened: false
    property real closedAt: 0
    property string wallpaperPath: ""

    // Ưu tiên trình phát đang chạy, không có thì cái đầu tiên
    readonly property MprisPlayer player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null

    Component.onCompleted: show()

    function show() {
        const focused = Hyprland.focusedMonitor?.name;
        window.screen = Quickshell.screens.find(s => s.name === focused) ?? Quickshell.screens[0];
        opened = true;
        wallpaperReader.running = true;
        controls.refresh();
        calendar.reset();
        panel.forceActiveFocus();
    }

    function hide() {
        if (!opened)
            return;
        opened = false;
        closedAt = Date.now();
    }

    Process {
        id: wallpaperReader

        command: ["sh", "-c", "readlink -e \"$HOME/.cache/current-wallpaper\""]
        stdout: StdioCollector {
            onStreamFinished: root.wallpaperPath = text.trim()
        }
    }

    Timer {
        interval: 600
        running: !root.opened
        onTriggered: Qt.quit()
    }

    IpcHandler {
        target: "dashboard"

        function toggle(): void {
            // Bấm đồng hồ lúc bảng đang mở: focus grab đã đóng bảng trước khi lệnh này tới,
            // nên bỏ qua lệnh mở lại ngay sau đó
            if (root.opened)
                root.hide();
            else if (Date.now() - root.closedAt > 300)
                root.show();
        }
    }

    PanelWindow {
        id: window

        visible: root.opened || panel.opacity > 0
        color: "transparent"
        anchors.top: true // chỉ neo cạnh trên: nằm giữa theo chiều ngang
        exclusiveZone: 0 // nằm dưới vùng waybar đã giữ
        implicitWidth: 940
        implicitHeight: 470
        mask: Region {
            item: panel
        }

        WlrLayershell.namespace: "dashboard"
        WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        HyprlandFocusGrab {
            windows: [window]
            active: root.opened
            onCleared: root.hide()
        }

        FocusScope {
            id: panel

            x: 18
            y: 6
            width: 904
            height: 428
            focus: true
            transformOrigin: Item.Top
            opacity: 0
            scale: 0.85

            Keys.onPressed: event => {
                event.accepted = true;
                if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q)
                    root.hide();
                else if (event.key === Qt.Key_Space && root.player?.canTogglePlaying)
                    root.player.togglePlaying();
                else if (event.key === Qt.Key_Left && root.player?.canGoPrevious)
                    root.player.previous();
                else if (event.key === Qt.Key_Right && root.player?.canGoNext)
                    root.player.next();
                else if (event.key === Qt.Key_Up)
                    controls.setVolume(Math.min(1, controls.volume + 0.05));
                else if (event.key === Qt.Key_Down)
                    controls.setVolume(Math.max(0, controls.volume - 0.05));
                else if (event.key === Qt.Key_M)
                    controls.toggleMute();
                else
                    event.accepted = false;
            }

            states: State {
                name: "open"
                when: root.opened
                PropertyChanges {
                    panel.opacity: 1
                    panel.scale: 1
                }
            }
            transitions: [
                Transition {
                    to: "open"
                    ParallelAnimation {
                        NumberAnimation {
                            property: "opacity"
                            duration: 180
                        }
                        NumberAnimation {
                            property: "scale"
                            duration: 360
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.6
                        }
                    }
                },
                Transition {
                    from: "open"
                    NumberAnimation {
                        properties: "opacity,scale"
                        duration: 150
                        easing.type: Easing.InQuart
                    }
                }
            ]

            RectangularShadow {
                anchors.fill: parent
                offset.y: 6
                radius: 28
                blur: 18
                color: Qt.alpha("black", 0.2) // dưới ignore_alpha của layer rule nên không bị blur
            }

            ClippingRectangle {
                anchors.fill: parent
                radius: 28
                color: Qt.alpha(Theme.bg, 0.8) // Hyprland blur phía sau

                // Điểm nhấn: kính nhuộm theo màu ảnh bìa (không có nhạc thì theo hình nền)
                Image {
                    id: glowSource

                    anchors.fill: parent
                    source: media.art
                    sourceSize: Qt.size(96, 48) // sẽ bị làm nhòe hết cỡ, không cần ảnh lớn
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: false
                }
                MultiEffect {
                    anchors.fill: parent
                    source: glowSource
                    blurEnabled: true
                    blur: 1
                    blurMax: 64
                    saturation: 0.35
                    autoPaddingEnabled: false
                    opacity: glowSource.status === Image.Ready ? 0.28 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 400
                        }
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: 28
                color: "transparent"
                border.width: 1
                border.color: Theme.edge
            }

            ClockTile {
                x: 16
                y: 16
                width: 232
                height: 276
                shown: root.opened
                delay: 40
            }
            ControlsTile {
                id: controls

                x: 16
                y: 304
                width: 232
                height: 108
                shown: root.opened
                delay: 130
            }
            MediaTile {
                id: media

                x: 260
                y: 16
                width: 372
                height: 396
                shown: root.opened
                delay: 80
                player: root.player
                wallpaper: root.wallpaperPath === "" ? "" : "file://" + root.wallpaperPath.split("/").map(encodeURIComponent).join("/")
                wallpaperName: root.wallpaperPath.slice(root.wallpaperPath.lastIndexOf("/") + 1).replace(/\.[^.]+$/, "").replace(/[-_]+/g, " ")
            }
            CalendarTile {
                id: calendar

                x: 644
                y: 16
                width: 244
                height: 276
                shown: root.opened
                delay: 120
            }
            StatsTile {
                x: 644
                y: 304
                width: 244
                height: 108
                shown: root.opened
                delay: 170
            }
        }
    }
}
