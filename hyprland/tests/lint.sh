#!/usr/bin/env bash
# Kiểm tra nhanh toàn bộ MacLand — chạy trên máy hoặc trong CI (.github/workflows/lint.yml):
#   bash hyprland/tests/lint.sh
# Thiếu công cụ nào thì bỏ qua bước đó (trong CI thì báo lỗi, để không "xanh" giả).
# Các bước:
#   1. Shell: bash -n (cú pháp) + ShellCheck mức error
#   2. Python: biên dịch được
#   3. Lua (cấu hình Hyprland, greeter): luac -p
#   4. QML: qmllint, CHỈ fail với lỗi nhóm [syntax…] (cú pháp, id trùng). Cảnh báo import/unqualified
#      là do CI không có module Quickshell → bỏ qua.
#   5. Tệp .desktop: desktop-file-validate
#   6. Mọi scripts/*.sh|py được cấu hình/QML/script gọi tới phải tồn tại
#   7. Kiểm thử logic JS (gjs hyprland/tests/*.test.js)
set -u
ROOT=$(cd "$(dirname "$(realpath "$0")")/../.." && pwd)
cd "$ROOT" || exit 2
CI=${CI:-}
fail=0; skipped=()
red() { printf '\033[31m%s\033[0m\n' "$*"; }
step() { printf '\n\033[1m── %s\033[0m\n' "$*"; }
bad() { red "  ✗ $*"; fail=1; }
need() {  # need <lệnh> <tên bước>: có thì 0; thiếu → bỏ qua (máy) / lỗi (CI)
  command -v "$1" >/dev/null && return 0
  if [[ -n $CI ]]; then bad "thiếu $1 — không chạy được bước $2"; else skipped+=("$2 (thiếu $1)"); fi
  return 1
}
files() { git ls-files -- "$@"; }

step "1. Shell"
mapfile -t SH < <(files '*.sh')
for f in "${SH[@]}"; do bash -n "$f" 2>&1 | sed 's/^/  /' | grep . && bad "$f: lỗi cú pháp"; done
echo "  ${#SH[@]} tệp .sh: bash -n xong"
if need shellcheck ShellCheck; then
  shellcheck -S error -x "${SH[@]}" || bad "ShellCheck báo lỗi"
fi

step "2. Python"
if need python3 Python; then
  mapfile -t PY < <(files '*.py')
  for f in "${PY[@]}"; do
    python3 -I -c 'import ast,sys; ast.parse(open(sys.argv[1], encoding="utf-8").read(), sys.argv[1])' "$f" || bad "$f"
  done
  echo "  ${#PY[@]} tệp .py"
fi

step "3. Lua"
LUAC=$(command -v luac || command -v luac5.4 || true)
if [[ -n $LUAC ]] || need luac Lua; then
  mapfile -t LUA < <(files '*.lua')
  for f in "${LUA[@]}"; do "$LUAC" -p "$f" || bad "$f"; done
  echo "  ${#LUA[@]} tệp .lua"
fi

step "4. QML (qmllint, chỉ lỗi cú pháp)"
QMLLINT=$(command -v qmllint-qt6 || command -v qmllint || ls /usr/lib64/qt6/bin/qmllint 2>/dev/null || true)
if [[ -n $QMLLINT ]] || need qmllint QML; then
  mapfile -t QML < <(files '*.qml')
  for f in "${QML[@]}"; do
    out=$("$QMLLINT" "$f" 2>&1 | grep -E '\[syntax[^]]*\]$')
    [[ -n $out ]] && { echo "$out" | sed 's/^/  /'; bad "$f"; }
  done
  echo "  ${#QML[@]} tệp .qml"
fi

step "5. Tệp .desktop"
if need desktop-file-validate desktop; then
  mapfile -t DESK < <(files '*.desktop')
  for f in "${DESK[@]}"; do
    # Setup.desktop dùng %k trong sh -c (hợp lệ khi chạy) — chỉ fail với "error:", bỏ qua hint
    out=$(desktop-file-validate --no-hints "$f" 2>&1 | grep -E 'error:')
    [[ -n $out ]] && { echo "$out" | sed 's/^/  /'; bad "$f"; }
  done
  echo "  ${#DESK[@]} tệp .desktop"
fi

step "6. Script được gọi tới phải tồn tại"
missing=$(grep -rhoE 'scripts/[A-Za-z0-9_.-]+\.(sh|py)' --include='*.lua' --include='*.qml' --include='*.sh' \
            --include='*.py' --include='*.desktop' --include='*.conf' hyprland setup.sh install.sh get.sh 2>/dev/null \
          | sort -u | while read -r s; do [[ -f hyprland/$s ]] || echo "$s"; done)
[[ -n $missing ]] && bad "không có: $(echo "$missing" | tr '\n' ' ')" || echo "  ok"

step "7. Kiểm thử JS (gjs)"
if need gjs "kiểm thử JS"; then
  for t in hyprland/tests/*.test.js; do gjs "$t" | sed 's/^/  /'; [[ ${PIPESTATUS[0]} -eq 0 ]] || bad "$t"; done
fi

echo
((${#skipped[@]})) && printf '  (bỏ qua: %s)\n' "${skipped[@]}"
if ((fail)); then red "Có lỗi."; exit 1; fi
printf '\033[32m%s\033[0m\n' "Tất cả kiểm tra đều qua."
