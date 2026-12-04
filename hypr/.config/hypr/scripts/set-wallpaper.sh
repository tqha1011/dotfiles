#!/usr/bin/env bash
# Đặt wallpaper và ghi lại vào ~/.cache/current-wallpaper (hyprlock dùng làm nền)

[ -f "$1" ] || exit 1

# --transition-fps mặc định của awww chỉ 30, trên màn 144Hz nhìn giật từng nấc
awww img "$1" --transition-type grow --transition-pos center --transition-fps 144 --transition-duration "${2:-1.5}"
ln -sf "$(realpath "$1")" "$HOME/.cache/current-wallpaper"
"$HOME/.config/hypr/scripts/theme-mode" refresh
