#!/usr/bin/env bash
# Thunderbird: luôn dùng khung cửa sổ hệ thống → chỉ một bộ nút 🔴🟡🟢 (do hyprbars vẽ).
# Thunderbird có thể tự vẽ thanh tiêu đề (Tuỳ biến → bỏ "Thanh tiêu đề"): khi đó nó vẽ − ▢ × riêng,
# chồng lên thanh 🔴🟡🟢 của Hyprland thành hai bộ nút. Ghim mail.tabs.drawInTitlebar = false trong
# user.js của mọi profile (bản RPM và Flatpak). Chạy mỗi lần đăng nhập (scripts/hypr-appearance.sh)
# để profile mới cũng được áp dụng. Chỉ thêm một khối có đánh dấu, không đụng phần người dùng viết.
# Gỡ: xoá các dòng "cupertino-plasma" trong user.js (uninstall.sh làm việc này).
set -u
PREFS='// cupertino-plasma: khung cửa sổ hệ thống → một bộ nút 🔴🟡🟢 (scripts/thunderbird-macos.sh)
user_pref("mail.tabs.drawInTitlebar", false); // cupertino-plasma'

n=0
for root in "$HOME/.thunderbird" \
            "$HOME/.var/app/org.mozilla.thunderbird_esr/.thunderbird" \
            "$HOME/.var/app/org.mozilla.Thunderbird/.thunderbird" \
            "$HOME/.var/app/net.thunderbird.Thunderbird/.thunderbird"; do
  [[ -f "$root/profiles.ini" ]] || continue
  for prof in "$root"/*/; do
    [[ -f "$prof/prefs.js" || -f "$prof/times.json" ]] || continue
    js="$prof/user.js"
    grep -q "cupertino-plasma" "$js" 2>/dev/null || printf '%s\n' "$PREFS" >> "$js"
    n=$((n + 1))
  done
done
echo "thunderbird-macos: $n profile"
