#!/usr/bin/env bash
# Ảnh thu nhỏ cho bảng chọn hình nền (giải mã ảnh gốc mỗi lần mở mất gần 2 giây).
# Chỉ làm ảnh mới hoặc đã đổi; bảng gọi chạy ngầm mỗi lần mở.
dir="$HOME/.local/share/wallpapers"
cache="$HOME/.cache/wall-picker"
mkdir -p "$cache"
exec 9>"$cache/.lock"
flock -n 9 || exit 0 # đang có lần chạy khác

shopt -s nullglob nocaseglob
for f in "$dir"/*.{jpg,jpeg,png,webp}; do
    thumb="$cache/${f##*/}.jpg"
    [[ -e $thumb && ! $f -nt $thumb ]] && continue
    # ghi ra file tạm rồi đổi tên: bảng không bao giờ đọc phải ảnh dở
    magick "${f}[0]" -auto-orient -thumbnail '960x540^' -quality 88 "jpg:$thumb.tmp" && mv "$thumb.tmp" "$thumb"
done
