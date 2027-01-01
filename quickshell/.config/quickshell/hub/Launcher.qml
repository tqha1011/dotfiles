// Trình mở app: tìm app, nhảy tới app đang mở, tính nhanh, chạy lệnh. Vẽ thành dock (Dock.qml).
// Lịch sử clipboard, menu bảng màu, chọn dự án và bảng phím tắt dùng thẻ danh sách trong file này.
// Cả hai chung ô nhập và chung con trỏ list.currentIndex.
//   đóng/mở:   ~/.config/hypr/scripts/hub.sh <launcher|clipboard|themes|projects|ide|keys>
//              (SUPER+Space, SUPER+SHIFT+V, SUPER+T, SUPER+O, SUPER+SHIFT+O, SUPER+/)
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
    property string mode: "launcher" // launcher | clipboard | themes | projects | ide | keys
    property string query: ""
    property bool wipeArmed: false // chờ bấm lần hai để xóa cả lịch sử clipboard
    property int keepIndex: -1     // giữ vị trí khi danh sách nạp lại sau khi xóa một mục
    property var clients: []
    property var history: ({}) // id app → số lần mở, để app hay dùng lên đầu
    property string pending: "" // lệnh focus chạy sau khi lớp phủ đã đóng

    readonly property var modes: ({
            launcher: { glyph: 0xF0349, hint: "", empty: "Không thấy app nào. Gõ > ở đầu để chạy lệnh.", keys: "" },
            clipboard: { glyph: 0xF014C, hint: "Tìm trong clipboard", empty: "Không có mục nào.", keys: "Enter chép     Alt+Delete xóa mục     Alt+Shift+Delete xóa hết" },
            themes: { glyph: 0xF03D8, hint: "Chọn bảng màu", empty: "Không có bộ màu nào khớp.", keys: "↑ ↓ xem thử     Enter áp dụng     Esc đóng" },
            projects: { glyph: 0xF024B, hint: "Mở dự án trong terminal + zellij", empty: "Không thấy dự án nào trong ~/Code.", keys: "Enter terminal     Shift+Enter IDE     Esc đóng" },
            ide: { glyph: 0xF0A1E, hint: "Mở dự án bằng IDE", empty: "Không thấy dự án nào trong ~/Code.", keys: "Enter IDE     Shift+Enter terminal     Esc đóng" },
            keys: { glyph: 0xF030C, hint: "Tìm phím tắt", empty: "Không có phím nào khớp.", keys: "Gõ tên việc hoặc tên phím     Esc đóng" }
        })
    readonly property var words: query.trim().toLowerCase().split(/\s+/).filter(w => w !== "")
    // Đang ở menu bảng màu: thẻ tự nhuộm theo dòng đang trỏ để xem thử
    property var preview: null

    // Màu theo bảng màu hiện tại (theme-render.py ghi), dự phòng TokyoNight
    property var palette: ({})
    readonly property var tokens: preview ?? palette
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

    readonly property var rows: mode === "clipboard" ? clip.rows(words) : mode === "themes" ? themes.rows(words) : mode === "projects" || mode === "ide" ? projects.rows(words) : mode === "keys" ? shortcuts.rows(words) : appRows()

    onRowsChanged: if (mode === "launcher")
        Qt.callLater(place)

    readonly property int home: mode === "launcher" ? Math.max(0, Math.floor((rows.length - 1) / 2)) : 0

    function appRows() {
        const q = query.trim();
        if (q.startsWith(">")) {
            const line = q.slice(1).trim();
            return line === "" ? [] : [{ kind: "command", key: "command", title: line, note: "chạy trong terminal", glyph: 0xF018D, value: line }];
        }
        const found = [];
        const result = calculate(q);
        if (result !== "")
            found.push({ kind: "calc", key: "calc", title: "= " + result, note: "Enter để chép", glyph: 0xF00EC, value: result });
        const needle = q.toLowerCase();
        const apps = DesktopEntries.applications.values.filter(e => !e.noDisplay).map(e => ({ entry: e, score: score(e, needle) })).filter(a => a.score > 0);
        apps.sort((a, b) => b.score - a.score || a.entry.name.localeCompare(b.entry.name));
        for (const a of apps.slice(0, 11 - found.length)) {
            const client = running[a.entry.id] ?? null;
            found.push({ kind: "app", key: a.entry.id, title: a.entry.name, note: client ? "đang mở ở space " + client.workspace.id + ", Shift+Enter mở thêm" : a.entry.genericName, entry: a.entry, client: client });
        }
        // Hợp nhất nằm giữa dock, kém dần ra hai bên; con trỏ bắt đầu ở root.home
        return found.reduce((line, row, i) => i % 2 ? [...line, row] : [row, ...line], []);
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

    function open(name) {
        if (opened && mode === name)
            hide();
        else
            show(name);
    }

    function show(name) {
        mode = name;
        preview = null;
        wipeArmed = false;
        keepIndex = -1;
        if (name === "clipboard")
            clip.refresh();
        else if (name === "themes")
            themes.refresh();
        else if (name === "keys")
            shortcuts.refresh();
        else if (name !== "launcher")
            projects.refresh();
        const focused = Hyprland.focusedMonitor?.name;
        window.screen = Quickshell.screens.find(s => s.name === focused) ?? Quickshell.screens[0];
        pending = "";
        input.text = "";
        list.currentIndex = home;
        if (name === "launcher")
            reader.running = true;
        opened = true;
        input.forceActiveFocus();
        Qt.callLater(root.place);
    }

    // Đặt con trỏ sau khi danh sách đổi: menu màu trỏ vào bộ đang dùng, xóa mục thì đứng yên chỗ cũ
    function place() {
        if (mode === "launcher")
            list.currentIndex = home; // ListView về 0 mỗi lần danh sách nạp lại
        else if (mode === "themes")
            list.currentIndex = Math.max(0, rows.findIndex(r => r.key === themes.current));
        else if (keepIndex >= 0)
            list.currentIndex = Math.min(keepIndex, rows.length - 1);
        tint();
    }

    function tint() {
        preview = opened && mode === "themes" ? rows[list.currentIndex]?.tokens ?? null : preview;
    }

    function remove(row) {
        if (mode !== "clipboard" || !row)
            return;
        keepIndex = list.currentIndex;
        mutate(["bash", "-c", 'printf "%s\\n" "$1" | cliphist delete; rm -f "$2/${1%%$\'\\t\'*}"', "_", row.value, clip.thumbDir]);
    }

    function wipe() {
        if (mode !== "clipboard")
            return;
        if (!wipeArmed) {
            wipeArmed = true;
            return;
        }
        wipeArmed = false;
        mutate(["bash", "-c", 'cliphist wipe && rm -rf "$1"', "_", clip.thumbDir]);
    }

    // Lệnh sửa lịch sử clipboard: chạy xong thì nạp lại danh sách
    function mutate(command) {
        mutator.command = command;
        mutator.running = true;
    }

    function hide() {
        opened = false;
    }

    function activate(row, fresh) {
        if (!opened || !row)
            return;
        if (row.kind === "clip") {
            run(["bash", "-c", 'printf "%s\\n" "$1" | cliphist decode | wl-copy', "_", row.value]);
        } else if (row.kind === "theme") {
            run([Quickshell.env("HOME") + "/.config/hypr/scripts/theme-mode", row.value]);
        } else if (row.kind === "project") {
            if ((mode === "ide") !== Boolean(fresh))
                run([Quickshell.env("HOME") + "/.config/hypr/scripts/open-in-ide.sh", row.value]);
            else
                run(["ghostty", "--working-directory=" + row.value, "--title=" + row.title, "-e", "zellij", "attach", "-c", row.title, "options", "--default-layout", "dev"]);
        } else if (row.kind === "calc") {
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
                root.palette = JSON.parse(text());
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

    ClipSource {
        id: clip

        onItemsChanged: Qt.callLater(root.place)
        onRevisionChanged: Qt.callLater(root.place)
    }

    ThemeSource {
        id: themes

        onPresetsChanged: Qt.callLater(root.place)
    }

    ProjectSource {
        id: projects
    }

    KeySource {
        id: shortcuts
    }

    Process {
        id: mutator

        onExited: clip.refresh()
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
            root.open("launcher");
        }
    }
    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            root.open("clipboard");
        }
    }
    IpcHandler {
        target: "themes"

        function toggle(): void {
            root.open("themes");
        }
    }
    IpcHandler {
        target: "projects"

        function toggle(): void {
            root.open("projects");
        }
    }
    IpcHandler {
        target: "keys"

        function toggle(): void {
            root.open("keys");
        }
    }
    IpcHandler {
        target: "ide"

        function toggle(): void {
            root.open("ide");
        }
    }

    PanelWindow {
        id: window

        visible: root.opened || card.opacity > 0 || dock.opacity > 0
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
            color: Qt.alpha("black", Math.max(0.22 * card.opacity, 0.1 * dock.opacity))
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.hide()
        }

        Dock {
            id: dock

            anchors.fill: parent
            theme: root
            opened: root.opened && root.mode === "launcher"
            rows: root.mode === "launcher" ? root.rows : []
            current: Math.max(0, list.currentIndex)
            searching: input.text !== "" || input.preeditText !== ""
            message: root.query.startsWith(">") ? "Gõ lệnh rồi Enter" : root.modes.launcher.empty
            onPointed: index => list.currentIndex = index
            onStepped: by => by > 0 ? list.incrementCurrentIndex() : list.decrementCurrentIndex()
            onPicked: (index, fresh) => root.activate(root.rows[index], fresh)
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
                enabled: card.state === "open"
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }
            }

            states: State {
                name: "open"
                when: root.opened && root.mode !== "launcher"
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
                text: String.fromCodePoint(root.modes[root.mode].glyph)
                color: root.accent
                font.family: "JetBrainsMono Nerd Font Propo"
                font.pixelSize: 24
            }

            TextInput {
                id: input

                parent: root.mode === "launcher" ? dock.searchBox : card
                x: root.mode === "launcher" ? 46 * dock.u : 64
                width: parent.width - x - 24
                height: root.mode === "launcher" ? parent.height : 68
                verticalAlignment: TextInput.AlignVCenter
                color: root.fg
                selectionColor: root.accent
                selectedTextColor: root.bg
                font.family: root.mono
                font.pixelSize: root.mode === "launcher" ? Math.round(26 * dock.u) : 20
                clip: true
                onTextChanged: {
                    root.query = text;
                    root.keepIndex = -1;
                    root.wipeArmed = false;
                    list.currentIndex = root.home;
                    Qt.callLater(root.tint);
                }

                Keys.onPressed: event => {
                    const ctrl = event.modifiers & Qt.ControlModifier;
                    event.accepted = true;
                    if (event.key === Qt.Key_Escape)
                        root.hide();
                    else if (event.key === Qt.Key_Delete && (event.modifiers & Qt.AltModifier)) {
                        if (event.isAutoRepeat)
                            return;
                        if (event.modifiers & Qt.ShiftModifier)
                            root.wipe();
                        else
                            root.remove(root.rows[list.currentIndex]);
                    }
                    else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || (ctrl && (event.key === Qt.Key_N || event.key === Qt.Key_J)))
                        list.incrementCurrentIndex();
                    else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || (ctrl && (event.key === Qt.Key_P || event.key === Qt.Key_K)))
                        list.decrementCurrentIndex();
                    else if (root.mode === "launcher" && !root.query.startsWith(">") && event.key === Qt.Key_Right) // gõ lệnh thì để mũi tên sửa chữ
                        list.incrementCurrentIndex();
                    else if (root.mode === "launcher" && !root.query.startsWith(">") && event.key === Qt.Key_Left)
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
                    text: root.modes[root.mode].hint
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
                text: root.modes[root.mode].empty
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
                onCurrentIndexChanged: Qt.callLater(root.tint)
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

                    ClippingRectangle {
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        visible: (row.modelData.picture ?? "") !== ""
                        width: 42
                        height: 38
                        radius: 8
                        color: "transparent"

                        Image {
                            anchors.fill: parent
                            source: row.modelData.picture ?? ""
                            sourceSize: Qt.size(126, 114)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                    }
                    Rectangle {
                        x: 21
                        anchors.verticalCenter: parent.verticalCenter
                        visible: (row.modelData.color ?? "") !== ""
                        width: 26
                        height: 26
                        radius: 8
                        color: visible ? row.modelData.color : "transparent"
                        border.width: 1
                        border.color: Qt.alpha(root.fg, 0.3)
                    }
                    Row {
                        anchors {
                            right: parent.right
                            rightMargin: row.modelData.note ? 100 : 18
                            verticalCenter: parent.verticalCenter
                        }
                        spacing: 6

                        Repeater {
                            model: row.modelData.swatches ?? []

                            Rectangle {
                                required property string modelData

                                width: 14
                                height: 14
                                radius: 7
                                color: modelData
                            }
                        }
                    }
                    Text {
                        x: 22
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !row.modelData.picture && !row.modelData.color
                        text: visible ? String.fromCodePoint(row.modelData.glyph ?? 0x20) : ""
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
                        text: row.modelData.note ?? ""
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: root.muted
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
                text: root.wipeArmed ? "Bấm Alt+Shift+Delete lần nữa để xóa TOÀN BỘ lịch sử" : root.modes[root.mode].keys
                color: Qt.alpha(root.fgDim, 0.65)
                font.family: root.mono
                font.pixelSize: 11
            }
        }
    }
}
