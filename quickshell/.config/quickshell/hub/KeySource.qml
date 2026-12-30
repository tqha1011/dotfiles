// Bảng phím tắt cho launcher (SUPER+/). Lấy từ `hyprctl binds -j`: bind nào có description
// trong hyprland.lua thì hiện, nên không bao giờ lệch với phím đang chạy.
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: source

    property var binds: [] // { combo, title }

    readonly property var names: ({
            grave: "`", slash: "/", left: "←", right: "→", up: "↑", down: "↓",
            "mouse:272": "Chuột trái", "mouse:273": "Chuột phải", mouse_down: "Lăn xuống", mouse_up: "Lăn lên",
            XF86AudioRaiseVolume: "Phím tăng tiếng", XF86AudioLowerVolume: "Phím giảm tiếng", XF86AudioMute: "Phím tắt tiếng",
            XF86AudioMicMute: "Phím tắt mic", XF86MonBrightnessUp: "Phím tăng sáng", XF86MonBrightnessDown: "Phím giảm sáng",
            XF86AudioNext: "Phím bài sau", XF86AudioPrev: "Phím bài trước", XF86AudioPlay: "Phím phát nhạc", XF86AudioPause: "Phím dừng nhạc"
        })

    function refresh() {
        reader.running = true;
    }

    // gõ không dấu vẫn khớp chữ có dấu
    function plain(text) {
        return text.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/đ/g, "d");
    }

    function combo(bind) {
        const mods = [[64, "SUPER"], [4, "CTRL"], [8, "ALT"], [1, "SHIFT"]].filter(m => bind.modmask & m[0]).map(m => m[1]);
        // bind đại diện cho cả vòng lặp workspace 1…10
        const key = bind.key === "1" ? "1…0" : names[bind.key] ?? (bind.key.length === 1 ? bind.key.toUpperCase() : bind.key);
        return [...mods, key].join(" + ");
    }

    function rows(words) {
        return binds.filter(b => words.every(w => plain(b.title + " " + b.combo).includes(plain(w)))).map(b => ({
                    kind: "key",
                    title: b.title,
                    note: b.combo,
                    glyph: 0xF030C
                }));
    }

    Process {
        id: reader

        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    source.binds = JSON.parse(text).filter(b => b.has_description).map(b => ({ combo: source.combo(b), title: b.description }));
                } catch (e) {
                    console.warn("hyprctl binds: " + e);
                }
            }
        }
    }
}
