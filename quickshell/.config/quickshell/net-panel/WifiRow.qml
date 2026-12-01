import QtQuick
import Quickshell.Networking

HudRow {
    id: row

    property var network
    property int bars: 1
    property string error: ""
    property bool askPassword: false // mật khẩu đã lưu bị từ chối → hỏi lại
    property bool sentPassword: false

    signal toggleExpanded
    signal advanced

    readonly property string key: "wifi:" + network.name
    readonly property bool secured: network.security !== WifiSecurityType.Open && network.security !== WifiSecurityType.Owe && network.security !== WifiSecurityType.Unknown
    readonly property bool usesPassword: [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(network.security)

    function open() {
        if (!expanded)
            toggleExpanded();
    }

    active: network.connected
    hasMore: network.known || network.connected
    title: network.name
    failed: error !== ""
    subtitle: error !== "" ? error : network.stateChanging ? "ĐANG XỬ LÝ…" : network.connected ? "LINKED" : network.known ? "ĐÃ LƯU" : ""
    trailing: network.connected ? Math.round(network.signalStrength * 100) + "%" : secured && !network.known ? Theme.glyph(0xF033E) : ""
    trailingIsIcon: !network.connected

    onClicked: {
        error = "";
        if (network.connected)
            toggleExpanded();
        else if (askPassword || (secured && !network.known))
            toggleExpanded();
        else
            network.connect();
    }
    onMoreClicked: toggleExpanded()

    leading: Row {
        height: 16
        spacing: 2

        Repeater {
            model: 4

            Rectangle {
                required property int index

                anchors.bottom: parent.bottom
                width: 4
                height: 4 * (index + 1)
                color: index < row.bars ? Theme.cyan : Theme.border
            }
        }
    }

    extra: {
        if (!network.connected && (askPassword || (secured && !network.known)))
            return usesPassword ? passwordForm : accountNote;
        return actions;
    }

    Component {
        id: actions

        Row {
            spacing: 8

            HudButton {
                label: row.network.connected ? "NGẮT" : "NỐI"
                onClicked: {
                    if (row.network.connected)
                        row.network.disconnect();
                    else
                        row.network.connect();
                    row.toggleExpanded();
                }
            }

            HudButton {
                visible: row.network.known
                label: "QUÊN MẠNG"
                tint: Theme.red
                onClicked: {
                    row.network.forget();
                    row.askPassword = false;
                    row.toggleExpanded();
                }
            }
        }
    }

    Component {
        id: passwordForm

        Item {
            implicitHeight: 30

            Rectangle {
                width: parent.width - submit.width - 8
                height: 30
                color: Theme.bgDark
                border.width: 1
                border.color: input.activeFocus ? Theme.cyan : Theme.border

                TextInput {
                    id: input

                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    color: Theme.fg
                    selectionColor: Theme.cyan
                    selectedTextColor: Theme.bgDark
                    font.family: Theme.mono
                    font.pixelSize: 12
                    clip: true
                    onAccepted: submit.send()
                    Component.onCompleted: forceActiveFocus()

                    HudText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text === ""
                        text: "mật khẩu (≥ 8 ký tự)"
                        color: Theme.muted
                    }
                }
            }

            HudButton {
                id: submit

                function send() {
                    if (!enabled)
                        return;
                    row.error = "";
                    row.sentPassword = true;
                    row.network.connectWithPsk(input.text);
                    row.toggleExpanded();
                }

                anchors.right: parent.right
                height: 30
                label: "NỐI"
                enabled: input.text.length >= 8
                onClicked: send()
            }
        }
    }

    Component {
        id: accountNote

        Column {
            spacing: 8

            HudText {
                width: row.width - 56
                wrapMode: Text.Wrap
                color: Theme.dim
                text: "Mạng này cần cấu hình tài khoản / kiểu bảo mật riêng."
            }

            HudButton {
                label: "NÂNG CAO"
                onClicked: row.advanced()
            }
        }
    }

    Connections {
        target: row.network

        function onConnectionFailed(reason) {
            if (reason === ConnectionFailReason.NoSecrets) {
                row.error = row.sentPassword ? "SAI MẬT KHẨU" : "CẦN MẬT KHẨU";
                if (row.usesPassword) {
                    row.askPassword = true;
                    row.open();
                }
            } else if (reason === ConnectionFailReason.WifiAuthTimeout) {
                row.error = "HẾT GIỜ XÁC THỰC";
            } else if (reason === ConnectionFailReason.WifiNetworkLost) {
                row.error = "MẤT SÓNG";
            } else {
                row.error = "KHÔNG NỐI ĐƯỢC";
            }
        }

        function onConnectedChanged() {
            if (!row.network.connected)
                return;
            row.error = "";
            row.askPassword = false;
            row.sentPassword = false;
        }
    }
}
