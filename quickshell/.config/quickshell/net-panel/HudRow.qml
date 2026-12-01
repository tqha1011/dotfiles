// Một dòng trong danh sách: icon bên trái, tên + trạng thái, số liệu bên phải,
// và phần mở rộng (nút hành động / ô mật khẩu) trượt xuống bên dưới.
import QtQuick

Item {
    id: row

    property bool active: false
    property bool expanded: false
    property bool hasMore: false // hiện nút "⋯" khi rê chuột (cũng mở được bằng chuột phải)
    property string title
    property string subtitle
    property bool failed: false
    property string trailing
    property bool trailingIsIcon: false
    property Component leading
    property Component extra

    signal clicked
    signal moreClicked

    implicitHeight: head.height + drawer.height

    Item {
        id: head

        width: parent.width
        height: row.subtitle !== "" ? 44 : 34

        // Nền: dòng đang kết nối có dải xanh mờ dần sang phải
        Rectangle {
            anchors.fill: parent
            visible: row.active
            gradient: Gradient {
                orientation: Gradient.Horizontal

                GradientStop { position: 0; color: Qt.alpha(Theme.green, 0.18) }
                GradientStop { position: 1; color: "transparent" }
            }
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Theme.cyan, 0.09)
            opacity: hover.hovered ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: 150 }
            }
        }

        Rectangle {
            width: 2
            height: parent.height
            color: row.active ? Theme.green : Theme.cyan
            visible: row.active || hover.hovered || row.expanded
        }

        HoverHandler {
            id: hover
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: event => {
                if (event.button === Qt.RightButton)
                    row.moreClicked();
                else
                    row.clicked();
            }
        }

        Loader {
            id: icon

            x: 12
            anchors.verticalCenter: parent.verticalCenter
            sourceComponent: row.leading
        }

        Column {
            x: 46
            width: end.x - x - 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            HudText {
                width: parent.width
                text: row.title
                font.pixelSize: 13
            }

            HudText {
                width: parent.width
                visible: text !== ""
                text: row.subtitle
                font.pixelSize: 10
                font.letterSpacing: 1
                color: row.failed ? Theme.red : Theme.dim
            }
        }

        Row {
            id: end

            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            HudText {
                anchors.verticalCenter: parent.verticalCenter
                visible: text !== ""
                text: row.trailing
                color: row.active ? Theme.green : Theme.muted
                font.family: row.trailingIsIcon ? Theme.iconFont : Theme.mono
                font.pixelSize: row.trailingIsIcon ? 14 : 12
            }

            HudText {
                anchors.verticalCenter: parent.verticalCenter
                visible: row.hasMore && (hover.hovered || row.expanded)
                text: Theme.glyph(0xF01D8)
                font.family: Theme.iconFont
                font.pixelSize: 16
                color: more.containsMouse ? Theme.cyan : Theme.dim

                MouseArea {
                    id: more

                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: row.moreClicked()
                }
            }
        }
    }

    Item {
        id: drawer

        y: head.height
        width: parent.width
        height: row.expanded && body.item ? body.item.implicitHeight + 14 : 0
        clip: true

        Behavior on height {
            NumberAnimation { duration: 300; easing.type: Easing.OutQuint }
        }

        Loader {
            id: body

            x: 46
            y: 6
            width: parent.width - 56
            active: row.expanded
            sourceComponent: row.extra
        }
    }
}
