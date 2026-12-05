// Bảng chọn hình nền: dải ảnh cắt nghiêng, ảnh đang chọn bung rộng ra.
//   đóng/mở:   ~/.config/hypr/scripts/hub.sh wallpaper   (SUPER+W)
// Nằm trong tiến trình chạy ngầm để bấm là hiện; đóng xong thì bỏ danh sách ảnh để trả RAM.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    property bool opened: false // cửa sổ đang mở
    property bool shown: false  // danh sách đã đọc xong, chạy animation hiện ra
    property bool loaded: false
    property var files: []
    property var thumbs: ({}) // đường dẫn ảnh gốc → ảnh thu nhỏ còn mới
    property string currentPath: ""
    property int index: 0

    // Màu theo bảng màu hiện tại (theme-render.py ghi), dự phòng TokyoNight
    property var tokens: ({})
    readonly property color bgDark: tokens.bg_dark ?? "#16161e"
    readonly property color fg: tokens.fg ?? "#c0caf5"
    readonly property color fgDim: tokens.fg_dim ?? "#a9b1d6"
    readonly property color accent: tokens.accent ?? "#7aa2f7"
    readonly property string mono: "JetBrainsMono Nerd Font"

    function show() {
        const focused = Hyprland.focusedMonitor?.name;
        window.screen = Quickshell.screens.find(s => s.name === focused) ?? Quickshell.screens[0];
        shown = false;
        loaded = false;
        files = [];
        opened = true;
        lister.running = true;
    }

    function hide() {
        opened = false;
        shown = false;
    }

    function move(step) {
        select(index + step);
    }

    function select(i) {
        index = Math.max(0, Math.min(files.length - 1, i));
    }

    function apply() {
        if (!opened || files.length === 0)
            return;
        Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/set-wallpaper.sh", files[index]]);
        hide();
    }

    // "tokyo-wet-street.jpg" → "tokyo wet street"
    function prettyName(path) {
        return path.slice(path.lastIndexOf("/") + 1).replace(/\.[^.]+$/, "").replace(/[-_]+/g, " ");
    }

    function fileUrl(path) {
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    // Dòng đầu là wallpaper hiện tại, các dòng sau là "ảnh gốc <tab> ảnh thu nhỏ (nếu có)", xếp theo tên
    Process {
        id: lister

        command: ["bash", "-c", `
            readlink -e "$HOME/.cache/current-wallpaper" || echo
            shopt -s nullglob nocaseglob
            for f in "$HOME"/.local/share/wallpapers/*.{jpg,jpeg,png,webp}; do
                t="$HOME/.cache/wall-picker/\${f##*/}.jpg"
                [[ -e $t && ! $f -nt $t ]] || t=
                printf '%s\\t%s\\t%s\\n' "\${f##*/}" "$(realpath "$f")" "$t"
            done | sort -f | cut -f2,3
        `]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                root.currentPath = lines.shift() ?? "";
                const pairs = lines.filter(l => l !== "").map(l => l.split("\t"));
                const list = pairs.map(p => p[0]);
                const found = {}; // QML không có Object.fromEntries
                for (const p of pairs)
                    if (p[1])
                        found[p[0]] = p[1];
                root.thumbs = found;
                // ảnh chưa có bản thu nhỏ thì lần này dùng ảnh gốc, tạo ngầm cho lần sau
                Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/wall-thumbs.sh"]);
                root.index = Math.max(0, list.indexOf(root.currentPath));
                root.files = list;
                root.loaded = true;
                Qt.callLater(() => root.shown = root.opened);
            }
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/theme/palette.json"
        blockLoading: true
        watchChanges: true // tiến trình sống lâu: đổi theme-mode phải đổi màu theo
        onFileChanged: reload()
        onLoaded: {
            try {
                root.tokens = JSON.parse(text());
            } catch (e) {
                console.warn("palette.json: " + e);
            }
        }
    }

    // Trễ hơn animation đóng: hủy các lát để không giữ ảnh trong RAM
    Timer {
        interval: 400
        running: !root.opened && root.files.length > 0
        onTriggered: root.files = []
    }

    IpcHandler {
        target: "wallpaper"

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

        WlrLayershell.namespace: "wall-picker"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        FocusScope {
            id: stage

            anchors.fill: parent
            focus: true
            opacity: root.opened ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: root.opened ? 200 : 150
                    easing.type: root.opened ? Easing.OutCubic : Easing.InQuart
                }
            }

            Keys.onPressed: event => {
                event.accepted = true;
                switch (event.key) {
                case Qt.Key_Left:
                case Qt.Key_H:
                    root.move(-1);
                    break;
                case Qt.Key_Right:
                case Qt.Key_L:
                    root.move(1);
                    break;
                case Qt.Key_PageUp:
                    root.move(-5);
                    break;
                case Qt.Key_PageDown:
                    root.move(5);
                    break;
                case Qt.Key_Home:
                    root.select(0);
                    break;
                case Qt.Key_End:
                    root.select(root.files.length - 1);
                    break;
                case Qt.Key_R:
                    root.select(Math.floor(Math.random() * root.files.length));
                    break;
                case Qt.Key_Return:
                case Qt.Key_Enter:
                case Qt.Key_Space:
                    root.apply();
                    break;
                case Qt.Key_Escape:
                case Qt.Key_Q:
                    root.hide();
                    break;
                default:
                    event.accepted = false;
                }
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(root.bgDark, 0.62) // Hyprland blur phía sau (layer rule wall-picker)
            }

            MouseArea {
                property real travel: 0

                anchors.fill: parent
                onClicked: root.hide()
                onWheel: wheel => {
                    // cộng dồn: touchpad gửi nhiều bước nhỏ
                    travel += wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x;
                    while (Math.abs(travel) >= 120) {
                        root.move(travel > 0 ? -1 : 1);
                        travel -= Math.sign(travel) * 120;
                    }
                }
            }

            Item {
                id: strip

                readonly property real tall: Math.round(Math.min(500, stage.height * 0.46))
                readonly property real lean: 0.18 // độ nghiêng: px ngang trên mỗi px dọc
                readonly property real wide: Math.round(Math.min(tall * 1.6, stage.width * 0.6))
                readonly property real narrow: 108
                readonly property real gap: 14

                width: parent.width
                height: tall
                anchors.verticalCenter: parent.verticalCenter
                scale: root.opened ? 1 : 0.9

                Behavior on scale {
                    NumberAnimation {
                        duration: 150
                        easing.type: Easing.InQuart
                    }
                }

                Repeater {
                    model: root.files

                    Item {
                        id: slice

                        required property int index
                        required property string modelData

                        readonly property int offset: index - root.index
                        readonly property bool selected: offset === 0
                        readonly property real leftEdge: (strip.width - strip.wide) / 2
                        property real reveal: 0

                        x: selected ? leftEdge
                            : offset < 0 ? leftEdge + offset * (strip.narrow + strip.gap)
                            : leftEdge + strip.wide + strip.gap + (offset - 1) * (strip.narrow + strip.gap)
                        y: (1 - reveal) * 70
                        width: selected ? strip.wide : strip.narrow
                        height: strip.tall
                        opacity: reveal
                        visible: x < strip.width + 300 && x + width > -300

                        // x và width dùng chung một đường cong nên khoảng cách giữa các lát luôn đều
                        Behavior on x {
                            enabled: root.shown
                            NumberAnimation {
                                duration: 380
                                easing.type: Easing.OutBack
                                easing.overshoot: 0.9
                            }
                        }
                        Behavior on width {
                            enabled: root.shown
                            NumberAnimation {
                                duration: 380
                                easing.type: Easing.OutBack
                                easing.overshoot: 0.9
                            }
                        }

                        // Mở ra: lát đang chọn lên trước, hai bên nối theo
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
                                    duration: Math.min(Math.abs(slice.offset), 7) * 35
                                }
                                NumberAnimation {
                                    property: "reveal"
                                    duration: 360
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 1.4
                                }
                            }
                        }

                        // Vẽ vào layer có multisample để cạnh nghiêng không răng cưa
                        Item {
                            x: -strip.lean * strip.tall / 2 - 2
                            width: slice.width + strip.lean * strip.tall + 4
                            height: slice.height
                            layer.enabled: true
                            layer.samples: 4
                            layer.smooth: true

                            Item {
                                id: slant

                                x: strip.lean * strip.tall / 2 + 2
                                width: slice.width
                                height: slice.height
                                clip: true
                                transform: Matrix4x4 {
                                    matrix: Qt.matrix4x4(1, -strip.lean, 0, strip.lean * strip.tall / 2,
                                                         0, 1, 0, 0,
                                                         0, 0, 1, 0,
                                                         0, 0, 0, 1)
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    color: root.bgDark // trong lúc ảnh đang tải
                                }

                                // Ảnh nghiêng ngược lại để không bị méo. Cỡ cố định: lát rộng ra là lộ thêm ảnh.
                                Image {
                                    x: (slant.width - width) / 2
                                    width: strip.wide + strip.lean * strip.tall
                                    height: strip.tall
                                    source: Math.abs(slice.offset) <= 9 ? root.fileUrl(root.thumbs[slice.modelData] ?? slice.modelData) : ""
                                    sourceSize: Qt.size(width, height)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: false // ảnh thu nhỏ đọc rất nhanh, và file cùng tên có thể đã đổi
                                    smooth: true
                                    transform: Matrix4x4 {
                                        matrix: Qt.matrix4x4(1, strip.lean, 0, -strip.lean * strip.tall / 2,
                                                             0, 1, 0, 0,
                                                             0, 0, 1, 0,
                                                             0, 0, 0, 1)
                                    }
                                    opacity: status === Image.Ready ? 1 : 0

                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: 200
                                        }
                                    }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    color: root.bgDark
                                    opacity: slice.selected ? 0 : hover.containsMouse ? 0.18 : 0.5

                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: 200
                                        }
                                    }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    color: "transparent"
                                    border.width: slice.selected ? 2 : 1
                                    border.color: slice.selected ? root.accent : Qt.alpha(root.fg, 0.16)
                                }

                                MouseArea {
                                    id: hover

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: slice.selected ? root.apply() : root.select(slice.index)
                                    onWheel: wheel => wheel.accepted = false
                                }
                            }
                        }
                    }
                }
            }

            Column {
                anchors {
                    top: strip.bottom
                    topMargin: 28
                    horizontalCenter: parent.horizontalCenter
                }
                spacing: 8
                visible: root.shown && root.files.length > 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.files.length > 0 ? root.prettyName(root.files[root.index]) : ""
                    textFormat: Text.PlainText // tên file là dữ liệu bên ngoài
                    color: root.fg
                    font.family: root.mono
                    font.pixelSize: 22
                    font.bold: true
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: `${root.index + 1} / ${root.files.length}` + (root.files[root.index] === root.currentPath ? ", đang dùng" : "")
                    color: root.files[root.index] === root.currentPath ? root.accent : root.fgDim
                    font.family: root.mono
                    font.pixelSize: 13
                }
            }

            Text {
                anchors {
                    bottom: parent.bottom
                    bottomMargin: 36
                    horizontalCenter: parent.horizontalCenter
                }
                text: "← → chọn     Enter đặt hình     R ngẫu nhiên     Esc đóng"
                color: Qt.alpha(root.fgDim, 0.7)
                font.family: root.mono
                font.pixelSize: 12
            }

            Text {
                anchors.centerIn: parent
                visible: root.loaded && root.files.length === 0
                text: "Chưa có ảnh nào. Thêm ảnh vào ~/.local/share/wallpapers rồi mở lại."
                color: root.fg
                font.family: root.mono
                font.pixelSize: 15
            }
        }
    }
}
