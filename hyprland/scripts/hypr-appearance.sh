#!/usr/bin/env bash
# Giao diện macOS cho phiên Hyprland — ĐỘC LẬP với GNOME.
#
# Trong Hyprland, GSETTINGS_BACKEND=keyfile (hypr/conf/env.lua) nên mọi app GTK/libadwaita
# và xdg-desktop-portal-gtk đọc/ghi GSettings vào ~/.config/glib-2.0/settings/keyfile —
# KHÔNG đụng dconf của GNOME. Script này (chạy mỗi lần Hyprland khởi động) ghi các giá trị
# macOS vào keyfile đó. Đổi giao diện: sửa biến dưới đây (và gtk-3.0/gtk-4.0/settings.ini).
set -u
export GSETTINGS_BACKEND=keyfile

THEMES_DIR="$HOME/.themes"
CURSOR_THEME=macOS
CURSOR_SIZE=24
FONT="Inter 11"
DOC_FONT="Inter 12"
MONO_FONT="JetBrainsMono Nerd Font 11"
BUTTONS="close,minimize,maximize:"

set_key() { gsettings set "$1" "$2" "$3" 2>/dev/null || echo "hypr-appearance: bỏ qua $1 $2" >&2; }
# chỉ ghi khi giá trị khác (không làm app nhận tín hiệu đổi cài đặt thừa)
ensure_key() {
    local cur
    cur=$(gsettings get "$1" "$2" 2>/dev/null)
    case "$cur" in "'$3'"|"$3") ;; *) set_key "$1" "$2" "$3" ;; esac
}
I=org.gnome.desktop.interface
apply_keys() {
    ensure_key $I cursor-theme         "$CURSOR_THEME"
    ensure_key $I cursor-size          "$CURSOR_SIZE"
    ensure_key $I font-name            "$FONT"
    ensure_key $I document-font-name   "$DOC_FONT"
    ensure_key $I monospace-font-name  "$MONO_FONT"
    ensure_key $I enable-animations    true
    # button-layout: Chrome và app GTK trên Wayland đọc qua portal → 🔴🟡🟢 bên trái (thiếu: chỉ có nút đóng bên phải)
    ensure_key org.gnome.desktop.wm.preferences button-layout "$BUTTONS"
    ensure_key org.gnome.desktop.wm.preferences titlebar-font "Inter Bold 11"
}
apply_keys
# Lúc đăng nhập nhiều app (xdg-desktop-portal-gtk, Nautilus…) cùng khởi động và ghi lại cả keyfile từ bản
# chúng đọc trước đó → các khoá trên có thể bị xoá mất. Kiểm tra lại vài lần và ghi lại nếu thiếu.
( for d in 10 60; do sleep "$d"; apply_keys; done ) >/dev/null 2>&1 &

# Sáng/Tối (theme GTK, icon, color-scheme, Qt, thanh tiêu đề) theo ~/.config/cupertino-plasma/shell.json
mode=$(sed -n 's/.*"appearance"[[:space:]]*:[[:space:]]*"\([a-z]*\)".*/\1/p' "${XDG_CONFIG_HOME:-$HOME/.config}/cupertino-plasma/shell.json" 2>/dev/null | head -1)
h=$(date +%-H)
case "$mode" in
  light) ;; auto) if (( h < 7 || h >= 19 )); then mode=dark; else mode=light; fi ;; *) mode=dark ;;
esac
bash "$(dirname "$(realpath "$0")")/cupertino-appearance.sh" "$mode" >/dev/null 2>&1 || true

# App tự vẽ thanh tiêu đề theo kiểu riêng: đưa về 🔴🟡🟢 (profile mới cũng được áp dụng)
bash "$(dirname "$(realpath "$0")")/firefox-macos.sh" >/dev/null 2>&1 || true
bash "$(dirname "$(realpath "$0")")/onlyoffice-macos.sh" >/dev/null 2>&1 || true
bash "$(dirname "$(realpath "$0")")/thunderbird-macos.sh" >/dev/null 2>&1 || true
bash "$(dirname "$(realpath "$0")")/vscode-wayland-ime.sh" >/dev/null 2>&1 || true

[[ "${1:-}" == "-v" ]] && { echo "keyfile: ${XDG_CONFIG_HOME:-$HOME/.config}/glib-2.0/settings/keyfile"; cat "${XDG_CONFIG_HOME:-$HOME/.config}/glib-2.0/settings/keyfile"; }
exit 0
