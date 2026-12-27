# Ctrl-E: mở màn hình `scripts` (repo devops_playground) ngay trong terminal, dòng lệnh giữ nguyên.
# Thay cho end-of-line mặc định; dùng phím End để nhảy về cuối dòng.
_scripts_widget() {
  zle -I
  command scripts </dev/tty
  zle reset-prompt
}
if (( $+commands[scripts] )); then
  zle -N _scripts_widget
  bindkey '^E' _scripts_widget
fi
