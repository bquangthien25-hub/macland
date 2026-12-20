#!/usr/bin/env python3
"""VS Code / VSCodium / Cursor lưu mật khẩu (đăng nhập GitHub, Settings Sync…) vào keyring của
GNOME trong Hyprland.

Electron chỉ tự nhận keyring khi XDG_CURRENT_DESKTOP là GNOME/KDE…; với "Hyprland" nó hiện hộp
thoại "An OS keyring couldn't be identified" rồi rơi về "basic" (mã hoá yếu, khoá nằm ngay trên
đĩa). Script đặt "password-store": "gnome-libsecret" trong argv.json — chỉ khi chưa đặt hoặc đang
là "basic"; giữ nguyên chú thích và các dòng khác. Secret Service do hypr/conf/autostart.lua bật.

Lưu ý: dữ liệu đã lưu kiểu "basic" không chuyển sang được → VS Code có thể hỏi đăng nhập lại
GitHub/tài khoản một lần."""
import json, os, re, sys

KEY, VALUE = "password-store", "gnome-libsecret"
dry = "--dry-run" in sys.argv
home = os.path.expanduser("~")

def strip_jsonc(t):
    t = re.sub(r'("(?:\\.|[^"\\])*")|//[^\n]*|/\*.*?\*/', lambda m: m.group(1) or "", t, flags=re.S)
    return re.sub(r",(\s*[}\]])", r"\1", t)

for app, d in (("VS Code", ".vscode"), ("VSCodium", ".vscode-oss"), ("Cursor", ".cursor"),
               ("VS Code (Flatpak)", ".var/app/com.visualstudio.code/data/vscode"),
               ("VSCodium (Flatpak)", ".var/app/com.vscodium.codium/data/codium")):
    d = os.path.join(home, d)
    if not os.path.isdir(d):
        continue
    p = os.path.join(d, "argv.json")
    text = open(p, encoding="utf-8").read() if os.path.exists(p) else "{\n}\n"
    try:
        data = json.loads(strip_jsonc(text) or "{}")
    except ValueError:
        print(f"  ! {p}: không đọc được JSON, bỏ qua (tự thêm \"{KEY}\": \"{VALUE}\")")
        continue
    cur = data.get(KEY)
    if cur == VALUE:
        print(f"  ✓ {app}: đã dùng keyring ({VALUE})")
        continue
    if cur not in (None, "basic"):
        print(f"  ✓ {app}: {KEY} = {cur!r} (người dùng tự đặt), giữ nguyên")
        continue
    if cur == "basic":
        # thay giá trị tại chỗ (bỏ qua dòng chú thích)
        new, n = re.subn(r'^(\s*"password-store"\s*:\s*)"basic"', rf'\1"{VALUE}"', text, count=1, flags=re.M)
        if n == 0:
            print(f"  ! {p}: không tìm thấy dòng \"{KEY}\" để sửa, bỏ qua")
            continue
    else:
        i = text.find("{")
        if i < 0:
            continue
        line = f'\n\t"{KEY}": "{VALUE}"' + ("" if not data else ",")
        new = text[: i + 1] + line + text[i + 1 :]
    if dry:
        print(f"    [dry-run] {p}: {KEY} = {VALUE}")
        continue
    open(p, "w", encoding="utf-8").write(new)
    print(f"  ✓ {app}: {KEY} = {VALUE} (lưu mật khẩu vào keyring GNOME; khởi động lại {app})")
