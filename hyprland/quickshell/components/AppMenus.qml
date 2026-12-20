import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs
import qs.services

// Menu ứng dụng trên Menu Bar kiểu macOS: [Tên app] Tệp Sửa Xem (Đi) Cửa sổ Trợ giúp.
// App Linux trên Wayland không xuất menu toàn cục, nên đây là bộ menu chuẩn của macOS:
// mỗi mục gửi phím tắt tương ứng tới cửa sổ đang dùng qua hàm cupertino_menu() của
// Hyprland (hypr/conf/mackeys.lua) — app thường Ctrl+…, terminal Ctrl+Shift….
// Đang mở một menu thì rê chuột sang tiêu đề khác sẽ chuyển menu, như macOS.
Row {
    id: root
    required property var barWindow
    required property string appName
    required property string appClass       // class Hyprland của cửa sổ đang focus ("" = màn hình nền)
    property string openMenu: ""
    // Có tai thỏ: chỉ hiện các menu vừa trong khoảng này (px tính từ mép trái), menu thừa ẩn hẳn
    // như macOS, không bị cắt giữa chữ
    property real maxRight: Infinity
    function fitsAt(i, w) {
        if (maxRight === Infinity) return true;
        let x = 0;
        for (let j = 0; j < i && j < menuRep.count; j++) {
            const it = menuRep.itemAt(j);
            if (it) x += it.implicitWidth + root.spacing;
        }
        return x + w <= maxRight;
    }
    spacing: 0

    readonly property bool isFinder: appClass === "" || /nautilus/i.test(appClass)
    readonly property var appWindows: appClass === "" ? []
        : Apps.clients.filter(c => c.class === appClass && c.workspace && c.workspace.id !== -99)

    // Chọn một mục: đóng menu TRƯỚC, đợi Hyprland nhả khoá focus của menu (HyprlandFocusGrab)
    // rồi mới gửi phím tắt — gửi ngay thì phím bị khoá focus nuốt mất, mục menu "chết".
    // Thư mục Tài liệu / Màn hình nền / Tải về thật của máy (có máy đặt tên tiếng Việt, tiếng Đức…)
    property var xdg: ({})
    Process {
        running: true
        command: ["sh", "-c", "for d in DOCUMENTS DESKTOP DOWNLOAD; do printf '%s=%s\\n' $d \"$(xdg-user-dir $d 2>/dev/null)\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const o = {};
                for (const l of text.split("\n")) { const i = l.indexOf("="); if (i > 0 && l.slice(i + 1) !== "") o[l.slice(0, i)] = l.slice(i + 1); }
                root.xdg = o;
            }
        }
    }
    function xdgDir(key, fallback) { return root.xdg[key] || fallback }

    // cửa sổ đang dùng có đang toàn màn hình (nút 🟢 / Super+F) → menu ghi "Thoát chế độ toàn màn hình"
    readonly property bool activeFullscreen: {
        const t = Hyprland.activeToplevel;
        if (!t) return false;
        const c = Apps.clients.find(x => x.address === "0x" + t.address || x.address === t.address);
        return !!c && (c.fullscreen || 0) !== 0;
    }
    property string pendingAct: ""
    Timer { id: actDelay; interval: 150; onTriggered: { const a = root.pendingAct; root.pendingAct = ""; root.run(a) } }
    function act(a) {
        openMenu = "";
        pendingAct = a;
        actDelay.restart();
    }
    function run(a) {
        if (/^m:[a-z_]+$/.test(a)) Quickshell.execDetached(["hyprctl", "eval", `cupertino_menu("${a.slice(2)}")`]);
        else if (root.keySpec.test(a)) Quickshell.execDetached(["hyprctl", "eval", `cupertino_keys("${a.slice(2)}")`]);
        else if (a === "spotlight") ShellState.toggleSpotlight();
        else if (a === "mission") ShellState.toggleMissionControl();
        else if (a === "launchpad") ShellState.toggleLaunchpad();
        else if (a === "about") ShellState.openSettings("about");
        else if (a === "settings") ShellState.openSettings("");
        else if (a === "help") Apps.openPath("https://github.com/bquangthien25-hub/macland#readme");
        else if (a === "finder") Quickshell.execDetached([Apps.openFrontScript, "--class", "org.gnome.Nautilus", "--", "nautilus", "--new-window"]);
        else if (a.startsWith("go:")) Quickshell.execDetached([Apps.openFrontScript, "--class", "org.gnome.Nautilus", "--", "nautilus", "--new-window", a.slice(3)]);
        else if (a.startsWith("focus:")) Apps.focusAddress(a.slice(6));
    }

    // "k:CTRL+SHIFT+P" hoặc hợp âm "k:CTRL+K CTRL+O" → gửi đúng tổ hợp phím đó (mackeys.lua: cupertino_keys)
    readonly property var keySpec: /^k:(?:(?:CTRL|SHIFT|ALT|SUPER)\+)*[A-Za-z0-9_]{1,12}(?: (?:(?:CTRL|SHIFT|ALT|SUPER)\+)*[A-Za-z0-9_]{1,12}){0,2}$/
    readonly property var keyGlyph: ({ CTRL: "Ctrl", SHIFT: "Shift", ALT: "Alt", SUPER: "Super", grave: "`", slash: "/", minus: "-", equal: "=",
                                       Up: "↑", Down: "↓", Left: "←", Right: "→", Return: "Enter", comma: ",", period: "." })
    function keyLabel(spec) {
        return spec.split(" ").map(ch => ch.split("+").map(t => keyGlyph[t] || t).join("+")).join(" ");
    }
    function k(vi, en, spec) { return it(vi, en, keyLabel(spec), "k:" + spec) }

    // Bộ menu riêng theo app (app Wayland không xuất menu toàn cục — xem chú thích đầu tệp)
    readonly property string profile: /^(code(-oss|-url-handler|-insiders)?|(vs)?codium|cursor|com\.microsoft\.VSCode(Insiders)?|com\.visualstudio\.code(-oss)?|com\.vscodium\.codium)$/i.test(appClass) ? "code"
        : /firefox|librewolf|zen|waterfox|floorp/i.test(appClass) ? "firefox"
        : /chrom|brave|microsoft-edge|vivaldi|opera/i.test(appClass) ? "chromium" : ""

    function codeMenus() {
        return [
            { key: "file", title: Tr.t("File", "Tệp"), items: [
                k("Tệp văn bản mới", "New Text File", "CTRL+N"),
                k("Cửa sổ mới", "New Window", "CTRL+SHIFT+N"),
                sep(),
                k("Mở tệp…", "Open File…", "CTRL+O"),
                k("Mở thư mục…", "Open Folder…", "CTRL+K CTRL+O"),
                k("Mở gần đây…", "Open Recent…", "CTRL+R"),
                sep(),
                k("Lưu", "Save", "CTRL+S"),
                k("Lưu thành…", "Save As…", "CTRL+SHIFT+S"),
                sep(),
                k("Tuỳ chọn: Cài đặt", "Preferences: Settings", "CTRL+comma"),
                sep(),
                k("Đóng trình soạn", "Close Editor", "CTRL+W"),
                k("Đóng thư mục", "Close Folder", "CTRL+K F"),
                k("Đóng cửa sổ", "Close Window", "CTRL+SHIFT+W")
            ] },
            { key: "edit", title: Tr.t("Edit", "Sửa"), items: [
                k("Hoàn tác", "Undo", "CTRL+Z"),
                k("Làm lại", "Redo", "CTRL+SHIFT+Z"),
                sep(),
                k("Cắt", "Cut", "CTRL+X"),
                k("Sao chép", "Copy", "CTRL+C"),
                k("Dán", "Paste", "CTRL+V"),
                sep(),
                k("Tìm", "Find", "CTRL+F"),
                k("Thay thế", "Replace", "CTRL+H"),
                k("Tìm trong các tệp", "Find in Files", "CTRL+SHIFT+F"),
                k("Thay thế trong các tệp", "Replace in Files", "CTRL+SHIFT+H"),
                sep(),
                k("Bật/tắt chú thích dòng", "Toggle Line Comment", "CTRL+slash"),
                k("Bật/tắt chú thích khối", "Toggle Block Comment", "CTRL+SHIFT+A")
            ] },
            { key: "selection", title: Tr.t("Selection", "Vùng chọn"), items: [
                k("Chọn tất cả", "Select All", "CTRL+A"),
                k("Mở rộng vùng chọn", "Expand Selection", "SHIFT+ALT+Right"),
                k("Thu hẹp vùng chọn", "Shrink Selection", "SHIFT+ALT+Left"),
                sep(),
                k("Chép dòng lên", "Copy Line Up", "CTRL+SHIFT+ALT+Up"),
                k("Chép dòng xuống", "Copy Line Down", "CTRL+SHIFT+ALT+Down"),
                k("Chuyển dòng lên", "Move Line Up", "ALT+Up"),
                k("Chuyển dòng xuống", "Move Line Down", "ALT+Down"),
                sep(),
                k("Thêm con trỏ phía trên", "Add Cursor Above", "SHIFT+ALT+Up"),
                k("Thêm con trỏ phía dưới", "Add Cursor Below", "SHIFT+ALT+Down"),
                k("Thêm lần xuất hiện kế tiếp", "Add Next Occurrence", "CTRL+D"),
                k("Chọn mọi lần xuất hiện", "Select All Occurrences", "CTRL+SHIFT+L")
            ] },
            { key: "view", title: Tr.t("View", "Xem"), items: [
                k("Bảng lệnh…", "Command Palette…", "CTRL+SHIFT+P"),
                sep(),
                k("Explorer", "Explorer", "CTRL+SHIFT+E"),
                k("Tìm kiếm", "Search", "CTRL+SHIFT+F"),
                k("Quản lý mã nguồn", "Source Control", "CTRL+SHIFT+G"),
                k("Chạy và gỡ lỗi", "Run and Debug", "CTRL+SHIFT+D"),
                k("Tiện ích mở rộng", "Extensions", "CTRL+SHIFT+X"),
                sep(),
                k("Sự cố", "Problems", "CTRL+SHIFT+M"),
                k("Đầu ra", "Output", "CTRL+SHIFT+U"),
                k("Terminal", "Terminal", "CTRL+grave"),
                sep(),
                k("Bật/tắt thanh bên", "Toggle Primary Side Bar", "CTRL+B"),
                k("Ngắt dòng", "Word Wrap", "ALT+Z"),
                k("Phóng to", "Zoom In", "CTRL+equal"),
                k("Thu nhỏ", "Zoom Out", "CTRL+minus"),
                k("Toàn màn hình", "Full Screen", "F11")
            ] },
            { key: "go", title: Tr.t("Go", "Đi"), items: [
                k("Lùi", "Back", "CTRL+ALT+minus"),
                k("Tiến", "Forward", "CTRL+SHIFT+minus"),
                sep(),
                k("Đi tới tệp…", "Go to File…", "CTRL+P"),
                k("Đi tới ký hiệu trong workspace…", "Go to Symbol in Workspace…", "CTRL+T"),
                k("Đi tới ký hiệu trong tệp…", "Go to Symbol in Editor…", "CTRL+SHIFT+O"),
                k("Đi tới định nghĩa", "Go to Definition", "F12"),
                k("Đi tới tham chiếu", "Go to References", "SHIFT+F12"),
                k("Đi tới dòng…", "Go to Line…", "CTRL+G"),
                sep(),
                k("Sự cố kế tiếp", "Next Problem", "F8"),
                k("Sự cố trước", "Previous Problem", "SHIFT+F8")
            ] },
            { key: "run", title: Tr.t("Run", "Chạy"), items: [
                k("Bắt đầu gỡ lỗi", "Start Debugging", "F5"),
                k("Chạy không gỡ lỗi", "Run Without Debugging", "CTRL+F5"),
                k("Dừng gỡ lỗi", "Stop Debugging", "SHIFT+F5"),
                k("Khởi động lại", "Restart Debugging", "CTRL+SHIFT+F5"),
                sep(),
                k("Bước qua", "Step Over", "F10"),
                k("Bước vào", "Step Into", "F11"),
                k("Bước ra", "Step Out", "SHIFT+F11"),
                sep(),
                k("Bật/tắt điểm dừng", "Toggle Breakpoint", "F9")
            ] },
            { key: "terminal", title: "Terminal", items: [
                k("Terminal mới", "New Terminal", "CTRL+SHIFT+grave"),
                k("Chia đôi terminal", "Split Terminal", "CTRL+SHIFT+5"),
                sep(),
                k("Chạy tác vụ build…", "Run Build Task…", "CTRL+SHIFT+B")
            ] }
        ];
    }
    function browserMenus(ff) {
        return [
            { key: "file", title: Tr.t("File", "Tệp"), items: [
                k("Tab mới", "New Tab", "CTRL+T"),
                k("Cửa sổ mới", "New Window", "CTRL+N"),
                ff ? k("Cửa sổ riêng tư mới", "New Private Window", "CTRL+SHIFT+P")
                   : k("Cửa sổ ẩn danh mới", "New Incognito Window", "CTRL+SHIFT+N"),
                k("Mở địa chỉ…", "Open Location…", "CTRL+L"),
                k("Mở tệp…", "Open File…", "CTRL+O"),
                sep(),
                k("Đóng tab", "Close Tab", "CTRL+W"),
                k("Đóng cửa sổ", "Close Window", "CTRL+SHIFT+W"),
                sep(),
                k("Lưu trang thành…", "Save Page As…", "CTRL+S"),
                k("In…", "Print…", "CTRL+P")
            ] },
            { key: "edit", title: Tr.t("Edit", "Sửa"), items: [
                k("Hoàn tác", "Undo", "CTRL+Z"),
                k("Làm lại", "Redo", "CTRL+SHIFT+Z"),
                sep(),
                k("Cắt", "Cut", "CTRL+X"),
                k("Sao chép", "Copy", "CTRL+C"),
                k("Dán", "Paste", "CTRL+V"),
                k("Chọn tất cả", "Select All", "CTRL+A"),
                sep(),
                k("Tìm trong trang…", "Find in Page…", "CTRL+F")
            ] },
            { key: "view", title: Tr.t("View", "Xem"), items: [
                k("Tải lại trang", "Reload Page", "CTRL+R"),
                k("Tải lại bỏ qua bộ nhớ đệm", "Force Reload", "CTRL+SHIFT+R"),
                sep(),
                k("Phóng to", "Zoom In", "CTRL+equal"),
                k("Thu nhỏ", "Zoom Out", "CTRL+minus"),
                k("Kích thước thực", "Actual Size", "CTRL+0"),
                sep(),
                k("Toàn màn hình", "Full Screen", "F11"),
                k("Công cụ nhà phát triển", "Developer Tools", "CTRL+SHIFT+I"),
                k("Xem mã nguồn trang", "View Page Source", "CTRL+U")
            ] },
            { key: "history", title: Tr.t("History", "Lịch sử"), items: [
                k("Lùi", "Back", "ALT+Left"),
                k("Tiến", "Forward", "ALT+Right"),
                k("Trang chủ", "Home", "ALT+Home"),
                sep(),
                k("Mở lại tab vừa đóng", "Reopen Closed Tab", "CTRL+SHIFT+T"),
                k("Hiện toàn bộ lịch sử", "Show All History", "CTRL+H"),
                k("Xoá lịch sử gần đây…", "Clear Recent History…", "CTRL+SHIFT+Delete")
            ] },
            { key: "bookmarks", title: Tr.t("Bookmarks", "Dấu trang"), items: [
                k("Đánh dấu trang này", "Bookmark This Page", "CTRL+D"),
                k("Đánh dấu mọi tab…", "Bookmark All Tabs…", "CTRL+SHIFT+D"),
                sep(),
                k("Quản lý dấu trang", "Manage Bookmarks", "CTRL+SHIFT+O"),
                k("Hiện/ẩn thanh dấu trang", "Toggle Bookmarks Toolbar", "CTRL+SHIFT+B")
            ] }
        ];
    }

    readonly property string home: Quickshell.env("HOME")
    function sep() { return { sep: true } }
    function it(vi, en, sc, a, extra) { return Object.assign({ text: Tr.t(en, vi), sc: sc || "", act: a }, extra || {}) }

    readonly property var menus: {
        const app = appName;
        const out = [];
        out.push({ key: "app", title: app, bold: true, items: isFinder && appClass === "" ? [
            it("Giới thiệu về Finder", "About Finder", "", "about"),
            sep(),
            it("Cài đặt…", "Settings…", "Ctrl+,", "settings"),
            sep(),
            it("Ẩn ứng dụng khác", "Hide Others", "", "m:hide_others"),
            it("Hiện tất cả", "Show All", "", "m:show_all")
        ] : [
            it("Cài đặt…", "Settings…", "Ctrl+,", "m:settings"),
            sep(),
            it("Ẩn " + app, "Hide " + app, "", "m:hide"),
            it("Ẩn ứng dụng khác", "Hide Others", "", "m:hide_others"),
            it("Hiện tất cả", "Show All", "", "m:show_all"),
            sep(),
            it("Thoát " + app, "Quit " + app, "Ctrl+Q", "m:quit")
        ] });
        if (profile === "code") for (const m of codeMenus()) out.push(m);
        else if (profile !== "") for (const m of browserMenus(profile === "firefox")) out.push(m);
        if (profile === "") out.push({ key: "file", title: Tr.t("File", "Tệp"), items: isFinder ? [
            it("Cửa sổ Finder mới", "New Finder Window", "Ctrl+N", "finder"),
            it("Tab mới", "New Tab", "Ctrl+T", "m:new_tab"),
            sep(),
            it("Đóng cửa sổ", "Close Window", "Ctrl+W", "m:close")
        ] : [
            it("Cửa sổ mới", "New Window", "Ctrl+N", "m:new_window"),
            it("Tab mới", "New Tab", "Ctrl+T", "m:new_tab"),
            it("Mở…", "Open…", "Ctrl+O", "m:open"),
            sep(),
            it("Đóng", "Close", "Ctrl+W", "m:close"),
            it("Lưu", "Save", "Ctrl+S", "m:save"),
            sep(),
            it("In…", "Print…", "Ctrl+P", "m:print")
        ] });
        if (profile === "") out.push({ key: "edit", title: Tr.t("Edit", "Sửa"), items: [
            it("Hoàn tác", "Undo", "Ctrl+Z", "m:undo"),
            it("Làm lại", "Redo", "Ctrl+Shift+Z", "m:redo"),
            sep(),
            it("Cắt", "Cut", "Ctrl+X", "m:cut"),
            it("Sao chép", "Copy", "Ctrl+C", "m:copy"),
            it("Dán", "Paste", "Ctrl+V", "m:paste"),
            it("Chọn tất cả", "Select All", "Ctrl+A", "m:select_all"),
            sep(),
            it("Tìm…", "Find…", "Ctrl+F", "m:find")
        ] });
        if (profile === "") out.push({ key: "view", title: Tr.t("View", "Xem"), items: [
            it("Phóng to", "Zoom In", "Ctrl++", "m:zoom_in"),
            it("Thu nhỏ", "Zoom Out", "Ctrl+−", "m:zoom_out"),
            it("Kích thước thực", "Actual Size", "Ctrl+0", "m:actual_size"),
            sep(),
            activeFullscreen ? it("Thoát chế độ toàn màn hình", "Exit Full Screen", "Super+F", "m:fullscreen")
                             : it("Vào chế độ toàn màn hình", "Enter Full Screen", "Super+F", "m:fullscreen")
        ] });
        if (isFinder) out.push({ key: "go", title: Tr.t("Go", "Đi"), items: [
            it("Gần đây", "Recents", "", "go:recent:///"),
            it("Tài liệu", "Documents", "", "go:" + xdgDir("DOCUMENTS", home + "/Documents")),
            it("Màn hình nền", "Desktop", "", "go:" + xdgDir("DESKTOP", home + "/Desktop")),
            it("Tải về", "Downloads", "", "go:" + xdgDir("DOWNLOAD", home + "/Downloads")),
            it("Thư mục người dùng", "Home", "", "go:" + home),
            sep(),
            it("Ứng dụng", "Applications", "", "launchpad"),
            it("Thùng rác", "Trash", "", "go:trash:///")
        ] });
        const win = [
            it("Thu nhỏ", "Minimize", "Super+↓", "m:minimize"),
            it("Thu phóng", "Zoom", "", "m:zoom"),
            it("Căn giữa", "Center", "", "m:center"),
            sep(),
            it("Xếp sang trái màn hình", "Tile Window to Left of Screen", "Super+←", "m:tile_left"),
            it("Xếp sang phải màn hình", "Tile Window to Right of Screen", "Super+→", "m:tile_right"),
            sep(),
            it("Mission Control", "Mission Control", "Super+Tab", "mission"),
            it("Đưa tất cả ra trước", "Bring All to Front", "", "m:show_all")
        ];
        if (appWindows.length > 0) {
            win.push(sep());
            for (const c of appWindows.slice(0, 12))
                win.push({ text: c.title || app, sc: "", act: "focus:" + c.address, checked: c.focusHistoryID === 0 });
        }
        out.push({ key: "window", title: Tr.t("Window", "Cửa sổ"), items: win });
        out.push({ key: "help", title: Tr.t("Help", "Trợ giúp"), items: [
            it("Tìm kiếm", "Search", "Super+Space", "spotlight"),
            it("Trợ giúp " + app, app + " Help", "", "m:help"),
            sep(),
            it("Hướng dẫn MacLand", "MacLand Help", "", "help")
        ] });
        return out;
    }

    Repeater {
        id: menuRep
        model: root.menus
        delegate: BarButton {
            id: title
            required property var modelData
            required property int index
            visible: menuRep.count >= 0 && root.fitsAt(index, implicitWidth)
            readonly property bool isOpen: root.openMenu === modelData.key
            padding: 8
            active: isOpen
            onClicked: root.openMenu = isOpen ? "" : modelData.key
            onHoveredChanged: if (hovered && root.openMenu !== "" && !title.isOpen) root.openMenu = title.modelData.key
            Text {
                textFormat: Text.PlainText
                anchors.verticalCenter: parent.verticalCenter
                text: title.modelData.title
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
                font.weight: title.modelData.bold ? Font.Bold : Font.Normal
                elide: Text.ElideRight
                width: Math.min(implicitWidth, 220)
            }

            PopupWindow {
                id: pop
                visible: title.isOpen
                color: "transparent"
                anchor.window: root.barWindow
                anchor.item: title
                anchor.edges: Edges.Bottom | Edges.Left
                anchor.gravity: Edges.Bottom | Edges.Right
                anchor.margins.top: 3
                implicitWidth: Math.max(230, col.widest + 90)
                implicitHeight: col.implicitHeight + 10
                DeferredGrab {
                    want: pop.visible
                    windows: [pop, root.barWindow]
                    onCleared: if (root.openMenu === title.modelData.key) root.openMenu = ""
                }
                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusMenu
                    color: Theme.glassStrong
                    LiquidGlass { radius: parent.radius }
                    border.width: 1
                    border.color: Theme.border
                    Column {
                        id: col
                        y: 5
                        width: parent.width
                        readonly property bool hasChecks: title.modelData.items.some(i => i.checked)
                        property real widest: 0
                        Repeater {
                            model: title.modelData.items
                            MenuItem {
                                required property var modelData
                                separator: modelData.sep === true
                                text: modelData.text || ""
                                shortcut: modelData.sc || ""
                                checked: modelData.checked === true
                                onTriggered: root.act(modelData.act)
                                TextMetrics { id: tw; font.family: Theme.font; font.pixelSize: Theme.fontSize; text: (modelData.text || "") + "    " + (modelData.sc || "") }
                                Component.onCompleted: col.widest = Math.max(col.widest, tw.width)
                            }
                        }
                    }
                }
            }
        }
    }
}
