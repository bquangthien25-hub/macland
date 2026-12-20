#!/usr/bin/env bash
# Màn hình đăng nhập MacLand (greetd + Hyprland tối giản + Quickshell, mã ở hyprland/greeter/).
#   greeter.sh install     cài greetd, chép greeter vào /usr/share, đổi màn hình đăng nhập (cần sudo)
#   greeter.sh uninstall   trả lại màn hình đăng nhập trước đó (GDM, SDDM, Plasma Login…)
#   greeter.sh sync        chép hình nền + ảnh đại diện hiện tại cho màn hình đăng nhập (không cần sudo)
#   greeter.sh test        chạy thử ngay trong phiên này với greetd giả (mật khẩu: test) — không đăng nhập thật
#   greeter.sh test --nested   như trên nhưng giống hệt lúc khởi động: một Hyprland con trong cửa sổ
#   greeter.sh status      đang dùng màn hình đăng nhập nào
#   greeter.sh refresh     đang dùng màn hình đăng nhập MacLand mà bản đã cài cũ hơn repo → chép bản mới
#                          (install.sh gọi mỗi lần cài/cập nhật; cần sudo, hoặc hộp mật khẩu pkexec khi không có terminal)
set -euo pipefail

here="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"   # thư mục hyprland/
src="$here/greeter"
dst=/usr/share/cupertino-plasma/greeter
data=/var/lib/cupertino-greeter
conf=/etc/greetd/config.toml
c_green=$'\e[32m' c_yellow=$'\e[33m' c_red=$'\e[31m' c_off=$'\e[0m'
ok()   { printf '%s✓%s %s\n' "$c_green" "$c_off" "$*"; }
warn() { printf '%s!%s %s\n' "$c_yellow" "$c_off" "$*"; }
die()  { printf '%s✗%s %s\n' "$c_red" "$c_off" "$*" >&2; exit 1; }

current_dm() { basename "$(readlink -f /etc/systemd/system/display-manager.service 2>/dev/null)" 2>/dev/null || true; }

# Hình nền hiện tại của người dùng (wallpaper.conf do set-wallpaper.sh ghi)
user_wallpaper() {
  local f w
  for f in "$HOME/.config/cupertino-plasma/wallpaper.conf" "$here/hypr/wallpaper.conf"; do
    [[ -f $f ]] || continue
    w="$(sed -n 's/^\$wallpaper[[:space:]]*=[[:space:]]*//p' "$f" | tail -1)"
    w="${w/#\~/$HOME}"
    [[ -n $w && -f $w ]] && { printf '%s\n' "$w"; return; }
  done
}

default_wallpaper() {   # như scripts/ensure-wallpaper.sh
  local w="$here/wallpapers/02-ribbon-midnight.jpg"
  [[ -f $w ]] || w="$(ls /usr/share/backgrounds/gnome/*.{jxl,png,jpg,webp} 2>/dev/null | head -1)"
  [[ -n $w ]] && printf '%s\n' "$w"
  return 0
}

# Chép hình nền + ảnh đại diện vào thư mục greeter đọc được (/home của bạn là 0700)
sync_to() {
  local out="$1" w
  mkdir -p "$out"
  if w="$(user_wallpaper)" && [[ -n $w ]]; then
    # ảnh lớn (6K, jxl…) → thu về 2560 px cho greeter nạp nhanh, nếu có magick
    if command -v magick >/dev/null 2>&1; then
      magick "$w" -resize '2560x2560>' -quality 90 "jpg:$out/wallpaper.tmp" 2>/dev/null || cp -f -- "$w" "$out/wallpaper.tmp"
    else
      cp -f -- "$w" "$out/wallpaper.tmp"
    fi
    mv -f "$out/wallpaper.tmp" "$out/wallpaper"
  fi
  if [[ -f $HOME/.face ]]; then cp -f -- "$HOME/.face" "$out/face"; else rm -f "$out/face"; fi
  chmod -R a+rX "$out" 2>/dev/null || true
}

cmd_sync() {
  local me; me="$(id -un)"
  if [[ -d $data/$me && -w $data/$me ]]; then
    sync_to "$data/$me"
    [[ ${1:-} == -q ]] || ok "đã cập nhật hình nền + ảnh đại diện cho màn hình đăng nhập"
  elif [[ ${1:-} != -q ]]; then
    warn "chưa cài màn hình đăng nhập MacLand (greeter.sh install)"
  fi
}

cmd_status() {
  local dm; dm="$(current_dm)"
  if [[ $dm == greetd.service ]] && grep -q cupertino-plasma "$conf" 2>/dev/null; then
    ok "màn hình đăng nhập: MacLand (greetd)"
  else
    echo "màn hình đăng nhập: ${dm:-không rõ}"
  fi
}

cmd_test() {
  command -v quickshell >/dev/null || die "thiếu quickshell"
  # (không dùng local: trap EXIT chạy sau khi hàm đã trả về)
  tmp="$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/cupertino-greeter.XXXXXX")"
  sock="$tmp/greetd.sock"
  python3 "$here/tools/fake-greetd.py" "$sock" &
  fake=$!
  trap 'kill $fake 2>/dev/null; rm -rf "$tmp"' EXIT
  for _ in $(seq 50); do [[ -S $sock ]] && break; sleep 0.05; done
  # dùng dữ liệu đã cài nếu có, không thì chép tạm hình nền + ảnh đại diện của bạn
  local d="$data"
  if [[ ! -d $data/$(id -un) ]]; then
    d="$tmp/data"; sync_to "$d/$(id -un)"
    local def; def="$(default_wallpaper)"; [[ -n $def ]] && cp -f -- "$def" "$d/wallpaper"
  fi
  echo "Chạy thử: mật khẩu là \"test\", Ctrl+Q để thoát."
  export GREETD_SOCK="$sock" CUPERTINO_GREETER_TEST=1 CUPERTINO_GREETER_DATA="$d" CUPERTINO_GREETER_STATE="$tmp/state.json"
  if [[ ${1:-} == --nested ]]; then
    shift
    # log (kèm logo chữ của Hyprland) vào file, không đổ ra terminal
    local log="${XDG_RUNTIME_DIR:-/tmp}/cupertino-greeter-test.log"
    echo "Log của Hyprland con: $log"
    start-hyprland -- -c "$src/hyprland.lua" "$@" >"$log" 2>&1
  else
    CUPERTINO_GREETER_WINDOWED=1 quickshell -p "$src" "$@"
  fi
}

cmd_install() {
  [[ -f /etc/fedora-release ]] || die "chỉ hỗ trợ Fedora"
  local prev; prev="$(current_dm)"
  echo "Cài màn hình đăng nhập MacLand (cần sudo)…"
  # shellcheck source=lib-dnf.sh
  source "$(dirname "$(readlink -f "$0")")/lib-dnf.sh"
  CUPERTINO_REQUIRED="greetd quickshell" dnf_install_safe greetd greetd-selinux quickshell rsms-inter-fonts adwaita-cursor-theme \
    qt6-qtimageformats kf6-kimageformats \
    policycoreutils-python-utils || die "thiếu gói bắt buộc cho màn hình đăng nhập — giữ màn hình đăng nhập cũ"

  # mã greeter: greetd chạy với tài khoản riêng, không đọc được /home → chép vào /usr/share
  sudo rm -rf "$dst"
  sudo install -d -m 755 "$dst"
  sudo cp -r "$src/." "$dst/"
  sudo chmod -R a+rX "$dst"
  ok "greeter → $dst"

  # thư mục dữ liệu: mỗi người dùng một thư mục con tự ghi được (greeter.sh sync)
  sudo install -d -m 755 "$data"
  # hình nền mặc định (cho tài khoản chưa có hình nền riêng)
  local def; def="$(default_wallpaper)"
  [[ -n $def ]] && sudo cp -f -- "$def" "$data/wallpaper"
  local u home
  while IFS=: read -r u _ uid _ _ home shell; do
    (( uid >= 1000 && uid < 60000 )) || continue
    [[ $shell == */nologin || $shell == */false ]] && continue
    sudo install -d -m 755 -o "$u" -g "$(id -gn "$u")" "$data/$u"
  done < /etc/passwd
  # SELinux: greetd chạy ở miền xdm_t (như GDM) → gắn nhãn xdm_var_lib_t để greeter đọc được
  if command -v semanage >/dev/null && selinuxenabled 2>/dev/null; then
    sudo semanage fcontext -a -t xdm_var_lib_t "$data(/.*)?" 2>/dev/null \
      || sudo semanage fcontext -m -t xdm_var_lib_t "$data(/.*)?"
    sudo restorecon -R "$data" "$dst"
  fi
  cmd_sync -q
  ok "hình nền + ảnh đại diện → $data/$(id -un)"

  # cấu hình greetd (giữ bản gốc một lần)
  [[ -f $conf.cupertino-bak ]] || sudo cp -a "$conf" "$conf.cupertino-bak"
  sudo tee "$conf" >/dev/null <<EOF
# Do MacLand (hyprland/scripts/greeter.sh) ghi. Bản gốc: $conf.cupertino-bak
[terminal]
vt = 1

[default_session]
command = "$dst/run.sh"
user = "greetd"
EOF
  # nhớ màn hình đăng nhập cũ để gỡ
  [[ -n $prev && $prev != greetd.service ]] && echo "$prev" | sudo tee "$data/previous-dm" >/dev/null

  # `enable --force` thay liên kết display-manager.service — KHÔNG gỡ GDM/SDDM, gỡ lại được
  sudo systemctl enable --force greetd.service
  [[ "$(current_dm)" == greetd.service ]] || die "không bật được greetd.service"
  ok "màn hình đăng nhập: MacLand (thay ${prev:-cũ}). Khởi động lại máy để thấy."
  echo "  Thử trước không cần đăng xuất: $0 test"
  echo "  Lỡ có lỗi: Ctrl+Alt+F3 → đăng nhập → $0 uninstall"
}

in_use() { [[ "$(current_dm)" == greetd.service ]] && grep -qs cupertino-plasma "$conf"; }

# Cập nhật MacLand chỉ kéo repo về ~/macland; greeter đã cài là BẢN CHÉP trong /usr/share (greetd chạy bằng
# tài khoản riêng, không đọc được /home) → không làm mới thì máy đã cài giữ mãi greeter cũ.
cmd_refresh() {
  local quiet=0; [[ ${1:-} == -q ]] && quiet=1
  in_use || { ((quiet)) || echo "không dùng màn hình đăng nhập MacLand — bỏ qua"; return 0; }
  if diff -rq "$src" "$dst" >/dev/null 2>&1; then
    ((quiet)) || ok "màn hình đăng nhập MacLand đã là bản mới nhất"
    return 0
  fi
  echo "Màn hình đăng nhập MacLand có bản mới — chép vào $dst (cần quyền quản trị)…"
  # chép vào thư mục tạm rồi mới tráo: lỗi giữa chừng không làm hỏng greeter đang dùng
  local script='set -e; rm -rf "$2.new"; install -d -m 755 "$2.new"; cp -r "$1/." "$2.new/"; chmod -R a+rX "$2.new"
    rm -rf "$2"; mv "$2.new" "$2"; if command -v restorecon >/dev/null; then restorecon -R "$2"; fi'
  local rc=0
  if [[ -t 0 ]]; then sudo sh -c "$script" sh "$src" "$dst" || rc=$?
  elif command -v pkexec >/dev/null; then pkexec /bin/sh -c "$script" sh "$src" "$dst" || rc=$?
  else rc=1; fi
  if ((rc == 0)) && diff -rq "$src" "$dst" >/dev/null 2>&1; then
    ok "đã cập nhật màn hình đăng nhập MacLand (thấy ở lần khởi động sau)"
  else
    warn "chưa cập nhật được màn hình đăng nhập (huỷ nhập mật khẩu?) — vẫn dùng bản cũ. Tự cập nhật: $0 refresh"
    return 1
  fi
}

cmd_uninstall() {
  local prev=""
  [[ -f $data/previous-dm ]] && prev="$(cat "$data/previous-dm")"
  if [[ -z $prev ]]; then
    for s in plasmalogin.service sddm.service gdm.service lightdm.service; do
      systemctl cat "$s" >/dev/null 2>&1 && { prev=$s; break; }
    done
  fi
  [[ -n $prev ]] || die "không tìm thấy màn hình đăng nhập nào khác để trả lại (cài gdm hoặc sddm trước)"
  sudo systemctl enable --force "$prev"
  [[ -f $conf.cupertino-bak ]] && sudo mv -f "$conf.cupertino-bak" "$conf"
  sudo rm -rf "$dst" "$data"
  if command -v semanage >/dev/null; then sudo semanage fcontext -d "$data(/.*)?" 2>/dev/null || true; fi
  ok "đã trả lại màn hình đăng nhập: $prev (khởi động lại máy để thấy)"
}

case "${1:-}" in
  install)   cmd_install ;;
  uninstall) cmd_uninstall ;;
  sync)      shift; cmd_sync "$@" ;;
  test)      shift; cmd_test "$@" ;;
  status)    cmd_status ;;
  refresh)   shift; cmd_refresh "$@" ;;
  *) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
