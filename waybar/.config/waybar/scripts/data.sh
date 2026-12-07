#!/usr/bin/env bash
# Module custom/data của waybar: lưu lượng wlan0 hôm nay (tải xuống + lên), tooltip liệt kê 7 ngày gần nhất.
# Đọc từ vnstat (service vnstat phải chạy); chạy rồi thoát, không có tiến trình thường trú.
# Hữu ích khi đang dùng hotspot điện thoại: thấy ngay máy đã ngốn bao nhiêu data.
IFACE=wlan0
WARN_MB=500   # vàng khi hôm nay vượt mức này
CRIT_MB=1500  # đỏ khi vượt mức này

json=$(vnstat -i "$IFACE" --json d 7 2>/dev/null) || { echo '{"text": "󰇚 --", "tooltip": "vnstat không chạy"}'; exit 0; }

jq -c --argjson warn "$WARN_MB" --argjson crit "$CRIT_MB" --arg today "$(date +%Y-%m-%d)" '
    def mb: . / 1048576;
    def size: if . >= 1073741824 then "\(. / 1073741824 * 10 | round / 10) GB" else "\(mb | round) MB" end;
    def day: "\(.date.year)-\(.date.month | tostring | if length < 2 then "0" + . else . end)-\(.date.day | tostring | if length < 2 then "0" + . else . end)";

    (.interfaces[0].traffic.day // []) as $days
    | ($days | map(select(day == $today)) | first // {rx: 0, tx: 0}) as $t
    | ($t.rx + $t.tx) as $total
    | {
        text: "󰇚 \($total | size)",
        class: (if ($total | mb) >= $crit then "critical" elif ($total | mb) >= $warn then "warning" else "" end),
        tooltip: (
            "<b>Hôm nay \($total | size)</b>  (↓ \($t.rx | size)  ↑ \($t.tx | size))"
            + ($days | reverse | map("\n\(day)  \((.rx + .tx) | size)") | join(""))
        )
    }' <<<"$json"
