#!/usr/bin/env bash
# Đóng/mở màn tổng quan workspace (quickshell). Bình thường đã chạy ngầm; lỡ tắt thì lệnh này khởi động lại.
qs ipc -c overview call overview toggle >/dev/null 2>&1 || exec qs -c overview -n -d >/dev/null
