#!/usr/bin/env bash
# Quét chữ trên màn hình (SUPER+SHIFT+X): khoanh vùng → chữ vào clipboard.
# Cần tesseract-data-eng / tesseract-data-vie. OCR_LANG và OCR_IMAGE để thử không cần khoanh vùng.

notify() { notify-send -a "OCR" "$@"; }

langs="${OCR_LANG:-$(tesseract --list-langs 2>/dev/null | grep -xE 'vie|eng' | sort -r | paste -sd+)}"
if [ -z "$langs" ]; then
    notify -u critical "Thiếu dữ liệu OCR" "sudo pacman -S tesseract-data-eng tesseract-data-vie"
    exit 1
fi

work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT

if [ -n "$OCR_IMAGE" ]; then
    cp "$OCR_IMAGE" "$work/shot.png"
else
    geometry=$(slurp) || exit 0
    grim -g "$geometry" "$work/shot.png" || exit 1
fi

# tesseract đọc chữ to, tối trên nền sáng là tốt nhất: phóng 3 lần, nền tối thì đảo màu
invert=()
[ "$(magick "$work/shot.png" -colorspace Gray -format '%[fx:mean<0.5]' info:)" = 1 ] && invert=(-negate)
magick "$work/shot.png" -colorspace Gray "${invert[@]}" -resize 300% "$work/big.png" || exit 1

text=$(tesseract "$work/big.png" - -l "$langs" 2>/dev/null | tr -d '\f')
if [ -z "${text//[[:space:]]/}" ]; then
    notify "Không đọc được chữ" "Thử khoanh sát vùng chữ hơn"
    exit 1
fi

printf '%s' "$text" | wl-copy
notify "Đã copy chữ" "${text:0:200}"
