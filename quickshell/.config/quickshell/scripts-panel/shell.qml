// Bảng script (SUPER+X): vỏ đồ hoạ cho lệnh `scripts` của repo devops_playground.
// Mỗi script là một cuộn băng (Cassette.qml), bên dưới là máy chạy băng: việc nó làm, cờ, các phím.
//   đóng/mở:   ~/.config/hypr/scripts/scripts-panel.sh
// Mọi dữ liệu và thao tác đều đi qua lệnh đó; việc cần gõ phím (chạy tay, log, sửa)
// mở trong ghostty nổi. Chạy theo yêu cầu, đóng xong là thoát.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

ShellRoot {
    id: root

    property bool opened: false
    property var items: []
    property string query: ""
    property string message: "" // kết quả bật/tắt lịch hoặc lỗi
    property bool loaded: false
    property int settling: 0 // số giây còn đọc lại sau khi vừa bấm chạy
    property var chosen: []   // các cờ đang chọn cho dòng hiện tại
    property string chosenFor: ""
    property int index: 0     // cuộn băng đang ở giữa

    readonly property string tool: Quickshell.env("HOME") + "/.local/bin/scripts"
    readonly property var rows: {
        const q = query.trim().toLowerCase();
        return q === "" ? items : items.filter(i => (i.name + " " + i.desc).toLowerCase().includes(q));
    }
    readonly property var current: rows[index] ?? null
    // mỗi dòng usage: "--cờ  giải thích" (cách nhau từ 2 dấu cách). Chỉ cờ đơn mới bấm chọn được,
    // cờ cần giá trị (--days N) thì gõ bằng Alt+Enter
    readonly property var flags: (current?.usage ?? "").split("\n").filter(l => l !== "").map(l => {
        const m = l.match(/^(.*?)\s{2,}(.*)$/);
        const name = m ? m[1] : l;
        return { name: name, text: m ? m[2] : "", pickable: /^--?[A-Za-z0-9][A-Za-z0-9_.-]*$/.test(name) };
    })
    // Sang script khác thì bỏ chọn, để --volumes không đi lạc. callLater: danh sách đọc lại
    // có thể nhảy dòng trong chốc lát
    readonly property string currentName: current?.name ?? ""
    onCurrentNameChanged: Qt.callLater(forget)
    readonly property bool busy: items.some(i => i.status === "running")

    // Màu theo bảng màu hiện tại (theme-render.py ghi), dự phòng TokyoNight
    property var tokens: ({})
    readonly property color bg: tokens.bg ?? "#1a1b26"
    readonly property color bgDark: tokens.bg_dark ?? "#16161e"
    readonly property color surface: tokens.surface ?? "#292e42"
    readonly property color fg: tokens.fg ?? "#c0caf5"
    readonly property color fgDim: tokens.fg_dim ?? "#a9b1d6"
    readonly property color muted: tokens.muted ?? "#565f89"
    readonly property color accent: tokens.accent ?? "#7aa2f7"
    readonly property color accent2: tokens.accent2 ?? "#bb9af7"
    readonly property color orange: tokens.orange ?? "#ff9e64"
    readonly property color green: tokens.green ?? "#9ece6a"
    readonly property color red: tokens.red ?? "#f7768e"
    readonly property color yellow: tokens.yellow ?? "#e0af68"
    readonly property var tones: [green, accent, yellow, accent2, orange]
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property string iconFont: "JetBrainsMono Nerd Font Propo"

    Component.onCompleted: show()

    function show() {
        const focused = Hyprland.focusedMonitor?.name;
        window.screen = Quickshell.screens.find(s => s.name === focused) ?? Quickshell.screens[0];
        message = "";
        chosen = [];
        input.text = "";
        index = 0;
        opened = true;
        refresh();
        input.forceActiveFocus();
    }

    function hide() {
        opened = false;
    }

    function refresh() {
        if (!reader.running)
            reader.running = true;
    }

    function forget() {
        if (currentName !== chosenFor) {
            chosen = [];
            chosenFor = currentName;
        }
    }

    function pick(flag) {
        if (!flag || !flag.pickable)
            return;
        const next = chosen.includes(flag.name) ? chosen.filter(n => n !== flag.name) : chosen.concat(flag.name);
        chosen = flags.map(f => f.name).filter(n => next.includes(n)); // giữ thứ tự khai báo
    }

    function step(by) {
        if (rows.length > 0)
            index = (index + by + rows.length) % rows.length;
    }

    // Băng xếp vòng tròn: cách cuộn ở giữa bao nhiêu, âm là bên trái
    function away(i) {
        const n = rows.length;
        const d = ((i - index) % n + n) % n;
        return d > n / 2 ? d - n : d;
    }

    function tint(status) {
        return status === "ok" ? green : status === "failed" ? red : status === "running" ? yellow : muted;
    }

    function mark(status) {
        return status === "ok" ? "✓" : status === "failed" ? "✗" : status === "running" ? "●" : "○";
    }

    // Việc cần bàn phím thì mở terminal, bảng đóng lại
    function terminal(command, name, args) {
        Quickshell.execDetached(["ghostty", "--class=ghostty.scripts", "-e", tool, command, name].concat(args ?? []));
        hide();
    }

    // Job đang bật lịch chạy nền qua systemd, bảng ở lại và cập nhật trạng thái
    function run(item) {
        if (!item || actor.running)
            return;
        if (item.name === chosenFor && chosen.length > 0) {
            terminal("run", item.name, chosen);
            return;
        }
        if (!item.on) {
            terminal("run", item.name);
            return;
        }
        message = "Starting " + item.name + "…";
        settling = 5;
        actor.command = [tool, "start", item.name];
        actor.running = true;
    }

    function toggle(item) {
        if (!item || actor.running)
            return;
        actor.command = [tool, "toggle", item.name];
        actor.running = true;
    }

    Process {
        id: reader

        command: ["bash", "-c", "\"$1\" sync && \"$1\" json", "-", root.tool]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "")
                    return;
                try {
                    const keep = root.current?.name;
                    root.items = JSON.parse(text);
                    root.loaded = true;
                    const at = root.rows.findIndex(i => i.name === keep);
                    root.index = Math.max(0, at);
                } catch (e) {
                    root.message = "Cannot read the script list: " + e;
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim() !== "")
                root.message = text.trim()
        }
    }

    Process {
        id: actor

        stdout: StdioCollector {
            id: actorOut
        }
        stderr: StdioCollector {
            id: actorErr
        }
        onExited: code => {
            const said = (actorErr.text + actorOut.text).trim();
            root.message = said !== "" ? said : "";
            root.refresh();
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.opened && (root.busy || root.settling > 0)
        onTriggered: {
            root.settling = Math.max(0, root.settling - 1);
            root.refresh();
        }
    }

    Timer {
        interval: 600
        running: !root.opened
        onTriggered: Qt.quit()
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

    IpcHandler {
        target: "scripts"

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
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.namespace: "scripts-panel"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // Trên ignore_alpha của layer rule nên cả màn hình phía sau mờ đi
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha("black", 0.5 * stage.opacity)
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.hide()
        }

        WheelHandler {
            property real turned: 0

            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                turned += event.angleDelta.y || event.angleDelta.x;
                if (Math.abs(turned) >= 120) {
                    root.step(turned > 0 ? -1 : 1);
                    turned = 0;
                }
            }
        }

        Item {
            id: stage

            // Vẽ theo khung 1880x1060 rồi phóng theo màn hình
            readonly property real fit: Math.min(parent.width / 1880, parent.height / 1060)

            width: 1880
            height: 1060
            anchors.centerIn: parent
            opacity: 0
            scale: fit * 0.9

            states: State {
                name: "open"
                when: root.opened
                PropertyChanges {
                    stage.opacity: 1
                    stage.scale: stage.fit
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

            Repeater {
                // So theo tên: đọc lại danh sách mỗi giây mà bánh băng không giật về đầu
                model: ScriptModel {
                    values: root.rows
                    objectProp: "name"
                }

                Cassette {
                    id: tape

                    required property int index
                    required property var modelData
                    readonly property int away: root.away(index)
                    readonly property int far: Math.abs(away)

                    theme: root
                    item: root.rows[index] ?? modelData // modelData có thể đã cũ
                    tone: root.tones[Math.max(0, root.items.findIndex(i => i.name === modelData.name)) % root.tones.length]
                    selected: away === 0
                    x: (stage.width - width) / 2 + Math.sign(away) * (far === 0 ? 0 : 610 + (far - 1) * 370)
                    y: 345 - height / 2
                    z: -far
                    scale: far === 0 ? 1.1 : far === 1 ? 0.72 : 0.5
                    opacity: far === 0 ? 1 : far === 1 ? 0.85 : far === 2 ? 0.45 : 0

                    Behavior on x {
                        enabled: root.opened && root.loaded
                        NumberAnimation {
                            duration: 320
                            easing.type: Easing.OutBack
                            easing.overshoot: 0.9
                        }
                    }
                    Behavior on scale {
                        enabled: root.opened && root.loaded
                        NumberAnimation {
                            duration: 260
                            easing.type: Easing.OutCubic
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation {
                            duration: 200
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: tape.far < 3
                        cursorShape: Qt.PointingHandCursor
                        onClicked: tape.selected ? root.run(tape.item) : root.index = tape.index
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 345 - height / 2
                visible: root.rows.length === 0
                text: root.message !== "" ? root.message : !root.loaded ? "Loading…" : root.items.length === 0 ? "No scripts yet" : "No script matches"
                textFormat: Text.PlainText
                color: root.fg
                font.family: root.mono
                font.pixelSize: 24
            }

            // Ô tìm chỉ hiện khi đang gõ
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 34
                width: 460
                height: 56
                radius: 28
                color: Qt.alpha(root.bg, 0.93)
                border.width: 1
                border.color: Qt.alpha(root.fg, 0.18)
                opacity: input.text !== "" || input.preeditText !== "" ? 1 : 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: 140
                    }
                }

                Text {
                    x: 24
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCodePoint(0xF0349)
                    color: root.accent
                    font.family: root.iconFont
                    font.pixelSize: 22
                }
                TextInput {
                    id: input

                    x: 62
                    width: parent.width - 88
                    height: parent.height
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.fg
                    selectionColor: root.accent
                    selectedTextColor: root.bg
                    font.family: root.mono
                    font.pixelSize: 20
                    clip: true
                    focus: true
                    onTextChanged: {
                        root.query = text;
                        root.index = 0;
                    }

                    Keys.onPressed: event => {
                        const ctrl = event.modifiers & Qt.ControlModifier;
                        event.accepted = true;
                        if (event.key === Qt.Key_Escape)
                            root.hide();
                        else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down || event.key === Qt.Key_Tab || (ctrl && (event.key === Qt.Key_N || event.key === Qt.Key_J)))
                            root.step(1);
                        else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || (ctrl && (event.key === Qt.Key_P || event.key === Qt.Key_K)))
                            root.step(-1);
                        else if (ctrl && event.key === Qt.Key_R)
                            root.refresh();
                        else if (!root.current || event.isAutoRepeat)
                            event.accepted = false;
                        else if ((event.modifiers & Qt.AltModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                            root.pick(root.flags[event.key - Qt.Key_1]);
                            deck.reveal(event.key - Qt.Key_1);
                        } else if (event.key === Qt.Key_PageDown)
                            deck.scroll(160);
                        else if (event.key === Qt.Key_PageUp)
                            deck.scroll(-160);
                        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            if (event.modifiers & Qt.AltModifier)
                                root.terminal("args", root.current.name);
                            else
                                root.run(root.current);
                        } else if (ctrl && event.key === Qt.Key_T)
                            root.toggle(root.current);
                        else if (ctrl && event.key === Qt.Key_L)
                            root.terminal("log", root.current.name);
                        else if (ctrl && event.key === Qt.Key_E)
                            root.terminal("edit", root.current.name);
                        else
                            event.accepted = false;
                    }
                }
            }

            // Máy chạy băng
            Rectangle {
                id: deck

                readonly property var steps: (root.current?.does || root.current?.desc || "No description yet. Ctrl+E to add a \"# does:\" line.").split("\n").filter(l => l !== "")

                function scroll(by) {
                    scroller.contentY = Math.max(0, Math.min(scroller.contentHeight - scroller.height, scroller.contentY + by));
                }

                // Chọn bằng Alt+số thì cuộn cho thấy cờ đó
                function reveal(index) {
                    const item = flagList.itemAt(index);
                    if (!item)
                        return;
                    const top = item.mapToItem(sheet, 0, 0).y;
                    if (top < scroller.contentY)
                        scroll(top - scroller.contentY);
                    else if (top + item.height > scroller.contentY + scroller.height)
                        scroll(top + item.height - scroller.contentY - scroller.height);
                }

                visible: root.current !== null
                anchors.horizontalCenter: parent.horizontalCenter
                y: 596
                width: 1140
                height: 28 + scroller.height + 20 + display.height + 24
                radius: 30
                color: Qt.alpha(root.bg, 0.93)
                border.width: 1
                border.color: Qt.alpha(root.fg, 0.16)

                Behavior on height {
                    enabled: root.opened && root.loaded
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutCubic
                    }
                }

                MouseArea {
                    anchors.fill: parent // bấm vào máy không đóng
                }

                // Script làm gì và nhận cờ nào; dài quá thì cuộn (PageUp/PageDown)
                Flickable {
                    id: scroller

                    x: 32
                    y: 28
                    width: 610
                    height: Math.max(170, Math.min(sheet.height, 240))
                    contentWidth: width
                    contentHeight: sheet.height
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    Connections {
                        target: root

                        function onCurrentNameChanged() {
                            scroller.contentY = 0;
                        }
                    }

                    Column {
                        id: sheet

                        width: scroller.width - 16
                        spacing: 9

                        Repeater {
                            model: deck.steps

                            Item {
                                required property string modelData

                                width: sheet.width
                                height: line.height

                                Rectangle {
                                    y: 8
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: root.accent
                                }
                                Text {
                                    id: line

                                    x: 20
                                    width: parent.width - 20
                                    text: parent.modelData
                                    textFormat: Text.PlainText
                                    wrapMode: Text.Wrap
                                    color: root.fg
                                    font.family: root.mono
                                    font.pixelSize: 16
                                }
                            }
                        }
                        Item {
                            visible: root.flags.length > 0
                            width: 1
                            height: 4
                        }
                        Repeater {
                            id: flagList

                            model: root.flags

                            Item {
                                id: flag

                                required property int index
                                required property var modelData
                                readonly property bool on: root.chosen.includes(modelData.name)

                                width: sheet.width
                                height: Math.max(chip.height, about.height)

                                Rectangle {
                                    id: chip

                                    width: Math.max(118, flagName.implicitWidth + 28)
                                    height: 36
                                    radius: 10
                                    color: flag.on ? root.accent : Qt.alpha(root.accent, over.containsMouse ? 0.22 : 0)
                                    border.width: 2
                                    border.color: flag.on ? root.accent : Qt.alpha(root.fg, flag.modelData.pickable ? 0.28 : 0.12)

                                    Behavior on color {
                                        ColorAnimation {
                                            duration: 140
                                        }
                                    }

                                    Text {
                                        id: flagName

                                        anchors.centerIn: parent
                                        text: flag.modelData.name
                                        textFormat: Text.PlainText
                                        color: flag.on ? root.bgDark : root.fg
                                        font.family: root.mono
                                        font.features: { "liga": 0, "calt": 0 } // giữ "--" là hai dấu gạch
                                        font.pixelSize: 15
                                        font.bold: flag.on
                                    }
                                }
                                Text {
                                    id: about

                                    anchors {
                                        left: chip.right
                                        leftMargin: 14
                                        right: hint.left
                                        rightMargin: 10
                                        verticalCenter: chip.verticalCenter
                                    }
                                    text: flag.modelData.text
                                    textFormat: Text.PlainText
                                    wrapMode: Text.Wrap
                                    color: root.fgDim
                                    font.family: root.mono
                                    font.pixelSize: 14
                                }
                                Text {
                                    id: hint

                                    anchors {
                                        right: parent.right
                                        verticalCenter: chip.verticalCenter
                                    }
                                    // cờ cần giá trị thì phải gõ tay
                                    text: !flag.modelData.pickable ? "Alt Enter" : flag.index < 9 ? "Alt " + (flag.index + 1) : ""
                                    color: root.muted
                                    font.family: root.mono
                                    font.pixelSize: 12
                                }
                                MouseArea {
                                    id: over

                                    anchors.fill: parent
                                    enabled: flag.modelData.pickable
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.pick(flag.modelData)
                                }
                            }
                        }
                    }
                }
                Rectangle {
                    visible: scroller.contentHeight > scroller.height + 1
                    x: scroller.x + scroller.width - 6
                    y: scroller.y + scroller.visibleArea.yPosition * scroller.height
                    width: 4
                    height: scroller.visibleArea.heightRatio * scroller.height
                    radius: 2
                    color: Qt.alpha(root.fg, 0.3)
                }

                Row {
                    anchors {
                        right: parent.right
                        rightMargin: 28
                    }
                    y: 28
                    spacing: 10

                    DeckKey {
                        theme: root
                        main: true
                        glyph: 0xF040A
                        label: "Run"
                        shortcut: "Enter"
                        onClicked: root.run(root.current)
                    }
                    DeckKey {
                        theme: root
                        glyph: 0xF0954
                        lit: root.current?.on ?? false
                        faded: (root.current?.schedule ?? "") === ""
                        label: faded ? "Manual" : lit ? "On" : "Off"
                        shortcut: "Ctrl T"
                        onClicked: root.toggle(root.current)
                    }
                    DeckKey {
                        theme: root
                        glyph: 0xF0219
                        faded: (root.current?.log ?? "") === ""
                        label: "Log"
                        shortcut: "Ctrl L"
                        onClicked: root.terminal("log", root.current.name)
                    }
                    DeckKey {
                        theme: root
                        glyph: 0xF03EB
                        label: "Edit"
                        shortcut: "Ctrl E"
                        onClicked: root.terminal("edit", root.current.name)
                    }
                }

                // Màn hình nhỏ của máy: thông báo, đúng lệnh sắp chạy, hoặc thông tin lần chạy; dưới là đuôi log
                Rectangle {
                    id: display

                    x: 28
                    y: scroller.y + scroller.height + 20
                    width: parent.width - 56
                    height: readout.height + 28
                    radius: 14
                    color: root.bgDark

                    Column {
                        id: readout

                        x: 18
                        y: 14
                        width: parent.width - 36
                        spacing: 8

                        Text {
                            width: parent.width
                            text: {
                                const i = root.current;
                                if (root.message !== "")
                                    return root.message.split("\n").pop();
                                if (!i)
                                    return "";
                                if (root.chosen.length > 0)
                                    return "❯ " + i.name + " " + root.chosen.join(" ");
                                const parts = [i.file];
                                if (i.status === "ok" || i.status === "failed")
                                    parts.push(`exit ${i.exit}, took ${i.took}s, ${i.when}`);
                                if (i.next !== "")
                                    parts.push("next " + i.next.replace(/:\d\d \S+$/, ""));
                                return parts.join("    ");
                            }
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            color: root.message !== "" || root.chosen.length > 0 ? root.accent : root.fgDim
                            font.family: root.mono
                            font.features: { "liga": 0, "calt": 0 }
                            font.pixelSize: 15
                            font.bold: root.chosen.length > 0
                        }
                        Text {
                            width: parent.width
                            visible: text !== ""
                            text: (root.current?.log ?? "").trim().split("\n").slice(-4).join("\n").replace(/\t+/g, "  ")
                            textFormat: Text.PlainText // log là dữ liệu bên ngoài
                            elide: Text.ElideRight
                            maximumLineCount: 4
                            color: root.muted
                            font.family: root.mono
                            font.pixelSize: 13
                        }
                    }
                }
            }
        }
    }
}
