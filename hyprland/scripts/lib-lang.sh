# Ngôn ngữ cho thông báo / hộp thoại của script, khớp với giao diện (quickshell/services/Tr.qml):
# Cài đặt → Chung → Ngôn ngữ (shell.json "lang"), không chọn thì theo LC_ALL / LC_MESSAGES / LANG.
#   . lib-lang.sh;  notify-send "$(t "Screenshot taken" "Đã chụp màn hình")"
macland_lang() {
  local l
  l=$(sed -n 's/.*"lang"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' \
        "${XDG_CONFIG_HOME:-$HOME/.config}/cupertino-plasma/shell.json" 2>/dev/null | head -1) || true
  [[ -z $l || $l == auto ]] && l=${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}
  printf '%s' "${l:0:2}" | tr '[:upper:]' '[:lower:]'
}
MACLAND_VI=0; [[ $(macland_lang) == vi ]] && MACLAND_VI=1
t() { if ((MACLAND_VI)); then printf '%s' "$2"; else printf '%s' "$1"; fi; }
