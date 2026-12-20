#!/usr/bin/env bash
# ONLYOFFICE: dùng khung cửa sổ của hệ thống (titlebar=system) thay khung tự vẽ.
# Khung tự vẽ của ONLYOFFICE (chạy qua XWayland) có − ▢ × kiểu Windows, chồng lên thanh
# 🔴🟡🟢 của Hyprland và để lại viền xám quanh cửa sổ (bóng trong suốt không hiển thị được).
# Với titlebar=system, cửa sổ chỉ còn một thanh tiêu đề kiểu macOS.
# Chạy mỗi lần đăng nhập (scripts/hypr-appearance.sh); áp dụng cho bản Flatpak và bản RPM.
set -u
n=0
for conf in "$HOME/.var/app/org.onlyoffice.desktopeditors/config/onlyoffice/DesktopEditors.conf" \
            "${XDG_CONFIG_HOME:-$HOME/.config}/onlyoffice/DesktopEditors.conf"; do
  dir=$(dirname "$conf")
  # chỉ đụng tới bản đã cài (thư mục dữ liệu flatpak / cấu hình đã tồn tại)
  case "$conf" in
    "$HOME/.var/app/"*) [[ -d "$HOME/.var/app/org.onlyoffice.desktopeditors" ]] || continue ;;
    *) [[ -d "$dir" ]] || continue ;;
  esac
  mkdir -p "$dir"
  if [[ ! -f "$conf" ]]; then
    printf '[General]\ntitlebar=system\n' > "$conf"
  elif grep -q '^titlebar=' "$conf"; then
    sed -i 's/^titlebar=.*/titlebar=system/' "$conf"
  elif grep -q '^\[General\]' "$conf"; then
    sed -i '/^\[General\]/a titlebar=system' "$conf"
  else
    printf '[General]\ntitlebar=system\n' | cat - "$conf" > "$conf.tmp" && mv "$conf.tmp" "$conf"
  fi
  n=$((n + 1))
done
# ONLYOFFICE 10 không nhận titlebar=system trong tệp cấu hình (mở app là nó ghi lại "custom" → hai bộ nút:
# 🔴🟡🟢 của Hyprland + − ▢ × tự vẽ). Cờ dòng lệnh --system-title-bar thì luôn ăn → chép tệp .desktop vào
# ~/.local/share/applications (cùng tên, che bản gốc) với cờ đó trong mọi dòng Exec. Tạo lại mỗi lần đăng
# nhập để theo kịp bản cập nhật.
APPS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
# Mọi dòng Exec chạy qua onlyoffice-launch.sh: bấm Dock ngay sau khi đóng ONLYOFFICE (tiến trình cũ chưa
# thoát hẳn) thì Dock nhảy mà không mở gì — script dọn tiến trình cũ không còn cửa sổ rồi mới mở.
LAUNCH="$(dirname "$(realpath "$0")")/onlyoffice-launch.sh"
for src in /var/lib/flatpak/exports/share/applications/org.onlyoffice.desktopeditors.desktop \
           "$HOME/.local/share/flatpak/exports/share/applications/org.onlyoffice.desktopeditors.desktop" \
           /usr/share/applications/onlyoffice-desktopeditors.desktop; do
  [[ -f "$src" ]] || continue
  dst="$APPS/$(basename "$src")"
  # tệp người dùng tự sửa (không có dấu của MacLand) thì để yên
  if [[ -f "$dst" ]] && ! grep -q '^X-Cupertino-Generated=onlyoffice-macos' "$dst"; then continue; fi
  mkdir -p "$APPS"
  sed -e '/--system-title-bar/!{
            s#\(^Exec=.*org\.onlyoffice\.desktopeditors\)\( \|$\)#\1 --system-title-bar\2#
            s#\(^Exec=[^ ]*onlyoffice-desktopeditors\)\( \|$\)#\1 --system-title-bar\2#
          }' \
      -e "s#^Exec=#Exec=\"$LAUNCH\" #" \
      -e '0,/^\[Desktop Entry\]/s//[Desktop Entry]\nX-Cupertino-Generated=onlyoffice-macos/' \
      "$src" > "$dst.tmp" && mv "$dst.tmp" "$dst"
  n=$((n + 1))
done
command -v update-desktop-database >/dev/null && update-desktop-database "$APPS" >/dev/null 2>&1
echo "onlyoffice-macos: $n cấu hình"
