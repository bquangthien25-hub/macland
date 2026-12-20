#!/bin/sh
# Máy ảo VirtualBox mở ra phủ kín màn hình (conf/windowfx.lua) nhưng Windows/Linux trong máy ảo khôi phục
# độ phân giải lần trước khi Guest Additions khởi động xong — VirtualBox chỉ báo cỡ mới khi cửa sổ ĐỔI cỡ.
# Script đợi Guest Additions sẵn sàng (run level 3 = đã vào màn hình chính) rồi "nhích" cửa sổ 1px và
# trả lại, để VirtualBox gửi đúng cỡ cửa sổ cho máy ảo.
#
# Trong lúc đó (và mãi, nếu máy ảo KHÔNG có Guest Additions) script canh cửa sổ: mỗi lần guest đổi độ
# phân giải, VirtualBox tự co cửa sổ theo guest và tự "đặt cho vừa màn hình" theo X11 — X11 không biết có
# Menu Bar nên cửa sổ bị đẩy lên (0,0), nằm dưới Menu Bar, thanh 🔴🟡🟢 của hyprbars ra ngoài màn hình.
# Script kéo nó về lại vùng làm việc. Máy ảo chưa có Guest Additions: báo một lần cách cài.
#   vbox-fit.sh <địa chỉ cửa sổ 0x…> <tên máy ảo>
addr=$1 vm=$2
case "$addr" in 0x*) ;; *) exit 1 ;; esac
[ -n "$vm" ] || exit 1
command -v VBoxManage >/dev/null || exit 0
TITLEBAR=30   # = TITLEBAR trong conf/windowfx.lua (hyprbars vẽ phía trên cửa sổ)

# In "gone" (cửa sổ đã đóng), "ok", hoặc "fix W H X Y" (cỡ/chỗ để đưa cửa sổ về trong vùng làm việc)
check() {
    { hyprctl clients -j; echo; hyprctl monitors -j; } | python3 -c '
import json, sys
addr, tb = sys.argv[1], int(sys.argv[2])
dec = json.JSONDecoder(); s = sys.stdin.read().strip()
clients, i = dec.raw_decode(s); mons = dec.raw_decode(s[i:].lstrip())[0]
c = next((c for c in clients if c["address"] == addr), None)
if c is None: print("gone"); sys.exit()
m = next((m for m in mons if m["id"] == c["monitor"]), None)
if m is None or not c["floating"] or c["fullscreen"]: print("ok"); sys.exit()
sc = m["scale"] or 1; r = m["reserved"]     # [trái, trên, phải, dưới]
L, T = m["x"] + r[0], m["y"] + r[1] + tb
R, B = m["x"] + m["width"] / sc - r[2], m["y"] + m["height"] / sc - r[3]
(x, y), (w, h) = c["at"], c["size"]
if x >= L - 1 and y >= T - 1 and x + w <= R + 1 and y + h <= B + 1: print("ok"); sys.exit()
w, h = min(w, R - L), min(h, B - T)
x = min(max(x, L), R - w); y = min(max(y, T), B - h)
print("fix", *(int(round(v)) for v in (w, h, x, y)))' "$addr" "$TITLEBAR" 2>/dev/null
}

ga() { VBoxManage showvminfo "$vm" --machinereadable 2>/dev/null | sed -n 's/^GuestAdditionsRunLevel=//p'; }

i=0 fixed=0 told=0
while :; do
    set -- $(check)
    case "$1" in
        gone|"") exit 0 ;;
        fix)
            hyprctl eval "hl.dispatch(hl.dsp.window.resize({ x = $2, y = $3, window = 'address:$addr' }))" >/dev/null
            hyprctl eval "hl.dispatch(hl.dsp.window.move({ x = $4, y = $5, window = 'address:$addr' }))" >/dev/null
            fixed=1 ;;
    esac
    # đến lượt hỏi Guest Additions: 3 s/lần trong 6 phút đầu, sau đó 15 s/lần (VBoxManage khá nặng)
    if [ $i -lt 120 ] || [ $((i % 5)) -eq 0 ]; then
        lvl=$(ga)
        case "$lvl" in
            3) break ;;
            "") exit 0 ;;               # máy ảo đã tắt / không tìm thấy
        esac
        # ~2 phút mà guest vẫn chưa có Guest Additions và cửa sổ đã bị VirtualBox đẩy lệch → báo cách cài
        if [ $told = 0 ] && [ $fixed = 1 ] && [ $i -ge 40 ] && command -v notify-send >/dev/null; then
            notify-send -a VirtualBox -i virtualbox "Máy ảo “$vm” chưa có Guest Additions" \
                "Màn hình máy ảo sẽ không tự vừa cửa sổ. Trong cửa sổ máy ảo: Devices → Insert Guest Additions CD image…, rồi chạy VBoxWindowsAdditions (Windows) hoặc VBoxLinuxAdditions.run (Linux) trong máy ảo và khởi động lại nó."
            told=1
        fi
    fi
    i=$((i + 1)); sleep 3
done

sleep 3                             # driver màn hình của máy ảo nhận cỡ sau khi đăng nhập xong
set -- $(check)
case "$1" in
    gone|"") exit 0 ;;
    fix)
        hyprctl eval "hl.dispatch(hl.dsp.window.resize({ x = $2, y = $3, window = 'address:$addr' }))" >/dev/null
        hyprctl eval "hl.dispatch(hl.dsp.window.move({ x = $4, y = $5, window = 'address:$addr' }))" >/dev/null
        exit 0 ;;                   # đổi cỡ thật → VirtualBox đã gửi cỡ mới cho guest
esac
geo=$(hyprctl clients -j | python3 -c '
import json, sys
for c in json.load(sys.stdin):
    if c["address"] == sys.argv[1]:
        print(c["size"][0], c["size"][1])' "$addr") || exit 0
[ -n "$geo" ] || exit 0
set -- $geo
w=$1 h=$2
hyprctl eval "hl.dispatch(hl.dsp.window.resize({ x = $((w - 1)), y = $h, window = 'address:$addr' }))" >/dev/null
sleep 0.4
hyprctl eval "hl.dispatch(hl.dsp.window.resize({ x = $w, y = $h, window = 'address:$addr' }))" >/dev/null
