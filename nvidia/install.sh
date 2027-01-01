#!/usr/bin/env bash
# Cài service giữ sàn xung NVIDIA (cần root): sudo ./nvidia/install.sh
# Thư mục nvidia/ không phải stow package.
# Gỡ: sudo systemctl disable gpu-clocks && sudo nvidia-smi -rgc -rmc
set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "Chạy bằng sudo: sudo $0" >&2
    exit 1
fi

src=$(dirname "$(realpath "$0")")
install -Dm755 "$src/gpu-clocks.sh" /usr/local/bin/gpu-clocks
install -Dm644 "$src/gpu-clocks.service" /etc/systemd/system/gpu-clocks.service
systemctl daemon-reload
systemctl enable gpu-clocks.service
systemctl restart gpu-clocks.service
echo "Đã cài và chạy gpu-clocks"
