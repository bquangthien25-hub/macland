// cupertino-minimize — bật nút thu nhỏ (🟡) cho app GTK4 / libadwaita trong Hyprland.
//
// Vì sao cần: GTK chỉ bật hành động "window.minimize" khi compositor báo khả năng
// MINIMIZE qua sự kiện xdg_toplevel.wm_capabilities (gtk/gtkwindow.c, hàm cập nhật
// action: `capabilities & GDK_TOPLEVEL_CAPABILITIES_MINIMIZE`). Hyprland 0.57 chỉ báo
// FULLSCREEN + MAXIMIZE (src/protocols/XDGShell.cpp), nên nút vàng của mọi app GTK4
// bị tắt (theme vẽ trong suốt → khoảng trống giữa nút đỏ và xanh).
//
// Cách làm: khi một cửa sổ Wayland mở, gửi lại wm_capabilities có thêm MINIMIZE và
// WINDOW_MENU, rồi xếp một configure (wm_capabilities được áp dụng ở configure kế tiếp).
// Khi người dùng bấm 🟡, app gửi xdg_toplevel.set_minimized. Hyprland 0.57 NHẬN nhưng BỎ yêu
// cầu đó (XDGShell đặt requestsMinimize rồi phát stateChanged; CWindow::onUpdateState chỉ đọc
// fullscreen/maximized, CWaylandBackend::setMinimized rỗng) và không phát "window.minimize".
// Hậu quả: Chrome/Firefox/Electron/Qt tưởng mình đã thu nhỏ, ngừng vẽ → cửa sổ "đơ" tại chỗ.
// Vì vậy plugin nghe stateChanged của từng toplevel và tự phát window.minimize →
// hypr/conf/rules.lua → cupertino_minimize() (cùng đường với 🟡 hyprbars, Super+H/M/↓).
//
// Ngoài ra: gắn tag "cupertino_csd" cho cửa sổ tự vẽ thanh tiêu đề (xem wantsServerSide), và
// phân loại cửa sổ X11 theo đúng thông tin app khai báo (xem classifyX11): "cupertino_popup"
// (menu, tooltip, combo…), "cupertino_dialog" (hộp thoại / cửa sổ phụ) → không cần danh sách app.
//
// Build: hyprland/scripts/build-hyprbars.sh (dùng chung cây header khớp phiên bản).

#include <any>
#include <algorithm>
#include <unordered_map>
#include <vector>
#include <cstdio>
#include <cstdlib>
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/event/EventBus.hpp>
// m_resource / m_toplevels là private; plugin chỉ đọc danh sách và gửi sự kiện.
// Mọi header khác đã include ở trên, nên chỉ XDGShell.hpp bị "mở khoá".
#define private public
#include <hyprland/src/protocols/XDGShell.hpp>
#include <hyprland/src/protocols/XDGDecoration.hpp>
#include <hyprland/src/protocols/ServerDecorationKDE.hpp>
#include <hyprland/src/desktop/view/window/X11Backend.hpp>
#include <hyprland/src/xwayland/XSurface.hpp>
#include <hyprland/src/xwayland/XWayland.hpp>
#undef private

inline HANDLE PHANDLE = nullptr;

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

static void advertise(CXDGToplevelResource* tl) {
    if (!tl || !tl->m_resource)
        return;
    // wm_capabilities chỉ có từ xdg_toplevel v5. Gửi cho client bind bản cũ hơn (Qt5: v1–4)
    // làm client chết ngay ("interface 'xdg_toplevel' has no event 3").
    if (wl_resource_get_version(tl->m_resource->resource()) < 5)
        return;

    wl_array arr;
    wl_array_init(&arr);
    for (uint32_t cap : {XDG_TOPLEVEL_WM_CAPABILITIES_WINDOW_MENU, XDG_TOPLEVEL_WM_CAPABILITIES_MAXIMIZE,
                         XDG_TOPLEVEL_WM_CAPABILITIES_FULLSCREEN, XDG_TOPLEVEL_WM_CAPABILITIES_MINIMIZE}) {
        auto p = static_cast<uint32_t*>(wl_array_add(&arr, sizeof(uint32_t)));
        *p     = cap;
    }
    tl->m_resource->sendWmCapabilities(&arr);
    wl_array_release(&arr);

    if (auto owner = tl->m_owner.lock())
        owner->scheduleConfigure();
}

// App có tự vẽ thanh tiêu đề (CSD) không? Cửa sổ Wayland nào xin compositor vẽ viền
// (xdg-decoration hoặc giao thức KDE, chế độ server-side: kitty, app Qt, VS Code với
// titleBarStyle native…) thì cần thanh hyprbars; còn lại (GTK3/4, libadwaita, Firefox,
// Chrome, Electron khung tự vẽ…) đã có nút riêng → gắn tag "cupertino_csd", và
// hypr/conf/plugins.lua tắt hyprbars cho tag này. Nhờ vậy không cần danh sách app.
// 1 = server-side (cần hyprbars), 0 = client-side (app tự vẽ), -1 = chưa biết (chưa thương lượng)
//
// Đọc chế độ APP XIN (mostRecentlyRequested), không phải chế độ Hyprland trả lời: Hyprland trả lời
// server-side cho mọi yêu cầu, kể cả khi app xin client-side. Chrome/Chromium/Edge/Vivaldi, Electron
// khung tự vẽ… xin client-side (set_mode(1)), nhận lại server-side (configure(2)) nhưng vẫn tự vẽ nút
// → đọc câu trả lời thì đoán sai, hyprbars vẽ thêm một bộ nút (đã kiểm bằng WAYLAND_DEBUG với
// Chrome 159 trên Hyprland 0.57). App chưa xin gì (requested = 0) thì mới dùng câu trả lời.
static int xdgMode(uint32_t m) { return m == ZXDG_TOPLEVEL_DECORATION_V1_MODE_SERVER_SIDE ? 1 : 0; }
static int kdeMode(uint32_t m) { return m == ORG_KDE_KWIN_SERVER_DECORATION_MODE_SERVER ? 1 : 0; }
static int decorationMode(CXDGToplevelResource* tl) {
    if (PROTO::xdgDecoration) {
        auto it = PROTO::xdgDecoration->m_decorations.find(tl->m_resource->resource());
        if (it != PROTO::xdgDecoration->m_decorations.end() && it->second) {
            if (it->second->mostRecentlyRequested != 0)
                return xdgMode(it->second->mostRecentlyRequested);
            if (it->second->mostRecentlySent != 0)
                return xdgMode(it->second->mostRecentlySent);
        }
    }
    if (PROTO::serverDecorationKDE) {
        auto owner = tl->m_owner.lock();
        auto surf  = owner ? owner->m_surface.lock() : nullptr;
        for (auto& d : PROTO::serverDecorationKDE->m_decos) {
            if (!d || !surf || d->m_surf != surf)
                continue;
            // KDE: 0 = None (không xin gì), 1 = Client, 2 = Server
            if (d->m_mostRecentlyRequested != 0)
                return kdeMode(d->m_mostRecentlyRequested);
            if (d->m_mostRecentlySent != 0)
                return kdeMode(d->m_mostRecentlySent);
        }
    }
    return -1;
}
static bool wantsServerSide(CXDGToplevelResource* tl) {
    return decorationMode(tl) == 1;
}

// toplevel → listener stateChanged (để phát window.minimize khi app xin thu nhỏ)
struct SMinHook {
    WP<CXDGToplevelResource> toplevel;
    CHyprSignalListener      listener;
};
static std::unordered_map<CXDGToplevelResource*, SMinHook> g_minHooks;

static void hookMinimize(SP<CXDGToplevelResource> tl) {
    std::erase_if(g_minHooks, [](const auto& kv) { return kv.second.toplevel.expired(); });
    if (!tl || g_minHooks.contains(tl.get()))
        return;
    WP<CXDGToplevelResource> weak = tl;
    g_minHooks[tl.get()]          = {weak, tl->m_events.stateChanged.listen([weak] {
        const auto TL = weak.lock();
        // requestsMinimize chỉ có giá trị trong lúc stateChanged đang phát (bị reset ngay sau)
        if (!TL || !TL->m_state.requestsMinimize.value_or(false))
            return;
        const auto W = TL->m_window.lock();
        if (!W)
            return;
        if (getenv("CUPERTINO_MINIMIZE_DEBUG"))
            fprintf(stderr, "[cupertino-minimize] set_minimized from %p\n", (void*)W.get());
        Event::bus()->m_events.window.minimize.emit(W, true);
    })};
}

static void dispatchTag(PHLWINDOW w, const char* tag) {
    char buf[160];
    snprintf(buf, sizeof buf, "hl.dsp.window.tag({ tag = \"%s\", window = \"address:0x%lx\" })", tag, (unsigned long)(uintptr_t)w.get());
    HyprlandAPI::invokeHyprctlCommand("dispatch", buf);
}

// Cửa sổ đã gắn tag. Mỗi lần đọc lại config (hyprctl reload…) Hyprland XOÁ tag động →
// app tự vẽ nút bị hyprbars vẽ thêm thanh = 2 bộ nút, popup X11 lại có viền/bóng…
// Sau reload: gắn lại tag cho các cửa sổ này.
struct STagged {
    PHLWINDOWREF window;
    std::string  tag;
};
static std::vector<STagged> g_tagged;

static void addTag(PHLWINDOW w, const std::string& tag) {
    std::erase_if(g_tagged, [](const auto& t) { return !t.window; });
    if (std::ranges::none_of(g_tagged, [&](const auto& t) { return t.window.lock() == w && t.tag == tag; }))
        g_tagged.push_back({w, tag});
    dispatchTag(w, ("+" + tag).c_str());
}
static void tagCSD(PHLWINDOW w) {
    addTag(w, "cupertino_csd");
}

static void onConfigReloaded() {
    std::erase_if(g_tagged, [](const auto& t) { return !t.window; });
    for (auto& t : g_tagged)
        if (auto w = t.window.lock())
            dispatchTag(w, ("+" + t.tag).c_str());
}

// ── Cửa sổ X11 (XWayland) ───────────────────────────────────────────────────
// Trên X11, menu / tooltip / combo / gợi ý… của app là CỬA SỔ riêng (Wayland thì là popup, không bao
// giờ dính window rule). Rule của Hyprland không xem được loại cửa sổ X11, nên trước đây phải đoán theo
// tên app (VirtualBox, Java…). Ở đây đọc thẳng điều app khai báo: override-redirect, _NET_WM_WINDOW_TYPE,
// cửa sổ phụ (transient), modal, _MOTIF_WM_HINTS không viền.
static bool hasType(const CXWaylandSurface& x, std::initializer_list<const char*> names) {
    for (auto n : names) {
        auto it = HYPRATOMS.find(n);
        if (it != HYPRATOMS.end() && it->second != 0 && std::ranges::find(x.m_atoms, it->second) != x.m_atoms.end())
            return true;
    }
    return false;
}
// _MOTIF_WM_HINTS { flags, functions, decorations, … }: bit 2 của flags = có trường decorations;
// decorations = 0 → app không cần khung, tự vẽ thanh tiêu đề. Hyprland không lưu giá trị này nên
// đọc thẳng bằng kết nối X riêng (không chen vào kết nối của bộ quản lý cửa sổ).
static bool x11NoDecorations(uint32_t xid) {
    static xcb_connection_t* c    = nullptr;
    static xcb_atom_t        atom = XCB_ATOM_NONE;
    if (!c) {
        const char* disp = getenv("DISPLAY");
        if (!disp || !*disp)
            return false;
        c = xcb_connect(disp, nullptr);
        if (xcb_connection_has_error(c)) {
            xcb_disconnect(c);
            c = nullptr;
            return false;
        }
        auto r = xcb_intern_atom_reply(c, xcb_intern_atom(c, 1, 15, "_MOTIF_WM_HINTS"), nullptr);
        if (r) {
            atom = r->atom;
            free(r);
        }
    }
    if (atom == XCB_ATOM_NONE || xcb_connection_has_error(c))
        return false;
    bool ret = false;
    auto r   = xcb_get_property_reply(c, xcb_get_property(c, 0, xid, atom, XCB_GET_PROPERTY_TYPE_ANY, 0, 5), nullptr);
    if (r) {
        if (r->format == 32 && xcb_get_property_value_length(r) >= 12) {
            auto v = (const uint32_t*)xcb_get_property_value(r);
            ret    = (v[0] & 2) && v[2] == 0;
        }
        free(r);
    }
    return ret;
}

static void classifyX11(PHLWINDOW w) {
    auto& be = w->backend();
    if (be.type() != Desktop::View::eBackendType::WINDOW_BACKEND_X11)
        return;
    const auto TR   = be.traits();
    auto       xs   = static_cast<Desktop::View::CX11Backend&>(be).m_xwaylandSurface.lock();
    const bool menu = xs &&
        hasType(*xs,
                {"_NET_WM_WINDOW_TYPE_MENU", "_NET_WM_WINDOW_TYPE_DROPDOWN_MENU", "_NET_WM_WINDOW_TYPE_POPUP_MENU", "_NET_WM_WINDOW_TYPE_TOOLTIP",
                 "_NET_WM_WINDOW_TYPE_COMBO", "_NET_WM_WINDOW_TYPE_DND", "_NET_WM_WINDOW_TYPE_NOTIFICATION"});
    const bool popup  = TR.overrideRedirect || menu;
    const bool dialog = !popup &&
        (TR.modal || TR.transient || (xs && hasType(*xs, {"_NET_WM_WINDOW_TYPE_DIALOG", "_NET_WM_WINDOW_TYPE_UTILITY", "_NET_WM_WINDOW_TYPE_SPLASH"})));
    if (getenv("CUPERTINO_MINIMIZE_DEBUG"))
        fprintf(stderr, "[cupertino-minimize] x11 %p OR=%d menu=%d modal=%d transient=%d noborder=%d nofocus=%d float=%d\n", (void*)w.get(),
                TR.overrideRedirect, menu, TR.modal, TR.transient, xs ? x11NoDecorations(xs->m_xID) : -1, TR.suggestsNoInitialFocus, TR.suggestsFloat);
    if (popup)
        addTag(w, "cupertino_popup");
    else {
        if (dialog)
            addTag(w, "cupertino_dialog");
        // _MOTIF_WM_HINTS không viền: app tự vẽ thanh tiêu đề + nút (ONLYOFFICE, Steam, Spotify…)
        if (xs && x11NoDecorations(xs->m_xID))
            tagCSD(w);
    }
}

static void onWindowOpen(PHLWINDOW w) {
    if (w)
        classifyX11(w);
    if (!PROTO::xdgShell)
        return;
    // window.open chỉ phát một lần cho mỗi cửa sổ → không cần đánh dấu đã gửi
    int n = 0, hit = 0;
    for (auto& tl : PROTO::xdgShell->m_toplevels) {
        n++;
        if (tl->m_window.lock() == w) {
            hit++;
            advertise(tl.get());
            hookMinimize(tl);
            if (tl->m_resource && !wantsServerSide(tl.get()))
                tagCSD(w);
        }
    }
    if (getenv("CUPERTINO_MINIMIZE_DEBUG"))
        fprintf(stderr, "[cupertino-minimize] open %p: %d toplevels, %d matched\n", (void*)w.get(), n, hit);
    (void)n;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    PHANDLE = handle;

    if (std::string{__hyprland_api_get_hash()} != std::string{__hyprland_api_get_client_hash()}) {
        HyprlandAPI::addNotification(PHANDLE, "[cupertino-minimize] Version mismatch — chạy lại scripts/build-hyprbars.sh",
                                     CHyprColor{1.0, 0.2, 0.2, 1.0}, 5000);
        throw std::runtime_error("[cupertino-minimize] Version mismatch");
    }

    static auto P = Event::bus()->m_events.window.open.listen([](PHLWINDOW w) { onWindowOpen(w); });
    static auto P2 = Event::bus()->m_events.config.reloaded.listen([] { onConfigReloaded(); });

    // Cửa sổ đã mở trước khi nạp plugin
    if (PROTO::xdgShell)
        for (auto& tl : PROTO::xdgShell->m_toplevels) {
            advertise(tl.get());
            hookMinimize(tl);
            // Nạp lại plugin giữa phiên (build-hyprbars.sh): chỉ gắn tag khi CHẮC app tự vẽ viền.
            // "Chưa biết" mà gắn tag thì hyprbars giấu thanh của app cần nó (VS Code native titlebar)
            // và không hiện lại kể cả khi tag mất sau reload (hyprbars chỉ xét lại khi rule đổi).
            if (auto w = tl->m_window.lock(); w && tl->m_resource && decorationMode(tl.get()) == 0)
                tagCSD(w);
        }

    return {"cupertino-minimize", "Yellow minimize button for every Wayland app (GTK4, Chrome, Firefox…); tags client-decorated windows (cupertino_csd) and X11 popups/dialogs", "Cupertino Plasma", "1.0"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_minHooks.clear();
    g_tagged.clear();
}
