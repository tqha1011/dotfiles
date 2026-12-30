#!/usr/bin/env bash
# Dựng dotfiles trên máy Arch mới: cài gói, oh-my-zsh + fzf-tab, rồi stow.
#   ./install.sh [--dry-run] [--no-packages]
# Chạy lại bao nhiêu lần cũng được. Không ghi đè file đang có: trùng thì dừng và liệt kê.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

modules=(hypr waybar rofi dunst fastfetch ghostty waypaper zsh assets theme atuin zellij yazi quickshell)

dry=0 packages=1
for arg; do
    case $arg in
        --dry-run) dry=1 ;;
        --no-packages) packages=0 ;;
        *) echo "dùng: ./install.sh [--dry-run] [--no-packages]" >&2; exit 2 ;;
    esac
done

die() { echo "lỗi: $*" >&2; exit 1; }
run() {
    printf '+ %s\n' "$*"
    [ "$dry" = 1 ] || "$@"
}
list() { grep -v '^#' "$1" | tr -s ' \n' '\n' | sed '/^$/d'; }

[ "$EUID" != 0 ] || die "chạy bằng user thường, script tự gọi sudo khi cần"

if [ "$packages" = 1 ]; then
    command -v pacman >/dev/null || die "cần Arch Linux (không thấy pacman)"
    mapfile -t official < <(list packages.txt)
    run sudo pacman -S --needed "${official[@]}"
    if command -v yay >/dev/null; then
        mapfile -t aur < <(list packages-aur.txt)
        run yay -S --needed "${aur[@]}"
    else
        echo "! chưa có yay, bỏ qua gói AUR (packages-aur.txt): cài yay rồi chạy lại"
    fi
    omz="$HOME/.oh-my-zsh"
    [ -d "$omz" ] || run git clone --depth 1 https://github.com/ohmyzsh/ohmyzsh "$omz"
    [ -d "$omz/custom/plugins/fzf-tab" ] || run git clone --depth 1 https://github.com/Aloxaf/fzf-tab "$omz/custom/plugins/fzf-tab"
fi

command -v stow >/dev/null || die "chưa có stow"
# tạo trước để stow link từng mục, không biến cả ~/.config thành link vào repo
run mkdir -p "$HOME/.config" "$HOME/.local/share"

# .stowrc ghi cứng /home/ha; --target trên dòng lệnh đè lên nó
if ! conflicts=$(stow --no --target="$HOME" "${modules[@]}" 2>&1); then
    echo "$conflicts" >&2
    die "có file trùng trong \$HOME, chuyển chúng đi chỗ khác rồi chạy lại"
fi
run stow --target="$HOME" "${modules[@]}"

cat <<'EOF'

Xong. Còn lại (tùy chọn, làm tay):
  chsh -s /usr/bin/zsh
  sudo systemctl enable --now vnstat power-profiles-daemon
  sudo ./sddm/install.sh        # màn đăng nhập
  sudo ./plymouth/install.sh    # hiệu ứng khởi động
EOF
