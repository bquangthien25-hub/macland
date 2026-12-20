-- Chuyển động kiểu macOS: tăng tốc nhanh, hãm mềm (ease-out quint / expo), mở cửa sổ nảy nhẹ.
-- speed tính bằng 1/10 giây (4 = 400 ms). Thu nhỏ vào Dock / Zoom dùng windowsMove
-- (hypr/conf/windowfx.lua), nên windowsMove quyết định độ mượt của hai hiệu ứng đó.
hl.config({ animations = { enabled = true, workspace_wraparound = false } })

hl.curve("macos",     { type = "bezier", points = { {0.22, 1},    {0.36, 1} } })  -- ease-out quint
hl.curve("expo",      { type = "bezier", points = { {0.16, 1},    {0.3, 1}  } })  -- ease-out expo
hl.curve("springy",   { type = "bezier", points = { {0.34, 1.32}, {0.64, 1} } })  -- vượt nhẹ rồi về (nảy)
hl.curve("macosOut",  { type = "bezier", points = { {0.05, 0.7},   {0.1, 1}  } })  -- đóng: phản hồi ngay khi nhấn, chậm dần
hl.curve("linear",    { type = "bezier", points = { {0, 0},       {1, 1}    } })
hl.curve("quick",     { type = "bezier", points = { {0.15, 0},    {0.1, 1}  } })

hl.animation({ leaf = "global",        enabled = true, speed = 6,   bezier = "macos" })
hl.animation({ leaf = "windows",       enabled = true, speed = 4,   bezier = "macos",    style = "popin 85%" })
-- mở app: 200 ms (300 ms trước đây làm app trông chậm dù đã khởi động xong; macOS ≈ 200–250 ms)
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 2,   bezier = "springy",  style = "popin 88%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 1.6, bezier = "macosOut", style = "popin 85%" })
-- di chuyển / đổi cỡ: thu nhỏ bay vào Dock, nở ra từ Dock, Zoom (nút xanh)
hl.animation({ leaf = "windowsMove",   enabled = true, speed = 3.5, bezier = "expo" })
hl.animation({ leaf = "border",        enabled = true, speed = 5,   bezier = "macos" })
hl.animation({ leaf = "fade",          enabled = true, speed = 2,   bezier = "quick" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 1.6, bezier = "macosOut" })
-- Launchpad / Spotlight / Trung tâm điều khiển hiện ra ngay khi bấm
hl.animation({ leaf = "layers",        enabled = true, speed = 2.5, bezier = "macos" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 2.2, bezier = "macos",    style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 2,   bezier = "macosOut", style = "fade" })
-- chuyển Space: vuốt touchpad bám tay 1:1 (input.lua), nhấc tay thì trượt nốt bằng expo
hl.animation({ leaf = "workspaces",    enabled = true, speed = 3.5, bezier = "expo",     style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 3.5, bezier = "expo",  style = "slidevert" })
