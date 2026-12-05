// Máy chủ thông báo (thay dunst): popup góc phải, OSD âm lượng/độ sáng, bảng lịch sử và chế độ không làm phiền.
//   bảng:               ~/.config/hypr/scripts/hub.sh notifications          (SUPER+N, chuông trên waybar)
//   đóng hết popup:     qs ipc -c hub call notifications dismissAll          (SUPER+SHIFT+N)
//   không làm phiền:    qs ipc -c hub call notifications dnd                 (SUPER+CTRL+N)
// Vẫn hiểu các hint kiểu dunst mà script trong repo gửi: value, x-dunst-stack-tag, frcolor, hlcolor.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications

Scope {
    id: root

    property bool opened: false // bảng lịch sử
    property real closedAt: 0
    property bool quiet: false  // không làm phiền
    property int unread: 0
    property var history: []    // chỉ nằm trong RAM, mới nhất đứng đầu
    property var osd: null      // { text, value, tint }
    property int serial: 0
    property date now: new Date()

    // Màu theo bảng màu hiện tại (theme-render.py ghi), dự phòng TokyoNight
    property var tokens: ({})
    readonly property color bg: tokens.bg ?? "#1a1b26"
    readonly property color fg: tokens.fg ?? "#c0caf5"
    readonly property color fgDim: tokens.fg_dim ?? "#a9b1d6"
    readonly property color muted: tokens.muted ?? "#565f89"
    readonly property color accent: tokens.accent ?? "#7aa2f7"
    readonly property color red: tokens.red ?? "#f7768e"
    readonly property string mono: "JetBrainsMono Nerd Font"

    readonly property var glyphs: ({
            "Terminal": 0xF018D,
            "Hyprshot": 0xF0E51,
            "Theme": 0xF03D8,
            "Color Picker": 0xF020A,
            "Clipboard": 0xF014C,
            "Dev": 0xF0174
        })

    Component.onCompleted: publish()

    function glyphFor(app) {
        return glyphs[app] ?? 0xF009A;
    }

    // Chỉ nhận file trên máy và ảnh do chính quickshell giữ: không tải ảnh từ mạng theo lời một thông báo
    function localSource(value) {
        if (!value)
            return "";
        if (value.startsWith("/"))
            return "file://" + value.split("/").map(encodeURIComponent).join("/");
        return value.startsWith("file:") || value.startsWith("image:") ? value : "";
    }

    function pictureOf(n) {
        const direct = localSource(n.image) || localSource(n.appIcon);
        if (direct !== "")
            return direct;
        const name = n.appIcon || n.desktopEntry;
        return name && !name.includes(":") ? Quickshell.iconPath(name, true) : "";
    }

    function plain(text) {
        return text.replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&apos;/g, "'").replace(/&amp;/g, "&");
    }

    function colorHint(value, fallback) {
        return /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(value ?? "") ? value : fallback;
    }

    function ago(time) {
        const minutes = Math.floor((now - time) / 60000);
        if (minutes < 1)
            return "vừa xong";
        if (minutes < 60)
            return minutes + " phút trước";
        return Qt.formatDateTime(time, minutes < 1440 ? "HH:mm" : "dd/MM HH:mm");
    }

    function receive(n) {
        if (n.appName === "OSD") {
            const hint = n.hints["value"];
            osd = {
                text: n.summary,
                value: hint === undefined ? -1 : Number(hint),
                tint: colorHint(n.hints["hlcolor"], "")
            };
            osdTimer.restart();
            return; // không tracked: hiện bằng viên OSD riêng, cập nhật tại chỗ
        }
        const tag = n.hints["x-dunst-stack-tag"] ?? "";
        if (!n.transient) {
            now = new Date();
            const shot = pictureOf(n);
            history = [{
                    tag: tag,
                    key: ++serial,
                    app: n.appName,
                    desktop: n.desktopEntry,
                    summary: plain(n.summary),
                    body: plain(n.body),
                    picture: shot.startsWith("image://qsimage") ? "" : shot, // ảnh gửi dạng dữ liệu mất khi thông báo đóng
                    critical: n.urgency === NotificationUrgency.Critical,
                    time: now
                }, ...history.filter(h => tag === "" || h.tag !== tag)].slice(0, 50);
            if (!opened)
                unread++;
            publish();
        }
        if (quiet && n.urgency !== NotificationUrgency.Critical)
            return;
        if (tag !== "") {
            for (const old of [...server.trackedNotifications.values])
                if (old !== n && old.hints["x-dunst-stack-tag"] === tag)
                    old.expire();
        }
        n.tracked = true;
    }

    function dismissAll() {
        for (const n of [...server.trackedNotifications.values])
            n.dismiss();
        osd = null;
    }

    function forget(key) {
        history = history.filter(h => h.key !== key);
        publish();
    }

    function show() {
        const focused = Hyprland.focusedMonitor?.name;
        center.screen = Quickshell.screens.find(s => s.name === focused) ?? Quickshell.screens[0];
        now = new Date();
        unread = 0;
        opened = true;
        sheet.forceActiveFocus();
        publish();
    }

    function hide() {
        if (!opened)
            return;
        opened = false;
        closedAt = Date.now();
    }

    // Nhảy tới cửa sổ của app đã gửi, nếu đang mở
    function reveal(item) {
        const wanted = [item.desktop, item.app].filter(s => s).map(s => s.toLowerCase());
        const found = Hyprland.toplevels.values.find(t => {
            const cls = (t.wayland?.appId ?? "").toLowerCase();
            return cls !== "" && wanted.some(w => cls === w || cls.includes(w));
        });
        if (!found)
            return;
        hide();
        jump.command = ["hyprctl", "dispatch", `hl.dsp.focus({ window = "address:0x${found.address}" })`];
        jump.start();
    }

    // Chuông trên waybar đọc file này (module custom/notify, signal 8)
    function publish() {
        const state = {
            text: quiet ? String.fromCodePoint(0xF009B) : String.fromCodePoint(0xF009A) + (unread > 0 ? " " + unread : ""),
            class: quiet ? "quiet" : unread > 0 ? "unread" : "",
            tooltip: quiet ? "Không làm phiền" : unread > 0 ? unread + " thông báo mới" : "Thông báo"
        };
        stateFile.setText(JSON.stringify(state) + "\n");
        Quickshell.execDetached(["pkill", "-RTMIN+8", "-x", "waybar"]);
    }

    function toggleQuiet() {
        quiet = !quiet;
        if (quiet) {
            for (const n of [...server.trackedNotifications.values])
                if (n.urgency !== NotificationUrgency.Critical)
                    n.expire();
        }
        publish();
    }

    NotificationServer {
        id: server

        bodySupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        keepOnReload: false
        onNotification: n => root.receive(n)
    }

    FileView {
        id: stateFile

        path: Quickshell.env("HOME") + "/.cache/notify-state.json"
        blockWrites: true // ghi xong rồi mới báo waybar đọc
        preload: false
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

    Timer {
        id: osdTimer

        interval: 1200
        onTriggered: root.osd = null
    }

    Timer {
        interval: 30000
        repeat: true
        running: root.opened
        onTriggered: root.now = new Date()
    }

    Timer {
        id: jump

        property var command: []

        interval: 180
        onTriggered: Quickshell.execDetached(command)
    }

    IpcHandler {
        target: "notifications"

        function toggle(): void {
            // Bấm chuông lúc bảng đang mở: focus grab đã đóng bảng trước khi lệnh này tới
            if (root.opened)
                root.hide();
            else if (Date.now() - root.closedAt > 300)
                root.show();
        }
        function dismissAll(): void {
            root.dismissAll();
        }
        function dnd(): void {
            root.toggleQuiet();
        }
    }

    // ---- Popup góc phải ----
    PanelWindow {
        id: popups

        visible: server.trackedNotifications.values.length > 0 || root.osd !== null
        color: "transparent"
        anchors {
            top: true
            right: true
        }
        margins {
            top: 14
            right: 14
        }
        exclusiveZone: 0 // nằm dưới vùng waybar đã giữ
        implicitWidth: 392
        implicitHeight: Math.max(1, stack.height + 12)
        mask: Region {
            item: stack
        }

        WlrLayershell.namespace: "notify-popup"
        WlrLayershell.layer: WlrLayer.Overlay

        Column {
            id: stack

            x: 6
            y: 6
            width: 380
            spacing: 10

            NotificationCard {
                width: parent.width
                visible: root.osd !== null
                palette: root
                summary: root.osd?.text ?? ""
                progress: root.osd?.value ?? -1
                tint: root.osd?.tint || root.accent
                edge: root.osd?.tint ? root.osd.tint : Qt.alpha(root.fg, 0.14)
                onClicked: root.osd = null
                onClosed: root.osd = null
            }

            Repeater {
                model: server.trackedNotifications

                NotificationCard {
                    id: popup

                    required property Notification modelData
                    required property int index

                    readonly property bool critical: modelData.urgency === NotificationUrgency.Critical
                    // expireTimeout < 0: app để mặc định; 0: không tự tắt
                    readonly property int life: modelData.expireTimeout > 0 ? modelData.expireTimeout
                        : modelData.expireTimeout === 0 || critical ? 0
                        : modelData.urgency === NotificationUrgency.Low ? 4000 : 6000
                    property real enter: 0

                    width: stack.width
                    visible: index >= server.trackedNotifications.values.length - 5
                    palette: root
                    app: modelData.appName
                    glyph: root.glyphFor(modelData.appName)
                    summary: root.plain(modelData.summary)
                    body: root.plain(modelData.body)
                    picture: root.pictureOf(modelData)
                    progress: modelData.hints["value"] === undefined ? -1 : Number(modelData.hints["value"])
                    tint: root.colorHint(modelData.hints["hlcolor"], critical ? root.red : root.accent)
                    edge: root.colorHint(modelData.hints["frcolor"], critical ? root.red : Qt.alpha(root.accent, 0.55))
                    actions: modelData.actions.filter(a => a.identifier !== "default")
                    closable: true
                    opacity: enter
                    transform: Translate {
                        x: (1 - popup.enter) * 90
                    }
                    onClosed: modelData.dismiss()
                    onActionPicked: action => action.invoke()
                    onClicked: {
                        const main = modelData.actions.find(a => a.identifier === "default");
                        if (main)
                            main.invoke();
                        else
                            modelData.dismiss();
                    }

                    NumberAnimation on enter {
                        from: 0
                        to: 1
                        duration: 340
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.3
                    }

                    HoverHandler {
                        id: hover
                    }

                    Timer {
                        id: expiry

                        interval: Math.max(1, popup.life)
                        running: popup.life > 0 && !hover.hovered // rê chuột vào thì chờ
                        onTriggered: popup.modelData.expire()
                    }

                    Connections {
                        target: popup.modelData
                        function onSummaryChanged() {
                            if (expiry.running)
                                expiry.restart();
                        }
                        function onBodyChanged() {
                            if (expiry.running)
                                expiry.restart();
                        }
                    }
                }
            }
        }
    }

    // ---- Bảng lịch sử trượt từ mép phải ----
    PanelWindow {
        id: center

        visible: root.opened || sheet.x < 440
        color: "transparent"
        anchors {
            top: true
            bottom: true
            right: true
        }
        exclusiveZone: 0
        implicitWidth: 440

        WlrLayershell.namespace: "notify-center"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        HyprlandFocusGrab {
            windows: [center]
            active: root.opened
            onCleared: root.hide()
        }

        FocusScope {
            id: sheet

            x: root.opened ? 8 : 440
            y: 4
            width: 420
            height: parent.height - 24
            focus: true

            Behavior on x {
                NumberAnimation {
                    duration: root.opened ? 380 : 160
                    easing.type: root.opened ? Easing.OutBack : Easing.InQuart
                    easing.overshoot: 0.8
                }
            }

            Keys.onEscapePressed: root.hide()

            Rectangle {
                anchors.fill: parent
                radius: 28
                color: Qt.alpha(root.bg, 0.8) // Hyprland blur phía sau
                border.width: 1
                border.color: Qt.alpha(root.fg, 0.14)
            }

            Text {
                x: 24
                y: 22
                text: "Thông báo"
                color: root.fg
                font.family: root.mono
                font.pixelSize: 20
                font.weight: Font.ExtraBold
            }

            Row {
                anchors {
                    right: parent.right
                    rightMargin: 18
                    top: parent.top
                    topMargin: 18
                }
                spacing: 8

                Repeater {
                    model: [
                        { label: "Không làm phiền", on: root.quiet, run: () => root.toggleQuiet() },
                        { label: "Xóa hết", on: false, run: () => {
                                root.history = [];
                                root.dismissAll();
                                root.publish();
                            } }
                    ]

                    Rectangle {
                        id: chip

                        required property var modelData

                        width: caption.implicitWidth + 24
                        height: 30
                        radius: 15
                        color: modelData.on ? root.accent : Qt.alpha(root.fg, over.containsMouse ? 0.16 : 0.08)

                        Text {
                            id: caption

                            anchors.centerIn: parent
                            text: chip.modelData.label
                            color: chip.modelData.on ? root.bg : root.fg
                            font.family: root.mono
                            font.pixelSize: 11
                            font.bold: chip.modelData.on
                        }
                        MouseArea {
                            id: over

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: chip.modelData.run()
                        }
                    }
                }
            }

            ListView {
                x: 14
                y: 66
                width: parent.width - 28
                height: parent.height - 80
                clip: true
                spacing: 10
                boundsBehavior: Flickable.StopAtBounds
                model: root.history

                delegate: NotificationCard {
                    id: past

                    required property var modelData

                    width: ListView.view.width
                    color: Qt.alpha(root.fg, 0.07)
                    palette: root
                    app: modelData.app
                    glyph: root.glyphFor(modelData.app)
                    summary: modelData.summary
                    body: modelData.body
                    picture: modelData.picture
                    edge: modelData.critical ? Qt.alpha(root.red, 0.7) : Qt.alpha(root.fg, 0.08)
                    stamp: root.ago(modelData.time)
                    closable: true
                    onClosed: root.forget(modelData.key)
                    onClicked: root.reveal(modelData)
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 12
                visible: root.history.length === 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: String.fromCodePoint(0xF009C)
                    color: Qt.alpha(root.fg, 0.25)
                    font.family: "JetBrainsMono Nerd Font Propo"
                    font.pixelSize: 64
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Chưa có thông báo nào"
                    color: root.fgDim
                    font.family: root.mono
                    font.pixelSize: 13
                }
            }
        }
    }
}
