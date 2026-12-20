#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
#  uninstall.sh — gỡ phần Hyprland của MacLand
#
#  Xoá các liên kết/file mà hyprland/install.sh tạo trong thư mục nhà, khôi phục bản sao lưu
#  gần nhất (~/.config_backup_*) nếu có. KHÔNG gỡ gói hệ thống, theme, app đã cài và không
#  đụng tới ~/Applications (AppImage của bạn).
#
#    ./hyprland/uninstall.sh            gỡ, giữ tuỳ chọn trong ~/.config/cupertino-plasma
#    ./hyprland/uninstall.sh --purge    gỡ cả tuỳ chọn (shell.json, system.conf, hình nền, hyprland.env)
#    ./hyprland/uninstall.sh --dry-run  chỉ in ra những gì sẽ làm
# ─────────────────────────────────────────────────────────────────────────────
set -uo pipefail
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
STABLE="$HOME/.local/share/cupertino-plasma"
REPO_ROOT="$(cd "$(dirname "$(realpath "$0")")/.." && pwd)"
PURGE=0 DRY=0
for a in "$@"; do
  case "$a" in
    --purge) PURGE=1 ;;
    -n|--dry-run) DRY=1 ;;
    -h|--help) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Tuỳ chọn không hợp lệ: $a" >&2; exit 2 ;;
  esac
done
[[ $EUID -eq 0 ]] && { echo "Đừng chạy bằng root/sudo." >&2; exit 1; }

say() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()  { printf '  \033[1;32m✓\033[0m %s\n' "$*"; }
run() { if ((DRY)); then printf '    [dry-run] %s\n' "$*"; else "$@"; fi; }

# bản sao lưu mới nhất của một file (đường dẫn tương đối với $HOME)
restore() {
  local rel="${1#"$HOME"/}" b
  for b in $(ls -d "$HOME"/.config_backup_* 2>/dev/null | sort -r); do
    if [[ -e "$b/$rel" || -L "$b/$rel" ]]; then
      run mkdir -p "$(dirname "$1")"; run mv "$b/$rel" "$1" && ok "khôi phục ${1/#$HOME/\~} từ ${b/#$HOME/\~}"
      return 0
    fi
  done
  return 1
}
# xoá symlink chỉ khi nó trỏ vào bản Hyprland của MacLand
unlink_ours() {
  local dst="$1" t
  [[ -L "$dst" ]] || return 0
  t=$(readlink "$dst")
  case "$t" in
    "$STABLE"/hyprland/*|"$REPO_ROOT"/hyprland/*|*/cupertino-plasma/hyprland/*)
      run rm -f "$dst" && ok "xoá ${dst/#$HOME/\~}"; restore "$dst" || true ;;
  esac
}

say "Dừng shell"
# chỉ khi đang KHÔNG ở trong phiên Hyprland (gỡ từ phiên khác); đang trong Hyprland thì để
# shell chạy tới khi đăng xuất
if [[ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then run pkill -x -u "$USER" quickshell; fi; true

say "Xoá liên kết cấu hình"
for d in "$CONFIG/hypr" "$CONFIG/quickshell" "$CONFIG/kitty" "$CONFIG/fuzzel" "$CONFIG/fcitx5" \
         "$CONFIG/autostart/org.fcitx.Fcitx5.desktop" \
         "$HOME/.local/share/applications/com.microsoft.VSCode.desktop" \
         "$CONFIG/xdg-desktop-portal" \
         "$CONFIG/systemd/user/xdg-desktop-portal-gtk.service.d/hyprland-keyfile.conf" \
         "$CONFIG/qt6ct/colors" "$CONFIG/qt5ct/colors" \
         "$CONFIG/systemd/user/hyprland-macos-session.target" \
         "$HOME/.local/bin/cupertino-update" \
         "$CONFIG/fontconfig/conf.d/60-cupertino.conf"; do
  unlink_ours "$d"
done

say "Xoá file sinh ra"
for f in "$CONFIG/qt6ct/qt6ct.conf" "$CONFIG/qt5ct/qt5ct.conf" \
         "$HOME/.local/share/applications/org.gnome.Settings.desktop" \
         "$HOME/.local/share/applications/cupertino-appimage.desktop" \
         "$HOME/.local/share/applications/code.desktop" \
         "$HOME/.local/share/applications/com.microsoft.VSCode.desktop" \
         "$HOME/.local/share/applications/com.visualstudio.code.desktop"; do
  if [[ -f "$f" ]] && grep -qs -e "cupertino" -e "Cupertino" -e "MacLand" -e "macOS-" -e "Hyprland" "$f"; then
    run rm -f "$f" && ok "xoá ${f/#$HOME/\~}"; restore "$f" || true
  fi
done
# GTK settings.ini: chỉ xoá bản do bản Hyprland sinh (theme MacTahoe/WhiteSur + nút trái)
for v in 3.0 4.0; do
  f="$CONFIG/gtk-$v/settings.ini"
  if [[ -f "$f" ]] && grep -qs "keyfile riêng\|GSettings dùng backend keyfile" "$f"; then
    run rm -f "$f" && ok "xoá ${f/#$HOME/\~}"; restore "$f" || true
  fi
done
# Plugin tự build
run rm -f "$HOME/.local/lib/hyprland/libhyprbars.so" "$HOME/.local/lib/hyprland/libcupertino-minimize.so" \
  && ok "xoá plugin hyprbars / cupertino-minimize đã build"

say "Trả lại app mặc định và Finder"
M="$CONFIG/mimeapps.list"
[[ -f "$M" ]] && run sed -i '/cupertino-appimage\.desktop/d' "$M" && ok "bỏ trình mở AppImage"
B="$CONFIG/gtk-3.0/bookmarks"
[[ -f "$B" ]] && run sed -i "\|^file://$HOME/Applications |d" "$B"
((DRY)) || update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
# Override Flatpak toàn cục do scripts/flatpak-theme.sh đặt: chỉ bỏ đúng các mục của MacLand
FG="${XDG_DATA_HOME:-$HOME/.local/share}/flatpak/overrides/global"
if [[ -f "$FG" ]]; then
  run sed -i -e '/^GTK_THEME=\(MacTahoe\|WhiteSur\)-/d' \
             -e '/^filesystems=/{:a; s/\(^filesystems=\|;\)\(~\/\.themes\|~\/\.icons\|xdg-data\/themes\|xdg-data\/icons\|xdg-config\/gtk-3\.0\|xdg-config\/gtk-4\.0\):ro\(;\|$\)/\1/; ta; s/;$//; /^filesystems=$/d}' "$FG" \
    && ok "bỏ theme macOS cho app Flatpak"
fi

say "Bỏ nút cửa sổ kiểu macOS trong Firefox"
for css in "$HOME"/.mozilla/firefox/*/chrome/userChrome.css "$CONFIG"/mozilla/firefox/*/chrome/userChrome.css \
           "$HOME"/.var/app/org.mozilla.firefox/.mozilla/firefox/*/chrome/userChrome.css; do
  [[ -f "$css" ]] || continue
  grep -q "cupertino-plasma:begin" "$css" || continue
  if ((DRY)); then printf '    [dry-run] bỏ khối cupertino-plasma trong %s\n' "$css"; continue; fi
  awk 'index($0,"/* cupertino-plasma:begin */"){skip=1} !skip{print} index($0,"/* cupertino-plasma:end */"){skip=0}' \
    "$css" > "$css.tmp" && mv "$css.tmp" "$css" && ok "${css/#$HOME/\~}"
done

say "Thunderbird: bỏ ghim khung cửa sổ hệ thống"
for js in "$HOME"/.thunderbird/*/user.js "$HOME"/.var/app/{org.mozilla.thunderbird_esr,org.mozilla.Thunderbird,net.thunderbird.Thunderbird}/.thunderbird/*/user.js; do
  [[ -f "$js" ]] && grep -q "cupertino-plasma" "$js" || continue
  run sed -i '/cupertino-plasma/d' "$js" && ok "${js/#$HOME/\~}"
done

if ((PURGE)); then
  say "Xoá tuỳ chọn"
  run rm -fv "$CONFIG/cupertino-plasma/shell.json" "$CONFIG/cupertino-plasma/system.conf" "$CONFIG/cupertino-plasma/wallpaper.conf" \
         "$CONFIG/cupertino-plasma/appearance.applied" "$CONFIG/cupertino-plasma/hyprland.env"
fi

# Màn hình đăng nhập MacLand (greetd) chạy mã trong /usr/share/cupertino-plasma → trả lại
# màn hình đăng nhập cũ (GDM/SDDM…), không thì gỡ xong vẫn đăng nhập bằng giao diện của bản này
if grep -q cupertino-plasma /etc/greetd/config.toml 2>/dev/null; then
  say "Trả lại màn hình đăng nhập cũ (cần sudo)"
  run bash "$REPO_ROOT/hyprland/scripts/greeter.sh" uninstall \
    || echo "  ! chưa trả lại được — chạy sau: $REPO_ROOT/hyprland/scripts/greeter.sh uninstall"
fi

if [[ -L "$STABLE" ]]; then
  run rm -f "$STABLE" && ok "xoá ${STABLE/#$HOME/\~}"
fi
run rm -f "$CONFIG/cupertino-plasma/edition" "$HOME/.local/share/applications/cupertino-setup.desktop" "$HOME/.local/share/applications/macland.desktop"
((DRY)) || systemctl --user daemon-reload 2>/dev/null || true

echo
echo "Đã gỡ bản Hyprland. Gói, theme và app đã cài được giữ lại; AppImage của bạn vẫn ở ~/Applications."
echo "Đăng xuất và chọn phiên khác ở màn hình đăng nhập."
if grep -qE "Cupertino Plasma|MacLand" /usr/bin/libreoffice 2>/dev/null; then
  echo "Quick Look cho tài liệu Office (/usr/bin/libreoffice, dùng ONLYOFFICE) vẫn còn — gỡ bằng: sudo rm /usr/bin/libreoffice"
fi
