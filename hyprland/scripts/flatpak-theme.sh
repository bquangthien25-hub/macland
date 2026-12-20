#!/usr/bin/env bash
# App Flatpak (cài từ Software / Flathub) dùng cùng giao diện macOS với app cài bằng dnf.
#   flatpak-theme.sh <tên theme GTK>      vd. MacTahoe-Dark
# Flatpak chạy trong sandbox: không thấy ~/.themes, ~/.config/gtk-4.0 (gtk.css của MacTahoe cho
# libadwaita) hay icon trong ~/.local/share/icons → app GTK/libadwaita vẽ nút xám kiểu Adwaita, còn
# hyprbars lại bỏ qua chúng vì chúng tự vẽ nút (tag cupertino_csd) → không có 🔴🟡🟢.
# Override TOÀN CỤC (không ghi app id) áp cho mọi app Flatpak, kể cả app cài SAU NÀY, nên không cần
# theo dõi việc cài app. scripts/cupertino-appearance.sh gọi script này mỗi lần đổi Sáng/Tối.
# Gỡ: uninstall.sh xoá đúng các mục dưới đây khỏi ~/.local/share/flatpak/overrides/global.
set -u
GTK="${1:-}"
command -v flatpak >/dev/null || exit 0
[[ -n "$GTK" ]] || { echo "dùng: $0 <tên theme GTK>" >&2; exit 2; }

GLOBAL="${XDG_DATA_HOME:-$HOME/.local/share}/flatpak/overrides/global"
# '~' để nguyên: flatpak tự hiểu là thư mục nhà (không ghi cứng /home/<user>)
# shellcheck disable=SC2088
FS=('~/.themes:ro' '~/.icons:ro' xdg-data/themes:ro xdg-data/icons:ro xdg-config/gtk-3.0:ro xdg-config/gtk-4.0:ro)

# Đã đặt đủ rồi thì thôi (script chạy mỗi lần đăng nhập / đổi chế độ)
if [[ -f "$GLOBAL" ]] && grep -q "^GTK_THEME=$GTK\$" "$GLOBAL"; then
  ok=1
  have=";$(sed -n 's/^filesystems=//p' "$GLOBAL");"
  for f in "${FS[@]}"; do [[ $have == *";$f;"* ]] || { ok=0; break; }; done
  ((ok)) && { echo "flatpak-theme: đã đặt ($GTK)"; exit 0; }
fi

args=(--env=GTK_THEME="$GTK")
for f in "${FS[@]}"; do args+=(--filesystem="$f"); done
flatpak override --user "${args[@]}" && echo "flatpak-theme: mọi app Flatpak dùng $GTK"
