import QtQuick
import Quickshell
import Quickshell.Networking

Column {
    id: section

    property bool panelOpen: false
    property string expandedKey: ""
    signal toggleExpanded(string key)
    signal advanced

    readonly property var device: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    // Đang nối → đã lưu → sóng mạnh. Xếp theo số vạch (không theo %) để danh sách đỡ nhảy.
    readonly property var networks: {
        if (!device || !Networking.wifiEnabled)
            return [];
        return device.networks.values.filter(n => n.name !== "").sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || (bars(b.signalStrength) - bars(a.signalStrength)) || a.name.localeCompare(b.name));
    }

    function bars(strength: real): int {
        return Math.max(1, Math.min(4, Math.ceil(strength * 4)));
    }

    spacing: 4

    // Chỉ quét khi bảng đang mở
    Binding {
        target: section.device
        property: "scannerEnabled"
        value: true
        when: section.device !== null && section.panelOpen && Networking.wifiEnabled
    }

    SectionHeader {
        width: parent.width
        title: "WI-FI"
        checked: Networking.wifiEnabled
        onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
        onAdvanced: section.advanced()
    }

    HudText {
        x: 12
        height: 30
        verticalAlignment: Text.AlignVCenter
        visible: section.networks.length === 0
        color: Theme.dim
        text: !section.device ? "Không thấy card Wi-Fi" : !Networking.wifiHardwareEnabled ? "Wi-Fi bị khóa bằng phím cứng" : !Networking.wifiEnabled ? "Wi-Fi đang tắt" : "Đang quét…"
    }

    Flickable {
        width: parent.width
        height: Math.min(list.implicitHeight, 232)
        contentHeight: list.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: list

            width: parent.width

            Repeater {
                // ScriptModel giữ nguyên dòng cũ khi sắp xếp lại, nên ô mật khẩu đang gõ không bị mất
                model: ScriptModel {
                    values: section.networks
                }

                delegate: WifiRow {
                    required property var modelData

                    width: list.width
                    network: modelData
                    bars: section.bars(modelData.signalStrength)
                    expanded: section.expandedKey === key
                    onToggleExpanded: section.toggleExpanded(key)
                    onAdvanced: section.advanced()
                }
            }
        }
    }
}
