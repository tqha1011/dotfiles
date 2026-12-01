// Bảng Wi-Fi + Bluetooth kiểu kính, thả xuống dưới góc phải waybar.
//   đóng/mở:   ~/.config/hypr/scripts/net-panel.sh
// Chạy theo yêu cầu: khởi động là mở bảng, đóng xong (và không còn việc dở) thì thoát để trả RAM.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Bluetooth

ShellRoot {
    id: root

    property bool opened: false
    property real closedAt: 0
    // Dòng đang mở rộng ("wifi:<ssid>" / "bt:<địa chỉ>"), chỉ một dòng một lúc
    property string expandedKey: ""
    // Đang ghép đôi / đang nối: chưa được thoát, nếu không thao tác bị hủy giữa chừng
    readonly property bool busy: Bluetooth.devices.values.some(d => d.pairing || d.state === BluetoothDeviceState.Connecting) || Networking.devices.values.some(device => device.networks.values.some(n => n.stateChanging))

    Component.onCompleted: show()

    // Trễ hơn animation đóng và đủ lâu để lệnh toggle từ cú bấm icon (vừa đóng bảng) còn gặp tiến trình này
    Timer {
        interval: 1500
        running: !root.opened && !root.busy
        onTriggered: Qt.quit()
    }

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
            top: 4
            right: 8 // + lề 12px trong cửa sổ = 20, thẳng mép viên thuốc cuối của waybar
        }
        exclusiveZone: 0 // nằm dưới vùng waybar đã giữ
        implicitWidth: 404 // bảng 380 + chỗ cho bóng đổ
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

            x: 12
            y: 4
            width: 380
            height: content.implicitHeight + 32
            focus: true
            transformOrigin: Item.TopRight
            opacity: 0
            scale: 0.85

            Keys.onEscapePressed: {
                if (root.expandedKey !== "")
                    root.toggleExpanded(root.expandedKey);
                else
                    root.hide();
            }

            // Nhịp chuyển động chung: vào nảy nhẹ (OutBack), ra easeInQuart 150ms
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
                            duration: 340
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.8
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

            GlassCard {
                anchors.fill: parent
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

                GlassButton {
                    visible: bluetooth.powered
                    label: bluetooth.scanning ? "Dừng quét" : "Quét Bluetooth"
                    tint: Theme.accent2
                    onClicked: bluetooth.toggleScan()
                }
            }
        }
    }
}
