// Lịch sử clipboard (cliphist) cho launcher. Ảnh được giải mã ra XDG_RUNTIME_DIR (RAM, mất khi tắt máy)
// để xem trước, vì clipboard có thể chứa thứ riêng tư.
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: source

    property var items: [] // { id, line, preview, image }
    property int revision: 0 // tăng khi ảnh xem trước đã giải mã xong
    readonly property string thumbDir: Quickshell.env("XDG_RUNTIME_DIR") + "/launcher-clip"

    function refresh() {
        lister.running = true;
    }

    function rows(words) {
        const found = [];
        for (const item of items) {
            if (words.length > 0 && !words.every(w => item.preview.toLowerCase().includes(w)))
                continue;
            const image = item.image;
            const color = /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(item.preview.trim()) ? item.preview.trim() : "";
            found.push({
                kind: "clip",
                title: image ? "Ảnh " + image[2] : item.preview,
                note: image ? image[1] : "",
                glyph: 0xF014C,
                color: color,
                picture: image && revision > 0 ? "file://" + thumbDir + "/" + item.id : "",
                value: item.line
            });
            if (found.length === 100)
                break;
        }
        return found;
    }

    Process {
        id: lister

        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                source.items = text.split("\n").filter(l => l.includes("\t")).map(line => {
                    const tab = line.indexOf("\t");
                    const preview = line.slice(tab + 1);
                    return {
                        id: line.slice(0, tab),
                        line: line,
                        preview: preview,
                        image: preview.match(/^\[\[ binary data (.+) (?:png|jpg|jpeg|bmp|gif) (\d+x\d+) \]\]$/)
                    };
                });
                const ids = source.items.filter(i => i.image).slice(0, 30).map(i => i.id);
                decoder.command = ["bash", "-c", `
                    umask 077; dir=$1; shift; mkdir -p "$dir"
                    for f in "$dir"/*; do [[ " $* " == *" \${f##*/} "* ]] || rm -f "$f"; done
                    for id; do [[ -s $dir/$id ]] || printf '%s\\t' "$id" | cliphist decode > "$dir/$id"; done
                `, "_", source.thumbDir, ...ids];
                decoder.running = true;
            }
        }
    }

    Process {
        id: decoder

        onExited: source.revision++
    }
}
