#!/usr/bin/env bash
# Chế độ Sáng / Tối cho toàn hệ thống (Cài đặt hệ thống → Giao diện).
#   cupertino-appearance.sh light|dark
# Quickshell gọi script này mỗi khi chế độ đổi (và lúc khởi động); scripts/hypr-appearance.sh
# gọi lúc đăng nhập. Đổi:
#   • GSettings (keyfile riêng của Hyprland): gtk-theme, icon-theme, color-scheme
#     → app libadwaita/GTK4, Firefox, kitty, xdg-desktop-portal đổi ngay
#   • ~/.config/gtk-3.0|gtk-4.0/settings.ini (dự phòng khi không có portal)
#   • ~/.config/gtk-4.0/gtk.css → bản Light/Dark của MacTahoe cho libadwaita
#   • qt6ct/qt5ct: bảng màu macOS-Light/Dark + icon
#   • hyprbars: màu thanh tiêu đề
#   • app Flatpak: theme + quyền đọc theme (scripts/flatpak-theme.sh)
set -u
MODE="${1:-dark}"
[[ "$MODE" == light || "$MODE" == dark ]] || { echo "dùng: $0 light|dark" >&2; exit 2; }
export GSETTINGS_BACKEND=keyfile
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"

if [[ $MODE == dark ]]; then
  V=Dark; ICONS=WhiteSur-dark; SCHEME=prefer-dark; PREFER=1
  BAR="rgba(2a2a2cd9)"; BARTEXT="rgba(ffffffd9)"; INACT="rgba(5a5a5eff)"
else
  V=Light; ICONS=WhiteSur-light; SCHEME=prefer-light; PREFER=0
  BAR="rgba(ececeee6)"; BARTEXT="rgba(000000d9)"; INACT="rgba(c7c7ccff)"
fi
GTK=MacTahoe-$V
[[ -d "$HOME/.themes/$GTK" || -d "/usr/share/themes/$GTK" ]] || GTK=WhiteSur-$V
for d in "$HOME/.local/share/icons" "$HOME/.icons" /usr/share/icons; do [[ -d "$d/$ICONS" ]] && break; done

I=org.gnome.desktop.interface
gsettings set $I gtk-theme "$GTK" 2>/dev/null
gsettings set $I icon-theme "$ICONS" 2>/dev/null
# prefer-light có từ GNOME 47; bản cũ dùng default
gsettings set $I color-scheme "$SCHEME" 2>/dev/null || gsettings set $I color-scheme default 2>/dev/null

# settings.ini: install.sh có thể đã symlink vào repo → thay bằng bản sao để không sửa repo
for v in 3.0 4.0; do
  f="$CFG/gtk-$v/settings.ini"
  [[ -e "$f" ]] || continue
  if [[ -L "$f" ]]; then cp --remove-destination "$(readlink -f "$f")" "$f"; fi
  sed -i -e "s/^gtk-theme-name=.*/gtk-theme-name=$GTK/" \
         -e "s/^gtk-icon-theme-name=.*/gtk-icon-theme-name=$ICONS/" \
         -e "s/^gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=$PREFER/" "$f"
done

# libadwaita: MacTahoe -l cài gtk-Light.css và gtk-Dark.css, gtk.css trỏ tới một trong hai
G4="$CFG/gtk-4.0"
[[ -f "$G4/gtk-$V.css" ]] && ln -sf "$G4/gtk-$V.css" "$G4/gtk.css"

# App Flatpak (cài từ Software): cho đọc theme macOS và dùng đúng bản Sáng/Tối → 🔴🟡🟢 như app dnf
bash "$(dirname "$(realpath "$0")")/flatpak-theme.sh" "$GTK" >/dev/null 2>&1 || true

# Qt
for q in qt6ct qt5ct; do
  f="$CFG/$q/$q.conf"
  [[ -f "$f" && -f "$CFG/$q/colors/macOS-$V.conf" ]] || continue
  sed -i -e "s|^color_scheme_path=.*|color_scheme_path=$CFG/$q/colors/macOS-$V.conf|" \
         -e "s/^icon_theme=.*/icon_theme=$ICONS/" "$f"
done

# Thanh tiêu đề hyprbars (chỉ khi đang trong phiên Hyprland)
if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v hyprctl >/dev/null; then
  hyprctl eval "pcall(hl.config, { plugin = { hyprbars = { bar_color = \"$BAR\", inactive_button_color = \"$INACT\", [\"col.text\"] = \"$BARTEXT\" } } })" >/dev/null 2>&1 || true
fi

mkdir -p "$CFG/cupertino-plasma"
PREV=$(cat "$CFG/cupertino-plasma/appearance.applied" 2>/dev/null)
echo "$MODE" > "$CFG/cupertino-plasma/appearance.applied"
# hyprbars giữ sẵn ảnh chữ tiêu đề đã vẽ: đổi col.text ở trên chỉ có tác dụng với tiêu đề vẽ sau.
# Đọc lại config (conf/plugins.lua lấy màu theo appearance.applied vừa ghi) → vẽ lại mọi thanh,
# không thì chế độ Tối còn chữ tiêu đề đen trên nền tối (và ngược lại). Chỉ khi chế độ thật sự đổi
# (script cũng chạy lúc đăng nhập / Quickshell khởi động).
if [[ "$PREV" != "$MODE" && -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v hyprctl >/dev/null; then
  hyprctl reload >/dev/null 2>&1 || true
fi
echo "cupertino-appearance: $MODE ($GTK, $ICONS)"
