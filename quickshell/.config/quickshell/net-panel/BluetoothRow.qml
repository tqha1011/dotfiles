import QtQuick
import Quickshell.Bluetooth

GlassRow {
    id: row

    property var device
    property string error: ""
    property bool connectAfterPair: false
    property int lastState: BluetoothDeviceState.Disconnected

    signal toggleExpanded

    readonly property string key: "bt:" + device.address

    active: device.connected
    hasMore: device.paired || device.connected
    title: device.name
    failed: error !== ""
    subtitle: {
        if (device.pairing)
            return "Đang ghép đôi…";
        if (device.state === BluetoothDeviceState.Connecting)
            return "Đang nối…";
        if (device.state === BluetoothDeviceState.Disconnecting)
            return "Đang ngắt…";
        if (error !== "")
            return error;
        return device.connected ? "Đã kết nối" : device.paired ? "Đã ghép đôi" : "Thiết bị mới";
    }
    trailing: device.batteryAvailable ? "Pin " + Math.round(device.battery * 100) + "%" : ""

    onClicked: {
        error = "";
        if (device.connected) {
            toggleExpanded();
        } else if (device.paired) {
            device.connect();
        } else if (!device.pairing) {
            // Mã PIN / xác nhận (nếu có) do agent của blueman-applet hiện lên
            connectAfterPair = true;
            device.pair();
        }
    }
    onMoreClicked: toggleExpanded()

    leading: Label {
        text: Theme.deviceGlyph(row.device.icon)
        font.family: Theme.iconFont
        font.pixelSize: 17
        color: Theme.accent2
    }

    extra: Component {
        Row {
            spacing: 8

            GlassButton {
                label: row.device.connected ? "Ngắt" : "Nối"
                tint: Theme.accent2
                onClicked: {
                    if (row.device.connected)
                        row.device.disconnect();
                    else
                        row.device.connect();
                    row.toggleExpanded();
                }
            }

            GlassButton {
                label: "Quên thiết bị"
                tint: Theme.red
                onClicked: {
                    row.device.forget();
                    row.toggleExpanded();
                }
            }
        }
    }

    // BlueZ có thể báo "paired" sau khi cờ "pairing" đã tắt, nên đợi một nhịp mới kết luận thất bại
    Timer {
        id: pairCheck

        interval: 800
        onTriggered: {
            if (row.connectAfterPair && !row.device.paired) {
                row.connectAfterPair = false;
                row.error = "Ghép đôi thất bại";
            }
        }
    }

    Connections {
        target: row.device

        function onPairingChanged() {
            if (!row.device.pairing)
                pairCheck.restart();
        }

        function onPairedChanged() {
            if (!row.device.paired || !row.connectAfterPair)
                return;
            row.connectAfterPair = false;
            row.device.trusted = true; // cho phép thiết bị tự nối lại lần sau
            row.device.connect();
        }

        function onStateChanged() {
            if (row.lastState === BluetoothDeviceState.Connecting && row.device.state === BluetoothDeviceState.Disconnected)
                row.error = "Không nối được";
            else if (row.device.connected)
                row.error = "";
            row.lastState = row.device.state;
        }
    }
}
