#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
#  setup.sh — Trình cài đặt MacLand có giao diện (cửa sổ, không cần gõ lệnh).
#
#  Cài, cập nhật hoặc gỡ MacLand — bằng các hộp thoại.
#  Bên dưới nó chỉ gọi ./install.sh (xem ./install.sh --help), nên kết quả giống hệt
#  khi dùng dòng lệnh.
#
#  Mở bằng cách: nhấp đúp "MacLand Setup" trong thư mục repo,
#  hoặc mục "MacLand" trong Launchpad / menu ứng dụng sau khi đã cài,
#  hoặc chạy ./setup.sh.
#  Cần zenity (GNOME/Hyprland) hoặc kdialog (KDE); không có cả hai thì mở Terminal.
# ─────────────────────────────────────────────────────────────────────────────
set -uo pipefail
ROOT="$(cd "$(dirname "$(realpath "$0")")" && pwd)"
INSTALL="$ROOT/install.sh"
APP="MacLand"
ICON="system-software-install"

[[ $EUID -eq 0 ]] && { echo "Đừng chạy bằng root/sudo." >&2; exit 1; }

# ── Ngôn ngữ: tiếng Việt nếu hệ thống dùng tiếng Việt, còn lại tiếng Anh ────
# Thứ tự: CUPERTINO_LANG → ngôn ngữ đã chọn trong Cài đặt của MacLand (shell.json) → hệ thống.
# Trong trình cài còn có dòng "Tiếng Việt / English" để đổi ngay.
_pref=$(sed -n 's/.*"lang"[[:space:]]*:[[:space:]]*"\([a-zA-Z_]*\)".*/\1/p' \
  "${XDG_CONFIG_HOME:-$HOME/.config}/cupertino-plasma/shell.json" 2>/dev/null | head -1)
[[ $_pref == auto ]] && _pref=""
LNG="${CUPERTINO_LANG:-${_pref:-${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}}}"
NL=$'\n'
t() { if [[ "$LNG" == vi* ]]; then printf '%s' "$1"; else printf '%s' "$2"; fi; }

# ── Bộ hộp thoại: zenity, hoặc kdialog ──────────────────────────────────────
if [[ -z "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]]; then UI=none
elif command -v zenity >/dev/null; then UI=zenity
elif command -v kdialog >/dev/null; then UI=kdialog
else UI=none; fi

# Không có hộp thoại → mở Terminal chạy bộ cài dòng lệnh
if [[ $UI == none ]]; then
  if [[ -t 0 ]]; then exec "$INSTALL"; fi
  for term in kitty ptyxis gnome-terminal konsole xterm; do
    command -v "$term" >/dev/null || continue
    case $term in
      gnome-terminal|ptyxis) exec "$term" -- "$INSTALL" ;;
      *) exec "$term" -e "$INSTALL" ;;
    esac
  done
  echo "Không tìm thấy zenity, kdialog hay Terminal. Chạy: $INSTALL" >&2; exit 1
fi

# Mở từ Terminal (vd. GNOME: chuột phải → Mở trong Hộp lệnh → ./setup.sh): tách khỏi Terminal
# để người dùng đóng Terminal cũng không ngắt việc cài giữa chừng.
if [[ -t 0 && -z "${CUPERTINO_SETUP_DETACHED:-}" ]]; then
  CUPERTINO_SETUP_DETACHED=1 setsid -f "$0" "$@" </dev/null >/dev/null 2>&1
  echo "$(t "Trình cài đặt đã mở trong cửa sổ riêng — bạn có thể đóng Terminal này." "Setup opened in its own window — you can close this terminal.")"
  exit 0
fi

Z=(zenity --title="$APP")
K=(kdialog --title "$APP" --icon "$ICON")

# ui_menu "câu hỏi" key1 "nhãn 1" key2 "nhãn 2"…   → in key được chọn
ui_menu() {
  local text="$1"; shift
  if [[ $UI == zenity ]]; then
    "${Z[@]}" --list --text="$text" --hide-header --hide-column=1 --print-column=1 \
      --column=k --column=v --width=600 --height=360 \
      --ok-label="$(t "Tiếp tục" "Continue")" --cancel-label="$(t Huỷ Cancel)" "$@"
  else
    "${K[@]}" --menu "$text" "$@"
  fi
}
# ui_check "câu hỏi" key "nhãn" on|off …   → in các key được chọn, mỗi dòng một key
ui_check() {
  local text="$1"; shift
  if [[ $UI == zenity ]]; then
    local a=()
    while (($#)); do a+=("$([[ $3 == on ]] && echo TRUE || echo FALSE)" "$1" "$2"); shift 3; done
    "${Z[@]}" --list --checklist --text="$text" --hide-header --hide-column=2 --print-column=2 \
      --separator=$'\n' --column=x --column=k --column=v --width=560 --height=360 \
      --ok-label="$(t "Tiếp tục" "Continue")" --cancel-label="$(t Huỷ Cancel)" "${a[@]}"
  else
    "${K[@]}" --separate-output --checklist "$text" "$@"
  fi
}
ui_yesno() {
  if [[ $UI == zenity ]]; then "${Z[@]}" --question --text="$1" --ok-label="${2:-OK}" --cancel-label="$(t Huỷ Cancel)" --width=420
  else "${K[@]}" --yes-label "${2:-OK}" --no-label "$(t Huỷ Cancel)" --yesno "$1"; fi
}
ui_info()  { if [[ $UI == zenity ]]; then "${Z[@]}" --info  --text="$1" --width=420; else "${K[@]}" --msgbox "$1"; fi; }
ui_error() { if [[ $UI == zenity ]]; then "${Z[@]}" --error --text="$1" --width=420; else "${K[@]}" --error "$1"; fi; }
ui_password() {
  if [[ $UI == zenity ]]; then "${Z[@]}" --password --title="$1"
  else "${K[@]}" --password "$1"; fi
}
ui_log() {   # ui_log file — xem nhật ký
  if [[ $UI == zenity ]]; then "${Z[@]}" --text-info --filename="$1" --width=760 --height=520 --font=monospace
  else "${K[@]}" --textbox "$1" 760 520; fi
}

# ui_progress "tiêu đề"  — đọc stdin: dòng "#chữ" đổi dòng trạng thái
ui_progress() {
  if [[ $UI == zenity ]]; then
    "${Z[@]}" --progress --pulsate --no-cancel --auto-close --text="$1" --width=480
  else
    local ref svc obj
    ref=$("${K[@]}" --progressbar "$1" 0) || { cat >/dev/null; return; }
    read -r svc obj <<<"$ref"
    kd() { local m=$1; shift; gdbus call --session --dest "$svc" --object-path "$obj" --method "org.kde.kdialog.ProgressDialog.$m" "$@" >/dev/null 2>&1; }
    kd showCancelButton false
    while IFS= read -r l; do [[ $l == "#"* ]] && kd setLabelText "${l#\#}"; done
    kd close
  fi
}

# ── Mật khẩu sudo: hỏi bằng hộp thoại, chỉ khi cần ──────────────────────────
# Mật khẩu nằm trong một file 0600 trong thư mục tạm 0700 (XDG_RUNTIME_DIR, bộ nhớ RAM),
# xoá khi thoát. Bộ cài gọi `sudo …` như thường; một lớp `sudo` giả trong PATH chuyển thành
# `sudo -A`, và trợ lý askpass đọc file đó — nên chỉ hỏi mật khẩu một lần.
RUN=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/cupertino-setup.XXXXXX") || exit 1
chmod 700 "$RUN"
trap 'rm -rf "$RUN"' EXIT
mkdir -p "$RUN/bin"
cat > "$RUN/askpass" <<'EOF'
#!/bin/sh
cat "$CUPERTINO_SETUP_RUN/pw" 2>/dev/null
EOF
cat > "$RUN/bin/sudo" <<'EOF'
#!/bin/sh
exec /usr/bin/sudo -A "$@"
EOF
chmod 700 "$RUN/askpass" "$RUN/bin/sudo"

get_sudo() {
  /usr/bin/sudo -n true 2>/dev/null && { : > "$RUN/pw"; return 0; }
  local pw tries=0
  while ((tries++ < 3)); do
    pw=$(ui_password "$(t "Nhập mật khẩu của bạn để cài gói hệ thống" "Enter your password to install system packages")") || return 1
    if printf '%s\n' "$pw" | /usr/bin/sudo -S -k -v -p '' 2>/dev/null; then
      (umask 077; printf '%s\n' "$pw" > "$RUN/pw"); pw=""
      return 0
    fi
    ui_error "$(t "Mật khẩu không đúng." "Wrong password.")"
  done
  return 1
}

# ── Chạy một lệnh của install.sh, hiện tiến trình, lưu nhật ký ───────────────
LOGDIR="${XDG_STATE_HOME:-$HOME/.local/state}/cupertino-plasma"
mkdir -p "$LOGDIR"
run_job() {   # run_job "tiêu đề" args…
  local title="$1"; shift
  local log; log="$LOGDIR/setup-$(date +%Y%m%d-%H%M%S).log"
  LAST_LOG="$log"
  printf '$ ./install.sh %s\n' "$*" > "$log"
  # Bộ cài chạy nền, ghi nhật ký; cửa sổ tiến trình chỉ ĐỌC nhật ký — lỡ đóng cửa sổ thì
  # việc cài vẫn chạy tiếp tới xong.
  ( export PATH="$RUN/bin:$PATH" SUDO_ASKPASS="$RUN/askpass" CUPERTINO_SETUP_RUN="$RUN"
    rm -f "$RUN/rc"; "$INSTALL" "$@"; echo $? > "$RUN/rc" ) </dev/null 2>&1 | sed -u 's/\x1b\[[0-9;]*[A-Za-z]//g' >> "$log" &
  local pid=$!
  tail -n +1 -f --pid="$pid" "$log" 2>/dev/null | sed -un 's/^ *==> */#/p' | ui_progress "$title"
  wait "$pid"
  local rc; rc=$(cat "$RUN/rc" 2>/dev/null || echo 1)
  rm -f "$RUN/pw"
  return "$rc"
}
done_dialog() {   # done_dialog rc "thành công" "thất bại"
  if (($1 == 0)); then
    if [[ $UI == zenity ]]; then
      "${Z[@]}" --info --text="$2" --width=440 --extra-button="$(t "Xem nhật ký" "Show log")" \
        | grep -q . && ui_log "$LAST_LOG"
    else ui_info "$2"; fi
  else
    if ui_yesno "$3${NL}${NL}$(t "Nhật ký" "Log"): ${LAST_LOG/#$HOME/\~}" "$(t "Xem nhật ký" "Show log")"; then ui_log "$LAST_LOG"; fi
  fi
}

# ── Luồng chính ──────────────────────────────────────────────────────────────
cur=$("$INSTALL" status --short 2>/dev/null || echo none)
ver=$(git -C "$ROOT" describe --tags --abbrev=0 --match 'v[0-9]*' 2>/dev/null || true); ver=${ver#v}

toggle_lang() { if [[ "$LNG" == vi* ]]; then LNG=en; else LNG=vi; fi; }

install_flow() {
  local opts args=() needs_sudo=0
  local items=(packages "$(t "Gói hệ thống (cần mật khẩu, Fedora)" "System packages (needs password, Fedora)")" on
               themes   "$(t "Theme, icon, con trỏ, font macOS" "macOS themes, icons, cursors, fonts")" on
               apps "$(t "Bộ app như macOS: App Store, Mail, ONLYOFFICE…" "macOS-like app set: App Store, Mail, ONLYOFFICE…")" on
               keeplo "$(t "Giữ LibreOffice (không gỡ khi cài ONLYOFFICE)" "Keep LibreOffice (don't remove it when ONLYOFFICE is installed)")" off
               login "$(t "Màn hình đăng nhập MacLand (thay GDM)" "MacLand login screen (replaces GDM)")" on)
  opts=$(ui_check "$(t "Cài thêm những gì? (lần đầu cài: nên chọn hết)" "What else to install? (first install: keep all checked)")" "${items[@]}") || return 1
  local keeplo=0
  while IFS= read -r o; do
    case "$o" in
      packages) args+=(--packages); needs_sudo=1 ;;
      themes)   args+=(--themes) ;;
      apps)     args+=(--apps); needs_sudo=1 ;;
      login)    args+=(--login-screen); needs_sudo=1 ;;
      keeplo)   keeplo=1 ;;
    esac
  done <<<"$opts"
  # Cài xong, hệ thống dùng thẳng thư mục này (qua ~/.local/share/cupertino-plasma) — nhắc đừng
  # để nó ở thư mục Tải về rồi lỡ xoá.
  local dl; dl=$(xdg-user-dir DOWNLOAD 2>/dev/null); [[ -z $dl || $dl == "$HOME" ]] && dl="$HOME/Downloads"
  if [[ "$ROOT/" == "$dl/"* || "$ROOT" == /tmp/* ]]; then
    ui_yesno "$(t "Thư mục cài đặt đang ở" "The setup folder is in") ${ROOT/#$HOME/\~}.${NL}${NL}$(t "Sau khi cài, máy sẽ dùng thẳng thư mục này — đừng xoá nó. Nên chuyển nó ra thư mục nhà (vd. ~/cupertino-plasma) trước rồi mở lại trình cài đặt." "After installing, your desktop uses this folder directly — don't delete it. Better: move it to your home folder (e.g. ~/cupertino-plasma) first and reopen setup.")" \
      "$(t "Vẫn cài ở đây" "Install from here anyway")" || return 1
  fi

  local msg
  msg="$(t "Sẽ cài MacLand." "This will install MacLand.")"
  ((needs_sudo)) && msg+="${NL}${NL}$(t "Cần mật khẩu của bạn để cài gói (dnf). Có thể mất 10–30 phút." "Your password is needed for packages (dnf). This can take 10–30 minutes.")"
  ui_yesno "$msg" "$(t "Cài đặt" "Install")" || return 1
  if ((needs_sudo)); then get_sudo || return 1; fi

  export CUPERTINO_KEEP_LIBREOFFICE=$keeplo
  run_job "$(t "Đang cài…" "Installing…")" hyprland "${args[@]}" -y
  done_dialog $? \
    "$(t "Đã cài xong.${NL}${NL}Đăng xuất rồi chọn phiên “Hyprland” ở màn hình đăng nhập (không chọn “Hyprland (uwsm-managed)”)." "Installed.${NL}${NL}Log out and pick the “Hyprland” session on the login screen (not “Hyprland (uwsm-managed)”).")" \
    "$(t "Cài đặt gặp lỗi." "Installation failed.")"
}

uninstall_flow() {
  local args=(uninstall -y) o
  o=$(ui_check "$(t "Gỡ MacLand. Gói, theme, app đã cài và ~/Applications được giữ lại." "Remove MacLand. Packages, themes, apps and ~/Applications are kept.")" \
    purge "$(t "Xoá cả tuỳ chọn (Cài đặt, hình nền…)" "Also delete preferences (settings, wallpaper…)")" off) || return 1
  [[ $o == *purge* ]] && args+=(--purge)
  ui_yesno "$(t "Gỡ MacLand khỏi máy này?" "Remove MacLand from this computer?")" "$(t "Gỡ" "Remove")" || return 1
  run_job "$(t "Đang gỡ…" "Removing…")" "${args[@]}"
  done_dialog $? "$(t "Đã gỡ. Đăng xuất để hoàn tất." "Removed. Log out to finish.")" "$(t "Gỡ gặp lỗi." "Removal failed.")"
}

while :; do
  if [[ $cur == none ]]; then
    act=$(ui_menu "$(t "MacLand: desktop giống macOS trên Hyprland." "MacLand: a macOS-like desktop on Hyprland.")" \
      install "$(t "Cài đặt" "Install")" \
      lang    "$(t "🌐  English" "🌐  Tiếng Việt")") || exit 0
  else
    # "Cập nhật" cần bản tải bằng git; bản tải ZIP: tải ZIP mới rồi chọn "Cài lại"
    upd=(); [[ -d "$ROOT/.git" ]] && upd=(update "$(t "Cập nhật lên bản mới nhất" "Update to the latest version")")
    act=$(ui_menu "$(t "Đã cài" "Installed"): <b>MacLand</b>   ${ver:+($ver)}${NL}$(t "Bạn muốn làm gì?" "What would you like to do?")" \
      "${upd[@]}" \
      reinstall "$(t "Cài lại / cài thêm gói, theme, app" "Reinstall / add packages, themes, apps")" \
      uninstall "$(t "Gỡ" "Remove")" \
      lang      "$(t "🌐  English" "🌐  Tiếng Việt")") || exit 0
  fi
  case "$act" in
    lang) toggle_lang; continue ;;
    update)
      run_job "$(t "Đang cập nhật…" "Updating…")" update
      done_dialog $? "$(t "Đã cập nhật. Đăng xuất rồi đăng nhập lại để dùng bản mới." "Updated. Log out and back in to use it.")" \
        "$(t "Cập nhật gặp lỗi." "Update failed.")" ;;
    install|reinstall) install_flow; [[ $act == install ]] && exit 0 ;;
    uninstall) uninstall_flow && exit 0 ;;
    *) exit 0 ;;
  esac
  cur=$("$INSTALL" status --short 2>/dev/null || echo none)
  [[ $cur == none ]] && exit 0
done
