// Màu lấy từ ~/.cache/theme/palette.json (theme-render.py ghi), đổi theme-mode là bảng đổi theo.
// Giá trị dự phòng là TokyoNight.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var tokens: ({})

    readonly property color bgDark: tokens.bg_dark ?? "#16161e"
    readonly property color surface: tokens.surface ?? "#292e42"
    readonly property color border: tokens.border ?? "#414868"
    readonly property color fg: tokens.fg ?? "#c0caf5"
    readonly property color muted: tokens.muted ?? "#565f89"
    readonly property color dim: Qt.tint(muted, Qt.alpha(fg, 0.35)) // chữ phụ: sáng hơn muted cho dễ đọc
    readonly property color accent2: tokens.accent2 ?? "#bb9af7"
    readonly property color cyan: tokens.cyan ?? "#7dcfff"
    readonly property color green: tokens.green ?? "#9ece6a"
    readonly property color red: tokens.red ?? "#f7768e"
    readonly property color fill: Qt.alpha(tokens.bg ?? "#1a1b26", 0.78) // nền kính, Hyprland blur phía sau
    readonly property color edge: Qt.alpha(fg, 0.14)
    readonly property color shine: Qt.alpha("white", 0.09)
    readonly property color inner: Qt.alpha(fg, 0.07) // khối lồng trong kính

    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property string iconFont: "JetBrainsMono Nerd Font Propo"

    function glyph(codepoint: int): string {
        return String.fromCodePoint(codepoint);
    }

    // Tên icon freedesktop mà BlueZ báo → glyph Nerd Font
    function deviceGlyph(icon: string): string {
        const map = {
            "audio-headphones": 0xF02CB,
            "audio-headset": 0xF02CE,
            "audio-card": 0xF04C3,
            "input-mouse": 0xF037D,
            "input-keyboard": 0xF030C,
            "input-gaming": 0xF0297,
            "phone": 0xF011C,
            "computer": 0xF0322
        };
        return glyph(map[icon] ?? 0xF00AF);
    }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/theme/palette.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.tokens = JSON.parse(text());
            } catch (e) {
                console.warn("palette.json: " + e);
            }
        }
    }
}
