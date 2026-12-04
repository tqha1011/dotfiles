#!/usr/bin/env bash
# Đóng/mở màn tổng quan workspace (quickshell). Chỉ chạy khi được mở và tự thoát sau khi đóng.
qs ipc -c overview call overview toggle >/dev/null 2>&1 || exec qs -c overview -n -d >/dev/null
