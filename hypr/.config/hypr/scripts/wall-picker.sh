#!/usr/bin/env bash
# Đóng/mở bảng chọn hình nền (quickshell). Chỉ chạy khi được mở và tự thoát sau khi đóng.
qs ipc -c wall-picker call picker toggle >/dev/null 2>&1 || exec qs -c wall-picker -n -d >/dev/null
