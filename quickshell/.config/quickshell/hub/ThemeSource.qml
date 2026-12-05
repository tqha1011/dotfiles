// Bảng màu cho launcher: các bộ trong palettes.toml + "theo wallpaper". Mỗi dòng mang theo đủ token
// để launcher tự nhuộm theo dòng đang trỏ (xem thử mà chưa áp dụng).
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: source

    property var presets: []
    property string current: ""

    function refresh() {
        reader.running = true;
    }

    function rows(words) {
        const all = presets.map(p => ({
                    kind: "theme",
                    title: p.label,
                    key: p.key,
                    swatches: [p.tokens.accent, p.tokens.accent2, p.tokens.cyan, p.tokens.green],
                    tokens: p.tokens
                }));
        all.push({ kind: "theme", title: "Theo wallpaper", key: "wallpaper", swatches: [], tokens: null });
        return all.filter(r => words.every(w => r.title.toLowerCase().includes(w))).map(r => Object.assign(r, {
                    glyph: 0xF03D8,
                    note: r.key === current ? "đang dùng" : "",
                    value: r.key
                }));
    }

    Process {
        id: reader

        command: ["python3", "-c", `
import json, os, subprocess, tomllib
home = os.path.expanduser('~')
presets = tomllib.load(open(home + '/.config/theme/palettes.toml', 'rb'))
status = subprocess.run([home + '/.config/hypr/scripts/theme-mode', 'status'], capture_output=True, text=True).stdout.strip()
print(json.dumps({'current': status, 'presets': [{'key': k, 'label': v['label'], 'tokens': v} for k, v in presets.items() if isinstance(v, dict) and 'label' in v]}))
`]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    source.current = data.current;
                    source.presets = data.presets;
                } catch (e) {
                    console.warn("palettes.toml: " + e);
                }
            }
        }
    }
}
