-- Biến môi trường CHỈ cho session Hyprland.
-- Nguồn duy nhất: ~/.local/share/cupertino-plasma/hyprland/environment.d/envvars.conf (KEY=VALUE).
-- File đó cố ý KHÔNG được symlink vào ~/.config/environment.d/ để không làm
-- hỏng ibus của GNOME — ở đây ta tự đọc và gọi hl.env() cho từng dòng.

local function load_env(path, required)
    local f = io.open(path, "r")
    if f then
        for line in f:lines() do
            local key, value = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
            if key then hl.env(key, value) end
        end
        f:close()
    elseif required then
        hl.notification.create({ text = "Không đọc được " .. path, timeout = 8000, color = "rgb(ff5f57)" })
    end
end
load_env(DOTFILES .. "/environment.d/envvars.conf", true)

-- PATH: phiên đăng nhập qua greeter không đọc ~/.bashrc, nên thiếu ~/.local/bin và ~/bin. Thiếu thì app
-- cài vào đó (cupertino-update, gnome-theme-switcher của bộ theme, AppImage, pipx…) hiện trong Launchpad
-- nhưng bấm không mở được. Chỉ đặt cho Hyprland (không đẩy sang systemd → không ảnh hưởng GNOME).
do
    local home = os.getenv("HOME")
    local path = os.getenv("PATH") or "/usr/local/bin:/usr/bin"
    for _, d in ipairs({ home .. "/bin", home .. "/.local/bin" }) do
        if not (":" .. path .. ":"):find(":" .. d .. ":", 1, true) then path = d .. ":" .. path end
    end
    hl.env("PATH", path)
end

-- ── Laptop hai card (iGPU + NVIDIA): app GTK4 vẽ bằng OpenGL thay vì Vulkan ──────────────
-- Renderer Vulkan mặc định của GTK4 liệt kê mọi GPU khi khởi động, đánh thức card NVIDIA đang
-- ngủ (runtime suspend) — mỗi lần mở Files/Text Editor/Settings… chậm thêm ~2.5 giây và tốn
-- pin. "ngl" chỉ chạy trên iGPU đang lái màn hình. Ghi đè được trong hyprland.env bên dưới.
do
    local function mod(m) local f = io.open("/sys/module/" .. m .. "/initstate", "r"); if f then f:close() return true end return false end
    if (mod("nvidia") or mod("nouveau")) and (mod("i915") or mod("xe") or mod("amdgpu")) then
        hl.env("GSK_RENDERER", "ngl")
    end
end
-- Ghi đè riêng của từng máy (không nằm trong repo, git pull không đụng tới), vd:
--   CUPERTINO_LANG=vi        giao diện Quickshell tiếng Việt (mặc định theo LANG)
--   CUPERTINO_WEATHER=Hanoi  thành phố cho widget thời tiết (off: tắt, trống: đoán theo IP)
--   CUPERTINO_DESKTOP_WIDGETS=0   ẩn widget trên desktop
load_env(os.getenv("HOME") .. "/.config/cupertino-plasma/hyprland.env", false)

-- ── Giao diện độc lập với GNOME (chọn theo những gì đang có trên máy) ────────
local function exists(path) local f = io.open(path, "r"); if f then f:close() return true end return false end

-- KHÔNG đặt GTK_THEME: biến này ghim cứng một theme (trước đây luôn MacTahoe-Dark → chế độ Sáng mà
-- app GTK vẫn tối, và app đang mở không đổi theo). App GTK3 tự đọc theme từ GSettings keyfile riêng
-- của Hyprland (GSETTINGS_BACKEND=keyfile, environment.d/envvars.conf), do scripts/cupertino-appearance.sh
-- ghi theo chế độ Sáng/Tối; libadwaita đọc ~/.config/gtk-4.0/gtk.css + color-scheme. App khởi chạy
-- qua D-Bus (Disks, Nautilus…) nhận GSETTINGS_BACKEND nhờ dbus-update-activation-environment
-- trong conf/autostart.lua. App Flatpak: scripts/flatpak-theme.sh.

-- Qt: qt6ct (cấu hình tĩnh ~/.config/qt6ct/qt6ct.conf) nếu đã cài; nếu chưa, dùng
-- cầu nối gtk3 (đọc theme GTK của chính phiên này — vẫn không dính GNOME).
if exists("/usr/lib64/qt6/plugins/platformthemes/libqt6ct.so") then
    hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
else
    hl.env("QT_QPA_PLATFORMTHEME", "gtk3")
end

-- ── Máy chỉ có card NVIDIA (máy bàn, laptop tắt iGPU) ───────────────────────
-- Theo hướng dẫn Hyprland: driver NVIDIA lái màn hình thì cần mấy biến này, không thì app hay
-- đen màn / video không tăng tốc. Laptop hai card (Intel/AMD lái màn hình, NVIDIA rời) KHÔNG
-- đặt: đặt vào sẽ đánh thức card rời, tốn pin.
local function loaded(mod) return exists("/sys/module/" .. mod .. "/initstate") end
CUPERTINO_NVIDIA_ONLY = loaded("nvidia_drm") and not (loaded("i915") or loaded("xe") or loaded("amdgpu"))
if CUPERTINO_NVIDIA_ONLY then
    hl.env("LIBVA_DRIVER_NAME", "nvidia")
    hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
    hl.env("NVD_BACKEND", "direct")
end
