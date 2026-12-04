// Màu lấy từ ~/.cache/theme/palette.json (theme-render.py ghi), dự phòng TokyoNight.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var tokens: ({})

    readonly property color bg: tokens.bg ?? "#1a1b26"
    readonly property color fg: tokens.fg ?? "#c0caf5"
    readonly property color dim: tokens.fg_dim ?? "#a9b1d6"
    readonly property color muted: tokens.muted ?? "#565f89"
    readonly property color accent: tokens.accent ?? "#7aa2f7"
    readonly property color accent2: tokens.accent2 ?? "#bb9af7"
    readonly property color cyan: tokens.cyan ?? "#7dcfff"
    readonly property color green: tokens.green ?? "#9ece6a"
    readonly property color red: tokens.red ?? "#f7768e"
    readonly property color edge: Qt.alpha(fg, 0.14)
    readonly property color inner: Qt.alpha(fg, 0.07) // ô lồng trong kính

    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property string iconFont: "JetBrainsMono Nerd Font Propo"

    function glyph(codepoint: int): string {
        return String.fromCodePoint(codepoint);
    }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/theme/palette.json"
        blockLoading: true
        onLoaded: {
            try {
                root.tokens = JSON.parse(text());
            } catch (e) {
                console.warn("palette.json: " + e);
            }
        }
    }
}
