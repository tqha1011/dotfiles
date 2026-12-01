import QtQuick

Text {
    color: Theme.fg
    font.family: Theme.mono
    font.pixelSize: 12
    textFormat: Text.PlainText // tên mạng / thiết bị là dữ liệu bên ngoài, không diễn giải như markup
    elide: Text.ElideRight
}
