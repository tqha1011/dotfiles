// Tiến trình quickshell chạy ngầm: những thứ cần bật ra ngay khi bấm, gộp chung để đỡ RAM.
// Khởi động cùng phiên (hyprland.lua), nằm ẩn; đóng/mở qua ~/.config/hypr/scripts/hub.sh <launcher|overview|notifications|wallpaper>.
import Quickshell

ShellRoot {
    Notifications {}
    Launcher {}
    Overview {}
    WallPicker {}
}
