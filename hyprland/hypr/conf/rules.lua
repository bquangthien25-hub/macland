-- Window / layer rules: bộ gõ, VirtualBox, lab bảo mật, password manager.

local function rule(spec) return hl.window_rule(spec) end

-- ── Chung ───────────────────────────────────────────────────────────────────
-- Kiểu macOS: MỌI cửa sổ mở ra đều nổi tự do (không chia ô), 75% màn hình, ở giữa.
-- Đặt đầu tiên để các rule riêng bên dưới (size/center…) được ghi đè.
-- Muốn một cửa sổ xếp lát lại: Cmd+Shift+F.
-- Chỉ cửa sổ Wayland: popup/menu/tooltip của Wayland không phải "cửa sổ" nên không bao giờ dính rule.
-- App X11 (XWayland) thì khác: menu, tooltip, combo… của chúng là cửa sổ X11 riêng, và Hyprland không
-- cho rule biết loại cửa sổ X11 → nếu ép 75% thì mọi popup X11 thành khung trống khổng lồ (lỗi menu
-- VirtualBox). Vì vậy app X11 chỉ nổi, giữ cỡ & chỗ app tự chọn; cửa sổ chính mở ở góc màn hình được
-- đưa ra giữa trong conf/windowfx.lua.
rule({ name = "float-all", match = { class = ".*", xwayland = false }, float = true, size = "monitor_w*0.75 monitor_h*0.75", center = true })
rule({ name = "float-all-x11", match = { xwayland = true }, float = true })
-- Plugin cupertino-minimize đọc loại cửa sổ X11 app khai báo và gắn tag (không cần danh sách app):
--   cupertino_popup  : menu, tooltip, combo, gợi ý… → không viền/bóng/blur/bo góc, không cướp focus
--   cupertino_csd    : app X11 tự vẽ thanh tiêu đề (_MOTIF_WM_HINTS) → không thêm viền/bóng/blur của
--                      MacLand (app hay chừa lề bóng trong suốt quanh cửa sổ → khung mờ to, như ONLYOFFICE)
-- Các rule theo tên app bên dưới (VirtualBox, Java…) vẫn giữ để dùng khi plugin chưa được build.
rule({ name = "x11-popups", match = { tag = "cupertino_popup" },
    no_focus = true, no_initial_focus = true, no_blur = true, no_shadow = true, border_size = 0, rounding = 0 })
rule({ name = "x11-csd", match = { tag = "cupertino_csd", xwayland = true },
    no_blur = true, no_shadow = true, border_size = 0, rounding = 0 })
-- Yêu cầu maximize của app (nút 🟢 / nhấp đúp thanh tiêu đề tự vẽ) → Zoom kiểu macOS: conf/windowfx.lua
rule({ -- sửa lỗi kéo-thả XWayland
    name  = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})
-- Cửa sổ phụ XWayland KHÔNG tiêu đề (tooltip, menu, popup của app Qt/Java/Electron chạy X11) bị
-- "float-all" ở trên phóng thành 75% màn hình → khung trống khổng lồ, nháy, cướp focus. Giữ đúng cỡ
-- và chỗ app yêu cầu, không focus khi mở, không blur/bóng (cùng cách đã làm cho VirtualBox bên dưới).
rule({ name = "xwayland-untitled", match = { xwayland = true, title = "^$" },
    float = true, size = "window_w window_h", center = false,
    no_initial_focus = true, no_blur = true, no_shadow = true })
-- Hộp thoại (modal): giữ cỡ app yêu cầu thay vì 75% màn hình của "float-all"
rule({ name = "dialogs-float", match = { modal = true }, float = true, center = true, size = "window_w window_h" })
-- Hộp thoại zenity/kdialog (trình cài MacLand setup.sh…): giữ đúng cỡ app yêu cầu,
-- không phóng lên 75% màn hình như cửa sổ thường.
-- Quick Look (Sushi, bấm Space trong Finder/Nautilus): cỡ theo nội dung, giữa màn hình, nổi trên cùng
rule({ name = "quick-look", match = { class = "^org\\.gnome\\.NautilusPreviewer$" },
    float = true, center = true, size = "window_w window_h" })
rule({ name = "script-dialogs", match = { class = "^(zenity|org\\.kde\\.kdialog.*)$" },
    float = true, center = true, size = "window_w window_h" })
rule({
    name  = "common-dialogs",
    match = { title = "^(Open File|Open Folder|Save As|Save File|File Upload|Choose Files?|Select a File|Properties|Preferences)(.*)$" },
    float = true, center = true, size = "monitor_w*0.6 monitor_h*0.7",
})
-- Tiện ích hệ thống nhỏ (âm thanh, Bluetooth, mạng): cửa sổ vừa phải, không 75% màn hình
rule({ name = "system-utilities",
    match = { class = "^(org\\.pulseaudio\\.pavucontrol|pavucontrol|blueman-manager|\\.?blueman-manager-wrapped|nm-connection-editor)$" },
    float = true, center = true, size = "monitor_w*0.6 monitor_h*0.7" })
-- ONLYOFFICE (X11) tự vẽ viền + bóng trong suốt quanh cửa sổ: blur/bóng/viền của Hyprland phủ lên vùng đó
-- thành một khung mờ tối to hơn cửa sổ thật.
rule({ name = "onlyoffice", match = { class = "^(ONLYOFFICE|DesktopEditors)$" },
    no_blur = true, no_shadow = true, border_size = 0, rounding = 0 })
rule({ name = "polkit", match = { class = "^(hyprpolkitagent|org.hyprland.hyprpolkitagent|polkit-gnome-authentication-agent-1|polkit-mate-authentication-agent-1)$" },
    float = true, center = true, stay_focused = true })
rule({ name = "pip", match = { title = "^(Picture-in-Picture|Picture in picture)$" },
    float = true, pin = true, keep_aspect_ratio = true })

-- ── Bộ gõ tiếng Việt fcitx5 ────────────────────────────────────────────────
-- Cửa sổ cấu hình/ứng viên của fcitx5: nổi, không blur, không cướp focus.
-- (Popup ứng viên trên Wayland là input-method surface → đã tắt blur bằng
--  decoration.blur.input_methods = false trong look.lua.)
rule({ name = "fcitx5", match = { class = "^(org.fcitx.*|fcitx.*|Fcitx5.*)$" },
    float = true, no_blur = true, no_shadow = true, no_initial_focus = true })
rule({ name = "fcitx5-config", match = { class = "^(org.fcitx.fcitx5-config-qt|fcitx5-config-qt)$" },
    float = true, center = true, size = "900 650" })

-- ── VirtualBox ──────────────────────────────────────────────────────────────
-- Mở trên Desktop đang dùng như mọi app (trước đây ép sang Space 4 → Hyprland tự tạo Desktop mới).
-- Tooltip / menu / popup của VirtualBox (Qt qua XWayland, class "VirtualBox") bị Hyprland quản lý như
-- cửa sổ thường → "float-all" phóng nó thành 75% màn hình ở giữa: rê chuột lên tab Details/Snapshots…
-- là một khung vàng to chớp liên tục. Giữ đúng cỡ & chỗ app yêu cầu, không focus, không trang trí.
-- CHỈ bắt tiêu đề rỗng / "VirtualBox" (popup): cửa sổ thật của VirtualBox cũng mang class "VirtualBox"
-- (wizard "New Virtual Machine", Preferences…) — bắt cả chúng thì no_focus làm wizard không nhận
-- focus/gõ phím được, bấm vào là Manager nhảy lên đè. Popup X11 thật plugin cupertino-minimize còn tự
-- gắn tag cupertino_popup (rule "x11-popups"), rule này chỉ là dự phòng khi plugin chưa build.
rule({ name = "vbox-popups", match = { class = "^(VirtualBox)$", title = "^(VirtualBox)?$", xwayland = true },
    size = "window_w window_h", center = false, no_focus = true, no_initial_focus = true,
    no_shadow = true, no_blur = true, border_size = 0, rounding = 0 })  -- không thanh hyprbars: conf/plugins.lua
-- Menu / popup của cửa sổ MÁY ẢO (Input, Devices, View…): class "VirtualBoxVM", tiêu đề cũng là
-- "VirtualBoxVM" (không rỗng) nên lọt qua "xwayland-untitled" → bị phóng thành 75% màn hình, một khung
-- trắng to đè lên máy ảo. Chỉ bắt tiêu đề rỗng/"VirtualBoxVM" để không đụng cửa sổ máy ảo thật
-- (VirtualBox bản cũ đặt class "VirtualBoxVM" cho cả cửa sổ chính, nhưng tiêu đề là tên máy ảo).
rule({ name = "vbox-vm-popups", match = { class = "^(VirtualBoxVM)$", title = "^(VirtualBoxVM)?$", xwayland = true },
    float = true, size = "window_w window_h", center = false, no_focus = true, no_initial_focus = true,
    no_shadow = true, no_blur = true, border_size = 0, rounding = 0 })
-- Cửa sổ máy ảo: không bo/viền để không cắt màn hình guest. KHÔNG khoá tỉ lệ khung hình: VirtualBox
-- (có Guest Additions) tự đổi độ phân giải guest theo cỡ cửa sổ; khoá tỉ lệ thì nút 🟢 / kéo giãn chỉ
-- phóng theo tỉ lệ cũ (cửa sổ 800×742 hẹp giữa màn hình) và guest không bao giờ được đổi cỡ.
rule({ name = "vbox-vm", match = { class = "^(VirtualBox Machine|VirtualBoxVM)$" },
    rounding = 0, border_size = 0 })
-- Hộp thoại con: Settings, Preferences, Media Manager, wizard…
rule({ name = "vbox-dialogs",
    match = { class = "^([Vv]irtual[Bb]ox.*)$", title = "^(.*(Settings|Preferences|Media Manager|Network Manager|Cloud Profile|Export|Import|Clone|Create Virtual|New Virtual|Session Information|Log Viewer|Global Tools).*)$" },
    float = true, center = true })

-- ── Lab bảo mật ─────────────────────────────────────────────────────────────
-- Burp, ZAP, Ghidra, Cutter, Wireshark mở trên Desktop đang dùng (trước đây ép sang Space 3 →
-- Hyprland tự tạo Desktop mới).

-- Java Swing (Burp/ZAP/Ghidra): cửa sổ phụ (title rỗng / win<N> / dialog) thả nổi.
local JAVA = "^(burp-StartBurp|install4j-burp-StartBurp|BurpSuite.*|org-zaproxy-zap-ZAP|OWASP ZAP|ghidra-Ghidra|Ghidra)$"
rule({ name = "java-popups", match = { class = JAVA, title = "^(win[0-9]+|)$" }, float = true })
rule({ name = "ghidra-subwindows",
    match = { class = "^(ghidra-Ghidra|Ghidra)$", title = "negative:^(Ghidra:.*|CodeBrowser.*|Ghidra)$" },
    float = true, center = true })
rule({ name = "burp-dialogs",
    match = { class = "^(burp-StartBurp|install4j-burp-StartBurp|BurpSuite.*)$", title = "negative:^(Burp Suite.*|win[0-9]+|)$" },
    float = true, center = true })

-- Wireshark: Follow TCP/UDP/TLS/HTTP Stream, Capture Options, Statistics… nổi.
rule({ name = "wireshark-dialogs",
    match = { class = "^(org.wireshark.Wireshark|[Ww]ireshark)$",
              title = "^(.*(Follow (TCP|UDP|TLS|HTTP|HTTP2|QUIC|SIP) Stream|Capture Options|Capture Interfaces|Statistics|Conversations|Endpoints|Expert Information|Preferences|Coloring Rules|Display Filter).*)$" },
    float = true, center = true, size = "1100 750" })

-- ── Bảo mật chia sẻ màn hình ────────────────────────────────────────────────
-- Password manager bị che đen khỏi OBS/Zoom/Discord/screencopy.
rule({ name = "no-screenshare-passwords",
    match = { class = "^(org.keepassxc.KeePassXC|KeePassXC|keepassxc|Bitwarden|bitwarden|com.bitwarden.desktop)$" },
    no_screen_share = true })

-- ── Layer rules (Quickshell / fuzzel) ──────────────────────────────────────
-- Giai đoạn 3: đặt WlrLayershell.namespace của Quickshell bắt đầu bằng "quickshell"
-- (vd. "quickshell:bar", "quickshell:dock") để nhận blur Frosted Glass.
hl.layer_rule({ name = "qs-blur", match = { namespace = "^(quickshell.*)$" }, blur = true, blur_popups = true, ignore_alpha = 0.2 })
hl.layer_rule({ name = "fuzzel-blur", match = { namespace = "^(launcher|fuzzel)$" }, blur = true, ignore_alpha = 0.2, animation = "popin 90%" })
hl.layer_rule({ name = "notif-blur", match = { namespace = "^(notifications)$" }, blur = true, ignore_alpha = 0.2 })
hl.layer_rule({ name = "selection-noanim", match = { namespace = "^(selection|hyprpicker)$" }, no_anim = true })
-- Lớp phủ Genie (thu nhỏ / khôi phục) phải hiện NGAY: nó thay cửa sổ thật trên màn hình. Có hiệu
-- ứng mờ dần của layersIn thì trong ~200 ms đầu lớp phủ còn trong suốt trong khi cửa sổ thật đã
-- bị giấu → thấy cửa sổ phía sau (thường tối) nháy lên chỗ cửa sổ. Không blur (khung toàn màn hình).
hl.layer_rule({ name = "genie-noanim", match = { namespace = "^(quickshell:genie)$" }, no_anim = true, blur = false })

-- ── Nút thu nhỏ (🟡) của app ────────────────────────────────────────────────
-- App (Chrome, Firefox, GTK4, Electron, Qt…) bấm nút 🟡 tự vẽ → xdg set_minimized. Hyprland 0.57
-- bỏ qua yêu cầu này (app ngừng vẽ, "đơ"); plugin cupertino-minimize biến nó thành sự kiện dưới
-- đây (XWayland thì Hyprland phát sẵn). Cùng một đường với 🟡 hyprbars và Super+H/M/↓.
hl.on("window.minimize", function(win, minimize)
    if win == nil or minimize == false then return end
    cupertino_minimize(win)   -- conf/windowfx.lua
end)
