#!/usr/bin/env python3
"""Đặt "window.titleBarStyle": "native" cho VS Code / Cursor / VSCodium (nếu người dùng
chưa tự đặt). Khi đó app không vẽ thanh tiêu đề + nút kiểu Windows nữa, và Hyprland
(hyprbars) vẽ thanh 🔴🟡🟢 kiểu macOS. Giữ nguyên chú thích và định dạng file settings.json
(chỉ chèn một dòng sau dấu "{" đầu tiên)."""
import json, os, re, sys

KEY = "window.titleBarStyle"
dry = "--dry-run" in sys.argv
cfg = os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config")

def strip_jsonc(t):
    t = re.sub(r'("(?:\\.|[^"\\])*")|//[^\n]*|/\*.*?\*/', lambda m: m.group(1) or "", t, flags=re.S)
    return re.sub(r",(\s*[}\]])", r"\1", t)

FLATPAK = os.path.expanduser("~/.var/app")
DIRS = [(app, os.path.join(cfg, app, "User")) for app in ("Code", "Cursor", "VSCodium", "Code - OSS")] + [
    ("Code (Flatpak)", os.path.join(FLATPAK, "com.visualstudio.code", "config", "Code", "User")),
    ("VSCodium (Flatpak)", os.path.join(FLATPAK, "com.vscodium.codium", "config", "VSCodium", "User")),
]
DIRS = list({os.path.realpath(d): (app, d) for app, d in reversed(DIRS)}.values())[::-1]  # bỏ trùng
for app, d in DIRS:
    if not os.path.isdir(os.path.dirname(d)):
        continue
    p = os.path.join(d, "settings.json")
    text = open(p, encoding="utf-8").read() if os.path.exists(p) else "{}\n"
    try:
        data = json.loads(strip_jsonc(text) or "{}")
    except ValueError:
        print(f"  ! {p}: không đọc được JSON, bỏ qua (tự thêm \"{KEY}\": \"native\")")
        continue
    if KEY in data:
        print(f"  ✓ {app}: đã có {KEY} = {data[KEY]!r}, giữ nguyên")
        continue
    i = text.find("{")
    if i < 0:
        continue
    empty = not data
    line = f'\n    "{KEY}": "native"' + ("" if empty else ",")
    new = text[: i + 1] + line + text[i + 1 :]
    if dry:
        print(f"    [dry-run] {p}: thêm {KEY} = native")
        continue
    os.makedirs(d, exist_ok=True)
    open(p, "w", encoding="utf-8").write(new)
    print(f"  ✓ {app}: {KEY} = native (thanh 🔴🟡🟢 do Hyprland vẽ)")
