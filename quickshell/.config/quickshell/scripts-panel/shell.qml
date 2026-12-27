// Bảng script (SUPER+X): vỏ đồ hoạ cho lệnh `scripts` của repo devops_playground.
//   đóng/mở:   ~/.config/hypr/scripts/scripts-panel.sh
// Mọi dữ liệu và thao tác đều đi qua lệnh đó; việc cần gõ phím (chạy tay, log, sửa)
// mở trong ghostty nổi. Chạy theo yêu cầu, đóng xong là thoát.
import QtQuick
import QtQuick.Effects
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
    property point pointer: Qt.point(0, 0) // vị trí chuột lần trước

    readonly property string tool: Quickshell.env("HOME") + "/.local/bin/scripts"
    readonly property var rows: {
        const q = query.trim().toLowerCase();
        return q === "" ? items : items.filter(i => (i.name + " " + i.desc).toLowerCase().includes(q));
    }
    readonly property var current: rows[list.currentIndex] ?? null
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
    readonly property color fg: tokens.fg ?? "#c0caf5"
    readonly property color fgDim: tokens.fg_dim ?? "#a9b1d6"
    readonly property color muted: tokens.muted ?? "#565f89"
    readonly property color accent: tokens.accent ?? "#7aa2f7"
    readonly property color green: tokens.green ?? "#9ece6a"
    readonly property color red: tokens.red ?? "#f7768e"
    readonly property color yellow: tokens.yellow ?? "#e0af68"
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property string iconFont: "JetBrainsMono Nerd Font Propo"

    Component.onCompleted: show()

    function show() {
        const focused = Hyprland.focusedMonitor?.name;
        window.screen = Quickshell.screens.find(s => s.name === focused) ?? Quickshell.screens[0];
        message = "";
        chosen = [];
        input.text = "";
        list.currentIndex = 0;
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
                    list.currentIndex = Math.max(0, at);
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

        visible: root.opened || card.opacity > 0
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

        MouseArea {
            anchors.fill: parent
            onClicked: root.hide()
        }

        Item {
            id: card

            readonly property real listHeight: Math.max(1, Math.min(5, root.rows.length)) * 62

            readonly property real sideWidth: 340

            width: 700
            height: 68 + 8 + listHeight + 8 + detail.height + 46
            x: Math.round((parent.width - width - 12 - sideWidth) / 2) // cả thẻ lẫn khung bên nằm giữa
            y: Math.round(parent.height * 0.16)
            transformOrigin: Item.Top
            opacity: 0
            scale: 0.85

            Behavior on height {
                enabled: root.opened && root.loaded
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

            // Khung bên: trượt theo dòng đang chọn, nói script làm gì và nhận tham số nào
            Item {
                id: side

                readonly property var item: root.current
                readonly property var steps: (item?.does || item?.desc || "").split("\n").filter(l => l !== "")
                readonly property real rowCentre: 76 + list.currentIndex * 62 - list.contentY + 31

                // Cao tối đa bằng màn hình, dài hơn thì cuộn (lăn chuột, PageUp/PageDown)
                readonly property real extra: command.visible ? command.height + 12 : 0
                readonly property real tallest: window.height - 80

                x: card.width + 12
                y: Math.max(40 - card.y, Math.min(rowCentre - 44, window.height - card.y - height - 40))
                width: card.sideWidth
                height: Math.min(sheet.height + 32 + extra, tallest)
                visible: item !== null

                Behavior on y {
                    NumberAnimation {
                        duration: 260
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.2
                    }
                }
                Behavior on height {
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutCubic
                    }
                }

                RectangularShadow {
                    anchors.fill: parent
                    offset.y: 8
                    radius: 22
                    blur: 22
                    color: Qt.alpha("black", 0.2)
                }
                Rectangle {
                    anchors.fill: parent
                    radius: 22
                    color: Qt.alpha(root.bg, 0.82)
                    border.width: 1
                    border.color: Qt.alpha(root.fg, 0.14)
                }
                // vạch nối sang dòng đang chọn
                Rectangle {
                    x: -12
                    y: Math.max(14, Math.min(side.height - 14, side.rowCentre - side.y)) - 1
                    width: 12
                    height: 2
                    color: root.accent
                }
                MouseArea {
                    anchors.fill: parent // bấm vào khung không đóng
                }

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

                onItemChanged: if (item?.name !== root.chosenFor)
                    scroller.contentY = 0

                Flickable {
                    id: scroller

                    x: 18
                    y: 16
                    width: parent.width - 36
                    height: side.height - 32 - side.extra
                    contentWidth: width
                    contentHeight: sheet.height
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    Column {
                        id: sheet

                        width: scroller.width
                        spacing: 10

                        Text {
                            text: "WHAT IT DOES"
                            color: root.accent
                            font.family: root.mono
                            font.pixelSize: 11
                            font.bold: true
                            font.letterSpacing: 1
                        }
                        Repeater {
                            model: side.steps

                            Row {
                                required property string modelData

                                width: sheet.width
                                spacing: 8

                                Rectangle {
                                    y: 6
                                    width: 5
                                    height: 5
                                    radius: 3
                                    color: root.muted
                                }
                                Text {
                                    width: parent.width - 13
                                    text: parent.modelData
                                    textFormat: Text.PlainText
                                    wrapMode: Text.Wrap
                                    color: root.fgDim
                                    font.family: root.mono
                                    font.pixelSize: 12
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 1
                            color: Qt.alpha(root.fg, 0.1)
                        }

                        Text {
                            text: root.flags.length ? "FLAGS" : "NO FLAGS"
                            color: root.flags.length ? root.accent : root.muted
                            font.family: root.mono
                            font.pixelSize: 11
                            font.bold: true
                            font.letterSpacing: 1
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
                                height: parts.height

                                Column {
                                    id: parts

                                    width: parent.width
                                    spacing: 4

                                    Row {
                                        spacing: 8

                                        Rectangle {
                                            width: flagName.implicitWidth + 18
                                            height: 24
                                            radius: 8
                                            color: flag.on ? root.accent : Qt.alpha(root.accent, over.containsMouse ? 0.28 : 0.14)

                                            Behavior on color {
                                                ColorAnimation {
                                                    duration: 140
                                                }
                                            }

                                            Text {
                                                id: flagName

                                                anchors.centerIn: parent
                                                text: (flag.on ? "✓ " : "") + flag.modelData.name
                                                textFormat: Text.PlainText
                                                color: flag.on ? root.bgDark : root.accent
                                                font.family: root.mono
                                                font.features: { "liga": 0, "calt": 0 } // giữ "--" là hai dấu gạch
                                                font.pixelSize: 12
                                                font.bold: true
                                            }
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: flag.modelData.pickable && flag.index < 9
                                            text: "Alt+" + (flag.index + 1)
                                            color: Qt.alpha(root.fgDim, 0.55)
                                            font.family: root.mono
                                            font.pixelSize: 10
                                        }
                                    }
                                    Text {
                                        width: parent.width
                                        visible: text !== ""
                                        text: flag.modelData.text
                                        textFormat: Text.PlainText
                                        wrapMode: Text.Wrap
                                        color: flag.on ? root.fgDim : root.muted
                                        font.family: root.mono
                                        font.pixelSize: 12
                                    }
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

                // Còn nội dung phía dưới
                Rectangle {
                    visible: scroller.contentHeight > scroller.height + 1
                    x: parent.width - 8
                    y: scroller.y + scroller.visibleArea.yPosition * scroller.height
                    width: 3
                    height: scroller.visibleArea.heightRatio * scroller.height
                    radius: 2
                    color: Qt.alpha(root.fg, 0.3)
                }

                // Đúng lệnh sẽ chạy khi bấm Enter, luôn ghim ở đáy
                Text {
                    id: command

                    x: 18
                    y: side.height - height - 16
                    width: parent.width - 36
                    visible: root.chosen.length > 0
                    text: "Enter ▸ " + root.currentName + " " + root.chosen.join(" ")
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    color: root.fg
                    font.family: root.mono
                    font.features: { "liga": 0, "calt": 0 }
                    font.pixelSize: 12
                    font.bold: true
                }
            }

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
                color: Qt.alpha(root.bg, 0.82)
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
                text: String.fromCodePoint(0xF018D)
                color: root.accent
                font.family: root.iconFont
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
                focus: true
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
                    else if (ctrl && event.key === Qt.Key_R)
                        root.refresh();
                    else if (!root.current || event.isAutoRepeat)
                        event.accepted = false;
                    else if ((event.modifiers & Qt.AltModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                        root.pick(root.flags[event.key - Qt.Key_1]);
                        side.reveal(event.key - Qt.Key_1);
                    } else if (event.key === Qt.Key_PageDown)
                        side.scroll(160);
                    else if (event.key === Qt.Key_PageUp)
                        side.scroll(-160);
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

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: input.text === "" && input.preeditText === ""
                    text: "Search scripts…"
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
                height: card.listHeight
                visible: root.rows.length === 0
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: !root.loaded ? "Loading…" : root.items.length === 0 ? "No scripts yet" : "Nothing matches"
                color: root.fgDim
                font.family: root.mono
                font.pixelSize: 13
            }

            ListView {
                id: list

                x: 12
                y: 76
                width: parent.width - 24
                height: card.listHeight
                clip: true
                model: root.rows
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 140
                highlightMoveVelocity: -1
                highlight: Rectangle {
                    radius: 16
                    color: Qt.alpha(root.fg, 0.09)

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 4
                        height: 28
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
                    height: 62

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // positionChanged: chuột nằm yên không cướp lựa chọn của bàn phím
                        // Đang kéo chuột sang khung bên (chủ yếu đi ngang sang phải) thì không đổi dòng
                        onPositionChanged: mouse => {
                            const at = mapToItem(card, mouse.x, mouse.y);
                            const dx = at.x - root.pointer.x, dy = at.y - root.pointer.y;
                            root.pointer = at;
                            if (root.flags.length === 0 || !(dx > 0 && dx > Math.abs(dy) * 0.6))
                                list.currentIndex = row.index;
                        }
                        onClicked: root.run(row.modelData)
                    }

                    Rectangle {
                        x: 18
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        height: 34
                        radius: 11
                        color: Qt.alpha(root.tint(row.modelData.status), 0.16)

                        Text {
                            id: statusMark

                            anchors.centerIn: parent
                            text: root.mark(row.modelData.status)
                            color: root.tint(row.modelData.status)
                            font.family: root.mono
                            font.pixelSize: 16
                            font.bold: true

                            SequentialAnimation on opacity {
                                running: row.modelData.status === "running"
                                loops: Animation.Infinite
                                alwaysRunToEnd: true
                                NumberAnimation {
                                    to: 0.3
                                    duration: 450
                                }
                                NumberAnimation {
                                    to: 1
                                    duration: 450
                                }
                            }
                        }
                    }
                    Column {
                        x: 66
                        anchors.verticalCenter: parent.verticalCenter
                        width: row.width - 66 - 200
                        spacing: 3

                        Text {
                            width: parent.width
                            text: row.modelData.name
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: root.fg
                            font.family: root.mono
                            font.pixelSize: 15
                            font.bold: row.current
                        }
                        Text {
                            width: parent.width
                            text: row.modelData.status === "never" ? row.modelData.desc : row.modelData.last + "  ·  " + row.modelData.desc
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: row.modelData.status === "failed" ? root.red : root.muted
                            font.family: root.mono
                            font.pixelSize: 12
                        }
                    }
                    Text {
                        anchors {
                            right: parent.right
                            rightMargin: 76
                            verticalCenter: parent.verticalCenter
                        }
                        text: row.modelData.schedule !== "" ? row.modelData.schedule : "manual"
                        textFormat: Text.PlainText
                        color: row.modelData.on ? root.fgDim : root.muted
                        font.family: root.mono
                        font.pixelSize: 12
                    }
                    // Công tắc lịch; script không có lịch thì là nút chạy
                    Rectangle {
                        anchors {
                            right: parent.right
                            rightMargin: 18
                            verticalCenter: parent.verticalCenter
                        }
                        visible: row.modelData.schedule !== ""
                        width: 42
                        height: 24
                        radius: 12
                        color: row.modelData.on ? root.accent : Qt.alpha(root.fg, 0.14)

                        Behavior on color {
                            ColorAnimation {
                                duration: 160
                            }
                        }

                        Rectangle {
                            x: row.modelData.on ? 21 : 3
                            y: 3
                            width: 18
                            height: 18
                            radius: 9
                            color: row.modelData.on ? root.bgDark : root.fgDim
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                list.currentIndex = row.index;
                                root.toggle(row.modelData);
                            }
                        }
                    }
                    Text {
                        anchors {
                            right: parent.right
                            rightMargin: 30
                            verticalCenter: parent.verticalCenter
                        }
                        visible: row.modelData.schedule === ""
                        text: String.fromCodePoint(0xF040A)
                        color: row.current ? root.accent : root.muted
                        font.family: root.iconFont
                        font.pixelSize: 20
                    }
                }
            }

            Rectangle {
                id: detail

                x: 18
                y: 84 + card.listHeight
                width: parent.width - 36
                height: visible ? body.height + 24 : 0
                visible: root.current !== null
                radius: 16
                color: Qt.alpha(root.bgDark, 0.7)
                border.width: 1
                border.color: Qt.alpha(root.fg, 0.08)

                Column {
                    id: body

                    x: 14
                    y: 12
                    width: parent.width - 28
                    spacing: 8

                    Text {
                        width: parent.width
                        text: {
                            const i = root.current;
                            if (!i)
                                return "";
                            const parts = [i.file];
                            if (i.status === "ok" || i.status === "failed")
                                parts.push(`exit ${i.exit}, took ${i.took}s, ${i.when}`);
                            if (i.next !== "")
                                parts.push("next " + i.next);
                            return parts.join("   ·   ");
                        }
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        color: root.fgDim
                        font.family: root.mono
                        font.pixelSize: 11
                    }
                    Text {
                        width: parent.width
                        text: {
                            const i = root.current;
                            if (!i)
                                return "";
                            if (i.log !== "")
                                return i.log.replace(/\t+/g, "  ");
                            return i.on ? "No log yet: waiting for the first scheduled run." : "No log. Scheduled runs are logged.";
                        }
                        textFormat: Text.PlainText // log là dữ liệu bên ngoài
                        wrapMode: Text.NoWrap
                        elide: Text.ElideRight
                        maximumLineCount: 8
                        color: root.muted
                        font.family: root.mono
                        font.pixelSize: 11
                    }
                }
            }

            Text {
                anchors {
                    bottom: parent.bottom
                    bottomMargin: 15
                    horizontalCenter: parent.horizontalCenter
                }
                width: parent.width - 36
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: root.message !== "" ? root.message.split("\n").pop() : "Enter run    Alt+Enter args    Ctrl+T on/off    Ctrl+L log    Ctrl+E edit    Esc close"
                textFormat: Text.PlainText
                color: root.message !== "" ? root.accent : Qt.alpha(root.fgDim, 0.65)
                font.family: root.mono
                font.pixelSize: 11
            }
        }
    }
}
