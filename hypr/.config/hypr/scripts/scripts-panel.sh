#!/usr/bin/env bash
# Đóng/mở bảng script (SUPER+X). Quickshell, chỉ chạy khi được mở.
qs ipc -c scripts-panel call scripts toggle >/dev/null 2>&1 || exec qs -c scripts-panel -n -d >/dev/null
