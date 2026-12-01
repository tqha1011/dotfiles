import QtQuick
import Quickshell.Bluetooth

HudRow {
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
            return "ĐANG GHÉP ĐÔI…";
        if (device.state === BluetoothDeviceState.Connecting)
            return "ĐANG NỐI…";
        if (device.state === BluetoothDeviceState.Disconnecting)
            return "ĐANG NGẮT…";
        if (error !== "")
            return error;
        return device.connected ? "LINKED" : device.paired ? "ĐÃ GHÉP ĐÔI" : "THIẾT BỊ MỚI";
    }
    trailing: device.batteryAvailable ? "PIN " + Math.round(device.battery * 100) + "%" : ""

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

    leading: HudText {
        text: Theme.deviceGlyph(row.device.icon)
        font.family: Theme.iconFont
        font.pixelSize: 17
        color: Theme.accent2
    }

    extra: Component {
        Row {
            spacing: 8

            HudButton {
                label: row.device.connected ? "NGẮT" : "NỐI"
                tint: Theme.accent2
                onClicked: {
                    if (row.device.connected)
                        row.device.disconnect();
                    else
                        row.device.connect();
                    row.toggleExpanded();
                }
            }

            HudButton {
                label: "QUÊN THIẾT BỊ"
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
                row.error = "GHÉP ĐÔI THẤT BẠI";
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
                row.error = "KHÔNG NỐI ĐƯỢC";
            else if (row.device.connected)
                row.error = "";
            row.lastState = row.device.state;
        }
    }
}
