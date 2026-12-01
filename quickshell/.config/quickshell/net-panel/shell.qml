// Bảng Wi-Fi + Bluetooth kiểu HUD, thả xuống dưới góc phải waybar.
//   chạy nền:  qs -c net-panel            (autostart trong hyprland.lua)
//   đóng/mở:   qs -c net-panel ipc call panel toggle
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

ShellRoot {
    id: root

    property bool opened: false
    property real closedAt: 0
    // Dòng đang mở rộng ("wifi:<ssid>" / "bt:<địa chỉ>"), chỉ một dòng một lúc
    property string expandedKey: ""

    function show() {
        const focused = Hyprland.focusedMonitor?.name;
        window.screen = Quickshell.screens.find(s => s.name === focused) ?? Quickshell.screens[0];
        opened = true;
        panel.forceActiveFocus();
    }

    function hide() {
        if (!opened)
            return;
        opened = false;
        expandedKey = "";
        closedAt = Date.now();
    }

    function toggleExpanded(key) {
        expandedKey = expandedKey === key ? "" : key;
        if (expandedKey === "")
            panel.forceActiveFocus();
    }

    function launch(command) {
        hide();
        Quickshell.execDetached(command);
    }

    IpcHandler {
        target: "panel"

        function toggle(): void {
            // Bấm icon trên waybar lúc bảng đang mở: focus grab đã đóng bảng trước khi lệnh này tới,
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
        anchors {
            top: true
            right: true
        }
        margins {
            top: 8
            right: 20 // khớp margin-right của waybar
        }
        exclusiveZone: 0 // nằm dưới vùng waybar đã giữ
        implicitWidth: 380
        // Cao cố định, chỉ nhận chuột trong phần bảng: tránh đổi kích thước surface mỗi frame animation
        implicitHeight: Math.min(860, (screen?.height ?? 900) - 70)
        mask: Region {
            item: panel
        }

        WlrLayershell.namespace: "net-panel"
        WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        HyprlandFocusGrab {
            windows: [window]
            active: root.opened
            onCleared: root.hide()
        }

        FocusScope {
            id: panel

            width: parent.width
            height: content.implicitHeight + 32
            focus: true
            transformOrigin: Item.TopRight
            opacity: 0
            scale: 0.92

            Keys.onEscapePressed: {
                if (root.expandedKey !== "")
                    root.toggleExpanded(root.expandedKey);
                else
                    root.hide();
            }

            // Nhịp chuyển động chung: vào easeOutQuint 300ms, ra easeInQuart 150ms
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
                    NumberAnimation {
                        properties: "opacity,scale"
                        duration: 300
                        easing.type: Easing.OutQuint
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

            HudFrame {
                anchors.fill: parent
                spinning: window.visible
            }

            Column {
                id: content

                x: 15
                y: 16
                width: parent.width - 30
                spacing: 14

                WifiSection {
                    width: parent.width
                    panelOpen: root.opened
                    expandedKey: root.expandedKey
                    onToggleExpanded: key => root.toggleExpanded(key)
                    onAdvanced: root.launch(["nm-connection-editor"])
                }

                BluetoothSection {
                    id: bluetooth

                    width: parent.width
                    panelOpen: root.opened
                    expandedKey: root.expandedKey
                    onToggleExpanded: key => root.toggleExpanded(key)
                    onAdvanced: root.launch(["blueman-manager"])
                }

                HudButton {
                    visible: bluetooth.powered
                    label: bluetooth.scanning ? "DỪNG QUÉT" : "QUÉT BLUETOOTH"
                    tint: Theme.accent2
                    onClicked: bluetooth.toggleScan()
                }
            }
        }
    }
}
