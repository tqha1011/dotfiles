#!/usr/bin/env bash
# Bật lại màn hình sau suspend/dpms-off (gọi từ hypridle: after_sleep_cmd dùng `force`, on-resume không).
#
# Vì sao cần: lúc máy suspend màn đang dpms off (listener 330s). Khi thức dậy, GPU (i915 + NVIDIA) còn
# đang re-init; một lệnh `dpms enable` bắn ngay lúc đó có thể trượt, Hyprland vẫn coi output là "on"
# → màn đen dù máy đã chạy và hyprlock vẫn đang khóa. Ở đây: chờ GPU ổn, bật lại, kiểm tra, ép
# off→on (modeset lại) nếu chưa lên, rồi đảm bảo hyprlock còn sống nếu session đang bị khóa.

# Hai nơi gọi cùng lúc khi resume (after_sleep_cmd + on-resume) → chạy lần lượt, không giẫm chân nhau
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/resume-display.lock"
flock -w 15 9 || exit 0

dpms() { hyprctl dispatch "hl.dsp.dpms({ action = \"$1\" })" >/dev/null 2>&1; }
is_on() { hyprctl monitors -j 2>/dev/null | grep -q '"dpmsStatus": true'; }

sleep 1 # đợi DRM/NVIDIA resume xong
dpms enable
sleep 0.5

# `force` (sau suspend): luôn ép modeset lại bằng off→on, vì Hyprland có thể tin output đang "on"
# trong khi panel thực sự vẫn tắt. Không có `force`: chỉ thử lại khi output còn báo off.
if [ "${1:-}" = force ]; then
    dpms disable
    sleep 0.5
    dpms enable
    sleep 0.5
fi
if ! is_on; then
    for _ in 1 2 3; do
        dpms disable
        sleep 0.5
        dpms enable
        sleep 1
        is_on && break
    done
fi

# Session đang khóa mà hyprlock đã chết → khóa lại, đừng để màn trống
if [ "$(loginctl show-session "${XDG_SESSION_ID:-auto}" -p LockedHint --value 2>/dev/null)" = "yes" ] \
    && ! pidof hyprlock >/dev/null; then
    hyprlock &
fi
