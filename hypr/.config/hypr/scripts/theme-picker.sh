#!/usr/bin/env bash
# Chọn bảng màu qua rofi (SUPER+T): các bộ trong palettes.toml + "theo wallpaper".
dir="$HOME/.config/hypr/scripts"

pidof rofi >/dev/null && exit 0

current=$("$dir/theme-mode" status)
keys=() rows=() selected=0

while IFS=$'\t' read -r key label accent accent2 cyan green; do
    [ "$key" = "$current" ] && selected=${#keys[@]}
    swatch=""
    for color in "$accent" "$accent2" "$cyan" "$green"; do
        swatch+="<span color='$color'>●</span> "
    done
    keys+=("$key")
    rows+=("$swatch  $label")
done < <("$dir/theme-render.py" list)

[ "$current" = wallpaper ] && selected=${#keys[@]}
keys+=(wallpaper)
rows+=("󰸉         Theo wallpaper")

index=$(printf '%s\n' "${rows[@]}" | rofi -dmenu -i -p "󰏘" -markup-rows -format i \
    -selected-row "$selected" -mesg "Enter: áp dụng bảng màu" -theme "$HOME/.config/rofi/theme-picker.rasi")

[ -n "$index" ] && [ "$index" -ge 0 ] && exec "$dir/theme-mode" "${keys[$index]}"
exit 0
