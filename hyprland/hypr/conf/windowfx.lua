-- Hiệu ứng cửa sổ kiểu macOS (chạy trong compositor, mượt theo đường cong windowsMove):
--   • Thu nhỏ (🟡, ⌘M, app tự thu nhỏ): cửa sổ co lại bay vào ô của nó trên Dock rồi mới ẩn
--     (special:minimized); khi đã ẩn thì lấy lại kích thước cũ.
--   • Khôi phục từ Dock: hiện ra ở đúng ô trên Dock rồi nở về chỗ & kích thước cũ.
--   • Zoom (🟢, nhấp đúp thanh tiêu đề): phóng vừa vùng làm việc — chừa Menu Bar, kéo xuống sát đáy
--     (Dock tự ẩn, rê chuột xuống mép dưới để hiện); bấm lần nữa trả về đúng kích thước & vị trí cũ.
-- Quickshell (Dock) báo ô đích qua cupertino_dock_slot(); không có Dock thì vẫn chạy, chỉ không bay.

CUPERTINO_DOCK = CUPERTINO_DOCK or nil   -- { x, y, w, h, top }: ô nhận cửa sổ kế tiếp + mép trên Dock
CUPERTINO_GEOM = CUPERTINO_GEOM or {}    -- address → { x, y, w, h } trước khi thu nhỏ
CUPERTINO_ZOOM = CUPERTINO_ZOOM or {}    -- address → { x, y, w, h } trước khi Zoom
CUPERTINO_ORIGIN = CUPERTINO_ORIGIN or {} -- address → id workspace gốc lúc thu nhỏ (cupertino_restore(addr, …, true))

CUPERTINO_TILE = CUPERTINO_TILE or {}    -- address → { side, prev = {x,y,w,h} } (xếp nửa màn hình)

-- Mỗi lần nạp lại config (Cài đặt, đổi Sáng/Tối, Super+Shift+R) Hyprland tạo lại Lua → các bảng trên
-- rỗng, bấm 🟢 không còn cỡ cũ để trả về. Nên lưu trạng thái Zoom / xếp nửa ra file trong
-- $XDG_RUNTIME_DIR (xoá khi đăng xuất) và đọc lại ở đây. Dòng: "Z addr x y w h" / "T addr side x y w h".
local STATE_FILE = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/cupertino-window-state"
local function save_state()
    local f = io.open(STATE_FILE, "w")
    if not f then return end
    local function i(v) return math.floor((tonumber(v) or 0) + 0.5) end
    local function r(g) return string.format("%d %d %d %d", i(g.x), i(g.y), i(g.w), i(g.h)) end
    for a, g in pairs(CUPERTINO_ZOOM) do f:write("Z ", a, " ", r(g), "\n") end
    for a, s in pairs(CUPERTINO_TILE) do
        if s.prev then f:write("T ", a, " ", s.side, " ", r(s.prev), "\n") end
    end
    f:close()
end
local function window_exists(addr)
    local ok, w = pcall(hl.get_window, "address:" .. addr)
    return ok and w ~= nil
end
local function load_state()
    local f = io.open(STATE_FILE, "r")
    if not f then return end
    for line in f:lines() do
        local a, x, y, ww, hh = line:match("^Z (%S+) (%-?%d+) (%-?%d+) (%d+) (%d+)$")
        if a and CUPERTINO_ZOOM[a] == nil and window_exists(a) then
            CUPERTINO_ZOOM[a] = { x = tonumber(x), y = tonumber(y), w = tonumber(ww), h = tonumber(hh) }
        end
        local b, side, x2, y2, w2, h2 = line:match("^T (%S+) (%a+) (%-?%d+) (%-?%d+) (%d+) (%d+)$")
        if b and CUPERTINO_TILE[b] == nil and window_exists(b) then
            CUPERTINO_TILE[b] = { side = side, prev = { x = tonumber(x2), y = tonumber(y2), w = tonumber(w2), h = tonumber(h2) } }
        end
    end
    f:close()
end
pcall(load_state)

local TITLEBAR = 30   -- hyprbars (conf/plugins.lua) vẽ phía trên cửa sổ
local GAP = 10      -- khe giữa hai cửa sổ xếp nửa màn hình
local EDGE = 0      -- khe ở mép màn hình khi Zoom / xếp nửa: 0 = phủ kín sát mép như macOS
local FLY_MS = 320    -- thời gian bay vào Dock trước khi ẩn (≈ windowsMove)

local function sel(w) return "address:" .. w.address end
-- Cửa sổ có thanh hyprbars (vẽ phía trên cửa sổ) hay tự vẽ nút (CSD — conf/plugins.lua)?
local CSD_PREFIX = { "^org%.gnome%.", "[Nn]autilus", "^gnome%-", "^org%.freedesktop%.", "^firefox", "^org%.mozilla%.",
                     "^google%-chrome", "^chrom", "^brave", "[Tt]elegram", "^discord", "^vesktop", "^[Ss]lack",
                     "^obsidian", "^[Ss]ignal", "^org%.quickshell", "^zenity", "^com%.github%.", "^io%.github%." }
local function has_titlebar(w)
    if hl.plugin == nil or hl.plugin.hyprbars == nil then return false end
    local tags = w.tags
    if type(tags) == "table" then
        for _, t in pairs(tags) do if t == "cupertino_csd" then return false end end
    elseif type(tags) == "string" and string.find(tags, "cupertino_csd", 1, true) then
        return false
    end
    -- có plugin cupertino-minimize thì tag ở trên là đủ (conf/plugins.lua: CUPERTINO_AUTO_CSD);
    -- danh sách tên chỉ để dự phòng, đoán sai thì Zoom/đặt cửa sổ che mất thanh 🔴🟡🟢
    if CUPERTINO_AUTO_CSD then return not string.find(w.class or "", "^org%.quickshell") end
    for _, p in ipairs(CSD_PREFIX) do if string.find(w.class or "", p) then return false end end
    return true
end
local function geom(w) return { x = w.at.x, y = w.at.y, w = w.size.x, h = w.size.y } end

-- Đặt cửa sổ vào hình chữ nhật (resize giữ tâm → resize trước, move sau). Có animation.
local function place(w, x, y, ww, hh)
    hl.dispatch(hl.dsp.window.resize({ x = math.floor(ww + 0.5), y = math.floor(hh + 0.5), window = sel(w) }))
    hl.dispatch(hl.dsp.window.move({ x = math.floor(x + 0.5), y = math.floor(y + 0.5), window = sel(w) }))
end
-- Như place nhưng không animation (đặt sẵn vị trí xuất phát)
local function warp(w, x, y, ww, hh)
    pcall(hl.config, { animations = { enabled = false } })
    place(w, x, y, ww, hh)
    pcall(hl.config, { animations = { enabled = true } })
end
local function hide(w)
    hl.dispatch(hl.dsp.window.move({ workspace = "special:minimized", follow = false, window = sel(w) }))
end
local function animatable(w)
    return w.floating and (w.fullscreen or 0) == 0 and w.workspace ~= nil
        and w.workspace.id ~= nil and w.workspace.id > 0
end
-- ô Dock thu nhỏ theo tỉ lệ cửa sổ (cạnh dài = cỡ icon)
local function slot_rect(d, g)
    local s = math.max(d.w, d.h)
    local ww, hh = s, s
    if g.w >= g.h then hh = s * g.h / g.w else ww = s * g.w / g.h end
    return d.x + (d.w - ww) / 2, d.y + (d.h - hh) / 2, ww, hh
end

-- ── Genie (Quickshell vẽ: quickshell/components/GenieOverlay.qml) ──
CUPERTINO_GENIE = CUPERTINO_GENIE or false     -- Quickshell báo đã sẵn sàng vẽ Genie
GENIE_WAIT = GENIE_WAIT or {}                   -- address → "hide" | "show" đang chờ Quickshell
function cupertino_genie_ready(on) CUPERTINO_GENIE = on and true or false end
local function emit(ev) hl.dispatch(hl.dsp.event(ev)) end
local function n(v) return tostring(math.floor(v + 0.5)) end
-- không animation (lớp Genie đã thay cửa sổ trên màn hình)
local function hide_now(w)
    pcall(hl.config, { animations = { enabled = false } })
    hide(w)
    pcall(hl.config, { animations = { enabled = true } })
end
local function show_now(w, g)
    local ws = hl.get_active_workspace()
    pcall(hl.config, { animations = { enabled = false } })
    hl.dispatch(hl.dsp.window.move({ workspace = ws and ws.id or 1, follow = false, window = sel(w) }))
    if g and w.floating then place(w, g.x, g.y, g.w, g.h) end
    pcall(hl.config, { animations = { enabled = true } })
    hl.dispatch(hl.dsp.focus({ window = sel(w) }))
end
function cupertino_genie_hide(addr)
    if GENIE_WAIT[addr] ~= "hide" then return end
    GENIE_WAIT[addr] = nil
    local w = hl.get_window("address:" .. addr)
    if w then hide_now(w) end
end
function cupertino_genie_show(addr)
    if GENIE_WAIT[addr] ~= "show" then return end
    GENIE_WAIT[addr] = nil
    local w = hl.get_window("address:" .. addr)
    if w == nil then return end
    show_now(w, CUPERTINO_GEOM[addr])
    CUPERTINO_GEOM[addr] = nil
end

-- Quickshell (Dock) gọi khi bố cục Dock đổi: ô nơi cửa sổ thu nhỏ kế tiếp sẽ nằm (toạ độ toàn cục)
function cupertino_dock_slot(x, y, w, h, top)
    -- giá trị hỏng (NaN, thiếu) → giữ ô cũ, không xoá
    for _, v in ipairs({ x, y, w, h }) do
        if type(v) ~= "number" or v ~= v then return end
    end
    if w <= 0 or h <= 0 then return end
    -- reserve = Dock chiếm bao nhiêu px từ đáy màn hình của nó. Mỗi màn hình có một Dock cùng cỡ,
    -- nên vùng làm việc của màn hình phụ (cao/thấp khác) tính theo khoảng này, không theo toạ độ.
    local reserve
    for _, m in ipairs(hl.get_monitors() or {}) do
        local sc = m.scale or 1
        if x >= m.x and x < m.x + m.width / sc and y >= m.y and y < m.y + m.height / sc then
            reserve = m.y + m.height / sc - (top or y)
        end
    end
    CUPERTINO_DOCK = { x = x, y = y, w = w, h = h, top = top or y, reserve = reserve }
end

-- Quickshell (Dock) gửi ô icon của từng app: class (chữ thường) → { x, y, w, h }. Cửa sổ thu nhỏ
-- bay vào đúng icon app của nó (không còn ô riêng cho cửa sổ thu nhỏ).
CUPERTINO_DOCK_APPS = CUPERTINO_DOCK_APPS or {}
function cupertino_dock_app_slots(t)
    if type(t) == "table" then CUPERTINO_DOCK_APPS = t end
end
local function dock_target(w)
    local d = CUPERTINO_DOCK
    local r = CUPERTINO_DOCK_APPS[string.lower(w.class or "")] or CUPERTINO_DOCK_APPS[string.lower(w.initial_class or "")]
    if r and d and type(r[1]) == "number" and r[3] and r[3] > 0 then
        return { x = r[1], y = r[2], w = r[3], h = r[4] or r[3], top = d.top }
    end
    return d
end

function cupertino_minimize(w)
    if w == nil or (w.workspace and w.workspace.name == "special:minimized") then return end
    if w.workspace and w.workspace.id and w.workspace.id > 0 then CUPERTINO_ORIGIN[w.address] = w.workspace.id end
    local d = dock_target(w)
    if d == nil or not animatable(w) then hide(w); return end
    local g = geom(w)
    CUPERTINO_GEOM[w.address] = g
    local x, y, ww, hh = slot_rect(d, g)
    if CUPERTINO_GENIE then
        local bar = has_titlebar(w) and TITLEBAR or 0
        local addr = w.address
        GENIE_WAIT[addr] = "hide"
        emit("cupertino:genie:min:" .. addr .. ":" .. n(g.x) .. ":" .. n(g.y - bar) .. ":" .. n(g.w) .. ":" .. n(g.h + bar)
             .. ":" .. n(x) .. ":" .. n(y) .. ":" .. n(ww) .. ":" .. n(hh))
        -- dự phòng: Quickshell không trả lời → tự giấu
        hl.timer(function()
            if GENIE_WAIT[addr] == "hide" then
                GENIE_WAIT[addr] = nil
                local cur = hl.get_window("address:" .. addr)
                if cur then hide(cur) end
            end
        end, { timeout = 700, type = "oneshot" })
        return
    end
    place(w, x, y, ww, hh)
    local addr = w.address
    hl.timer(function()
        local cur = hl.get_window("address:" .. addr)
        if cur == nil then return end
        hide(cur)
        warp(cur, g.x, g.y, g.w, g.h)   -- đã ẩn: trả kích thước thật (app không phải vẽ cỡ tí hon)
    end, { timeout = FLY_MS, type = "oneshot" })
end

-- Khôi phục: sx, sy, sw, sh = ô của cửa sổ trên Dock (Quickshell biết); thiếu thì hiện tại chỗ cũ.
-- Mặc định kéo về Space HIỆN TẠI (như macOS); to_origin = true → về workspace lúc thu nhỏ.
function cupertino_restore(addr, sx, sy, sw, sh, to_origin)
    if type(addr) ~= "string" or not string.match(addr, "^0x%x+$") then return end
    local w = hl.get_window("address:" .. addr)
    if w == nil then return end
    local origin = CUPERTINO_ORIGIN[addr]
    CUPERTINO_ORIGIN[addr] = nil
    if to_origin and origin then
        hl.dispatch(hl.dsp.focus({ workspace = origin }))
    end
    local ws = hl.get_active_workspace()
    local g = CUPERTINO_GEOM[addr] or geom(w)
    CUPERTINO_GEOM[addr] = nil
    local fly = w.floating and type(sw) == "number" and sw > 0
    if fly and CUPERTINO_GENIE then
        local x, y, ww, hh = slot_rect({ x = sx, y = sy, w = sw, h = sh or sw }, g)
        CUPERTINO_GEOM[addr] = g
        GENIE_WAIT[addr] = "show"
        emit("cupertino:genie:restore:" .. addr .. ":" .. n(g.x) .. ":" .. n(g.y) .. ":" .. n(g.w) .. ":" .. n(g.h)
             .. ":" .. n(x) .. ":" .. n(y) .. ":" .. n(ww) .. ":" .. n(hh))
        hl.timer(function()
            if GENIE_WAIT[addr] == "show" then cupertino_genie_show(addr) end
        end, { timeout = 1200, type = "oneshot" })
        return
    end
    -- chuyển về Space hiện tại trước (Hyprland đặt lại vị trí khi đổi workspace), rồi mới
    -- đặt cửa sổ vào ô Dock (không animation) và cho nở ra chỗ cũ — cùng một nhịp, chưa kịp vẽ
    hl.dispatch(hl.dsp.window.move({ workspace = ws and ws.id or 1, follow = false, window = sel(w) }))
    hl.dispatch(hl.dsp.focus({ window = sel(w) }))
    if fly then
        local x, y, ww, hh = slot_rect({ x = sx, y = sy, w = sw, h = sh or sw }, g)
        warp(w, x, y, ww, hh)
        -- nở ra ở nhịp sau: Hyprland chốt vị trí cửa sổ vừa đổi workspace ở frame kế tiếp
        hl.timer(function()
            local cur = hl.get_window("address:" .. addr)
            if cur then place(cur, g.x, g.y, g.w, g.h) end
        end, { timeout = 30, type = "oneshot" })
    end
end

-- Vùng làm việc cho Zoom / xếp nửa màn hình: chừa Menu Bar, khe EDGE và thanh tiêu đề hyprbars (vẽ phía
-- trên cửa sổ). KHÔNG chừa Dock: Dock tự ẩn khi có cửa sổ chạm vào (quickshell FloatingDock) và hiện lại
-- khi rê chuột xuống mép dưới — như macOS bật "Tự động ẩn Dock", cửa sổ dùng hết chiều cao.
local function work_area(w)
    local m = w.monitor or hl.get_active_monitor()
    if m == nil then return nil end
    local sc = m.scale or 1
    local mw, mh = m.width / sc, m.height / sc
    local r = m.reserved or {}
    local left = m.x + (r.left or 0) + EDGE
    local right = m.x + mw - (r.right or 0) - EDGE
    local top = m.y + (r.top or 0) + EDGE + (has_titlebar(w) and TITLEBAR or 0)
    local bottom = m.y + mh - (r.bottom or 0) - EDGE
    return left, top, right, bottom
end

-- Toàn màn hình kiểu macOS (Super+F, menu Xem, cử chỉ; nút 🟢 là Zoom): cửa sổ phủ kín màn hình, Dock bị che,
-- Menu Bar tự ẩn (chạm mép trên để hiện). Chỉ compositor phóng to (internal = 2); app vẫn ở trạng thái
-- thường (client = 0) nên giữ nguyên giao diện — Chrome còn thanh tab, VS Code còn menu… — khác F11.
-- Bấm lần nữa: trả về đúng chỗ và cỡ cũ.
function cupertino_fullscreen(w)
    w = w or hl.get_active_window()
    if w == nil then return end
    local on = (w.fullscreen or 0) ~= 0
    hl.dispatch(hl.dsp.window.fullscreen_state({ internal = on and 0 or 2, client = 0, window = sel(w) }))
end

function cupertino_zoom(w)
    if w == nil then return end
    if not w.floating then   -- cửa sổ lát: dùng chế độ maximized của Hyprland
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle", window = sel(w) }))
        return
    end
    if (w.fullscreen or 0) ~= 0 then
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "unset", window = sel(w) }))
    end
    local z = CUPERTINO_ZOOM[w.address]
    if z then
        CUPERTINO_ZOOM[w.address] = nil
        CUPERTINO_TILE[w.address] = nil
        save_state()
        place(w, z.x, z.y, z.w, z.h)
        return
    end
    local left, top, right, bottom = work_area(w)
    if left == nil then return end
    local aw, ah = right - left, bottom - top
    -- Không có cỡ cũ (vd. cửa sổ mở sẵn to hết cỡ) mà cửa sổ đã chiếm trọn vùng làm việc:
    -- bấm 🟢 thu về cỡ vừa phải ở giữa (2/3), như macOS — thay vì Zoom lại tại chỗ (trông như không ăn).
    if not CUPERTINO_TILE[w.address] and math.abs(w.at.x - left) <= 4 and math.abs(w.at.y - top) <= 4
        and math.abs(w.size.x - aw) <= 4 and math.abs(w.size.y - ah) <= 4 then
        local nw, nh = aw * 2 / 3, ah * 2 / 3
        place(w, left + (aw - nw) / 2, top + (ah - nh) / 2, nw, nh)
        return
    end
    CUPERTINO_ZOOM[w.address] = CUPERTINO_TILE[w.address] and CUPERTINO_TILE[w.address].prev or geom(w)
    CUPERTINO_TILE[w.address] = nil
    save_state()
    place(w, left, top, aw, ah)
end

-- ── Xếp cửa sổ nửa màn hình (như macOS: Cửa sổ › Di chuyển & Đổi cỡ › Trái / Phải) ──
-- Super ← / Super → hoặc menu Cửa sổ trên Menu Bar. Bấm lại đúng phía = trả cỡ & vị trí cũ;
-- bấm phía kia = chuyển sang. Hai cửa sổ xếp hai bên = chia đôi màn hình.
CUPERTINO_TILE = CUPERTINO_TILE or {}    -- address → { side, prev = {x,y,w,h} }
function cupertino_tile(w, side)
    if w == nil or (side ~= "left" and side ~= "right") then return end
    if not w.floating then   -- cửa sổ đang lát của Hyprland: không đụng
        return
    end
    if (w.fullscreen or 0) ~= 0 then
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "unset", window = sel(w) }))
    end
    local t = CUPERTINO_TILE[w.address]
    if t and t.side == side then          -- bấm lại → về chỗ cũ
        CUPERTINO_TILE[w.address] = nil
        save_state()
        place(w, t.prev.x, t.prev.y, t.prev.w, t.prev.h)
        return
    end
    local left, top, right, bottom = work_area(w)
    if left == nil then return end
    -- chỗ cũ để trả về: trước khi xếp lần đầu (hoặc trước khi Zoom)
    local prev = (t and t.prev) or CUPERTINO_ZOOM[w.address] or geom(w)
    CUPERTINO_ZOOM[w.address] = nil
    CUPERTINO_TILE[w.address] = { side = side, prev = prev }
    save_state()
    local half = (right - left - GAP) / 2
    if side == "left" then place(w, left, top, half, bottom - top)
    else place(w, left + half + GAP, top, half, bottom - top) end
end

-- App tự vẽ nút (GTK, Firefox, Chrome…) xin maximize → Hyprland phủ cả Dock. Đổi thành Zoom:
-- bỏ maximized (Hyprland trả lại cỡ cũ) rồi Zoom; lần sau app xin maximize lại = Zoom về cỡ cũ.
hl.on("window.fullscreen", function(w)
    if w == nil or not w.floating or (w.fullscreen or 0) ~= 1 then return end
    local addr = w.address
    hl.timer(function()
        local cur = hl.get_window("address:" .. addr)
        if cur == nil or (cur.fullscreen or 0) ~= 1 then return end
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "unset", window = sel(cur) }))
        cur = hl.get_window("address:" .. addr)
        if cur then cupertino_zoom(cur) end
    end, { timeout = 1, type = "oneshot" })
end)

-- Như macOS: cửa sổ nào được focus (bấm Dock, mở app mới, Cmd+Tab, Mission Control…) thì nổi lên
-- trên cùng. Hyprland mặc định chỉ đổi focus, cửa sổ nổi vẫn nằm sau cửa sổ to hơn → tưởng app không mở.
hl.on("window.active", function(w)
    if w ~= nil and w.floating then hl.dispatch(hl.dsp.window.bring_to_top()) end
end)

-- Focus + đưa lên trên cùng một cửa sổ (Dock, Mission Control, menu Cửa sổ…). Lớp phủ của shell
-- (Mission Control) đang giữ bàn phím thì Hyprland bỏ qua lệnh focus → thử lại sau khi lớp phủ đóng.
function cupertino_focus(addr)
    if type(addr) ~= "string" or not string.match(addr, "^0x%x+$") then return end
    local sel = "address:" .. addr
    local function go()
        hl.dispatch(hl.dsp.focus({ window = sel }))
        local w = hl.get_active_window()
        if w and ("0x" .. tostring(w.address):gsub("^0x", "")) == addr then
            hl.dispatch(hl.dsp.window.bring_to_top())
            return true
        end
        return false
    end
    if not go() then
        hl.timer(function() if not go() then hl.timer(go, { timeout = 150, type = "oneshot" }) end end,
                 { timeout = 60, type = "oneshot" })
    end
end

-- Dock / bảng chọn cửa sổ: kéo một cửa sổ đang ở Space khác về Space hiện tại rồi focus + đưa
-- lên trên. (Cửa sổ đã thu nhỏ đi qua cupertino_restore để nở ra từ ô Dock.)
function cupertino_bring(addr)
    if type(addr) ~= "string" or not string.match(addr, "^0x%x+$") then return end
    local w = hl.get_window("address:" .. addr)
    if w == nil then return end
    if w.workspace and w.workspace.name == "special:minimized" then cupertino_restore(addr); return end
    local ws = hl.get_active_workspace()
    if ws and w.workspace and (w.workspace.id or 0) > 0 and w.workspace.id ~= ws.id then
        hl.dispatch(hl.dsp.window.move({ workspace = ws.id, follow = false, window = sel(w) }))
    end
    cupertino_focus(addr)
end

-- Dock: bấm icon của app đang focus (1 cửa sổ) → thu nhỏ đúng cửa sổ đó
function cupertino_minimize_addr(addr)
    if type(addr) ~= "string" or not string.match(addr, "^0x%x+$") then return end
    cupertino_minimize(hl.get_window("address:" .. addr))
end

-- Hiện màn hình nền (góc nóng / cử chỉ): như macOS, đẩy mọi cửa sổ của Space hiện tại trượt ra
-- hai mép màn hình (chừa một mép mỏng); gọi lần nữa thì trượt về đúng chỗ cũ.
CUPERTINO_DESKTOP = CUPERTINO_DESKTOP or nil
function cupertino_show_desktop()
    local ws = hl.get_active_workspace()
    local m = hl.get_active_monitor()
    if ws == nil or m == nil then return end
    local st = CUPERTINO_DESKTOP
    if st ~= nil and st.ws == ws.id then
        for _, w in ipairs(hl.get_windows() or {}) do
            local p = st.wins[w.address]
            if p then hl.dispatch(hl.dsp.window.move({ x = p.x, y = p.y, window = sel(w) })) end
        end
        CUPERTINO_DESKTOP = nil
        return
    end
    local sc = (m.scale and m.scale > 0) and m.scale or 1
    local mx, my = m.x or 0, m.y or 0
    local W, H = m.width / sc, m.height / sc
    local SLIVER = 24
    local wins, k = {}, 0
    for _, w in ipairs(hl.get_windows() or {}) do
        if w.workspace and w.workspace.id == ws.id and w.mapped ~= false and animatable(w) then
            local g = geom(w)
            wins[w.address] = { x = g.x, y = g.y }
            local cx, cy = g.x + g.w / 2 - mx, g.y + g.h / 2 - my
            -- cửa sổ nằm giữa: chia lần lượt sang trái / phải
            local left = cx < W / 2
            if math.abs(cx - W / 2) < W * 0.06 then k = k + 1; left = (k % 2 == 1) end
            local nx = left and (mx + SLIVER - g.w) or (mx + W - SLIVER)
            local ny = g.y + ((cy < H / 2) and -H * 0.08 or H * 0.08)
            hl.dispatch(hl.dsp.window.move({ x = math.floor(nx), y = math.floor(ny), window = sel(w) }))
        end
    end
    if next(wins) ~= nil then CUPERTINO_DESKTOP = { ws = ws.id, wins = wins } end
end

-- App xin kích hoạt (mở link → Chrome, app chạy nền tải xong, thông báo…): conf/look.lua tắt
-- focus_on_activate vì nó kéo luôn sang Space của app → "tự chuyển desktop". Ở đây chỉ đưa cửa sổ
-- lên trước khi nó nằm trên Space đang xem; ở Space khác thì để yên (bấm Dock để tới).
hl.on("window.urgent", function(w)
    if w == nil or w.workspace == nil then return end
    local cur = hl.get_active_workspace()
    if cur ~= nil and w.workspace.id == cur.id then
        hl.dispatch(hl.dsp.focus({ window = sel(w) }))
    end
end)

-- ── Hiệu ứng kiểu Compiz (Quickshell vẽ: components/FxCube.qml) ──
-- Bật/tắt trong Cài đặt → Màn hình nền & Dock → Hiệu ứng (fx.cube, mặc định bật;
-- conf/user.lua cập nhật CUPERTINO_FX). Quickshell chưa sẵn sàng thì mọi thứ chạy như bình thường.
CUPERTINO_FX = CUPERTINO_FX or { cube = true }
CUPERTINO_FX_READY = CUPERTINO_FX_READY or false
function cupertino_fx_ready(on) CUPERTINO_FX_READY = on and true or false end
-- Đóng cửa sổ (nút đỏ, Alt+F4, vuốt đóng)
function cupertino_close(w)
    w = w or hl.get_active_window()
    if w == nil then return end
    hl.dispatch(hl.dsp.window.close({ window = "address:" .. w.address }))
end

-- Chuyển Space kiểu khối lập phương: Quickshell chụp Space hiện tại, ghép sẵn Space đích, che màn
-- hình rồi gọi cupertino_fx_cube_go để chuyển thật (không animation, đang bị che) trong lúc khối xoay.
FX_CUBE = FX_CUBE or nil
function cupertino_space(target)
    local cur = hl.get_active_workspace()
    local from = cur and cur.id or 1
    local to = tonumber(target)
    -- Trái / phải (Ctrl+Alt+←/→, vuốt): chỉ tới Desktop ĐÃ CÓ — ở Desktop cuối thì đứng yên, không tự
    -- tạo Desktop mới như trước (Super+số vẫn tạo được, vì đó là chủ ý). Desktop mới: nút + Mission Control.
    if target == "r+1" or target == "r-1" then
        to = nil
        local ok, list = pcall(hl.get_workspaces)
        for _, ws in ipairs(ok and list or {}) do
            local id = ws.id or 0
            if id > 0 then
                if target == "r+1" and id > from and (to == nil or id < to) then to = id end
                if target == "r-1" and id < from and (to == nil or id > to) then to = id end
            end
        end
        if to == nil then return end
    end
    local special = hl.get_active_special_workspace and hl.get_active_special_workspace()
    if to == nil or to < 1 or to == from or from < 1 or special
       or not (CUPERTINO_FX.cube and CUPERTINO_FX_READY) then
        if to and to >= 1 then hl.dispatch(hl.dsp.focus({ workspace = to })) end
        return
    end
    FX_CUBE = to
    emit("cupertino:fx:cube:" .. (to > from and "next" or "prev") .. ":" .. from .. ":" .. to)
    hl.timer(function() cupertino_fx_cube_go(to) end, { timeout = 400, type = "oneshot" })
end
-- Xoá Desktop (nút ✕ trong Mission Control, như macOS): dời mọi cửa sổ của Desktop `id` sang Desktop
-- `target` (Quickshell chọn Desktop kế bên); đang đứng ở Desktop bị xoá thì chuyển sang `target`.
-- Desktop trống không còn ai xem thì Hyprland tự bỏ. Cửa sổ đã thu nhỏ (special:minimized) không đụng.
function cupertino_space_remove(id, target)
    id, target = tonumber(id), tonumber(target)
    if id == nil or target == nil or id < 1 or target < 1 or id == target then return end
    local cur = hl.get_active_workspace()
    if cur ~= nil and cur.id == id then
        hl.dispatch(hl.dsp.focus({ workspace = target }))
    end
    for _, w in ipairs(hl.get_windows() or {}) do
        if w.workspace ~= nil and w.workspace.id == id then
            hl.dispatch(hl.dsp.window.move({ workspace = target, follow = false, window = sel(w) }))
        end
    end
end
function cupertino_fx_cube_go(to)
    to = tonumber(to)
    if FX_CUBE == nil or FX_CUBE ~= to then return end
    FX_CUBE = nil
    pcall(hl.config, { animations = { enabled = false } })
    hl.dispatch(hl.dsp.focus({ workspace = to }))
    pcall(hl.config, { animations = { enabled = true } })
end

-- Cửa sổ mới mở phải nằm trong vùng làm việc. App có cỡ tối thiểu lớn hơn 75% màn hình (Calculator,
-- Settings… trên màn nhỏ hoặc phóng to nhiều) được "center" đặt mép trên lên trên Menu Bar, có khi ra
-- ngoài màn hình → không kéo được thanh tiêu đề. Như macOS: dời vào trong, mép trên luôn ngay dưới Menu Bar. Bỏ qua popup X11 không tiêu đề, PiP, toàn màn hình.
-- tag do plugin cupertino-minimize gắn (tag động hiện kèm dấu "*")
local function has_tag(w, name)
    for _, t in ipairs(w.tags or {}) do
        if t == name or t == name .. "*" then return true end
    end
    return false
end
local function fit_new_window(addr)
    local cur = hl.get_window("address:" .. addr)
    if cur == nil or not animatable(cur) or cur.pinned then return end
    local left, top, right, bottom = work_area(cur)
    if left == nil then return end
    local g = geom(cur)
    -- popup X11 (menu, tooltip, combo): tiêu đề rỗng, hoặc trùng class mà nhỏ (menu Qt của VirtualBox:
    -- "VirtualBoxVM"). Cửa sổ chính cũng có thể có tiêu đề = class (Minecraft Launcher) nhưng to.
    if has_tag(cur, "cupertino_popup") then return end   -- menu/tooltip X11: để đúng chỗ app đặt
    if cur.xwayland then
        local title = cur.title or ""
        if title == "" then return end
        if title == cur.class and g.w < (right - left) * 0.6 and g.h < (bottom - top) * 0.6 then return end
    end
    -- Chỉ dời, không thu: cửa sổ to hơn vùng làm việc là do app không cho nhỏ hơn ("float-all" đã
    -- đặt 75% màn hình); ép thu thì app nở lại quanh tâm và mép trên lại bật lên trên Menu Bar.
    -- To hơn vùng làm việc → mép trên/trái nằm sát mép vùng làm việc, phần thừa ở dưới/phải.
    local nx = math.max(left, math.min(g.x, right - g.w))
    local ny = math.max(top, math.min(g.y, bottom - g.h))
    -- App X11 không bị "float-all" đặt giữa (conf/rules.lua); app không nhớ vị trí thì mở ở góc
    -- trên-trái màn hình → đưa ra giữa vùng làm việc như cửa sổ Wayland.
    local m = cur.monitor
    if cur.xwayland and m ~= nil and g.x <= m.x + 1 and g.y <= m.y + 1 then
        nx = math.max(left, left + (right - left - g.w) / 2)
        ny = math.max(top, top + (bottom - top - g.h) / 2)
    end
    -- App X11 to hơn cả màn hình (Minecraft Launcher 1280x720 trên màn nhỏ): thu cho vừa; app X11
    -- thường nhận cỡ compositor đặt. App không chịu thì lần chạy thứ 2 chỉ dời như trên.
    local W, H = right - left, bottom - top
    if cur.xwayland and (g.w > W + 1 or g.h > H + 1) then
        local nw, nh = math.min(g.w, W), math.min(g.h, H)
        hl.dispatch(hl.dsp.window.resize({ x = math.floor(nw), y = math.floor(nh), window = sel(cur) }))
        nx = math.max(left, left + (W - nw) / 2)
        ny = math.max(top, top + (H - nh) / 2)
    end
    if math.abs(nx - g.x) > 1 or math.abs(ny - g.y) > 1 then
        hl.dispatch(hl.dsp.window.move({ x = math.floor(nx + 0.5), y = math.floor(ny + 0.5), window = sel(cur) }))
    end
end
hl.on("window.open", function(w)
    if w == nil then return end
    local addr = w.address
    hl.timer(function() fit_new_window(addr) end, { timeout = 120, type = "oneshot" })
    -- lần 2: nhiều app (Electron, Java, GIMP…) tự đổi cỡ/chỗ ngay sau khi hiện
    hl.timer(function() fit_new_window(addr) end, { timeout = 900, type = "oneshot" })
end)

-- ── Máy ảo VirtualBox: mở ra vừa khít màn hình đang dùng ──
-- Cửa sổ máy ảo (tiêu đề "<tên> [Running] - Oracle VirtualBox") phủ vùng làm việc của màn hình nó mở
-- trên đó (màn laptop, màn ngoài… mỗi màn một cỡ). Máy ảo có Guest Additions thì độ phân giải bên trong
-- đổi theo: scripts/vbox-fit.sh đợi Guest Additions sẵn sàng rồi nhắc VirtualBox gửi cỡ cửa sổ.
-- Bấm 🟢 vẫn thu về cỡ vừa phải như mọi cửa sổ (cupertino_zoom).
hl.on("window.open", function(w)
    if w == nil or not w.xwayland then return end
    if not string.match(w.class or "", "^VirtualBox Machine$") and not string.match(w.class or "", "^VirtualBoxVM$") then return end
    local vm = string.match(w.title or "", "^(.-) %[[^%]]*%] %- Oracle VirtualBox")
    if vm == nil or vm == "" then return end
    local addr = w.address
    hl.timer(function()
        local cur = hl.get_window("address:" .. addr)
        if cur == nil or not cur.floating then return end
        local left, top, right, bottom = work_area(cur)
        if left == nil then return end
        place(cur, left, top, right - left, bottom - top)
        hl.exec_cmd(string.format("%s/scripts/vbox-fit.sh %s '%s'", DOTFILES, addr, (vm:gsub("'", "'\\''"))))
    end, { timeout = 1200, type = "oneshot" })
end)
