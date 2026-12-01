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
        height: row.subtitle !== "" ? 46 : 36

        // Nền bo tròn: nhuộm xanh khi đang kết nối, sáng lên khi rê chuột
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 1
            anchors.bottomMargin: 1
            radius: 16
            color: row.active ? Qt.alpha(Theme.green, hover.hovered ? 0.24 : 0.15) : hover.hovered || row.expanded ? Qt.alpha(Theme.fg, 0.09) : "transparent"
            border.width: 1
            border.color: row.active ? Qt.alpha(Theme.green, 0.35) : "transparent"

            Behavior on color {
                ColorAnimation { duration: 120 }
            }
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

            Label {
                width: parent.width
                text: row.title
                font.pixelSize: 13
            }

            Label {
                width: parent.width
                visible: text !== ""
                text: row.subtitle
                font.pixelSize: 10
                color: row.failed ? Theme.red : Theme.dim
            }
        }

        Row {
            id: end

            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: text !== ""
                text: row.trailing
                color: row.active ? Theme.green : Theme.muted
                font.family: row.trailingIsIcon ? Theme.iconFont : Theme.mono
                font.pixelSize: row.trailingIsIcon ? 14 : 12
            }

            Label {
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
