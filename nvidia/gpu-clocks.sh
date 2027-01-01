#!/bin/sh
# Giữ sàn xung NVIDIA khi cắm màn Asus. Để yên thì card tự hạ xung, lúc chuyển workspace
# tăng lại không kịp nên khựng khoảng nửa giây. Không cắm màn thì không đụng, đỡ tốn pin.
grep -qa VG27AQME5F /sys/class/drm/card*-*/edid 2>/dev/null || exit 0
nvidia-smi --lock-memory-clocks=5501,7001
nvidia-smi --lock-gpu-clocks=600,2100
