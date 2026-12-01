#!/usr/bin/env bash
# Module custom/ram của waybar: RAM đang dùng, tooltip liệt kê 8 chương trình ăn RAM nhất.
# Chạy vài giây một lần rồi thoát, không có tiến trình thường trú.
#
# Mỗi chương trình = tổng RssAnon (bộ nhớ riêng) của mọi tiến trình cùng tên, đọc từ /proc/<pid>/status:
# rẻ, và không đếm lặp thư viện dùng chung như cộng RSS (Brave chạy vài chục tiến trình).
{
    cat /proc/meminfo
    cat /proc/[0-9]*/status 2>/dev/null
} | LC_ALL=C awk -v top=8 '
    # Tên tiến trình là dữ liệu bên ngoài: thoát ký tự cho markup Pango rồi cho JSON
    function escape(s) {
        gsub(/&/, "\\&amp;", s); gsub(/</, "\\&lt;", s); gsub(/>/, "\\&gt;", s)
        gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s); gsub(/[[:cntrl:]]/, " ", s)
        return s
    }
    function size(kb) { return kb >= 1048576 ? sprintf("%.1f GB", kb / 1048576) : sprintf("%d MB", kb / 1024) }

    $1 == "MemTotal:"     { total = $2 }
    $1 == "MemAvailable:" { available = $2 }
    $1 == "SwapTotal:"    { swap_total = $2 }
    $1 == "SwapFree:"     { swap_free = $2 }
    $1 == "Name:"         { name = $0; sub(/^Name:[ \t]+/, "", name) }
    $1 == "RssAnon:"      { memory[name] += $2; count[name]++ }

    END {
        used = total - available
        percent = int(100 * used / total + 0.5)
        class = percent >= 90 ? "critical" : percent >= 75 ? "warning" : ""

        tip = sprintf("<b>RAM %.1f / %.1f GB (%d%%)</b>", used / 1048576, total / 1048576, percent)
        tip = tip sprintf("\\nSwap %.1f / %.1f GB\\n", (swap_total - swap_free) / 1048576, swap_total / 1048576)
        for (i = 0; i < top; i++) {
            best = ""
            for (n in memory)
                if (best == "" || memory[n] > memory[best])
                    best = n
            if (best == "")
                break
            label = count[best] > 1 ? best " x" count[best] : best
            # %-20s đệm trước khi thoát ký tự để cột không lệch
            padded = sprintf("%-20s", label)
            tip = tip "\\n" escape(padded) sprintf("%9s", size(memory[best]))
            delete memory[best]
        }
        tip = tip "\\n\\n<span alpha=\"60%\">Bấm để mở btop</span>"
        gsub(/alpha="60%"/, "alpha=\\\"60%\\\"", tip)

        printf "{\"text\":\"RAM %.1fG\",\"tooltip\":\"%s\",\"class\":\"%s\",\"percentage\":%d}\n", used / 1048576, tip, class, percent
    }
'
