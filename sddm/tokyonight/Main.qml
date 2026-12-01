// SDDM theme — cùng bố cục với hyprlock: nền tối + mờ nhẹ, giờ mảnh lớn ở trên,
// ảnh đại diện + lời chào + ô mật khẩu trong suốt ở dưới. Test: sddm-greeter-qt6 --test-mode --theme <thư mục này>
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Effects
import Qt5Compat.GraphicalEffects as GE

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: bg

    readonly property color bg: "#1a1b26"
    readonly property color surface: "#292e42"
    readonly property color white: "#ffffff"
    readonly property color soft: Qt.rgba(1, 1, 1, 0.85)
    readonly property color faint: Qt.rgba(1, 1, 1, 0.6)
    readonly property color red: "#f7768e"
    readonly property color yellow: "#e0af68"

    readonly property string display: "Inter Display"
    readonly property string mono: "JetBrainsMono Nerd Font Propo"

    property date now: new Date()
    property bool failed: false
    property bool busy: false

    // ---- Dữ liệu user/session (ListView vô hình để đọc role của phần tử hiện tại) ----
    // Không dùng visible: false / kích thước 0 — khi đó ListView không tạo delegate, currentItem = null

    ListView {
        id: users
        width: 1
        height: 1
        opacity: 0
        interactive: false
        model: userModel
        currentIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
        delegate: Item {
            width: 1
            height: 1
            property string userName: model.name
            property string realName: model.realName
            property string icon: model.icon
        }
    }

    ListView {
        id: sessions
        width: 1
        height: 1
        opacity: 0
        interactive: false
        model: sessionModel
        currentIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
        delegate: Item {
            width: 1
            height: 1
            property string sessionName: model.name
        }
    }

    readonly property string userName: users.currentItem ? users.currentItem.userName : userModel.lastUser
    readonly property string firstName: {
        const real = users.currentItem ? users.currentItem.realName : ""
        const parts = real.trim().split(/\s+/)
        return parts.length && parts[0] ? parts[parts.length - 1] : userName
    }

    function login() {
        if (busy || password.text.length === 0)
            return
        busy = true
        failed = false
        sddm.login(userName, password.text, sessions.currentIndex)
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false
            root.failed = true
            password.text = ""
            password.forceActiveFocus()
            shake.start()
        }
        function onLoginSucceeded() {
            fadeOut.start()
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    // ---- Nền ----

    Image {
        id: wallpaper
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        blurEnabled: true
        autoPaddingEnabled: false // để mặc định thì nền bị phóng và lệch tâm
        blur: 1.0
        blurMax: 14
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: Number(config.dimOpacity) || 0.62
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: 0

        NumberAnimation on opacity {
            id: fadeIn
            to: 1
            duration: 400
            easing.type: Easing.OutQuint
        }

        NumberAnimation {
            id: fadeOut
            target: content
            property: "opacity"
            to: 0
            duration: 250
            easing.type: Easing.OutQuint
        }

        // ---- Đồng hồ ----
        // Vị trí tính theo tỉ lệ chiều cao, trùng toạ độ trong hyprlock.conf ở 1080p

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.height * 0.264 - height / 2
            text: Qt.formatTime(root.now, "HH:mm")
            color: root.white
            font.family: root.display
            font.weight: Font.ExtraLight
            font.pixelSize: root.height * 0.241
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.height * 0.421 - height / 2
            text: {
                const s = root.now.toLocaleDateString(Qt.locale("vi_VN"), "dddd, dd MMMM")
                return s.charAt(0).toUpperCase() + s.slice(1)
            }
            color: root.soft
            font.family: root.display
            font.pixelSize: root.height * 0.026
        }

        // ---- Người dùng ----

        Item {
            id: avatar
            width: root.height * 0.078
            height: width
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.height * 0.741 - height / 2

            Rectangle {
                id: avatarMask
                anchors.fill: parent
                anchors.margins: 2
                radius: width / 2
                color: root.surface
                visible: !face.visible

                Text {
                    anchors.centerIn: parent
                    text: root.firstName.charAt(0).toUpperCase()
                    color: root.white
                    font.family: root.display
                    font.weight: Font.DemiBold
                    font.pixelSize: parent.height * 0.45
                }
            }

            Image {
                id: faceSource
                anchors.fill: parent
                anchors.margins: 2
                source: users.currentItem ? users.currentItem.icon : ""
                fillMode: Image.PreserveAspectCrop
                visible: false
            }

            GE.OpacityMask {
                id: face
                anchors.fill: faceSource
                source: faceSource
                maskSource: avatarMask
                visible: faceSource.status === Image.Ready
            }

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "transparent"
                border.width: 2
                border.color: Qt.rgba(1, 1, 1, 0.35)
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.height * 0.808 - height / 2
            text: {
                const h = root.now.getHours()
                const part = h >= 5 && h < 12 ? "morning" : h >= 12 && h < 18 ? "afternoon" : "evening"
                return "Good " + part + ", " + (config.displayName || root.firstName)
            }
            color: root.white
            font.family: root.display
            font.pixelSize: root.height * 0.0175
        }

        // ---- Ô mật khẩu: viền chỉ đổi màu khi đang kiểm tra / Caps Lock (vàng) hoặc sai (đỏ) ----

        Item {
            id: field
            width: root.height * 0.296
            height: root.height * 0.05
            x: (parent.width - width) / 2
            y: root.height * 0.869 - height / 2

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: Qt.rgba(1, 1, 1, 0.12)
                border.width: 1
                border.color: root.failed ? root.red : root.busy || keyboard.capsLock ? root.yellow : Qt.rgba(1, 1, 1, 0.28)
                Behavior on border.color { ColorAnimation { duration: 300; easing.type: Easing.OutQuint } }
            }

            TextField {
                id: password
                anchors.fill: parent
                anchors.leftMargin: 24
                anchors.rightMargin: 24
                focus: true
                enabled: !root.busy
                echoMode: TextInput.Password
                passwordCharacter: "•"
                horizontalAlignment: TextInput.AlignHCenter
                verticalAlignment: TextInput.AlignVCenter
                color: root.white
                font.family: root.mono
                font.pixelSize: 17
                font.letterSpacing: 4
                background: Item {}
                onTextEdited: root.failed = false
                onAccepted: root.login()
                Keys.onEscapePressed: text = ""
            }

            // Placeholder tự vẽ: TextField Basic ẩn placeholder khi đang focus + căn giữa
            Text {
                anchors.centerIn: parent
                visible: password.text.length === 0
                text: "Nhập mật khẩu"
                color: root.soft
                font.family: root.mono
                font.italic: true
                font.pixelSize: 16
            }

            SequentialAnimation {
                id: shake
                property real base: (field.parent.width - field.width) / 2
                NumberAnimation { target: field; property: "x"; to: shake.base - 12; duration: 50 }
                NumberAnimation { target: field; property: "x"; to: shake.base + 10; duration: 70 }
                NumberAnimation { target: field; property: "x"; to: shake.base - 6; duration: 70 }
                NumberAnimation { target: field; property: "x"; to: shake.base; duration: 120; easing.type: Easing.OutQuint }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: field.bottom
            anchors.topMargin: 14
            text: root.failed ? "Sai mật khẩu, thử lại" : keyboard.capsLock ? "Caps Lock đang bật" : ""
            color: root.failed ? root.red : root.yellow
            font.family: root.display
            font.pixelSize: 13
        }

        // ---- Góc dưới: session (trái), nguồn (phải) — nhỏ, im lặng ----

        Text {
            id: sessionButton
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 40
            text: "󰍹  " + (sessions.currentItem ? sessions.currentItem.sessionName : "")
            color: sessionArea.containsMouse ? root.white : root.faint
            font.family: root.mono
            font.pixelSize: 14
            Behavior on color { ColorAnimation { duration: 150 } }

            MouseArea {
                id: sessionArea
                anchors.fill: parent
                anchors.margins: -8
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: sessions.currentIndex = (sessions.currentIndex + 1) % sessions.count
            }
        }

        Row {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 40
            spacing: 28

            Repeater {
                model: [
                    { glyph: "󰜉", action: "reboot", enabled: sddm.canReboot, danger: false },
                    { glyph: "󰐥", action: "powerOff", enabled: sddm.canPowerOff, danger: true }
                ]

                Text {
                    required property var modelData
                    visible: modelData.enabled
                    text: modelData.glyph
                    color: area.containsMouse ? (modelData.danger ? root.red : root.white) : root.faint
                    font.family: root.mono
                    font.pixelSize: 20
                    Behavior on color { ColorAnimation { duration: 150 } }

                    MouseArea {
                        id: area
                        anchors.fill: parent
                        anchors.margins: -8
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: modelData.action === "reboot" ? sddm.reboot() : sddm.powerOff()
                    }
                }
            }
        }
    }

    Component.onCompleted: password.forceActiveFocus()
}
