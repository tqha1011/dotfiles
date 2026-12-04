#!/usr/bin/env bash
# Đóng/mở một màn của tiến trình quickshell chạy ngầm:  hub.sh <launcher|overview>
# Bình thường nó đã chạy từ lúc đăng nhập; lỡ tắt thì khởi động lại rồi mới mở.
toggle() { qs ipc -c hub call "$1" toggle >/dev/null 2>&1; }

toggle "$1" && exit 0
qs -c hub -n -d >/dev/null 2>&1
for _ in {1..30}; do
    sleep 0.1
    toggle "$1" && exit 0
done
# Quickshell hỏng thì vẫn phải mở được app
[ "$1" = launcher ] && exec rofi -show drun -theme ~/.config/rofi/launcher.rasi
exit 1
