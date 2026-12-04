// Menu nguồn: năm lát cắt nghiêng, mỗi lát là một ô cửa nhìn vào hình nền hiện tại.
//   đóng/mở:   ~/.config/hypr/scripts/power-menu.sh   (SUPER+Escape, icon nguồn trên waybar)
// Tắt máy, khởi động lại, đăng xuất phải bấm hai lần. Chạy theo yêu cầu, đóng xong là thoát.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.UPower

ShellRoot {
    id: root

    property bool opened: false
    property bool shown: false
    property int selected: 0 // mặc định là "Khóa": lỡ bấm Enter cũng vô hại
    property int armed: -1   // lát đang chờ bấm lần hai
    property var pending: [] // lệnh chạy sau khi menu đã đóng
    property var pointer: null // vị trí chuột lần trước
    property int uptime: 0   // giây
    property string wallpaper: ""

    readonly property var actions: [
        { label: "Khóa", glyph: 0xF033E, keys: [Qt.Key_L], hint: "L", confirm: false, command: ["loginctl", "lock-session"] },
        { label: "Ngủ", glyph: 0xF04B2, keys: [Qt.Key_S, Qt.Key_U], hint: "S", confirm: false, command: ["systemctl", "suspend"] },
        { label: "Tắt máy", glyph: 0xF0425, keys: [Qt.Key_P], hint: "P", confirm: true, command: ["systemctl", "poweroff"] },
        { label: "Khởi động lại", glyph: 0xF0709, keys: [Qt.Key_R], hint: "R", confirm: true, command: ["systemctl", "reboot"] },
        { label: "Đăng xuất", glyph: 0xF0343, keys: [Qt.Key_E], hint: "E", confirm: true, command: ["hyprctl", "dispatch", "hl.dsp.exit()"] }
    ]

    // Màu theo bảng màu hiện tại (theme-render.py ghi), dự phòng TokyoNight
    property var tokens: ({})
    readonly property color bg: tokens.bg ?? "#1a1b26"
    readonly property color bgDark: tokens.bg_dark ?? "#16161e"
    readonly property color fg: tokens.fg ?? "#c0caf5"
    readonly property color fgDim: tokens.fg_dim ?? "#a9b1d6"
    readonly property color accent: tokens.accent ?? "#7aa2f7"
    readonly property color red: tokens.red ?? "#f7768e"
    readonly property string mono: "JetBrainsMono Nerd Font"

    readonly property var battery: UPower.displayDevice
    readonly property string userName: {
        const u = Quickshell.env("USER") ?? "";
        return u.charAt(0).toUpperCase() + u.slice(1);
    }
    readonly property string summary: {
        const h = Math.floor(uptime / 3600), m = Math.floor(uptime % 3600 / 60);
        const up = "đã bật máy " + (h > 0 ? h + " giờ " : "") + m + " phút";
        return battery?.isLaptopBattery ? `Pin ${Math.round(battery.percentage * 100)}%, ${up}` : up.charAt(0).toUpperCase() + up.slice(1);
    }

    Component.onCompleted: show()

    function show() {
        const focused = Hyprland.focusedMonitor?.name;
        window.screen = Quickshell.screens.find(s => s.name === focused) ?? Quickshell.screens[0];
        selected = 0;
        armed = -1;
        pointer = null;
        shown = false;
        opened = true;
        reader.running = true;
    }

    function hide() {
        opened = false;
        shown = false;
        armed = -1;
    }

    function select(i) {
        const next = (i + actions.length) % actions.length;
        if (next !== selected)
            armed = -1;
        selected = next;
    }

    // Chỉ chọn khi chuột thật sự di chuyển: lát trượt qua dưới con trỏ đứng yên thì không tính
    function hover(i, at) {
        const moved = pointer !== null && Math.hypot(at.x - pointer.x, at.y - pointer.y) > 2;
        if (pointer === null || moved)
            pointer = at;
        if (moved)
            select(i);
    }

    function activate(i) {
        if (!opened || !shown)
            return;
        select(i);
        if (actions[selected].confirm && armed !== selected) {
            armed = selected;
            disarm.restart();
            return;
        }
        pending = actions[selected].command;
        hide();
        delayed.start();
    }

    function run(command) {
        Quickshell.execDetached(command);
    }

    Process {
        id: reader

        command: ["bash", "-c", `cut -d. -f1 /proc/uptime; readlink -e "$HOME/.cache/current-wallpaper"`]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                root.uptime = Number(lines[0]) || 0;
                root.wallpaper = lines[1] ? "file://" + lines[1].split("/").map(encodeURIComponent).join("/") : "";
                Qt.callLater(() => root.shown = root.opened);
            }
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/theme/palette.json"
        blockLoading: true
        onLoaded: {
            try {
                root.tokens = JSON.parse(text());
            } catch (e) {
                console.warn("palette.json: " + e);
            }
        }
    }

    Timer {
        id: disarm

        interval: 3000
        onTriggered: root.armed = -1
    }

    // Chờ menu đóng hẳn rồi mới khóa / ngủ
    Timer {
        id: delayed

        interval: 180
        onTriggered: root.run(root.pending)
    }

    Timer {
        interval: 600
        running: !root.opened
        onTriggered: Qt.quit()
    }

    IpcHandler {
        target: "power"

        function toggle(): void {
            if (root.opened)
                root.hide();
            else
                root.show();
        }
    }

    PanelWindow {
        id: window

        visible: root.opened || stage.opacity > 0
        color: "transparent"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore // phủ cả waybar

        WlrLayershell.namespace: "power-menu"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        FocusScope {
            id: stage

            readonly property real tall: 400
            readonly property real lean: 0.18
            readonly property real narrow: 190
            readonly property real wide: 400
            readonly property real gap: 14
            readonly property real total: (root.actions.length - 1) * (narrow + gap) + wide
            readonly property real originX: (width - total) / 2
            readonly property real originY: (height - tall) / 2 + 20

            anchors.fill: parent
            focus: true
            opacity: root.shown ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: root.shown ? 200 : 150
                    easing.type: root.shown ? Easing.OutCubic : Easing.InQuart
                }
            }

            Keys.onPressed: event => {
                event.accepted = true;
                const hot = root.actions.findIndex(a => a.keys.includes(event.key));
                if (event.key === Qt.Key_Left || event.key === Qt.Key_H || event.key === Qt.Key_Backtab)
                    root.select(root.selected - 1);
                else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab)
                    root.select(root.selected + 1);
                else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q)
                    root.hide();
                else if (event.isAutoRepeat)
                    return; // giữ phím không được tính là bấm lần hai
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)
                    root.activate(root.selected);
                else if (hot >= 0)
                    root.activate(hot);
                else
                    event.accepted = false;
            }

            // Nguồn ảnh dùng chung cho các lát
            Image {
                id: picture

                width: stage.width
                height: stage.height
                source: root.wallpaper
                sourceSize: Qt.size(width, height)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(root.bgDark, 0.72) // Hyprland blur phía sau (layer rule power-menu)
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.hide()
            }

            Column {
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    bottom: strip.top
                    bottomMargin: 4
                }
                spacing: 8

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Tạm biệt, " + root.userName
                    textFormat: Text.PlainText
                    color: root.fg
                    font.family: root.mono
                    font.pixelSize: 34
                    font.weight: Font.ExtraBold
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.summary
                    color: root.fgDim
                    font.family: root.mono
                    font.pixelSize: 14
                }
            }

            // Một layer multisample cố định cho cả dải: cạnh nghiêng mịn, không cấp phát lại khi lát đổi cỡ
            Item {
                id: strip

                y: stage.originY - 70
                width: stage.width
                height: stage.tall + 140
                layer.enabled: true
                layer.samples: 4

                Repeater {
                    model: root.actions

                    Item {
                        id: slice

                        required property int index
                        required property var modelData

                        readonly property bool current: index === root.selected
                        readonly property bool armed: index === root.armed
                        readonly property color tint: armed || (current && modelData.confirm) ? root.red : root.accent
                        property real reveal: 0

                        x: stage.originX + index * (stage.narrow + stage.gap) + (index > root.selected ? stage.wide - stage.narrow : 0)
                        y: 70 + (1 - reveal) * 60
                        width: current ? stage.wide : stage.narrow
                        height: stage.tall
                        opacity: reveal

                        Behavior on x {
                            NumberAnimation {
                                duration: 360
                                easing.type: Easing.OutBack
                                easing.overshoot: 0.9
                            }
                        }
                        Behavior on width {
                            NumberAnimation {
                                duration: 360
                                easing.type: Easing.OutBack
                                easing.overshoot: 0.9
                            }
                        }

                        states: State {
                            name: "in"
                            when: root.shown
                            PropertyChanges {
                                slice.reveal: 1
                            }
                        }
                        transitions: Transition {
                            to: "in"
                            SequentialAnimation {
                                PauseAnimation {
                                    duration: slice.index * 40
                                }
                                NumberAnimation {
                                    property: "reveal"
                                    duration: 360
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 1.4
                                }
                            }
                        }

                        Item {
                            id: slant

                            anchors.fill: parent
                            clip: true
                            transform: Matrix4x4 {
                                matrix: Qt.matrix4x4(1, -stage.lean, 0, stage.lean * stage.tall / 2,
                                                     0, 1, 0, 0,
                                                     0, 0, 1, 0,
                                                     0, 0, 0, 1)
                            }

                            Rectangle {
                                anchors.fill: parent
                                color: root.bg
                            }
                            // Ảnh đứng yên theo màn hình (và nghiêng ngược lại): các lát như ô cửa của cùng một bức
                            ShaderEffectSource {
                                x: -slice.x
                                y: -stage.originY
                                width: stage.width
                                height: stage.height
                                sourceItem: picture
                                transform: Matrix4x4 {
                                    matrix: Qt.matrix4x4(1, stage.lean, 0, -stage.lean * (stage.originY + stage.tall / 2),
                                                         0, 1, 0, 0,
                                                         0, 0, 1, 0,
                                                         0, 0, 0, 1)
                                }
                            }
                            Rectangle {
                                anchors.fill: parent
                                color: root.bgDark
                                opacity: slice.current ? 0.35 : 0.78

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: 200
                                    }
                                }
                            }
                            Rectangle {
                                anchors.fill: parent
                                opacity: slice.armed ? 0.55 : slice.current ? 0.35 : 0
                                gradient: Gradient {
                                    GradientStop { position: 0.35; color: "transparent" }
                                    GradientStop { position: 1.0; color: slice.tint }
                                }
                            }
                            // Thời gian còn lại để bấm lần hai
                            Rectangle {
                                anchors.bottom: parent.bottom
                                height: 6
                                color: root.red
                                visible: slice.armed

                                NumberAnimation on width {
                                    running: slice.armed
                                    from: stage.wide
                                    to: 0
                                    duration: 3000
                                }
                            }
                            Rectangle {
                                anchors.fill: parent
                                color: "transparent"
                                border.width: slice.current ? 2 : 1
                                border.color: slice.current ? slice.tint : Qt.alpha(root.fg, 0.16)
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPositionChanged: mouse => root.hover(slice.index, mapToItem(stage, mouse.x, mouse.y))
                                onClicked: root.activate(slice.index)
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 14

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: String.fromCodePoint(slice.modelData.glyph)
                                color: slice.current ? root.fg : Qt.alpha(root.fg, 0.6)
                                font.family: "JetBrainsMono Nerd Font Propo"
                                font.pixelSize: slice.current ? 92 : 54

                                Behavior on font.pixelSize {
                                    NumberAnimation {
                                        duration: 300
                                        easing.type: Easing.OutBack
                                    }
                                }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: slice.modelData.label
                                color: slice.current ? root.fg : Qt.alpha(root.fg, 0.6)
                                font.family: root.mono
                                font.pixelSize: slice.current ? 24 : 14
                                font.bold: true
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: slice.armed ? "Bấm lần nữa để xác nhận" : "phím " + slice.modelData.hint
                                color: slice.armed ? root.fg : Qt.alpha(root.fgDim, 0.7)
                                font.family: root.mono
                                font.pixelSize: 12
                                font.bold: slice.armed
                            }
                        }
                    }
                }
            }

            Text {
                anchors {
                    bottom: parent.bottom
                    bottomMargin: 36
                    horizontalCenter: parent.horizontalCenter
                }
                text: "← → chọn     Enter thực hiện     tắt máy, khởi động lại, đăng xuất: bấm hai lần     Esc đóng"
                color: Qt.alpha(root.fgDim, 0.7)
                font.family: root.mono
                font.pixelSize: 12
            }
        }
    }
}
