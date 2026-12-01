#!/usr/bin/env bash
# Menu nguồn (SUPER+Escape và icon nguồn trên waybar).
# -L/-R = (1920 - 5*180 - 4*16) / 2, theo cỡ nút trong wlogout/style.css
pidof wlogout >/dev/null || exec wlogout -p layer-shell -b 5 -c 16 -T 440 -B 440 -L 478 -R 478
