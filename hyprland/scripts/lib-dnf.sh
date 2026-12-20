# shellcheck shell=bash
# Cài gói DNF "chịu lỗi" — dùng chung cho mọi script cài đặt (source file này).
#
# Repo Fedora/COPR thỉnh thoảng hỏng tạm thời: một gói bị gỡ khỏi Fedora (vd polkit-gnome),
# hoặc gói chưa được build lại theo thư viện mới (vd fcitx5-qt6 đòi đúng qt6-qtbase 6.11.2 khi
# repo đã lên 6.11.3). Gọi `dnf install` thẳng thì MỘT gói lỗi làm hỏng CẢ giao dịch.
#
#   dnf_install_safe <gói>...
#     - bỏ qua gói không tồn tại (--skip-unavailable) và gói lỗi phụ thuộc (--skip-broken)
#     - lỗi mạng/metadata: làm mới metadata rồi thử lại một lần
#     - cuối cùng liệt kê gói còn thiếu và ghi vào danh sách chờ (PENDING_FILE);
#       `cupertino-update` sẽ tự cài lại khi repo Fedora đã sửa
#     - trả về 1 chỉ khi có gói trong CUPERTINO_REQUIRED (cách nhau bởi dấu cách) vẫn thiếu
#
#   dnf_retry_pending   cài lại các gói trong danh sách chờ (gọi từ cupertino-update)

PENDING_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/cupertino-plasma/pending-packages"

_dnf_log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
_dnf_warn() { printf '\033[1;33m!\033[0m %s\n' "$*" >&2; }

# Gói (hoặc "provides", vd tên file/thư viện) đã có trên máy chưa
_pkg_present() {
  [[ $1 == @* ]] && return 1   # nhóm gói: để dnf tự quyết
  rpm -q "$1" >/dev/null 2>&1 || rpm -q --whatprovides "$1" >/dev/null 2>&1
}

_pending_update() {   # $1 = danh sách gói còn thiếu (mỗi dòng một gói)
  mkdir -p "$(dirname "$PENDING_FILE")"
  local p all
  all=$( { cat "$PENDING_FILE" 2>/dev/null; printf '%s\n' "$1"; } | sort -u | sed '/^$/d')
  # chỉ giữ gói vẫn còn thiếu
  for p in $all; do _pkg_present "$p" || echo "$p"; done > "$PENDING_FILE.tmp"
  mv "$PENDING_FILE.tmp" "$PENDING_FILE"
  [[ -s $PENDING_FILE ]] || rm -f "$PENDING_FILE"
}

_dnf_run() {
  # allow_downgrade=0: không bao giờ hạ cấp gói đang có (vd cả bộ Qt) chỉ để vừa một gói phụ
  # build theo thư viện cũ — gói đó bị bỏ qua và vào danh sách chờ thay vào đó.
  local opts=(-y --skip-unavailable --skip-broken --setopt=allow_downgrade=0)
  sudo dnf install "${opts[@]}" "$@" && return 0
  _dnf_warn "dnf lỗi — làm mới metadata rồi thử lại"
  sudo dnf clean metadata >/dev/null 2>&1 || true
  sleep 3
  sudo dnf install "${opts[@]}" --refresh "$@" || _dnf_warn "dnf vẫn lỗi (mạng?)"
  return 0
}

dnf_install_safe() {
  local want=() p
  for p in "$@"; do _pkg_present "$p" || want+=("$p"); done
  if ((${#want[@]} == 0)); then _dnf_log "Mọi gói đã được cài"; _pending_update ""; return 0; fi

  # Gói BẮT BUỘC cài trước, trong giao dịch riêng: nếu cài chung, --skip-broken có thể hy sinh
  # chính gói bắt buộc để giữ gói phụ đang xung đột với nó (đã gặp trên Fedora 45: quickshell
  # cần Qt 6.12 nhưng hyprland-qt-support/qt6ct của COPR còn ghim Qt cũ → dnf bỏ quickshell).
  local req_want=() rest=() req r
  for p in "${want[@]}"; do
    req=0
    for r in ${CUPERTINO_REQUIRED:-}; do [[ $p == "$r" ]] && req=1; done
    if ((req)); then req_want+=("$p"); else rest+=("$p"); fi
  done
  if ((${#req_want[@]})); then _dnf_run "${req_want[@]}"; fi
  if ((${#rest[@]})); then _dnf_run "${rest[@]}"; fi

  local missing=()
  for p in "${want[@]}"; do _pkg_present "$p" || missing+=("$p"); done
  _pending_update "$(printf '%s\n' "${missing[@]}")"
  ((${#missing[@]} == 0)) && return 0

  _dnf_warn "Chưa cài được ${#missing[@]} gói (repo Fedora/COPR đang thiếu hoặc lỗi phụ thuộc):"
  printf '    %s\n' "${missing[@]}" >&2
  _dnf_warn "Đã ghi vào danh sách chờ — 'cupertino-update' sẽ tự cài lại khi repo được sửa."

  local req
  for req in ${CUPERTINO_REQUIRED:-}; do
    if printf '%s\n' "${missing[@]}" | grep -qx -- "$req"; then
      _dnf_warn "Thiếu gói BẮT BUỘC: $req"; return 1
    fi
  done
  return 0
}

dnf_retry_pending() {
  [[ -s $PENDING_FILE ]] || return 0
  local pkgs=() p
  while IFS= read -r p; do
    # gói đã bị gỡ hẳn khỏi mọi repo (vd polkit-gnome) thì thôi, không thử mãi
    if [[ -z $(dnf repoquery -q --whatprovides "$p" </dev/null 2>/dev/null) ]]; then
      _dnf_warn "Bỏ khỏi danh sách chờ: $p (không còn trong repo nào)"
    else pkgs+=("$p"); fi
  done < "$PENDING_FILE"
  rm -f "$PENDING_FILE"
  ((${#pkgs[@]})) || return 0
  _dnf_log "Thử cài lại các gói đang chờ: ${pkgs[*]}"
  dnf_install_safe "${pkgs[@]}" || true
}
