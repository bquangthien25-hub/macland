-- hyprbars: thanh tiêu đề với 3 nút Traffic Lights Đỏ–Vàng–Xanh ở góc TRÁI.
-- Gói: hyprland-plugin-hyprbars (COPR sdegler/hyprland) → /usr/lib64/hyprland/.
-- Mọi thứ được bọc điều kiện: nếu plugin thiếu / lệch ABI thì Hyprland vẫn chạy,
-- chỉ hiện thông báo. (Ở chế độ --verify-config plugin không được nạp → bỏ qua.)

-- Ưu tiên bản tự build khớp phiên bản Hyprland (scripts/build-hyprbars.sh →
-- ~/.local/lib/hyprland/), sau đó mới tới bản của gói hệ thống.
local PLUGIN_DIRS = { os.getenv("HOME") .. "/.local/lib/hyprland", "/usr/lib64/hyprland" }

local function notify(msg)
    hl.notification.create({ text = msg, timeout = 10000, color = "rgb(ff5f57)" })
end

local function load_plugin(name)
    for _, dir in ipairs(PLUGIN_DIRS) do
        local path = dir .. "/lib" .. name .. ".so"
        local f = io.open(path, "r")
        if f then
            f:close()
            local ok, err = pcall(hl.plugin.load, path)
            if ok and hl.plugin[name] ~= nil then return true end
            -- Lần đọc config ĐẦU TIÊN khi đăng nhập: load() thành công nhưng plugin chỉ
            -- đăng ký sau khi compositor khởi động xong, rồi Hyprland tự đọc lại config.
            -- Đó không phải lỗi → im lặng, và không thử nạp thêm bản ở thư mục khác.
            if ok then return false end
            -- Hay gặp nhất: "Version mismatch" khi gói plugin build cho bản Hyprland khác.
            notify(name .. ": không nạp được " .. path .. (err and (" — " .. tostring(err)) or "")
                .. ". Chạy cupertino-update (hoặc scripts/build-hyprbars.sh) để build lại")
        end
    end
    return false
end

-- Chế độ Sáng/Tối đang dùng (scripts/cupertino-appearance.sh ghi; mặc định Tối)
local function appearance_light()
    local f = io.open(os.getenv("HOME") .. "/.config/cupertino-plasma/appearance.applied", "r")
    if not f then return false end
    local m = f:read("*l"); f:close()
    return m == "light"
end
local LIGHT = appearance_light()

-- cupertino-minimize (plugins/cupertino-minimize, build cùng scripts/build-hyprbars.sh):
-- báo cho app GTK4/libadwaita rằng compositor hỗ trợ thu nhỏ → nút 🟡 sáng và bấm được
-- (Hyprland mặc định không báo, GTK vẽ nút này mờ/không bấm được), và TỰ NHẬN RA app nào tự vẽ
-- nút (tag cupertino_csd) → dùng bên dưới. Nạp trước hyprbars. Không có thì bỏ qua.
local AUTO_CSD = false
do
    local path = os.getenv("HOME") .. "/.local/lib/hyprland/libcupertino-minimize.so"
    local f = io.open(path, "r")
    if f then f:close(); AUTO_CSD = pcall(hl.plugin.load, path) end
end
CUPERTINO_AUTO_CSD = AUTO_CSD   -- conf/windowfx.lua (has_titlebar)

if load_plugin("hyprbars") and hl.plugin.hyprbars ~= nil then
    hl.config({
        plugin = {
            hyprbars = {
                bar_height                 = 30,
                bar_color                  = LIGHT and "rgba(ececeee6)" or "rgba(2a2a2cd9)", -- hơi trong để blur xuyên qua
                bar_blur                   = true,
                bar_title_enabled          = true,
                bar_text_size              = 11,
                bar_text_font              = "Inter",
                bar_text_weight            = "semibold",
                bar_text_align             = "center",
                bar_buttons_alignment      = "left",
                bar_padding                = 12,
                bar_button_padding         = 8,
                bar_part_of_window         = true,
                bar_precedence_over_border = true,
                icon_on_hover              = true,  -- ký hiệu ×−+ chỉ hiện khi rê chuột, như macOS
                inactive_button_color      = LIGHT and "rgba(c7c7ccff)" or "rgba(5a5a5eff)", -- nút xám khi cửa sổ không focus
                on_double_click            = [[hyprctl eval 'cupertino_zoom(hl.get_active_window())']],
            },
        },
    })

    -- Màu chữ tiêu đề (tên khoá có dấu chấm) — tách riêng để lỗi tên khoá không ảnh hưởng phần trên.
    pcall(hl.config, { plugin = { hyprbars = { ["col.text"] = LIGHT and "rgba(000000d9)" or "rgba(ffffffd9)" } } })

    -- ONLYOFFICE cũng KHÔNG nằm trong danh sách: scripts/onlyoffice-macos.sh luôn chạy nó với
    -- --system-title-bar (bỏ − ▢ × tự vẽ), nên nút 🔴🟡🟢 phải do hyprbars vẽ.
    -- VS Code / Cursor / Codium KHÔNG nằm trong danh sách: chúng chỉ vẽ nút kiểu Windows
    -- (hoặc không có nút khi titleBarStyle = native), nên dùng thanh hyprbars; install.sh
    -- đặt "window.titleBarStyle": "native" để không bị 2 thanh tiêu đề.
    -- Không vẽ thanh hyprbars cho app TỰ VẼ nút điều khiển (client-side decorations),
    -- nếu không mỗi cửa sổ có 2 bộ nút. Trên Wayland mọi app GTK3/GTK4 (theme WhiteSur
    -- đã có 🔴🟡🟢), Firefox, Chrome/Chromium/Brave, Electron, Telegram đều tự vẽ.
    -- hyprbars chỉ còn cho app không có nút: kitty/foot/Alacritty, Qt, Java (Burp, Ghidra),
    -- VirtualBox, Wireshark… Gặp app nào bị 2 bộ nút: thêm class (xem `hyprctl clients`) vào đây.
    local CSD_APPS = table.concat({
        "org\\.gnome\\..*", ".*[Nn]autilus.*", "gnome-.*", "org\\.freedesktop\\..*",
        -- chỉ Firefox (userChrome 🔴🟡🟢); Thunderbird dùng khung hệ thống
        -- (scripts/thunderbird-macos.sh) → cần thanh hyprbars, không được nằm đây
        "firefox.*", "org\\.mozilla\\.firefox.*",
        "google-chrome.*", "chrom(e|ium).*", "brave-browser.*",
        "org\\.telegram\\.desktop", ".*[Tt]elegram.*", "discord", "vesktop", "[Ss]lack", "obsidian",
        "[Ss]ignal", "zenity", "com\\.github\\..*",
        "io\\.github\\..*", "app\\.drey\\..*", "de\\.haeckerfelix\\..*", "page\\.tesk\\..*",
        "com\\.mattjakeman\\..*", "xdg-desktop-portal-gtk", "gtk.*", "simple-scan", "evince",
        "eog", "loupe", "baobab", "seahorse", "transmission-gtk", "satty",
        "com\\.usebottles\\..*", "it\\.mijorus\\..*", "org\\.fedoraproject\\..*",
        "org\\.quickshell",  -- System Settings của MacLand tự vẽ đèn giao thông
        -- KHÔNG thêm app GTK3 dùng thanh tiêu đề thường (không HeaderBar) như virt-manager,
        -- blueman-manager, nm-connection-editor: chúng xin compositor vẽ khung (server-side) nên
        -- không tự có nút nào — nằm đây là mất luôn 🔴🟡🟢. App tự vẽ nút được plugin
        -- cupertino-minimize tự nhận ra (tag cupertino_csd); danh sách này chỉ để chắc ăn.
    }, "|")
    -- Có plugin cupertino-minimize: nó hỏi chính app có tự vẽ khung không (đúng cho MỌI app, kể cả app
    -- tải về sau) → KHÔNG dùng danh sách đoán theo tên nữa; danh sách đoán sai là nguồn lỗi "app không
    -- có nút / có 2 bộ nút" (ONLYOFFICE, Thunderbird, virt-manager…). Chỉ giữ cửa sổ của MacLand.
    if AUTO_CSD then CSD_APPS = "org\\.quickshell" end
    hl.window_rule({ name = "hyprbars-skip-csd", match = { class = "^(" .. CSD_APPS .. ")$" }, ["hyprbars:no_bar"] = true })
    -- tooltip/popup của VirtualBox (conf/rules.lua: vbox-popups): chỉ tiêu đề rỗng / "VirtualBox";
    -- cửa sổ thật cùng class (wizard "New Virtual Machine", Preferences…) vẫn có thanh 🔴🟡🟢
    hl.window_rule({ name = "hyprbars-skip-vbox-popups", match = { class = "^(VirtualBox)$", title = "^(VirtualBox)?$" }, ["hyprbars:no_bar"] = true })
    -- menu/popup của cửa sổ máy ảo VirtualBox (conf/rules.lua: vbox-vm-popups)
    hl.window_rule({ name = "hyprbars-skip-vbox-vm-popups", match = { class = "^(VirtualBoxVM)$", title = "^(VirtualBoxVM)?$" }, ["hyprbars:no_bar"] = true })
    -- Tự động: plugin cupertino-minimize gắn tag "cupertino_csd" cho mọi cửa sổ Wayland
    -- KHÔNG xin compositor vẽ viền (tức app tự vẽ nút). Danh sách trên chỉ còn là dự phòng
    -- khi plugin chưa được build (AUTO_CSD = false).
    hl.window_rule({ name = "hyprbars-skip-tagged-csd", match = { tag = "cupertino_csd" }, ["hyprbars:no_bar"] = true })
    hl.window_rule({ name = "hyprbars-skip-popups", match = { tag = "cupertino_popup" }, ["hyprbars:no_bar"] = true })

    -- Thứ tự thêm nút: Đỏ → Vàng → Xanh (từ trái sang phải với alignment = left).
    hl.plugin.hyprbars.add_button({ -- Đỏ: đóng
        bg_color = "rgb(ff5f57)", fg_color = "rgb(4d0000)", size = 12, icon = "×",
        action   = [[hyprctl eval 'cupertino_close(hl.get_active_window())']],   -- conf/windowfx.lua
    })
    hl.plugin.hyprbars.add_button({ -- Vàng: thu nhỏ xuống Dock
        bg_color = "rgb(febc2e)", fg_color = "rgb(5a3d00)", size = 12, icon = "−",
        action   = [[hyprctl eval 'cupertino_minimize(hl.get_active_window())']],
    })
    hl.plugin.hyprbars.add_button({ -- Xanh: Zoom vừa vùng làm việc, vẫn thấy nút (toàn màn hình thật: Super+F)
        bg_color = "rgb(28c840)", fg_color = "rgb(003d00)", size = 12, icon = "+",
        action   = [[hyprctl eval 'cupertino_zoom(hl.get_active_window())']],
    })
end

