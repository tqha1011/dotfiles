#!/usr/bin/env bash
# Đóng/mở menu nguồn (SUPER+Escape và icon nguồn trên waybar). Quickshell, chỉ chạy khi được mở.
qs ipc -c power-menu call power toggle >/dev/null 2>&1 || exec qs -c power-menu -n -d >/dev/null
