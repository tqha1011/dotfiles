import QtQuick
import Quickshell.Networking

GlassRow {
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
    subtitle: error !== "" ? error : network.stateChanging ? "Đang xử lý…" : network.connected ? "Đã kết nối" : network.known ? "Đã lưu" : ""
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
                radius: 2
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

            GlassButton {
                label: row.network.connected ? "Ngắt" : "Nối"
                onClicked: {
                    if (row.network.connected)
                        row.network.disconnect();
                    else
                        row.network.connect();
                    row.toggleExpanded();
                }
            }

            GlassButton {
                visible: row.network.known
                label: "Quên mạng"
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
                radius: 15
                color: Theme.inner
                border.width: 1
                border.color: input.activeFocus ? Theme.cyan : Theme.edge

                TextInput {
                    id: input

                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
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

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text === ""
                        text: "Mật khẩu (≥ 8 ký tự)"
                        color: Theme.muted
                    }
                }
            }

            GlassButton {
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
                label: "Nối"
                enabled: input.text.length >= 8
                onClicked: send()
            }
        }
    }

    Component {
        id: accountNote

        Column {
            spacing: 8

            Label {
                width: row.width - 56
                wrapMode: Text.Wrap
                color: Theme.dim
                text: "Mạng này cần cấu hình tài khoản / kiểu bảo mật riêng."
            }

            GlassButton {
                label: "Nâng cao"
                onClicked: row.advanced()
            }
        }
    }

    Connections {
        target: row.network

        function onConnectionFailed(reason) {
            if (reason === ConnectionFailReason.NoSecrets) {
                row.error = row.sentPassword ? "Sai mật khẩu" : "Cần mật khẩu";
                if (row.usesPassword) {
                    row.askPassword = true;
                    row.open();
                }
            } else if (reason === ConnectionFailReason.WifiAuthTimeout) {
                row.error = "Hết giờ xác thực";
            } else if (reason === ConnectionFailReason.WifiNetworkLost) {
                row.error = "Mất sóng";
            } else {
                row.error = "Không nối được";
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
