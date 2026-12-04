#!/usr/bin/env bash
# Đóng/mở bảng điều khiển trung tâm (quickshell). Chỉ chạy khi được mở và tự thoát sau khi đóng.
qs ipc -c dashboard call dashboard toggle >/dev/null 2>&1 || exec qs -c dashboard -n -d >/dev/null
