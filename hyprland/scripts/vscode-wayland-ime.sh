#!/usr/bin/env bash
# VS Code: thêm cờ IME Wayland (fcitx5 gõ tiếng Việt khi VS Code chạy Wayland native trong Hyprland).
# Trước đây MacLand link một tệp .desktop cố định gọi /usr/share/code/code — chỉ đúng với bản RPM;
# với bản Flatpak (com.visualstudio.code) tệp đó trỏ tới chương trình không tồn tại → bấm mở không
# lên gì. Giờ chép tệp .desktop của bản ĐANG CÀI (RPM hoặc Flatpak) vào ~/.local/share/applications
# (cùng tên, che bản gốc) rồi thêm cờ vào mọi dòng Exec. Chạy mỗi lần đăng nhập
# (scripts/hypr-appearance.sh) để theo kịp bản cập nhật. Trong GNOME (XWayland) Electron bỏ qua cờ.
set -u
FLAGS="--enable-wayland-ime --wayland-text-input-version=3"
MARK="X-Cupertino-Generated=vscode-wayland-ime"
APPS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"

# Dọn tệp cũ: symlink tới applications/com.microsoft.VSCode.desktop trong repo MacLand
old="$APPS/com.microsoft.VSCode.desktop"
if [[ -L "$old" ]] && [[ "$(readlink "$old")" == */hyprland/applications/com.microsoft.VSCode.desktop ]]; then
  rm -f "$old"
fi

n=0
for src in /usr/share/applications/code.desktop \
           /usr/share/applications/com.microsoft.VSCode.desktop \
           /var/lib/flatpak/exports/share/applications/com.visualstudio.code.desktop \
           "$HOME/.local/share/flatpak/exports/share/applications/com.visualstudio.code.desktop"; do
  [[ -f "$src" ]] || continue
  dst="$APPS/$(basename "$src")"
  # tệp người dùng tự sửa (không có dấu của MacLand) thì để yên
  if [[ -e "$dst" ]] && ! grep -q "^$MARK" "$dst"; then continue; fi
  mkdir -p "$APPS"
  sed -e "/--enable-wayland-ime/!{
            s#\(^Exec=.* com\.visualstudio\.code\)\( \|\$\)#\1 $FLAGS\2#
            s#\(^Exec=[^ ]*/code\)\( \|\$\)#\1 $FLAGS\2#
          }" \
      -e "0,/^\[Desktop Entry\]/s//[Desktop Entry]\n$MARK/" \
      "$src" > "$dst.tmp" && mv "$dst.tmp" "$dst"
  n=$((n + 1))
done
command -v update-desktop-database >/dev/null && update-desktop-database "$APPS" >/dev/null 2>&1
echo "vscode-wayland-ime: $n tệp .desktop"
