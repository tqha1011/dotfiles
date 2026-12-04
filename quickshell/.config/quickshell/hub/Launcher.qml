// Trình mở app kiểu Spotlight: tìm app, nhảy tới app đang mở, tính nhanh, chạy lệnh.
//   đóng/mở:   ~/.config/hypr/scripts/hub.sh launcher   (SUPER+Space, SUPER+R)
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

Scope {
    id: root

    property bool opened: false
    property string query: ""
    property var clients: []
    property var history: ({}) // id app → số lần mở, để app hay dùng lên đầu
    property string pending: "" // lệnh focus chạy sau khi lớp phủ đã đóng

    // Màu theo bảng màu hiện tại (theme-render.py ghi), dự phòng TokyoNight
    property var tokens: ({})
    readonly property color bg: tokens.bg ?? "#1a1b26"
    readonly property color fg: tokens.fg ?? "#c0caf5"
    readonly property color fgDim: tokens.fg_dim ?? "#a9b1d6"
    readonly property color muted: tokens.muted ?? "#565f89"
    readonly property color accent: tokens.accent ?? "#7aa2f7"
    readonly property string mono: "JetBrainsMono Nerd Font"

    // app id → cửa sổ được dùng gần nhất của app đó
    readonly property var running: {
        const map = {};
        if (DesktopEntries.applications.values.length === 0)
            return map;
        for (const c of [...clients].sort((a, b) => a.focusHistoryID - b.focusHistoryID)) {
            const id = DesktopEntries.heuristicLookup(c.class)?.id;
            if (id && !map[id])
                map[id] = c;
        }
        return map;
    }

    readonly property var rows: {
        const q = query.trim();
        if (q.startsWith(">")) {
            const line = q.slice(1).trim();
            return line === "" ? [] : [{ kind: "command", title: line, note: "chạy trong terminal", glyph: 0xF018D, value: line }];
        }
        const found = [];
        const result = calculate(q);
        if (result !== "")
            found.push({ kind: "calc", title: "= " + result, note: "Enter để chép", glyph: 0xF00EC, value: result });
        const needle = q.toLowerCase();
        const apps = DesktopEntries.applications.values.filter(e => !e.noDisplay).map(e => ({ entry: e, score: score(e, needle) })).filter(a => a.score > 0);
        apps.sort((a, b) => b.score - a.score || a.entry.name.localeCompare(b.entry.name));
        for (const a of apps.slice(0, 30)) {
            const client = running[a.entry.id] ?? null;
            found.push({ kind: "app", title: a.entry.name, note: client ? "đang mở ở space " + client.workspace.id : a.entry.genericName, entry: a.entry, client: client });
        }
        return found;
    }

    function score(entry, needle) {
        const used = Math.min(history[entry.id] ?? 0, 30);
        if (needle === "")
            return 1 + used * 10 + (running[entry.id] ? 5 : 0);
        const name = entry.name.toLowerCase();
        const words = name.split(/[\s\-_.]+/);
        let s = 0;
        if (name.startsWith(needle))
            s = 1000;
        else if (words.some(w => w.startsWith(needle)))
            s = 800;
        else if (needle.length > 1 && words.map(w => w.charAt(0)).join("").startsWith(needle)) // "vsc" → Visual Studio Code
            s = 700;
        else if (name.includes(needle))
            s = 600;
        else if ([entry.id, entry.genericName, ...entry.keywords].some(t => t.toLowerCase().includes(needle)))
            s = 400;
        else if (needle.length > 1) {
            let at = 0; // chữ cái xuất hiện đúng thứ tự
            for (const ch of name)
                if (ch === needle[at])
                    at++;
            if (at === needle.length)
                s = 200;
        }
        return s === 0 ? 0 : s + used * 5;
    }

    // Chỉ nhận số và phép toán, nên đưa vào Function là an toàn
    function calculate(text) {
        if (!/^[\d\s+\-*\/().,%^]+$/.test(text) || !/\d\)?\s*[+\-*\/%^]/.test(text))
            return "";
        try {
            const v = Function('"use strict"; return (' + text.replace(/,/g, ".").replace(/\^/g, "**") + ")")();
            return Number.isFinite(v) ? String(parseFloat(v.toPrecision(12))) : "";
        } catch (e) {
            return ""; // đang gõ dở
        }
    }

    function show() {
        const focused = Hyprland.focusedMonitor?.name;
        window.screen = Quickshell.screens.find(s => s.name === focused) ?? Quickshell.screens[0];
        pending = "";
        input.text = "";
        list.currentIndex = 0;
        reader.running = true;
        opened = true;
        input.forceActiveFocus();
    }

    function hide() {
        opened = false;
    }

    function activate(row, fresh) {
        if (!opened || !row)
            return;
        if (row.kind === "calc") {
            run(["wl-copy", row.value]);
        } else if (row.kind === "command") {
            run(["ghostty", "-e", "zsh", "-ic", row.value + "\nexec zsh"]);
        } else if (row.client && !fresh) {
            pending = `hl.dsp.focus({ window = "address:${row.client.address}" })`;
            jump.start();
        } else {
            remember(row.entry.id);
            const command = [...row.entry.command];
            run(row.entry.runInTerminal ? ["ghostty", "-e", ...command] : command, row.entry.workingDirectory);
        }
        hide();
    }

    function run(command, directory) {
        Quickshell.execDetached({
            command: command,
            workingDirectory: directory || Quickshell.env("HOME")
        });
    }

    function remember(id) {
        const next = Object.assign({}, history);
        next[id] = (next[id] ?? 0) + 1;
        history = next;
        store.setText(JSON.stringify(next));
    }

    FileView {
        id: store

        path: Quickshell.env("HOME") + "/.cache/launcher-history.json"
        blockLoading: true
        printErrors: false // lần đầu chưa có file
        onLoaded: {
            try {
                root.history = JSON.parse(text());
            } catch (e) {
                console.warn("launcher-history.json: " + e);
            }
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/theme/palette.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.tokens = JSON.parse(text());
            } catch (e) {
                console.warn("palette.json: " + e);
            }
        }
    }

    Process {
        id: reader

        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.clients = JSON.parse(text).filter(c => c.mapped && c.workspace.id > 0);
                } catch (e) {
                    console.warn("hyprctl: " + e);
                }
            }
        }
    }

    // Chờ lớp phủ trả bàn phím rồi mới focus, nếu không Hyprland kéo về cửa sổ cũ
    Timer {
        id: jump

        interval: 180
        onTriggered: Quickshell.execDetached(["hyprctl", "dispatch", root.pending])
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            if (root.opened)
                root.hide();
            else
                root.show();
        }
    }

    PanelWindow {
        id: window

        visible: root.opened || card.opacity > 0
        color: "transparent"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.namespace: "launcher"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // Tối nhẹ cho thẻ nổi lên; alpha dưới ignore_alpha nên phần còn lại của màn hình không bị blur
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha("black", 0.22 * card.opacity)
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.hide()
        }

        Item {
            id: card

            readonly property int shownRows: Math.min(7, root.rows.length)

            width: 660
            height: 68 + (root.rows.length === 0 ? 54 : shownRows * 54) + 52
            x: Math.round((parent.width - width) / 2)
            y: Math.round(parent.height * 0.2)
            transformOrigin: Item.Top
            opacity: 0
            scale: 0.85

            Behavior on height {
                enabled: root.opened
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }
            }

            states: State {
                name: "open"
                when: root.opened
                PropertyChanges {
                    card.opacity: 1
                    card.scale: 1
                }
            }
            transitions: [
                Transition {
                    to: "open"
                    ParallelAnimation {
                        NumberAnimation {
                            property: "opacity"
                            duration: 140
                        }
                        NumberAnimation {
                            property: "scale"
                            duration: 300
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
                offset.y: 8
                radius: 26
                blur: 22
                color: Qt.alpha("black", 0.2) // dưới ignore_alpha của layer rule nên không bị blur
            }

            Rectangle {
                anchors.fill: parent
                radius: 26
                color: Qt.alpha(root.bg, 0.82) // Hyprland blur phía sau (layer rule launcher)
                border.width: 1
                border.color: Qt.alpha(root.fg, 0.14)
            }

            MouseArea {
                anchors.fill: parent // bấm vào thẻ không đóng
            }

            Text {
                x: 24
                height: 68
                verticalAlignment: Text.AlignVCenter
                text: String.fromCodePoint(root.query.startsWith(">") ? 0xF018D : 0xF0349)
                color: root.accent
                font.family: "JetBrainsMono Nerd Font Propo"
                font.pixelSize: 24
            }

            TextInput {
                id: input

                x: 64
                width: parent.width - 88
                height: 68
                verticalAlignment: TextInput.AlignVCenter
                color: root.fg
                selectionColor: root.accent
                selectedTextColor: root.bg
                font.family: root.mono
                font.pixelSize: 20
                clip: true
                onTextChanged: {
                    root.query = text;
                    list.currentIndex = 0;
                }

                Keys.onPressed: event => {
                    const ctrl = event.modifiers & Qt.ControlModifier;
                    event.accepted = true;
                    if (event.key === Qt.Key_Escape)
                        root.hide();
                    else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || (ctrl && (event.key === Qt.Key_N || event.key === Qt.Key_J)))
                        list.incrementCurrentIndex();
                    else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || (ctrl && (event.key === Qt.Key_P || event.key === Qt.Key_K)))
                        list.decrementCurrentIndex();
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        root.activate(root.rows[list.currentIndex], event.modifiers & Qt.ShiftModifier);
                    else
                        event.accepted = false;
                }

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: input.text === "" && input.preeditText === ""
                    text: "Tìm app, gõ phép tính, hoặc > lệnh"
                    color: root.muted
                    font: input.font
                }
            }

            Rectangle {
                x: 18
                y: 68
                width: parent.width - 36
                height: 1
                color: Qt.alpha(root.fg, 0.1)
            }

            Text {
                y: 76
                width: parent.width
                height: 54
                visible: root.rows.length === 0
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: root.query.startsWith(">") ? "Gõ lệnh rồi Enter" : "Không thấy app nào. Gõ > ở đầu để chạy lệnh."
                color: root.fgDim
                font.family: root.mono
                font.pixelSize: 13
            }

            ListView {
                id: list

                x: 12
                y: 76
                width: parent.width - 24
                height: card.height - 120
                clip: true
                model: root.rows
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 140
                highlightMoveVelocity: -1
                highlight: Rectangle {
                    radius: 16
                    color: Qt.alpha(root.fg, 0.09)

                    Rectangle {
                        x: 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: 4
                        height: 24
                        radius: 2
                        color: root.accent
                    }
                }

                delegate: Item {
                    id: row

                    required property int index
                    required property var modelData
                    readonly property bool current: ListView.isCurrentItem

                    width: list.width
                    height: 54

                    IconImage {
                        x: 18
                        anchors.verticalCenter: parent.verticalCenter
                        visible: row.modelData.kind === "app"
                        implicitSize: 30
                        source: {
                            const icon = row.modelData.entry?.icon ?? "";
                            if (row.modelData.kind !== "app")
                                return "";
                            return icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, "application-x-executable");
                        }
                    }
                    Text {
                        x: 22
                        anchors.verticalCenter: parent.verticalCenter
                        visible: row.modelData.kind !== "app"
                        text: visible ? String.fromCodePoint(row.modelData.glyph) : ""
                        color: root.accent
                        font.family: "JetBrainsMono Nerd Font Propo"
                        font.pixelSize: 22
                    }

                    Text {
                        id: title

                        x: 64
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, row.width - 330)
                        text: row.modelData.title
                        textFormat: Text.PlainText // tên app / lệnh là dữ liệu bên ngoài
                        elide: Text.ElideRight
                        color: root.fg
                        font.family: root.mono
                        font.pixelSize: 15
                        font.bold: row.current
                    }
                    Text {
                        anchors {
                            left: title.right
                            leftMargin: 16
                            right: parent.right
                            rightMargin: 18
                            verticalCenter: parent.verticalCenter
                        }
                        horizontalAlignment: Text.AlignRight
                        text: row.modelData.note
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: row.modelData.client ? root.accent : root.muted
                        font.family: root.mono
                        font.pixelSize: 12
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // positionChanged: chuột nằm yên không cướp lựa chọn của bàn phím
                        onPositionChanged: list.currentIndex = row.index
                        onClicked: mouse => root.activate(row.modelData, mouse.modifiers & Qt.ShiftModifier)
                    }
                }
            }

            Text {
                anchors {
                    bottom: parent.bottom
                    bottomMargin: 15
                    horizontalCenter: parent.horizontalCenter
                }
                text: root.rows[list.currentIndex]?.client ? "Enter nhảy tới     Shift+Enter mở cửa sổ mới     Esc đóng" : "↑ ↓ chọn     Enter mở     Esc đóng"
                color: Qt.alpha(root.fgDim, 0.65)
                font.family: root.mono
                font.pixelSize: 11
            }
        }
    }
}
