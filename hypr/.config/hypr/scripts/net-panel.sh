#!/usr/bin/env bash
# Đóng/mở bảng Wi-Fi + Bluetooth (quickshell). Bảng chỉ chạy khi được mở và tự thoát sau khi đóng,
# nên không chiếm RAM lúc không dùng.
qs ipc -c net-panel call panel toggle >/dev/null 2>&1 || exec qs -c net-panel -n -d >/dev/null
