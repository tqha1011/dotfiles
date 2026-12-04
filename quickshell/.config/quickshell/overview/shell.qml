// Tổng quan workspace: mỗi workspace một thẻ có hình xem trước cửa sổ, thẻ đang đứng được đánh dấu.
//   đóng/mở:   ~/.config/hypr/scripts/overview.sh   (SUPER+Tab)
// Chạy ngầm từ lúc đăng nhập (hyprland.lua, OVERVIEW_HIDDEN=1) để bấm là hiện ngay; tốn khoảng 180 MB RAM.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

ShellRoot {
    id: root

    property bool opened: false // cửa sổ đang mở
    property bool shown: false  // dữ liệu đã đọc xong, chạy animation hiện ra
    property var clients: []
    property var monitors: []
    property int current: 1  // workspace đang đứng
    property int selected: 1 // thẻ đang trỏ tới
    property var drag: null  // { client, width, height } khi đang kéo một cửa sổ
    property point dragPos
    property string pending: "" // lệnh chạy sau khi lớp phủ đã đóng

    readonly property int count: clients.reduce((n, c) => Math.max(n, c.workspace.id), Math.max(5, current))
    readonly property int columns: count <= 6 ? 3 : Math.ceil(count / 2)

    // Màu theo bảng màu hiện tại (theme-render.py ghi), dự phòng TokyoNight
    property var tokens: ({})
    readonly property color bg: tokens.bg ?? "#1a1b26"
    readonly property color bgDark: tokens.bg_dark ?? "#16161e"
    readonly property color surface: tokens.surface ?? "#292e42"
    readonly property color fg: tokens.fg ?? "#c0caf5"
    readonly property color fgDim: tokens.fg_dim ?? "#a9b1d6"
    readonly property color accent: tokens.accent ?? "#7aa2f7"
    readonly property string mono: "JetBrainsMono Nerd Font"

    Component.onCompleted: {
        if (!Quickshell.env("OVERVIEW_HIDDEN")) // khởi động cùng phiên thì nằm ẩn
            show();
    }

    function show() {
        const focused = Hyprland.focusedMonitor?.name;
        window.screen = Quickshell.screens.find(s => s.name === focused) ?? Quickshell.screens[0];
        shown = false;
        drag = null;
        pending = "";
        opened = true;
        Hyprland.refreshToplevels();
        reader.fresh = true;
        reader.running = true;
    }

    function hide() {
        opened = false;
        shown = false;
        drag = null;
    }

    // Chuyển tới workspace (hoặc thẳng tới một cửa sổ)
    function go(workspace, address) {
        if (!opened)
            return;
        if (address)
            pending = `hl.dsp.focus({ window = "address:${address}" })`;
        else if (workspace !== current)
            pending = `hl.dsp.focus({ workspace = ${workspace} })`;
        hide();
        if (pending !== "")
            jump.start();
    }

    function moveWindow(address, workspace) {
        Quickshell.execDetached(["hyprctl", "dispatch", `hl.dsp.window.move({ workspace = ${workspace}, follow = false, window = "address:${address}" })`]);
        selected = workspace;
        reload.start();
    }

    function step(delta) {
        selected = (selected - 1 + delta + count) % count + 1;
    }

    // Danh sách .desktop nạp trễ: đọc applications.values để tên/icon tự cập nhật khi nạp xong
    function entry(cls) {
        return DesktopEntries.applications.values.length > 0 ? DesktopEntries.heuristicLookup(cls) : null;
    }

    function appName(cls) {
        return entry(cls)?.name ?? cls.split(".").pop();
    }

    function appIcon(cls) {
        return Quickshell.iconPath(entry(cls)?.icon ?? cls, "application-x-executable");
    }

    function windowsOn(workspace) {
        return clients.filter(c => c.workspace.id === workspace);
    }

    Process {
        id: reader

        property bool fresh: false // lần đọc đầu sau khi mở: đặt con trỏ vào workspace hiện tại

        command: ["bash", "-c", `printf '{"clients":%s,"active":%s,"monitors":%s}' "$(hyprctl clients -j)" "$(hyprctl activeworkspace -j)" "$(hyprctl monitors -j)"; printf '\\n%s' "$(readlink -e "$HOME/.cache/current-wallpaper")"`]
        stdout: StdioCollector {
            onStreamFinished: {
                const cut = text.lastIndexOf("\n");
                try {
                    const data = JSON.parse(text.slice(0, cut));
                    root.monitors = data.monitors;
                    root.current = data.active.id;
                    root.clients = data.clients.filter(c => c.mapped && !c.hidden && c.workspace.id > 0);
                } catch (e) {
                    console.warn("hyprctl: " + e);
                }
                const wall = text.slice(cut + 1);
                wallpaper.source = wall === "" ? "" : "file://" + wall.split("/").map(encodeURIComponent).join("/");
                if (reader.fresh) {
                    reader.fresh = false;
                    root.selected = root.current;
                }
                Qt.callLater(() => root.shown = root.opened);
            }
        }
    }

    // Ảnh nền thẻ, tải một lần rồi các thẻ dùng chung
    Image {
        id: wallpaper

        visible: false
        sourceSize: Qt.size(640, 360)
        asynchronous: true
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

    // Bấm SUPER+số trong lúc đang xem: dấu "đang ở đây" đi theo
    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged() {
            const id = Hyprland.focusedWorkspace?.id ?? 0;
            if (root.opened && id > 0)
                root.current = id;
        }
    }

    Timer {
        id: reload

        interval: 150
        onTriggered: {
            Hyprland.refreshToplevels();
            reader.running = true;
        }
    }

    // Chờ lớp phủ trả bàn phím rồi mới chuyển, nếu không Hyprland kéo focus về cửa sổ cũ
    Timer {
        id: jump

        interval: 180
        onTriggered: Quickshell.execDetached(["hyprctl", "dispatch", root.pending])
    }

    IpcHandler {
        target: "overview"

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

        WlrLayershell.namespace: "overview"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        FocusScope {
            id: stage

            readonly property real gap: 28
            readonly property real cardWidth: Math.floor(Math.min(520, (width - 120 - (root.columns - 1) * gap) / root.columns))
            readonly property real cardHeight: Math.floor(cardWidth * height / Math.max(1, width))

            function workspaceAt(point) {
                for (let i = 0; i < cards.count; i++) {
                    const card = cards.itemAt(i);
                    const p = stage.mapToItem(card, point.x, point.y);
                    if (card.contains(p))
                        return card.workspace;
                }
                return 0;
            }

            anchors.fill: parent
            focus: true
            opacity: root.shown ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: root.shown ? 180 : 150
                    easing.type: root.shown ? Easing.OutCubic : Easing.InQuart
                }
            }

            Keys.onPressed: event => {
                event.accepted = true;
                if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9)
                    root.go(event.key === Qt.Key_0 ? 10 : event.key - Qt.Key_0);
                else if (event.key === Qt.Key_Left || event.key === Qt.Key_H || event.key === Qt.Key_Backtab)
                    root.step(-1);
                else if (event.key === Qt.Key_Right || event.key === Qt.Key_L || event.key === Qt.Key_Tab)
                    root.step(1);
                else if (event.key === Qt.Key_Up || event.key === Qt.Key_K)
                    root.selected = root.selected > root.columns ? root.selected - root.columns : root.selected;
                else if (event.key === Qt.Key_Down || event.key === Qt.Key_J)
                    root.selected = Math.min(root.count, root.selected + root.columns);
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)
                    root.go(root.selected);
                else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q)
                    root.hide();
                else
                    event.accepted = false;
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(root.bgDark, 0.72) // Hyprland blur phía sau (layer rule overview)
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.hide()
            }

            Column {
                anchors.centerIn: parent
                spacing: 34
                scale: root.shown ? 1 : 1.1

                Behavior on scale {
                    NumberAnimation {
                        duration: root.shown ? 360 : 150
                        easing.type: root.shown ? Easing.OutBack : Easing.InQuart
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Bạn đang ở workspace " + root.current
                    color: root.fg
                    font.family: root.mono
                    font.pixelSize: 26
                    font.bold: true
                }

                Grid {
                    anchors.horizontalCenter: parent.horizontalCenter
                    columns: root.columns
                    spacing: stage.gap

                    Repeater {
                        id: cards

                        model: root.count

                        Item {
                            id: card

                            required property int index
                            readonly property int workspace: index + 1
                            readonly property bool isCurrent: workspace === root.current
                            readonly property bool isSelected: workspace === root.selected
                            readonly property bool isTarget: root.drag !== null && stage.workspaceAt(root.dragPos) === workspace
                            readonly property var windows: root.windowsOn(workspace)

                            width: stage.cardWidth
                            height: stage.cardHeight + 48
                            scale: isTarget ? 1.06 : isSelected ? 1.03 : 1

                            Behavior on scale {
                                NumberAnimation {
                                    duration: 220
                                    easing.type: Easing.OutBack
                                }
                            }

                            ClippingRectangle {
                                id: frame

                                width: parent.width
                                height: stage.cardHeight
                                radius: 18
                                color: root.bg

                                ShaderEffectSource {
                                    anchors.fill: parent
                                    sourceItem: wallpaper
                                    visible: wallpaper.status === Image.Ready
                                    // cắt giữa cho đúng tỉ lệ thẻ
                                    sourceRect: {
                                        const w = wallpaper.width, h = wallpaper.height, r = frame.width / frame.height;
                                        return w / h > r ? Qt.rect((w - h * r) / 2, 0, h * r, h) : Qt.rect(0, (h - w / r) / 2, w, w / r);
                                    }
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    color: Qt.alpha(root.bgDark, card.windows.length === 0 ? 0.72 : 0.45)
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: root.selected = card.workspace
                                    onClicked: root.go(card.workspace)
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: card.windows.length === 0
                                    text: card.workspace
                                    color: Qt.alpha(root.fg, 0.35)
                                    font.family: root.mono
                                    font.pixelSize: stage.cardHeight * 0.42
                                    font.weight: Font.ExtraBold
                                }

                                Repeater {
                                    model: card.windows

                                    Item {
                                        id: thumb

                                        required property var modelData
                                        readonly property var monitor: root.monitors.find(m => m.id === modelData.monitor) ?? root.monitors[0]
                                        readonly property real ratio: stage.cardWidth / (monitor.width / monitor.scale)
                                        readonly property var toplevel: Hyprland.toplevels.values.find(t => "0x" + t.address === modelData.address)

                                        x: (modelData.at[0] - monitor.x) * ratio
                                        y: (modelData.at[1] - monitor.y) * ratio
                                        width: modelData.size[0] * ratio
                                        height: modelData.size[1] * ratio
                                        z: (modelData.floating ? 2000 : 1000) - modelData.focusHistoryID
                                        opacity: root.drag?.client.address === modelData.address ? 0.3 : 1

                                        ClippingRectangle {
                                            anchors.fill: parent
                                            radius: 8
                                            color: root.surface

                                            ScreencopyView {
                                                id: copy

                                                anchors.fill: parent
                                                captureSource: thumb.toplevel?.wayland ?? null
                                                live: root.opened && card.isSelected // chỉ thẻ đang trỏ mới chạy trực tiếp, đỡ tốn GPU
                                            }
                                        }
                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 8
                                            color: "transparent"
                                            border.width: 1
                                            border.color: area.containsMouse ? root.accent : Qt.alpha(root.fg, 0.22)
                                        }

                                        // Icon app luôn hiện để liếc là biết cửa sổ gì
                                        IconImage {
                                            anchors.centerIn: parent
                                            implicitSize: Math.min(46, thumb.height * 0.4, thumb.width * 0.4)
                                            source: root.appIcon(thumb.modelData.class)
                                        }

                                        MouseArea {
                                            id: area

                                            property point start
                                            property bool dragging: false

                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                            onEntered: root.selected = card.workspace
                                            onPressed: mouse => {
                                                start = Qt.point(mouse.x, mouse.y);
                                                dragging = false;
                                            }
                                            onPositionChanged: mouse => {
                                                if (!pressed)
                                                    return;
                                                if (!dragging && Math.hypot(mouse.x - start.x, mouse.y - start.y) < 8)
                                                    return;
                                                dragging = true;
                                                root.dragPos = mapToItem(stage, mouse.x, mouse.y);
                                                if (!root.drag)
                                                    root.drag = {
                                                        client: thumb.modelData,
                                                        width: thumb.width,
                                                        height: thumb.height
                                                    };
                                            }
                                            onReleased: mouse => {
                                                if (!dragging) {
                                                    root.go(card.workspace, thumb.modelData.address);
                                                    return;
                                                }
                                                const target = stage.workspaceAt(mapToItem(stage, mouse.x, mouse.y));
                                                root.drag = null;
                                                if (target > 0 && target !== card.workspace)
                                                    root.moveWindow(thumb.modelData.address, target);
                                            }
                                            onCanceled: root.drag = null
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                anchors.fill: frame
                                radius: 18
                                color: "transparent"
                                border.width: card.isCurrent || card.isTarget ? 3 : card.isSelected ? 2 : 1
                                border.color: card.isCurrent || card.isTarget ? root.accent : Qt.alpha(root.fg, card.isSelected ? 0.75 : 0.14)
                            }

                            Rectangle {
                                x: 12
                                y: -13
                                visible: card.isCurrent
                                width: here.implicitWidth + 22
                                height: 26
                                radius: 13
                                color: root.accent

                                Text {
                                    id: here

                                    anchors.centerIn: parent
                                    text: "Đang ở đây"
                                    color: root.bg
                                    font.family: root.mono
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                            }

                            Row {
                                anchors {
                                    top: frame.bottom
                                    topMargin: 10
                                    horizontalCenter: frame.horizontalCenter
                                }
                                spacing: 10

                                Text {
                                    id: number

                                    anchors.verticalCenter: parent.verticalCenter
                                    text: card.workspace
                                    color: card.isCurrent ? root.accent : root.fg
                                    font.family: root.mono
                                    font.pixelSize: 22
                                    font.weight: Font.ExtraBold
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(implicitWidth, card.width - number.width - 30)
                                    text: card.windows.length === 0 ? "trống" : [...new Set(card.windows.map(c => root.appName(c.class)))].join(", ")
                                    textFormat: Text.PlainText // tên app là dữ liệu bên ngoài
                                    elide: Text.ElideRight
                                    color: card.windows.length === 0 ? Qt.alpha(root.fgDim, 0.5) : root.fgDim
                                    font.family: root.mono
                                    font.pixelSize: 13
                                }
                            }
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "← → ↑ ↓ chọn     Enter hoặc số: nhảy tới     kéo cửa sổ sang thẻ khác để chuyển     Esc đóng"
                    color: Qt.alpha(root.fgDim, 0.7)
                    font.family: root.mono
                    font.pixelSize: 12
                }
            }

            // Bóng cửa sổ đi theo chuột khi kéo
            Rectangle {
                visible: root.drag !== null
                x: root.dragPos.x - width / 2
                y: root.dragPos.y - height / 2
                width: Math.min(220, root.drag?.width ?? 0)
                height: root.drag ? width * root.drag.height / root.drag.width : 0
                radius: 10
                color: Qt.alpha(root.surface, 0.92)
                border.width: 2
                border.color: root.accent

                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 40
                    source: root.drag ? root.appIcon(root.drag.client.class) : ""
                }
            }
        }
    }
}
