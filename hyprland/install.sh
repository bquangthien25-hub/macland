#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
#  install.sh — MacLand, phần Hyprland: liên kết cấu hình vào ~/.config (idempotent)
#
#  Cách dùng:
#    ./install.sh               tạo symlink (sao lưu cấu hình cũ trước khi thay)
#    ./install.sh --dry-run     chỉ in ra những gì sẽ làm
#    ./install.sh --packages    + cài gói hệ thống (sudo, scripts/install-system-packages.sh)
#    ./install.sh --themes      + cài theme/icon/cursor/font cấp user (scripts/install-themes.sh)
#    ./install.sh --apps        + bộ app như macOS: App Store, Mail, Maps, ONLYOFFICE…
#                                 và font Office (scripts/install-apps.sh, install-fonts.sh)
#    ./install.sh --all         = --packages --themes --apps
#    ./install.sh --login-screen + màn hình đăng nhập MacLand thay GDM/SDDM (sudo,
#                                 scripts/greeter.sh; gỡ: scripts/greeter.sh uninstall)
#
#  Không đụng tới GNOME: environment.d/envvars.conf KHÔNG được link vào
#  ~/.config/environment.d (Hyprland tự đọc file này trong hypr/conf/env.lua).
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

DOTFILES="$(cd "$(dirname "$(realpath "$0")")" && pwd)"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
BACKUP="$HOME/.config_backup_$(date +%Y%m%d-%H%M%S)"

DRY=0 PKGS=0 THEMES=0 APPS=0 LOGIN=0
for a in "$@"; do
  case "$a" in
    -n|--dry-run) DRY=1 ;;
    --packages)   PKGS=1 ;;
    --themes)     THEMES=1 ;;
    --apps)       APPS=1 ;;
    --all)        PKGS=1 THEMES=1 APPS=1 ;;
    --login-screen) LOGIN=1 ;;
    -h|--help)    sed -n '3,/^# ───*$/{/^# ───*$/!p}' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Tuỳ chọn không hợp lệ: $a (xem --help)" >&2; exit 2 ;;
  esac
done

c_blue=$'\033[1;34m' c_green=$'\033[1;32m' c_yellow=$'\033[1;33m' c_red=$'\033[1;31m' c_off=$'\033[0m'
log()  { printf '%s==>%s %s\n' "$c_blue" "$c_off" "$*"; }
ok()   { printf '  %s✓%s %s\n' "$c_green" "$c_off" "$*"; }
warn() { printf '  %s!%s %s\n' "$c_yellow" "$c_off" "$*"; }
err()  { printf '  %s✗%s %s\n' "$c_red" "$c_off" "$*"; }
run()  { if ((DRY)); then printf '    [dry-run] %s\n' "$*"; else "$@"; fi; }

# ── Danh sách liên kết: <nguồn trong dotfiles>  <đích> ──────────────────────
LINKS=(
  "hypr                               $CONFIG/hypr"
  "quickshell                         $CONFIG/quickshell"
  "kitty                              $CONFIG/kitty"
  "fuzzel                             $CONFIG/fuzzel"
  "fcitx5                             $CONFIG/fcitx5"
  # Ẩn autostart fcitx5 trong GNOME (Hyprland tự chạy fcitx5 trong autostart.lua)
  "autostart/org.fcitx.Fcitx5.desktop $CONFIG/autostart/org.fcitx.Fcitx5.desktop"
  # Giao diện macOS độc lập với GNOME (GTK tĩnh, portal riêng của Hyprland, Qt)
  "xdg-desktop-portal                 $CONFIG/xdg-desktop-portal"
  "systemd/xdg-desktop-portal-gtk.service.d/hyprland-keyfile.conf $CONFIG/systemd/user/xdg-desktop-portal-gtk.service.d/hyprland-keyfile.conf"
  # qt6ct/qt5ct: chỉ link thư mục màu; file .conf được sinh riêng (chứa đường dẫn $HOME)
  "qt6ct/colors                       $CONFIG/qt6ct/colors"
  "qt5ct/colors                       $CONFIG/qt5ct/colors"
  # Bật graphical-session.target cho Hyprland → xdg-desktop-portal chạy được
  "systemd/hyprland-macos-session.target $CONFIG/systemd/user/hyprland-macos-session.target"
  # Chữ trong mọi app gần macOS: Inter / font đơn cách kiểu Menlo, vẽ chữ thang xám
  "fontconfig/conf.d/60-cupertino.conf $CONFIG/fontconfig/conf.d/60-cupertino.conf"
  # Lệnh cập nhật an toàn (khóa bộ Hyprland, snapshot trước mỗi lần dnf)
  "scripts/safe-update.sh             $HOME/.local/bin/cupertino-update"
)

backed_up=0
# Link đi qua đường dẫn cố định $STABLE (không trỏ thẳng vào repo) → chuyển repo đi chỗ
# khác chỉ cần chạy lại installer (hoặc sửa một symlink $STABLE).
link() {
  local src="$STABLE/hyprland/$1" dst="$2"
  [[ -e "$DOTFILES/$1" ]] || { err "thiếu nguồn: $DOTFILES/$1"; return 1; }

  if [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]]; then
    ok "${dst/#$HOME/\~} (đã đúng)"
    return 0
  fi
  if [[ -L "$dst" && "$(readlink "$dst")" == "$DOTFILES/$1" ]]; then
    : # bản cài cũ link thẳng vào repo — thay luôn, không cần sao lưu
  elif [[ -e "$dst" || -L "$dst" ]]; then
    local rel="${dst#"$HOME"/}"
    run mkdir -p "$BACKUP/$(dirname "$rel")"
    run mv "$dst" "$BACKUP/$rel"
    warn "sao lưu ${dst/#$HOME/\~} → ${BACKUP/#$HOME/\~}/$rel"
    backed_up=1
  fi
  run mkdir -p "$(dirname "$dst")"
  run ln -sfn "$src" "$dst"
  ok "${dst/#$HOME/\~} → ${src/#$HOME/\~}"
}

# ── 0. Gói hệ thống & theme (tuỳ chọn) ───────────────────────────────────────
if ((PKGS)); then
  log "Cài gói hệ thống (cần sudo)"
  run bash "$DOTFILES/scripts/install-system-packages.sh"
fi
if ((APPS)); then
  log "Cài bộ ứng dụng mặc định + font Office (cần sudo)"
  run bash "$DOTFILES/scripts/install-apps.sh"
  run bash "$DOTFILES/scripts/install-fonts.sh" ${CUPERTINO_FONTS_DIR:+"$CUPERTINO_FONTS_DIR"}
fi
if ((THEMES)); then
  log "Cài theme/icon/cursor/font cấp user"
  run bash "$DOTFILES/scripts/install-themes.sh"
fi

# ── 1. Đường dẫn cố định ~/.local/share/cupertino-plasma → thư mục repo ──────
# Cấu hình Hyprland/Quickshell gọi script qua đường dẫn này, nên repo clone ở đâu cũng được.
STABLE="$HOME/.local/share/cupertino-plasma"
REPO_ROOT="$(cd "$DOTFILES/.." && pwd)"
log "Đường dẫn cố định ${STABLE/#$HOME/\~}"
if [[ -L "$STABLE" && "$(readlink -f "$STABLE")" == "$REPO_ROOT" ]]; then
  ok "${STABLE/#$HOME/\~} (đã đúng)"
elif [[ -e "$STABLE" && ! -L "$STABLE" ]]; then
  err "${STABLE/#$HOME/\~} đã tồn tại và không phải symlink — xoá/di chuyển nó rồi chạy lại"; exit 1
else
  run mkdir -p "$(dirname "$STABLE")"
  run ln -sfn "$REPO_ROOT" "$STABLE"
  ok "${STABLE/#$HOME/\~} → ${REPO_ROOT/#$HOME/\~}"
fi

# ── 1b. Symlink ──────────────────────────────────────────────────────────────
log "Liên kết cấu hình vào ${CONFIG/#$HOME/\~}"
for entry in "${LINKS[@]}"; do
  # shellcheck disable=SC2086
  link $entry
done
((backed_up)) && log "Cấu hình cũ đã được sao lưu tại ${BACKUP/#$HOME/\~}"

run systemctl --user daemon-reload

# ── 1c. File sinh theo $HOME (không symlink được vì chứa đường dẫn tuyệt đối) ──
gen() { # gen <nguồn trong hyprland/> <đích>
  local src="$DOTFILES/$1" dst="$2"
  if ((DRY)); then printf '    [dry-run] sinh %s từ %s\n' "$dst" "$src"; return; fi
  mkdir -p "$(dirname "$dst")"
  if [[ -e "$dst" && ! -L "$dst" ]] && ! sed "s|@HOME@|$HOME|g" "$src" | cmp -s - "$dst"; then
    local rel="${dst#"$HOME"/}"; mkdir -p "$BACKUP/$(dirname "$rel")"; cp -a "$dst" "$BACKUP/$rel"
    warn "sao lưu ${dst/#$HOME/\~} → ${BACKUP/#$HOME/\~}/$rel"
  fi
  [[ -L "$dst" ]] && rm -f "$dst"
  sed "s|@HOME@|$HOME|g" "$src" > "$dst"
  ok "${dst/#$HOME/\~} (sinh từ $1)"
}
log "Hình nền"
if ((DRY)); then
  printf '    [dry-run] scripts/ensure-wallpaper.sh (tạo ~/.config/cupertino-plasma/wallpaper.conf nếu thiếu)\n'
else
  bash "$DOTFILES/scripts/ensure-wallpaper.sh" >/dev/null
  ok "~/.config/cupertino-plasma/wallpaper.conf ($(sed -n 's/^\$wallpaper *= *//p' "$HOME/.config/cupertino-plasma/wallpaper.conf" | tail -1))"
fi

log "Sinh cấu hình theo \$HOME"
gen qt6ct/qt6ct.conf "$CONFIG/qt6ct/qt6ct.conf"
gen qt5ct/qt5ct.conf "$CONFIG/qt5ct/qt5ct.conf"
# "Cài đặt" ở Spotlight/Launchpad/Dock → System Settings của Quickshell (thay gnome-control-center)
gen applications/org.gnome.Settings.desktop "$HOME/.local/share/applications/org.gnome.Settings.desktop"
# GTK: bản sao (không symlink) vì Cài đặt → Giao diện (Sáng/Tối) ghi vào đây
gen gtk-3.0/settings.ini "$CONFIG/gtk-3.0/settings.ini"
gen gtk-4.0/settings.ini "$CONFIG/gtk-4.0/settings.ini"
# Nhấp đúp file .AppImage → hỏi "Chuyển vào Ứng dụng" như macOS; .rpm/.flatpakref → App Store
gen applications/cupertino-appimage.desktop "$HOME/.local/share/applications/cupertino-appimage.desktop"
if ((!DRY)); then
  xdg-mime default cupertino-appimage.desktop application/vnd.appimage application/x-iso9660-appimage 2>/dev/null || true
  # Thư mục → Finder, ảnh → Xem ảnh, PDF → Papers, văn bản → Text Editor (kitty/GIMP hay tự giành)
  bash "$DOTFILES/scripts/default-apps.sh" fix
  if [[ -f /usr/share/applications/gnome-software-local-file-packagekit.desktop ]]; then
    xdg-mime default gnome-software-local-file-packagekit.desktop application/x-rpm application/x-redhat-package-manager 2>/dev/null || true
  fi
  if [[ -f /usr/share/applications/gnome-software-local-file-flatpak.desktop ]]; then
    xdg-mime default gnome-software-local-file-flatpak.desktop application/vnd.flatpak application/vnd.flatpak.ref application/vnd.flatpak.repo 2>/dev/null || true
  fi
  update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
  # Thư mục Ứng dụng (AppImage) trên thanh bên của Finder, như macOS
  mkdir -p "$HOME/Applications"
  BM="$CONFIG/gtk-3.0/bookmarks"
  grep -qs "file://$HOME/Applications" "$BM" || echo "file://$HOME/Applications Ứng dụng" >> "$BM"
fi

# ── 2. Quyền thực thi cho script ─────────────────────────────────────────────
log "chmod +x scripts/*.sh"
run chmod +x "$DOTFILES"/scripts/*.sh "$DOTFILES/install.sh"
ok "$(ls "$DOTFILES"/scripts/*.sh | wc -l) script"

# ── 2b. hyprbars khớp phiên bản Hyprland (không cần sudo) ────────────────────
log "hyprbars + cupertino-minimize (3 nút Đỏ–Vàng–Xanh)"
HB_SO="$HOME/.local/lib/hyprland/libhyprbars.so"
HL_RPM_TIME=$(rpm -q --qf '%{INSTALLTIME}' hyprland 2>/dev/null || echo 0)
MIN_SO="$HOME/.local/lib/hyprland/libcupertino-minimize.so"
if [[ -f "$HB_SO" && -f "$MIN_SO" && $(stat -c %Y "$HB_SO") -ge $HL_RPM_TIME \
      && $(stat -c %Y "$MIN_SO") -ge $(stat -c %Y "$DOTFILES/plugins/cupertino-minimize/main.cpp") ]]; then
  ok "đã có bản build mới hơn Hyprland đang cài"
elif command -v g++ >/dev/null && command -v Hyprland >/dev/null; then
  run bash "$DOTFILES/scripts/build-hyprbars.sh" && ok "đã build $HB_SO"
else
  warn "chưa build được (cần gcc-c++ và Hyprland) — chạy scripts/build-hyprbars.sh sau"
fi

# ── 2c. VS Code / Cursor: thanh tiêu đề native → Hyprland vẽ 🔴🟡🟢 ─────────────
log "VS Code: thanh tiêu đề kiểu macOS"
if ((DRY)); then python3 "$DOTFILES/scripts/vscode-native-titlebar.py" --dry-run
else python3 "$DOTFILES/scripts/vscode-native-titlebar.py"; fi
log "VS Code: cờ IME Wayland (gõ tiếng Việt bằng fcitx5) cho bản RPM hoặc Flatpak đang cài"
if ((DRY)); then echo "  (dry-run) scripts/vscode-wayland-ime.sh"
else bash "$DOTFILES/scripts/vscode-wayland-ime.sh"; fi
log "VS Code: lưu mật khẩu vào keyring (không hỏi \"OS keyring couldn't be identified\")"
if ((DRY)); then python3 "$DOTFILES/scripts/vscode-keyring.py" --dry-run
else python3 "$DOTFILES/scripts/vscode-keyring.py"; fi

# ── 3. Avatar cho màn hình khoá (~/.face) ────────────────────────────────────
log "Avatar màn hình khoá"
if [[ -e "$HOME/.face" ]]; then
  ok "~/.face đã có"
elif [[ -r "/var/lib/AccountsService/icons/$USER" ]]; then
  run cp "/var/lib/AccountsService/icons/$USER" "$HOME/.face"
  ok "chép ảnh tài khoản GNOME → ~/.face"
else
  warn "chưa có ~/.face — đặt ảnh vuông bất kỳ vào ~/.face để hiện avatar"
fi

# ── 4. input-remapper ────────────────────────────────────────────────────────
# Phím Command đã được Hyprland xử lý (hypr/conf/mackeys.lua); KHÔNG tạo preset
# Super→Ctrl để tránh map hai lần (xem input-remapper-2/README.md).
log "input-remapper"
if systemctl is-enabled --quiet input-remapper.service 2>/dev/null; then
  ok "service đã bật (không nạp preset Command — xem input-remapper-2/README.md)"
elif command -v input-remapper-control >/dev/null; then
  warn "service chưa bật: sudo systemctl enable --now input-remapper (tuỳ chọn)"
else
  warn "chưa cài input-remapper (tuỳ chọn)"
fi

# ── 5. Kiểm tra ──────────────────────────────────────────────────────────────
log "Kiểm tra"
fail=0
for b in Hyprland hyprlock hypridle hyprpaper quickshell kitty fuzzel fcitx5 grim slurp wl-copy cliphist brightnessctl; do
  command -v "$b" >/dev/null || { err "thiếu lệnh: $b (chạy ./install.sh --packages)"; fail=1; }
done
if command -v Hyprland >/dev/null; then
  if env -u HYPRLAND_INSTANCE_SIGNATURE Hyprland --verify-config -c "$DOTFILES/hypr/hyprland.lua" 2>&1 | grep -q 'config ok'; then
    ok "hyprland.lua hợp lệ"
  else
    err "hyprland.lua lỗi: Hyprland --verify-config -c $DOTFILES/hypr/hyprland.lua"; fail=1
  fi
fi
if command -v fuzzel >/dev/null; then
  fuzzel --config="$DOTFILES/fuzzel/fuzzel.ini" --check-config >/dev/null 2>&1 \
    && ok "fuzzel.ini hợp lệ" || { err "fuzzel.ini lỗi"; fail=1; }
fi
[[ -f /usr/share/wayland-sessions/hyprland.desktop ]] \
  && ok "session 'Hyprland' đã đăng ký ở màn hình đăng nhập" \
  || { err "chưa có /usr/share/wayland-sessions/hyprland.desktop"; fail=1; }
[[ -d "$HOME/.themes/WhiteSur-Dark" ]] || warn "chưa có theme WhiteSur (./install.sh --themes)"
# Không bắt buộc nhưng thiếu thì một tính năng im lặng không chạy
for b in notify-send xdg-user-dir jq satty nmcli pkexec flatpak lpstat upower; do
  command -v "$b" >/dev/null || warn "thiếu lệnh $b — một số tính năng sẽ không chạy (./install.sh --packages)"
done
python3 -c 'import gi; gi.require_version("Gio", "2.0")' 2>/dev/null || warn "thiếu python3-gobject — Cài đặt, Dock, Spotlight cần nó"
python3 -c 'import gi; gi.require_version("Tsparql", "3.0")' 2>/dev/null || warn "thiếu tinysparql — Spotlight chỉ tìm được tên tệp (plocate)"
if lspci 2>/dev/null | grep -qi "vga.*nvidia\|3d.*nvidia" && ! modinfo -n nvidia >/dev/null 2>&1; then
  warn "máy có card NVIDIA nhưng chưa cài driver NVIDIA (RPM Fusion akmod-nvidia): Hyprland chạy trên nouveau sẽ chậm"
fi

if ((LOGIN)); then
  log "Màn hình đăng nhập MacLand (cần sudo)"
  run bash "$DOTFILES/scripts/greeter.sh" install || { err "chưa đổi được màn hình đăng nhập"; fail=1; }
else
  # Đã dùng màn hình đăng nhập MacLand từ trước: làm mới bản chép trong /usr/share khi repo có bản mới
  # (không thì cập nhật MacLand không bao giờ tới greeter). Không dùng / đã mới nhất → im lặng, không hỏi
  # mật khẩu. Lỗi/huỷ không làm hỏng lần cài: chỉ cảnh báo (greeter.sh tự in cách làm lại).
  run bash "$DOTFILES/scripts/greeter.sh" refresh -q || true
fi

echo
if ((fail)); then
  err "Hoàn tất nhưng còn lỗi ở trên."
  exit 1
fi
printf '%sXong.%s Đăng xuất → chọn session "Hyprland" (không phải uwsm) ở màn hình đăng nhập.\n' "$c_green" "$c_off"
