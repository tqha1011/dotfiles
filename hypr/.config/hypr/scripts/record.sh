#!/usr/bin/env bash
# Quay màn hình (SUPER+SHIFT+R). Kéo chọn vùng (bấm một cái = cả màn hình), bấm phím lần nữa là dừng.
#   record.sh          bật / dừng
#   record.sh status   JSON cho waybar (custom/record)
# Video vào ~/Videos/Recordings và được copy dạng file, dán thẳng vào chat / PR được.

dir="${RECORD_DIR:-$HOME/Videos/Recordings}"
state="${XDG_RUNTIME_DIR:-/tmp}/record.state" # "pid giờ-bắt-đầu"

# pid wf-recorder đang quay, rỗng nếu không quay
running() {
    local pid since
    read -r pid since 2>/dev/null <"$state" || return 1
    [ "$(cat "/proc/$pid/comm" 2>/dev/null)" = wf-recorder ] && echo "$pid $since"
}

refresh() { pkill -RTMIN+9 -x waybar; } # signal 9 = custom/record

if [ "$1" = status ]; then
    if now=$(running); then
        t=$(($(date +%s) - ${now#* }))
        printf '{"text":"● %02d:%02d","class":"recording","tooltip":"Đang quay, bấm để dừng"}\n' $((t / 60)) $((t % 60))
    else
        echo '{"text":""}' # waybar ẩn module rỗng
    fi
    exit
fi

# Đang quay → dừng; tiến trình đã khởi động nó lo phần lưu và thông báo
if now=$(running); then
    kill -INT "${now% *}"
    exit
fi

pgrep -x slurp >/dev/null && exit # đang chọn vùng dở
geometry="${RECORD_GEOMETRY:-$(slurp -o)}" || exit 0
[ -n "$geometry" ] || exit 0

# h264 yuv420p (để trình duyệt / GitHub phát được) cần rộng và cao là số chẵn
read -r position size <<<"$geometry"
geometry="$position $((${size%x*} / 2 * 2))x$((${size#*x} / 2 * 2))"

mkdir -p "$dir"
file="$dir/$(date +%Y-%m-%d_%H-%M-%S).mp4"
wf-recorder -g "$geometry" -r 60 -x yuv420p -f "$file" >/dev/null 2>"$state.log" &
pid=$!
echo "$pid $(date +%s)" >"$state"

# đồng hồ trên waybar: chỉ đánh thức nó trong lúc đang quay
while :; do
    refresh
    sleep 1
done &
ticker=$!

wait "$pid"
kill "$ticker"
rm -f "$state"
refresh

if [ -s "$file" ]; then
    printf 'file://%s\r\n' "$file" | wl-copy --type text/uri-list
    notify-send -a "Quay màn hình" "Đã lưu video" "$(basename "$file"), đã copy vào clipboard"
else
    notify-send -a "Quay màn hình" -u critical "Không quay được" "$(tail -n 3 "$state.log")"
fi
