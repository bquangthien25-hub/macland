#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
#  MacLand — bộ cài. Phiên Hyprland + shell Quickshell riêng, giống macOS.
#  (Thích giao diện hơn dòng lệnh? Chạy ./setup.sh — trình cài đặt có cửa sổ, làm đúng các việc dưới.)
#
#  ./install.sh [tuỳ chọn]              cài (hoặc cài lại) MacLand
#  ./install.sh status                  đã cài chưa, repo ở đâu, phiên bản
#  ./install.sh update                  git pull rồi cài lại (không đụng gói hệ thống)
#  ./install.sh uninstall [--purge]     gỡ (--purge: xoá cả tuỳ chọn)
#
#  Tuỳ chọn thường dùng (cài lần đầu trên Fedora: dùng --all):
#    --all             cài gói hệ thống (sudo dnf) + theme/icon/cursor/font + bộ app
#    --packages        chỉ cài gói hệ thống
#    --themes          chỉ cài theme/icon/cursor/font (cấp user, không cần sudo)
#    --apps            bộ app như macOS: App Store, Mail, ONLYOFFICE…
#    --login-screen    màn hình đăng nhập MacLand riêng (greetd), thay GDM/SDDM
#    --dry-run         chỉ in ra những gì sẽ làm
#    -y, --yes         không hỏi lại (dùng trong script / máy chủ cấu hình)
#
#  Ví dụ:  ./install.sh --all --apps -y
#  Gỡ:     ./install.sh uninstall      (= ./hyprland/uninstall.sh)
# ─────────────────────────────────────────────────────────────────────────────
set -uo pipefail
ROOT="$(cd "$(dirname "$(realpath "$0")")" && pwd)"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
MARK="$CONFIG/cupertino-plasma/edition"

usage() { sed -n '2,/^# ───*$/{/^# ───*$/!p}' "$0" | sed 's/^# \{0,1\}//'; }
[[ $EUID -eq 0 ]] && { echo "Đừng chạy bằng root/sudo. Chạy: ./install.sh $*" >&2; exit 1; }

installed() {
  [[ "$(cat "$MARK" 2>/dev/null)" == hyprland ]] \
    || [[ "$(readlink "$CONFIG/quickshell" 2>/dev/null)" == */cupertino-plasma/hyprland/quickshell ]] \
    || [[ "$(readlink "$CONFIG/hypr" 2>/dev/null)" == */cupertino-plasma/hyprland/hypr ]]
}

# ── Lệnh phụ: status / uninstall / update ───────────────────────────────────
YES=0; for a in "$@"; do [[ "$a" == -y || "$a" == --yes ]] && YES=1; done
case "${1:-}" in
  status)
    if installed; then cur=hyprland; else cur=none; fi
    ver=$(git -C "$ROOT" describe --tags --abbrev=0 --match 'v[0-9]*' 2>/dev/null || echo "?"); ver=${ver#v}
    if [[ "${2:-}" == --short ]]; then echo "$cur"; exit 0; fi
    echo "edition: $cur"
    echo "repo:    $ROOT"
    echo "version: $ver"
    exit 0 ;;
  uninstall|remove)
    shift
    installed || { echo "Chưa cài MacLand."; exit 0; }
    args=() udry=0; for a in "$@"; do
      case "$a" in
        --dry-run|-n) udry=1; args+=("$a") ;;
        --purge) args+=("$a") ;;
        -y|--yes) ;;
        *) echo "Tuỳ chọn không hợp lệ: $a" >&2; exit 2 ;;
      esac
    done
    if ((!YES)) && [[ -t 0 ]]; then
      read -r -p "  Gỡ MacLand? [y/N] " yn
      [[ "$yn" =~ ^[Yy] ]] || { echo "Đã huỷ."; exit 1; }
    fi
    bash "$ROOT/hyprland/uninstall.sh" "${args[@]}"; r=$?
    ((r == 0 && !udry)) && rm -f "$MARK"
    exit $r ;;
  update)
    installed || { echo "Chưa cài — chạy ./install.sh trước." >&2; exit 1; }
    if [[ -n "${MACLAND_NO_PULL:-}" ]]; then
      :   # app MacLand đã chuyển tới bản phát hành mới
    elif [[ -d "$ROOT/.git" ]]; then
      # lên bản phát hành mới nhất (tag vX.Y.Z), giống nút "Update Now" trong app MacLand
      exec bash "$ROOT/hyprland/scripts/macland-update.sh" update
    else
      echo "==> Repo không phải bản git — chỉ cài lại từ file hiện có"
    fi
    echo "==> Cài lại"
    exec bash "$0" ;;
  kde)
    echo "Bản KDE đã bị bỏ: MacLand giờ chỉ còn bản Hyprland. Chạy: ./install.sh --all" >&2
    exit 2 ;;
  hyprland) shift ;;   # cú pháp cũ: ./install.sh hyprland [tuỳ chọn]
esac

if (($# == 0)) && [[ -t 0 ]]; then
  read -r -p "  Cài luôn gói hệ thống + theme + bộ app (khuyên dùng cho lần đầu, cần sudo)? [Y/n] " a2
  [[ "$a2" =~ ^[Nn] ]] || set -- --all
fi

args=() dry=0
for a in "$@"; do
  case "$a" in
    --dry-run|-n) args+=("$a"); dry=1 ;;
    --apps|--login-screen|--all|--packages|--themes) args+=("$a") ;;
    --switch|-y|--yes) ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Tuỳ chọn không hợp lệ: $a" >&2; usage; exit 2 ;;
  esac
done

# Màn hình đăng nhập: bộ cài giao diện (setup.sh) tích sẵn mục này, nhưng --all không gồm nó
# (đổi trình quản lý đăng nhập cần sudo) → cài bằng dòng lệnh thì không bao giờ có. Hỏi khi có
# người trả lời (-y: giữ nguyên, không tự thay GDM/SDDM), và chỉ khi chưa dùng greetd.
if ((!YES && !dry)) && [[ -t 0 ]] && [[ " ${args[*]} " != *" --login-screen "* ]] \
   && [[ "$(basename "$(readlink -f /etc/systemd/system/display-manager.service 2>/dev/null)")" != greetd.service ]]; then
  read -r -p "  Dùng màn hình đăng nhập MacLand thay GDM/SDDM (cần sudo; gỡ: hyprland/scripts/greeter.sh uninstall)? [Y/n] " a3
  [[ "$a3" =~ ^[Nn] ]] || args+=(--login-screen)
fi

# ── Cài ──────────────────────────────────────────────────────────────────────
bash "$ROOT/hyprland/install.sh" "${args[@]}"; r=$?
if ((r == 0 && !dry)); then
  mkdir -p "$(dirname "$MARK")"; echo hyprland > "$MARK"
  # App "MacLand" trong Launchpad: phiên bản, cập nhật (cửa sổ Quickshell); chưa chạy shell thì mở trình cài
  mkdir -p "$HOME/.local/share/applications"
  rm -f "$HOME/.local/share/applications/cupertino-setup.desktop"
  cat > "$HOME/.local/share/applications/macland.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=MacLand
Comment=Check for updates, reinstall or remove MacLand
Comment[vi]=Kiểm tra bản cập nhật, cài lại hoặc gỡ MacLand
Exec=sh -c "quickshell ipc call macland open 2>/dev/null || exec $HOME/.local/share/cupertino-plasma/setup.sh"
Icon=$ROOT/hyprland/quickshell/assets/macland.png
Categories=Settings;System;
Keywords=macland;cupertino;macos;update;upgrade;uninstall;
Terminal=false
EOF
fi
exit $r
