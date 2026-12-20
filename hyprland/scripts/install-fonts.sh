#!/usr/bin/env bash
# Font cho văn bản Office (Word/Excel/PowerPoint mở bằng ONLYOFFICE) hiển thị đúng.
#
#   install-fonts.sh               font tự do thay thế cùng kích thước (Carlito = Calibri,
#                                  Caladea = Cambria, Liberation = Arial/Times/Courier)
#                                  + bộ Microsoft Core Fonts (Arial, Times New Roman, Verdana,
#                                  Georgia…) tải trực tiếp theo giấy phép của Microsoft
#   install-fonts.sh <thư mục>     chép thêm mọi font .ttf/.otf/.ttc trong thư mục đó, vd. font
#                                  bạn có bản quyền, hoặc C:\Windows\Fonts của máy Windows:
#                                  install-fonts.sh /run/media/$USER/Windows/Windows/Fonts
#
# Repo KHÔNG kèm sẵn file font Windows/Office: đó là font thương mại, không được phép
# phát hành lại trong một dự án công khai. Script chỉ tải/chép trên máy của chính bạn.
set -euo pipefail
log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
# shellcheck source=lib-dnf.sh
source "$(dirname "$0")/lib-dnf.sh"
DEST="$HOME/.local/share/fonts/cupertino-office"
mkdir -p "$DEST"

log "Font thay thế tự do (DNF)"
dnf_install_safe google-carlito-fonts google-crosextra-caladea-fonts \
  liberation-fonts-all dejavu-fonts-all google-noto-sans-fonts google-noto-serif-fonts cabextract

# ── Microsoft Core Fonts (Arial, Times New Roman, Courier New, Verdana, Georgia, Trebuchet,
# Comic Sans, Impact, Andale Mono, Webdings, Tahoma) ───────────────────────────────────────
# Tải thẳng các bộ cài gốc Microsoft cho phép phát hành lại (SourceForge: corefonts, mscorefonts2)
# vào thư mục font của BẠN — không cần sudo. KHÔNG dùng gói msttcore-fonts-installer: gói đó đóng theo
# định dạng RPM cũ, rpm của Fedora 44 từ chối ("DIGESTS NOT OK") nên dnf cài luôn thất bại.
# Mỗi file so SHA-256 cố định (lấy từ cabfiles.sha256sums của dự án mscorefonts2) trước khi giải nén.
# Bỏ qua bước này: CUPERTINO_MS_FONTS=0
MS_DIR="$HOME/.local/share/fonts/msttcore"
ms_fonts_ok() { [[ -s "$MS_DIR/times.ttf" && -s "$MS_DIR/arial.ttf" ]]; }
install_ms_fonts() {
  local tmp f url sum ok=0 bad=0
  tmp=$(mktemp -d); trap 'rm -rf "$tmp"' RETURN
  mkdir -p "$MS_DIR"
  # file  SHA-256  thư mục SourceForge
  while read -r f sum proj; do
    url="https://downloads.sourceforge.net/$proj/$f"
    for _ in 1 2 3; do   # SourceForge chuyển hướng qua mirror ngẫu nhiên, đôi khi mirror lỗi → thử lại
      if curl -fsSL --proto '=https' --proto-redir '=https' --tlsv1.2 --retry 2 --connect-timeout 15 \
           --max-time 300 -o "$tmp/$f" "$url" \
         && echo "$sum  $tmp/$f" | sha256sum -c --quiet - 2>/dev/null; then
        break
      fi
      rm -f "$tmp/$f"; sleep 2
    done
    if [[ ! -s "$tmp/$f" ]]; then
      echo "  ! $f: không tải được hoặc SHA-256 KHÔNG KHỚP — bỏ qua"; bad=$((bad + 1)); continue
    fi
    case "$f" in
      wd97vwr32.exe)   # Tahoma nằm trong viewer1.cab bên trong
        cabextract -q -L -F viewer1.cab -d "$tmp" "$tmp/$f" \
          && cabextract -q -L -F '*.ttf' -d "$MS_DIR" "$tmp/viewer1.cab" ;;
      *) cabextract -q -L -F '*.ttf' -d "$MS_DIR" "$tmp/$f" ;;
    esac && ok=$((ok + 1))
  done <<'LIST'
EUupdate.EXE 464dd2cd5f09f489f9ac86ea7790b7b8548fc4e46d9f889b68d2cdce47e09ea8 mscorefonts2
andale32.exe 0524fe42951adc3a7eb870e32f0920313c71f170c859b5f770d82b4ee111e970 corefonts
arialb32.exe a425f0ffb6a1a5ede5b979ed6177f4f4f4fdef6ae7c302a7b7720ef332fec0a8 corefonts
comic32.exe 9c6df3feefde26d4e41d4a4fe5db2a89f9123a772594d7f59afd062625cd204e corefonts
courie32.exe bb511d861655dde879ae552eb86b134d6fae67cb58502e6ff73ec5d9151f3384 corefonts
georgi32.exe 2c2c7dcda6606ea5cf08918fb7cd3f3359e9e84338dc690013f20cd42e930301 corefonts
impact32.exe 6061ef3b7401d9642f5dfdb5f2b376aa14663f6275e60a51207ad4facf2fccfb corefonts
webdin32.exe 64595b5abc1080fba8610c5c34fab5863408e806aafe84653ca8575bed17d75a corefonts
wd97vwr32.exe f61126a6d17b2d126a7f31b142504dce4934f7989c55f1c13c6477b3fe80b3d2 corefonts
LIST
  chmod 644 "$MS_DIR"/*.ttf 2>/dev/null || true
  echo "  $ok bộ font đã cài vào $MS_DIR$( ((bad)) && echo " ($bad lỗi)")"
}
if [[ "${CUPERTINO_MS_FONTS:-1}" != 0 ]] && ! ms_fonts_ok; then
  log "Microsoft Core Fonts (Arial, Times New Roman, Verdana, Georgia, Tahoma…)"
  if command -v cabextract >/dev/null; then install_ms_fonts
  else echo "  ! Thiếu cabextract (sudo dnf install cabextract) — bỏ qua Microsoft Core Fonts"; fi
fi

if [[ -n "${1:-}" ]]; then
  [[ -d "$1" ]] || { echo "Không có thư mục: $1"; exit 1; }
  log "Chép font từ $1"
  n=0
  while IFS= read -r -d '' f; do cp -n "$f" "$DEST/" && n=$((n + 1)); done \
    < <(find "$1" -maxdepth 2 -type f \( -iname '*.ttf' -o -iname '*.otf' -o -iname '*.ttc' \) -print0)
  echo "  $n file → $DEST"
fi

log "Cập nhật bộ nhớ đệm font"
fc-cache -f "$HOME/.local/share/fonts" >/dev/null
# ONLYOFFICE (Flatpak) cần quyền đọc thư mục font người dùng
command -v flatpak >/dev/null && flatpak info org.onlyoffice.desktopeditors >/dev/null 2>&1 \
  && flatpak override --user --filesystem=xdg-data/fonts:ro org.onlyoffice.desktopeditors || true
if [[ "${CUPERTINO_MS_FONTS:-1}" != 0 ]] && [[ "$(fc-match -f '%{family}' 'Times New Roman')" != *"Times New Roman"* ]]; then
  printf '\033[1;33m!\033[0m %s\n' "CHƯA có Times New Roman (mạng tới SourceForge lỗi?). Chạy lại: $0" >&2
  printf '\033[1;33m!\033[0m %s\n' "Văn bản vẫn giữ bố cục nhờ font thay thế Liberation Serif." >&2
fi
log "Xong. Tắt hẳn ONLYOFFICE (flatpak kill org.onlyoffice.desktopeditors) rồi mở lại để thấy font mới."
