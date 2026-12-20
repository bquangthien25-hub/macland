-- Tự khởi chạy khi vào session Hyprland (tương đương exec-once).
-- Lưu ý: KHÔNG export biến IM (XMODIFIERS, QT_IM_MODULE…) vào systemd --user
-- để không ảnh hưởng ibus của GNOME. fcitx5 thừa hưởng env từ Hyprland.

hl.on("hyprland.start", function()
    -- Portal / D-Bus biết đây là Hyprland (chỉ các biến an toàn cho session khác).
    -- Rồi bật graphical-session.target (qua hyprland-macos-session.target) để
    -- xdg-desktop-portal chạy được: theme/dark mode/vị trí nút cho app, hộp thoại
    -- mở file, chia sẻ màn hình. Session "Hyprland" thường không tự bật target này.
    -- (hypr-appearance.sh trước: ghi giao diện macOS vào keyfile GSettings RIÊNG của
    --  Hyprland để portal-gtk đọc đúng ngay khi khởi động; restart portal-gtk phòng khi
    --  nó đã chạy từ trước với giá trị cũ.)
    hl.exec_cmd("sh -c '" .. DOTFILES .. "/scripts/hypr-appearance.sh; dbus-update-activation-environment --systemd WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE XDG_SESSION_CLASS HYPRLAND_INSTANCE_SIGNATURE GSK_RENDERER GSETTINGS_BACKEND && systemctl --user try-restart xdg-desktop-portal-gtk.service; systemctl --user start hyprland-macos-session.target'")

    hl.exec_cmd("hyprctl setcursor macOS 24")
    -- Tiếng khởi động (Cài đặt → Âm thanh) và app mặc định kiểu macOS cho thư mục/ảnh/PDF/văn bản
    -- (app cài sau như kitty, GIMP hay tự giành → bấm thư mục lại mở Terminal)
    hl.exec_cmd(DOTFILES .. "/scripts/startup-sound.sh")
    hl.exec_cmd(DOTFILES .. "/scripts/default-apps.sh fix")
    -- màn hình đăng nhập MacLand (nếu đã cài): giữ hình nền + ảnh đại diện khớp với máy
    hl.exec_cmd(DOTFILES .. "/scripts/greeter.sh sync -q")
    -- bộ gõ tiếng Việt. fcitx5 có bàn phím riêng (keyboard-us trong profile): máy bàn phím khác
    -- thì đổi theo kiểu bàn phím hệ thống trước khi chạy, không thì gõ sai ký tự.
    local kb = CUPERTINO_KB or { layout = "us", variant = "" }
    local fx = string.match(kb.layout, "^[%w_]+") or "us"
    local fv = string.match(kb.variant or "", "^[%w_]+")
    if fv then fx = fx .. "-" .. fv end
    if fx ~= "us" then
        hl.exec_cmd("sh -c 'p=\"$HOME/.config/fcitx5/profile\"; [ -f \"$p\" ] && sed -i -e \"s/^Default Layout=.*/Default Layout=" .. fx
            .. "/\" -e \"s/^Name=keyboard-.*/Name=keyboard-" .. fx .. "/\" \"$p\"; exec fcitx5 -d --replace'")
    else
        hl.exec_cmd("fcitx5 -d --replace")
    end
    -- Secret Service (keyring GNOME, đã mở khoá lúc đăng nhập qua PAM): VS Code, Chrome, GNOME
    -- Online Accounts… lưu mật khẩu ở đây. GNOME tự bật qua autostart OnlyShowIn=GNOME, Hyprland thì không.
    hl.exec_cmd("gnome-keyring-daemon --start --components=secrets")
    -- hộp thoại xác thực: hyprpolkitagent; nếu chưa cài được (COPR chưa build theo Qt mới)
    -- thì dùng mate-polkit (GTK, không phụ thuộc Qt) — xem scripts/install-system-packages.sh
    hl.exec_cmd("sh -c 'systemctl --user start hyprpolkitagent 2>/dev/null"
        .. " || exec /usr/libexec/polkit-mate-authentication-agent-1'")
    -- org.gnome.SessionManager tối giản: App Store "Cập nhật & Khởi động lại" (và app khác) gọi
    -- Reboot/Shutdown qua đây → systemd-logind. Không có thì App Store huỷ cập nhật, im lặng.
    hl.exec_cmd(DOTFILES .. "/scripts/session-manager.py")
    hl.exec_cmd("wl-paste --type text  --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")

    -- Giao diện macOS (Quickshell, Giai đoạn 3) — chỉ chạy khi đã có cấu hình.
    -- Menu Bar, Dock…: quickshell-session.sh tự chạy lại Quickshell nếu nó crash
    hl.exec_cmd(DOTFILES .. "/scripts/quickshell-session.sh")
    -- Fedora nâng Qt mà chưa build lại quickshell → báo, có nút "Build lại" (chờ Quickshell nhận thông báo)
    hl.exec_cmd("sh -c 'sleep 20; exec " .. DOTFILES .. "/scripts/quickshell-rebuild.sh notify'")
    -- có bản phát hành MacLand mới → thông báo, nút "Cập nhật…" mở app MacLand (1 phút sau khi đăng nhập, rồi 6 giờ/lần)
    hl.exec_cmd(DOTFILES .. "/scripts/macland-update.sh watch")
    -- Hình nền (hyprpaper, ảnh ở ~/.config/cupertino-plasma/wallpaper.conf) + idle/khoá màn hình (Giai đoạn 4).
    -- ensure-wallpaper.sh: tạo/sửa ~/.config/cupertino-plasma/wallpaper.conf nếu thiếu hoặc
    -- ảnh không còn, vì hyprpaper/hyprlock dừng hẳn khi file nguồn lỗi.
    hl.exec_cmd("sh -c '" .. DOTFILES .. "/scripts/ensure-wallpaper.sh; exec hyprpaper'")
    -- hypridle chạy với cấu hình sinh từ Cài đặt → Màn hình khoá (thời gian chờ), xem scripts/idle-config.sh
    hl.exec_cmd("sh -c '" .. DOTFILES .. "/scripts/idle-config.sh write && exec hypridle -c \"$HOME/.config/cupertino-plasma/hypridle.conf\" || exec hypridle'")
end)

-- Thoát Hyprland: tắt graphical-session.target để không rò sang phiên GNOME sau đó.
hl.on("hyprland.shutdown", function()
    os.execute("systemctl --user stop hyprland-macos-session.target graphical-session.target")
    -- GSETTINGS_BACKEND=keyfile chỉ dành cho Hyprland: gỡ khỏi môi trường systemd/D-Bus để app của
    -- phiên GNOME sau đó lại đọc dconf của GNOME
    os.execute("systemctl --user unset-environment GSETTINGS_BACKEND")
end)
