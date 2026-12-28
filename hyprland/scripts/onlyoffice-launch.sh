#!/bin/sh
# Mở ONLYOFFICE (lệnh thật nằm sau, trong "$@" — scripts/onlyoffice-macos.sh chèn script này vào
# đầu mọi dòng Exec của tệp .desktop).
#
# ONLYOFFICE chỉ cho một tiến trình: mở lần hai thì nó chuyển yêu cầu cho tiến trình đang chạy rồi
# thoát ngay. Nhưng đóng cửa sổ xong, tiến trình cũ còn sống thêm vài giây (hay kèm crash lúc thoát
# trong libascdocumentscore + ghi coredump). Bấm Dock/Launchpad trong lúc đó → yêu cầu gửi cho tiến
# trình sắp chết → Dock nhảy mà không có cửa sổ nào.
#
# Nên: kiểm tra TRƯỚC xem có tiến trình cũ không còn cửa sổ hay không. Chỉ tự mở lại đúng 1 lần khi
# có tiến trình cũ không cửa sổ, lệnh mới thoát nhanh (< 4 s) và vẫn không có cửa sổ nào xuất hiện
# — tránh tình huống người dùng tự đóng app lại bị script tưởng lỗi mà mở lại lần nữa.
[ $# -gt 0 ] || exit 2
command -v hyprctl >/dev/null || exec "$@"   # ngoài Hyprland: không biết cửa sổ → chạy thẳng

log() { [ -n "${CUPERTINO_DEBUG:-}" ] && echo "onlyoffice-launch: $*" >&2; return 0; }
has_window() {
    hyprctl clients -j 2>/dev/null | grep -qiE '"(initial)?class"[[:space:]]*:[[:space:]]*"[^"]*(onlyoffice|desktopeditors)[^"]*"'
}
alive() {
    pgrep -x DesktopEditors >/dev/null 2>&1 ||
        { command -v flatpak >/dev/null 2>&1 && flatpak ps --columns=application 2>/dev/null | grep -qx 'org\.onlyoffice\.desktopeditors'; }
}

pre_alive=0
if alive && ! has_window; then
    pre_alive=1
fi

"$@" &
pid=$!
i=0
while [ $i -lt 40 ]; do                      # tối đa 20 s
    has_window && { log "có cửa sổ"; exit 0; }
    kill -0 "$pid" 2>/dev/null || break      # lệnh đã thoát mà chưa có cửa sổ
    sleep 0.5; i=$((i + 1))
done
kill -0 "$pid" 2>/dev/null && { log "đang khởi động"; exit 0; }   # vẫn đang khởi động → để yên
[ "$pre_alive" -eq 1 ] || { log "không có tiến trình cũ → không tự mở lại"; exit 0; }
[ "$i" -lt 8 ] || { log "lệnh chạy đủ lâu → người dùng đã đóng app, không mở lại"; exit 0; }
sleep 1; has_window && exit 0                # tiến trình kia mở cửa sổ hơi chậm
log "tiến trình cũ không cửa sổ nuốt lệnh mở → dọn rồi mở lại"

i=0
while alive && [ $i -lt 10 ]; do sleep 0.5; i=$((i + 1)); done
if alive; then
    flatpak kill org.onlyoffice.desktopeditors 2>/dev/null
    pkill -x DesktopEditors 2>/dev/null
    sleep 1
fi
exec "$@"
