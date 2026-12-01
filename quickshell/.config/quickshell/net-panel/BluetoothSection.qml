import QtQuick
import Quickshell
import Quickshell.Bluetooth

Column {
    id: section

    property bool panelOpen: false
    property string expandedKey: ""
    signal toggleExpanded(string key)
    signal advanced

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool powered: adapter?.enabled ?? false
    readonly property bool scanning: powered && adapter.discovering
    property bool startedScan: false // chỉ tự dừng lượt quét do bảng này bật

    // Đang nối → đã ghép đôi → thiết bị mới (chỉ hiện khi đang quét và có tên)
    readonly property var devices: {
        if (!powered)
            return [];
        return adapter.devices.values.filter(d => d.paired || d.connected || d.pairing || (scanning && d.deviceName !== "")).sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name));
    }

    function togglePower() {
        if (!adapter)
            return;
        if (adapter.state === BluetoothAdapterState.Blocked)
            Quickshell.execDetached(["sh", "-c", "rfkill unblock bluetooth && sleep 0.5 && bluetoothctl power on"]);
        else
            adapter.enabled = !adapter.enabled;
    }

    function toggleScan() {
        if (!powered)
            return;
        startedScan = !adapter.discovering;
        adapter.discovering = startedScan;
    }

    function stopOwnScan() {
        if (startedScan && scanning)
            adapter.discovering = false;
        startedScan = false;
    }

    onPanelOpenChanged: {
        if (!panelOpen)
            stopOwnScan();
    }

    spacing: 4

    Timer {
        interval: 30000
        running: section.startedScan && section.scanning
        onTriggered: section.stopOwnScan()
    }

    SectionHeader {
        width: parent.width
        title: "BLUETOOTH"
        tint: Theme.accent2
        checked: section.powered
        onToggled: section.togglePower()
        onAdvanced: section.advanced()
    }

    Radar {
        width: parent.width
        scanning: section.scanning && section.panelOpen
        devices: section.devices.filter(d => !d.paired)
    }

    HudText {
        x: 12
        height: 30
        verticalAlignment: Text.AlignVCenter
        visible: section.devices.length === 0
        color: Theme.dim
        text: !section.adapter ? "Không thấy card Bluetooth" : !section.powered ? "Bluetooth đang tắt" : section.scanning ? "Đang tìm thiết bị…" : "Chưa ghép đôi thiết bị nào"
    }

    Flickable {
        width: parent.width
        height: Math.min(list.implicitHeight, 200)
        contentHeight: list.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: list

            width: parent.width

            Repeater {
                model: ScriptModel {
                    values: section.devices
                }

                delegate: BluetoothRow {
                    required property var modelData

                    width: list.width
                    device: modelData
                    expanded: section.expandedKey === key
                    onToggleExpanded: section.toggleExpanded(key)
                }
            }
        }
    }
}
