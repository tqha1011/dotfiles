// Dự án trong ~/Code (repo git sâu tối đa 4 cấp, giống _proj_roots trong zsh/nav.zsh) cho launcher.
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: source

    property var projects: [] // { path, name, parent, branch }

    function refresh() {
        lister.running = true;
    }

    function rows(words) {
        return projects.filter(p => words.every(w => (p.parent + "/" + p.name).toLowerCase().includes(w)))
            // tên khớp đứng trước thư mục cha khớp
            .sort((a, b) => words.length === 0 ? 0 : (b.name.toLowerCase().startsWith(words[0]) - a.name.toLowerCase().startsWith(words[0])))
            .slice(0, 100)
            .map(p => ({
                    kind: "project",
                    title: p.name,
                    note: [p.parent, p.branch].filter(s => s !== "").join("  " + String.fromCodePoint(0xF062C) + " "),
                    glyph: 0xF024B,
                    value: p.path
                }));
    }

    Process {
        id: lister

        command: ["bash", "-c", `
            fd --hidden --max-depth 4 --glob '.git' "$HOME/Code" 2>/dev/null | sed -E 's#/\\.git/?$##' | sort |
            while IFS= read -r dir; do
                printf '%s\\t%s\\n' "$dir" "$(git -C "$dir" branch --show-current 2>/dev/null)"
            done
        `]
        stdout: StdioCollector {
            onStreamFinished: {
                const base = Quickshell.env("HOME") + "/Code/";
                source.projects = text.split("\n").filter(l => l !== "").map(line => {
                    const [path, branch] = line.split("\t");
                    const parts = path.replace(base, "").split("/");
                    return { path: path, name: parts.pop(), parent: parts.join("/"), branch: branch ?? "" };
                });
            }
        }
    }
}
