#!/usr/bin/python3 -I
# Chỉ báo E/V trên Menu Bar: theo dõi bộ gõ fcitx5 và in "E" hoặc "V" mỗi khi đổi.
# Chạy suốt một tiến trình, hỏi fcitx5 qua D-Bus ngay trong tiến trình (vài micro giây mỗi lần),
# thay cho việc mỗi giây bật sh + pgrep + fcitx5-remote. fcitx5 không phát tín hiệu khi đổi
# bộ gõ nên vẫn phải hỏi định kỳ, nhưng không còn tạo tiến trình mới.
# Không bao giờ tự khởi động fcitx5 (NO_AUTO_START): trên bus dùng chung với phiên KDE/GNOME,
# đánh thức fcitx5 sẽ chiếm bộ gõ của phiên đó.
import sys

from gi.repository import Gio, GLib

POLL_MS = 400
bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
last = None


def call_fcitx(method, reply_type):
    r = bus.call_sync("org.fcitx.Fcitx5", "/controller", "org.fcitx.Fcitx.Controller1",
                      method, None, GLib.VariantType(reply_type),
                      Gio.DBusCallFlags.NO_AUTO_START, 500, None)
    return r.unpack()[0]


def current():
    try:
        state = call_fcitx("State", "(i)")
        # 0 = không có input context đang focus (desktop, app không dùng IME, khoảnh khắc chuyển cửa sổ):
        # giữ nguyên trạng thái E/V trước đó thay vì nhảy về "E".
        if state == 0:
            return last if last is not None else "E"
        if state == 1:
            return "E"
        name = call_fcitx("CurrentInputMethod", "(s)")
    except GLib.Error:
        return "E"   # fcitx5 chưa chạy / đang khởi động lại
    if name == "":
        return last if last is not None else "E"
    return "E" if name.startswith("keyboard") else "V"


def tick():
    global last
    v = current()
    if v != last:
        last = v
        try:
            print(v, flush=True)
        except BrokenPipeError:   # Quickshell đã thoát
            loop.quit()
            return False
    return True


loop = GLib.MainLoop()
tick()
GLib.timeout_add(POLL_MS, tick)
try:
    loop.run()
except KeyboardInterrupt:
    sys.exit(0)
