# Điều hướng dự án và tìm kiếm — nạp bởi ~/.zshrc (mọi *.zsh trong ~/.config/zsh)
_open_in_ide=~/.config/hypr/scripts/open-in-ide.sh

# Bảng chọn thư mục: → vào thư mục đang trỏ, ← lên một cấp, Enter cd tới mục đang trỏ, Esc huỷ.
# "." là thư mục đang xem, nên `cd` rồi ← Enter tương đương `cd ..`
_cd_browse() {
  local dir=$PWD out key sel target rc
  local -a lines subdirs
  while true; do
    # N: không khớp thì rỗng, -/: chỉ thư mục (kể cả symlink), :t: lấy tên; thư mục ẩn xếp cuối
    subdirs=(${dir%/}/*(N-/:t) ${dir%/}/.*(N-/:t))
    out=$(print -rl -- . .. ${subdirs:#.git} | _CD_DIR=$dir fzf --expect=left,right \
      --header "${(D)dir}"$'\n→ vào  ← lên  Enter: cd tới  Esc: huỷ' \
      --preview 'eza -1 --icons --group-directories-first --color=always -- "$_CD_DIR"/{}')
    rc=$?
    (( rc == 130 )) && return 0       # Esc / Ctrl-C
    (( rc > 1 )) && return $rc        # 1 chỉ là không có mục nào khớp, ← vẫn phải chạy
    lines=("${(@f)out}")
    key=$lines[1] sel=$lines[2]
    case $sel in
      ''|.) target=$dir ;;
      ..)   target=${dir:h} ;;
      *)    target=${dir%/}/$sel
    esac
    case $key in
      left)  dir=${dir:h} ;;
      right) dir=$target ;;
      *)     [[ -z $sel || $target == $PWD ]] || builtin cd -- "$target"
             return ;;
    esac
  done
}

# Gõ `cd` trơn ở dòng lệnh thì mở bảng chọn (về home: `cd ~`). Có tham số, gọi từ hàm/script
# hoặc không có terminal thì vẫn là cd của zoxide.
cd() {
  if (( $# == 0 && $#funcstack == 1 )) && [[ -t 0 && -t 1 ]] && command -v fzf >/dev/null; then
    _cd_browse
  elif (( $+functions[__zoxide_z] )); then
    __zoxide_z "$@"
  else
    builtin cd "$@"
  fi
}

# Mọi repo git (cả worktree) sâu tối đa 4 cấp dưới ~/Code
_proj_roots() {
  fd --hidden --max-depth 4 --glob '.git' ~/Code 2>/dev/null | sed -E 's#/\.git/?$##' | sort
}

# Chọn dự án bằng fzf, in đường dẫn đầy đủ; một kết quả khớp thì chọn luôn
_proj_pick() {
  _proj_roots | sed "s#^$HOME/Code/##" | fzf --query "${*:-}" --select-1 --exit-0 \
    --header 'Dự án' --preview "git -C ~/Code/{} log --oneline --color=always -8 2>/dev/null; echo; eza -1 --icons --color=always ~/Code/{}" \
    | sed "s#^#$HOME/Code/#"
}

# pj [từ khoá]: nhảy vào dự án
pj() { local dir; dir=$(_proj_pick "$@") && [[ -n $dir ]] && cd "$dir" }

# zp [từ khoá]: nhảy vào dự án và vào phiên zellij cùng tên (layout dev: shell / run / git)
zp() {
  local dir; dir=$(_proj_pick "$@") && [[ -n $dir ]] || return
  cd "$dir" && zellij attach -c "${dir:t}" options --default-layout dev
}

# o [đường dẫn] [dòng]: mở bằng IDE hợp với dự án (Gradle/Maven → IDEA, .NET → Rider, còn lại → VS Code)
o() { "$_open_in_ide" "${1:-.}" "$2" }

# ff [từ khoá]: tìm file theo tên, xem trước bằng bat, Enter mở bằng IDE
ff() {
  local f; f=$(fd --type f --hidden --follow --exclude .git | fzf --query "${*:-}" \
    --preview 'bat --color=always --style=numbers --line-range=:200 {}') && [[ -n $f ]] && o "$f"
}

# rgf [từ khoá]: tìm nội dung bằng ripgrep, kết quả cập nhật theo từng phím, Enter mở đúng dòng bằng IDE
rgf() {
  local rg='rg --column --line-number --no-heading --color=always --smart-case'
  local sel; sel=$(fzf --ansi --disabled --query "${*:-}" \
    --bind "start:reload:$rg {q} || true" \
    --bind "change:reload:sleep 0.1; $rg {q} || true" \
    --delimiter : \
    --preview 'bat --color=always --highlight-line {2} {1}' \
    --preview-window 'up,60%,border-bottom,+{2}+3/3,~3') && [[ -n $sel ]] || return
  local -a p=("${(@s/:/)sel}")
  o "${p[1]}" "${p[2]}"
}
