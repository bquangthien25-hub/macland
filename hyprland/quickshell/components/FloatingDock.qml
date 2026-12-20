import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import qs
import qs.services

// Dock nổi macOS: [Ghim] | [Đang chạy] | [Downloads · Cửa sổ thu nhỏ · Thùng rác]
// Phóng to icon theo con trỏ, tự ẩn khi có cửa sổ chạm tới, hiện lại khi rê chuột xuống cạnh dưới.
PanelWindow {
    id: dock
    required property var modelData
    screen: modelData

    // ── Ứng dụng có sẵn để ghim (Prefs.defaultDockPins chọn mặc định; người dùng thêm / xoá bằng
    // chuột phải). ids: thử lần lượt các .desktop id; match: regex class cửa sổ Hyprland.
    readonly property var pinnedSpec: [
        { key: "finder",    name: "Finder",      ids: ["org.gnome.Nautilus", "thunar", "org.kde.dolphin", "nemo"], match: "nautilus|thunar|dolphin|nemo", icon: "system-file-manager" },
        { key: "launchpad", name: "Launchpad",   action: "launchpad", icon: "view-app-grid" },
        { key: "browser",   name: "",            ids: ["org.mozilla.firefox", "firefox", "brave-browser", "com.brave.Browser", "google-chrome", "chromium-browser"], match: "firefox|brave|chrom" },
        { key: "messages",  name: "",            ids: ["org.telegram.desktop", "vesktop", "discord", "com.discordapp.Discord", "signal-desktop", "org.signal.Signal"], match: "telegram|discord|vesktop|signal" },
        { key: "mail",      name: "Mail",        ids: ["org.mozilla.Thunderbird", "thunderbird", "net.thunderbird.Thunderbird", "org.gnome.Geary", "geary"], match: "thunderbird|geary" },
        { key: "maps",      name: "Maps",        ids: ["org.gnome.Maps"], match: "org\\.gnome\\.Maps" },
        { key: "photos",    name: "Photos",      ids: ["org.gnome.Loupe", "org.gnome.Shotwell", "shotwell"], match: "loupe|shotwell" },
        { key: "calendar",  name: "Calendar",    ids: ["org.gnome.Calendar"], match: "org\\.gnome\\.Calendar" },
        { key: "contacts",  name: "Contacts",    ids: ["org.gnome.Contacts"], match: "org\\.gnome\\.Contacts" },
        { key: "music",     name: "",            ids: ["spotify", "com.spotify.Client", "spotify-launcher", "org.gnome.Music", "io.bassi.Amberol", "org.gnome.Rhythmbox3", "rhythmbox", "org.gnome.Lollypop", "org.kde.elisa", "org.gnome.Decibels"], match: "spotify|music|amberol|rhythmbox|lollypop|elisa|decibels" },
        { key: "notes",     name: "Notes",       ids: ["org.gnome.TextEditor", "obsidian", "md.obsidian.Obsidian", "org.gnome.gedit"], match: "texteditor|obsidian|gedit" },
        { key: "office",    name: "",            ids: ["org.onlyoffice.desktopeditors", "onlyoffice-desktopeditors"], match: "onlyoffice|DesktopEditors" },
        { key: "appstore",  name: "App Store",   ids: ["org.gnome.Software"], match: "org\\.gnome\\.Software" },
        { key: "terminal",  name: "Terminal",    ids: ["org.gnome.Ptyxis"], match: "^org\\.gnome\\.Ptyxis$" },
        { key: "settings",  name: "System Settings", ids: ["org.gnome.Settings"], match: "^org\\.quickshell$|control-center|org\\.gnome\\.Settings", icon: "preferences-system",
          action: "settings" }
    ]

    anchors { bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    implicitHeight: dock.iconMax + bgHeight - dock.iconSize + Theme.dockMargin + 44
    color: "transparent"
    WlrLayershell.namespace: "quickshell:dock"
    WlrLayershell.layer: WlrLayer.Top

    readonly property int pad: 8
    // Màn hình hẹp: thu nhỏ đều cả dock cho vừa màn hình, kể cả lúc phóng to (như macOS).
    // Phần phóng to thêm ≈ 2.7 × (iconMax − icon) quanh con trỏ.
    readonly property int nIcons: items.filter(it => it.kind !== "sep").length
    readonly property real fit: {
        const avail = (screen ? screen.width : 1920) - 24 - pad * 2;
        const fixed = (items.length - nIcons) * sepWidth + (items.length - 1) * spacing;
        const need = nIcons * Theme.dockIcon + 2.7 * (Theme.dockIconMax - Theme.dockIcon);
        return Math.max(0.5, Math.min(1, (avail - fixed) / need));
    }
    readonly property int iconSize: Math.round(Theme.dockIcon * fit)
    readonly property int iconMax: Math.round(Theme.dockIconMax * fit)
    readonly property int bgHeight: dock.iconSize + pad * 2
    readonly property int spacing: 4
    readonly property int sepWidth: 17

    // ── Dữ liệu ──
    // Ghim: thứ tự & danh sách do người dùng chọn (Prefs.dockPins — chuột phải icon để Giữ / Xoá)
    function esc(t) { return t.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") }
    readonly property var pinned: {
        DesktopEntries.applications.values.length; // phụ thuộc: cập nhật khi .desktop thay đổi
        const out = [];
        for (const key of Prefs.dockPins) {
            if (key.startsWith("app:")) {
                const entry = DesktopEntries.byId(key.slice(4));
                if (!entry || out.some(o => o.entryId === entry.id)) continue;
                out.push({ kind: "app", key: "pin:" + key, pinKey: key, name: entry.name, entryId: entry.id, icon: entry.icon,
                           match: "", action: "", cmd: null });
                continue;
            }
            const p = pinnedSpec.find(x => x.key === key);
            if (!p) continue;
            let entry = null;
            for (const id of (p.ids || [])) { entry = DesktopEntries.byId(id); if (entry) break; }
            if (!entry && !p.action && !p.cmd) continue;
            // Nhóm (browser, music…) = MỘT app đã cài (entry đầu tiên tìm thấy). Cửa sổ khớp CHÍNH XÁC
            // theo entry đó (Apps.windowsForEntry) — regex `match` chỉ còn cho mục không có app
            // riêng (Settings của shell): trước đây "firefox|brave|chrom" làm Chrome bị tính là Firefox.
            out.push({ kind: "app", key: "pin:" + p.key, pinKey: p.key, name: p.name || (entry ? entry.name : p.key),
                       entryId: entry ? entry.id : "", icon: p.icon || (entry ? entry.icon : ""),
                       match: p.action ? (p.match || "") : "", action: p.action || "", cmd: p.cmd || null });
        }
        return out;
    }
    // desktop id → khoá ghim (Launchpad dùng để hiện "Thêm vào Dock" / "Xoá khỏi Dock")
    onPinnedChanged: publishPins()
    Component.onCompleted: publishPins()
    function publishPins() {
        const m = {};
        for (const p of pinned) if (p.entryId) m[p.entryId] = p.pinKey;
        ShellState.dockPinnedIds = m;
    }
    // Cửa sổ của một ô Dock (mọi cửa sổ: đang hiện, ở Space khác, đã thu nhỏ)
    function windowsFor(m) {
        if (!m || m.kind !== "app") return [];
        if (m.entryId) return Apps.windowsForEntry(DesktopEntries.byId(m.entryId));
        if (m.match) return Apps.windowsOf(m.match).filter(c => Apps.dockWindow(c));
        if (m.appKey) return Apps.clients.filter(c => Apps.dockWindow(c) && Apps.appKeyFor(c) === m.appKey);
        return [];
    }
    // App đang chạy nhưng không ghim: nhóm cửa sổ theo app (Apps.appKeyFor — khớp chính xác)
    readonly property var running: {
        const owned = {};
        for (const p of pinned) for (const c of dock.windowsFor(p)) owned[c.address] = true;
        const seen = {};
        const out = [];
        for (const c of Apps.clients) {
            const cls = c.class || c.initialClass;
            if (!cls || owned[c.address] || !Apps.dockWindow(c)) continue;
            const key = Apps.appKeyFor(c);
            if (seen[key]) continue;
            seen[key] = true;
            const e = key.startsWith("class:") ? null : DesktopEntries.byId(key);
            out.push({ kind: "app", key: "run:" + key, appKey: key, pinKey: e ? "app:" + e.id : "",
                       name: e ? e.name : Apps.nameFor(cls), entryId: "", icon: e ? e.icon : "",
                       cls: cls, match: "", action: "", cmd: null });
        }
        return out;
    }
    readonly property var items: {
        let arr = pinned.slice();
        if (running.length > 0) arr.push({ kind: "sep", key: "sep1" });
        arr = arr.concat(running);
        arr.push({ kind: "sep", key: "sep2" });
        arr.push({ kind: "downloads", key: "downloads", name: "Downloads" });
        // Cửa sổ thu nhỏ KHÔNG có ô riêng: nằm chung icon của app (mỗi cửa sổ một chấm), bấm icon
        // hoặc chọn trong bảng cửa sổ để khôi phục.
        arr.push({ kind: "trash", key: "trash", name: Tr.t("Trash", "Thùng rác") });
        return arr;
    }

    // Vị trí tâm của từng ô ở trạng thái chưa phóng to → phóng to ổn định, không rung.
    readonly property var baseCenters: {
        const c = [];
        let x = 0;
        for (let i = 0; i < items.length; i++) {
            const w = items[i].kind === "sep" ? sepWidth : dock.iconSize;
            c.push(x + w / 2);
            x += w + spacing;
        }
        return c;
    }
    readonly property real baseWidth: items.length * spacing - spacing + items.reduce((a, it) => a + (it.kind === "sep" ? sepWidth : dock.iconSize), 0)
    // Phóng to bám con trỏ trực tiếp (không Behavior trên từng icon — animation khởi động
    // lại mỗi lần chuột nhích sẽ trễ & giật). Chỉ hệ số vào/ra (magnify) được animate.
    property real lastMouseX: -10000
    readonly property real mouseBaseX: lastMouseX - (width - baseWidth) / 2
    property real magnify: (hover.hovered || dropArea.containsDrag) && Prefs.dockMagnification ? 1 : 0
    Behavior on magnify { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    function sizeAt(index) {
        const c = baseCenters[index];
        if (c === undefined) return dock.iconSize;
        const d = Math.abs(mouseBaseX - c) / (dock.iconSize * 2.6);
        if (d >= 1) return dock.iconSize;
        const f = (Math.cos(d * Math.PI) + 1) / 2;
        return dock.iconSize + (dock.iconMax - dock.iconSize) * f * magnify;
    }

    // ── Ô Dock cho hiệu ứng thu nhỏ / khôi phục cửa sổ (hypr/conf/windowfx.lua) ──
    // Toạ độ toàn cục (logic) của ô thứ i khi chưa phóng to.
    function slotRect(i) {
        const scr = dock.screen;
        const cx = scr.x + (dock.width - baseWidth) / 2 + baseCenters[i];
        const top = scr.y + scr.height - Theme.dockMargin - dock.pad - dock.iconSize;
        return [cx - dock.iconSize / 2, top, dock.iconSize, dock.iconSize];
    }
    readonly property bool primary: ShellState.focusedScreen === dock.screen
    readonly property var slotInfo: {
        const scr = dock.screen;
        if (!scr || dock.width <= 0) return null;
        // Cửa sổ thu nhỏ bay vào CHÍNH icon app của nó: class (chữ thường) → ô; address → ô
        // (khôi phục nở ra từ đó). Dự phòng (class lạ): ô Thùng rác.
        const next = slotRect(items.findIndex(it => it.kind === "trash"));
        const mins = {}, classes = {};
        items.forEach((it, i) => {
            if (it.kind !== "app") return;
            const r = slotRect(i);
            for (const c of dock.windowsFor(it)) {
                mins[c.address] = r;
                for (const k of [c.class, c.initialClass]) if (k) classes[k.toLowerCase()] = r;
            }
            const e = it.entryId ? DesktopEntries.byId(it.entryId) : null;
            for (const k of Apps.classKeys(e)) if (!classes[k]) classes[k] = r;
        });
        return { next: next, top: scr.y + scr.height - Theme.dockMargin - dock.bgHeight, mins: mins, classes: classes };
    }
    onSlotInfoChanged: pushSlot.restart()
    onPrimaryChanged: pushSlot.restart()
    Connections {
        target: Hyprland
        function onRawEvent(ev) { if (ev.name === "configreloaded") pushSlot.restart() }
    }
    Timer {
        id: pushSlot
        interval: 200
        onTriggered: {
            if (!dock.primary || !dock.slotInfo) return;
            ShellState.dockMinRects = dock.slotInfo.mins;
            const n = dock.slotInfo.next.map(v => Math.round(v));
            if (n.some(v => !isFinite(v)) || !isFinite(dock.slotInfo.top)) return;
            Quickshell.execDetached(["hyprctl", "eval", `cupertino_dock_slot(${n.join(", ")}, ${Math.round(dock.slotInfo.top)})`]);
            // ô icon theo class → Lua table literal (chỉ nhận class an toàn, không cần escape)
            const parts = [];
            for (const k in dock.slotInfo.classes) {
                const r = dock.slotInfo.classes[k].map(v => Math.round(v));
                if (/^[A-Za-z0-9._-]+$/.test(k) && r.every(v => isFinite(v))) parts.push(`["${k}"]={${r.join(",")}}`);
            }
            Quickshell.execDetached(["hyprctl", "eval", `cupertino_dock_app_slots({${parts.join(",")}})`]);
        }
    }

    // ── Kéo-thả: ô dưới con trỏ, lệnh cho từng loại ô ──
    property int dropIndex: -1
    function cellAt(x, y) {
        const p = rootItem.mapToItem(row, x, y);
        if (p.y < -40 || p.y > row.height + 20) return -1;
        for (let i = 0; i < row.children.length; i++) {
            const c = row.children[i];
            if (c.modelData === undefined || c.isSep) continue;
            if (p.x >= c.x - dock.spacing / 2 && p.x < c.x + c.width + dock.spacing / 2)
                return dock.items.findIndex(it => it.key === c.modelData.key);
        }
        return -1;
    }
    function dropCommand(m) {
        if (m.kind === "trash") return ["trash"];
        if (m.kind === "downloads") return ["downloads"];
        if (m.kind !== "app" || m.action) return null;     // Launchpad, Cài đặt: không nhận tệp
        const id = m.entryId || (m.appKey && !m.appKey.startsWith("class:") ? m.appKey : "");
        return id ? ["open", id] : null;
    }
    signal bounceRequested(int index)
    function bounceIndex(i) { bounceRequested(i) }

    // ── Tự ẩn thông minh ──
    readonly property var hmon: Hyprland.monitorFor(screen)
    readonly property int wsId: hmon && hmon.activeWorkspace ? hmon.activeWorkspace.id : -1
    readonly property bool windowTouches: {
        const scr = dock.screen;
        if (!scr) return false;
        const top = scr.y + scr.height - Theme.dockMargin - bgHeight - 6;
        const left = scr.x + bg.x, right = left + bg.width;
        return Apps.visibleClients.some(c => c.workspace.id === wsId
            && c.at[1] + c.size[1] > top && c.at[0] < right && c.at[0] + c.size[0] > left);
    }
    property bool revealed: false
    readonly property bool popupOpen: downloadsPopup.visible || dockMenu.open || winPicker.open || preview.open || dropArea.containsDrag
    readonly property bool hidden: windowTouches && !revealed && !popupOpen && !ShellState.launchpadOpen

    Timer { id: revealTimer; interval: 90; onTriggered: dock.revealed = true }
    Timer { id: hideTimer; interval: 450; onTriggered: dock.revealed = false }

    // Vùng nhận chuột: khi ẩn chỉ còn dải 2px ở cạnh dưới.
    mask: Region { item: dock.hidden ? trigger : hitArea }
    Item {
        id: trigger
        x: bg.x; width: bg.width
        anchors.bottom: parent.bottom
        height: 2
    }
    Item {
        id: hitArea
        x: bg.x; width: bg.width
        anchors.bottom: parent.bottom
        height: bgHeight + Theme.dockMargin + (hover.hovered || dropArea.containsDrag ? dock.iconMax - dock.iconSize + 40 : 0)
    }

    Item {
        id: rootItem
        anchors.fill: parent
        HoverHandler {
            id: hover
            onPointChanged: if (hovered) dock.lastMouseX = point.position.x
            onHoveredChanged: {
                if (hovered) { hideTimer.stop(); if (!dock.revealed) revealTimer.restart(); }
                else { revealTimer.stop(); hideTimer.restart(); }
            }
        }

        // ── Kéo tệp thả lên Dock (như macOS) ──
        //   lên icon app → mở tệp bằng app đó · Thùng rác → bỏ vào thùng rác · Tải về → chuyển vào đó.
        // Đưa tệp xuống cạnh dưới là Dock hiện ra (dải 2px vẫn nhận kéo-thả khi Dock đang ẩn).
        DropArea {
            id: dropArea
            anchors.fill: parent
            keys: ["text/uri-list"]
            onEntered: drag => { hideTimer.stop(); dock.revealed = true; dock.lastMouseX = drag.x; dock.dropIndex = dock.cellAt(drag.x, drag.y) }
            onPositionChanged: drag => { dock.lastMouseX = drag.x; dock.dropIndex = dock.cellAt(drag.x, drag.y) }
            onExited: { dock.dropIndex = -1; hideTimer.restart() }
            onDropped: drop => {
                const i = dock.cellAt(drop.x, drop.y);
                dock.dropIndex = -1;
                hideTimer.restart();
                const uris = (drop.urls || []).map(u => String(u)).filter(u => u.startsWith("file://"));
                const m = i >= 0 ? dock.items[i] : null;
                const cmd = m ? dock.dropCommand(m) : null;
                if (!cmd || uris.length === 0) { drop.accepted = false; return; }
                drop.acceptProposedAction();
                Quickshell.execDetached([SysInfo.scripts + "/dock-drop.py"].concat(cmd, uris));
                // Thùng rác / Tải về tự cập nhật qua dock-watch.py; thả lên app → icon nảy
                if (m.kind !== "trash" && m.kind !== "downloads") dock.bounceIndex(i);
            }
        }

        // nền kính mờ
        Rectangle {
            id: bg
            readonly property real slide: dock.hidden ? dock.bgHeight + Theme.dockMargin + 6 : 0
            width: row.width + dock.pad * 2
            height: dock.bgHeight
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - height - Theme.dockMargin + slide
            Behavior on y { NumberAnimation { duration: Theme.animNormal + 60; easing.type: Easing.OutCubic } }
            radius: Theme.radiusPanel
            color: Theme.glass
            LiquidGlass { radius: parent.radius }
            border.width: 1
            border.color: Theme.border
        }

        Row {
            id: row
            spacing: dock.spacing
            height: dock.iconMax
            anchors.horizontalCenter: bg.horizontalCenter
            y: bg.y + bg.height - dock.pad - height

            Repeater {
                model: ScriptModel { values: dock.items; objectProp: "key" }
                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool isSep: modelData.kind === "sep"
                    width: isSep ? dock.sepWidth : icon.width
                    height: row.height

                    Rectangle {
                        visible: cell.isSep
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 4
                        width: 1
                        height: dock.iconSize - 8
                        color: Theme.separator
                    }

                    DockItem {
                        id: icon
                        visible: !cell.isSep
                        size: cell.isSep ? 0 : dock.sizeAt(cell.index)

                        readonly property var wins: { Apps.clients; return dock.windowsFor(cell.modelData) }
                        // Tra lại mỗi khi danh sách app đổi: ghi lại tệp .desktop (onlyoffice-macos.sh,
                        // vscode-wayland-ime.sh… chạy lúc đăng nhập, cài/cập nhật app) làm Quickshell huỷ
                        // đối tượng cũ → giữ đối tượng cũ thì entry thành null, bấm Dock chỉ nhảy mà không mở.
                        readonly property var entry: {
                            DesktopEntries.applications.values;
                            const m = cell.modelData;
                            const id = m.entryId || (m.appKey && !m.appKey.startsWith("class:") ? m.appKey : "");
                            return id ? DesktopEntries.byId(id) : null;
                        }

                        label: cell.modelData.name || ""
                        running: wins.length > 0
                        windowCount: wins.length
                        // nảy liên tục từ lúc bấm mở tới khi app có cửa sổ (tối đa 8 s) — chỉ ô được bấm
                        launching: launchTimer.running && wins.length === 0
                        Timer { id: launchTimer; interval: 8000 }
                        iconSource: {
                            const m = cell.modelData;
                            switch (m.kind) {
                            case "downloads": return Quickshell.iconPath("folder-download", "folder");
                            case "trash": return Quickshell.iconPath(trashFull ? "user-trash-full" : "user-trash", "user-trash");
                            default:
                                if (m.icon) return Quickshell.iconPath(m.icon, "application-x-executable");
                                return Apps.iconFor(m.cls);
                            }
                        }
                        badge: ""
                        stack: cell.modelData.kind === "downloads" && Prefs.dockDownloadsStack ? dock.dlFiles : []
                        dropHover: dock.dropIndex === cell.index
                        Connections { target: dock; function onBounceRequested(i) { if (i === cell.index) icon.bounce() } }
                        onHoveredChanged: dock.iconHover(icon, cell.modelData, hovered, wins.length)

                        onClicked: mouse => {
                            dock.closePreview();
                            const m = cell.modelData;
                            if (mouse.button === Qt.RightButton && m.kind === "app") {
                                dockMenu.show(icon, m, wins, entry);
                                return;
                            }
                            if (m.kind === "downloads") { downloadsPopup.anchorItem = icon; downloadsPopup.toggle(); return; }
                            if (m.kind === "trash") {
                                if (mouse.button === Qt.RightButton) Quickshell.execDetached(["gio", "trash", "--empty"]);
                                else Quickshell.execDetached(["gio", "open", "trash:///"]);
                                return;
                            }
                            if (m.action === "launchpad") { ShellState.toggleLaunchpad(); return; }
                            if (m.action === "settings") { ShellState.openSettings(""); return; }
                            const forceNew = mouse.button === Qt.MiddleButton;
                            if (!forceNew) {
                                const r = Apps.dockClick(wins);
                                if (r === "picker") { winPicker.show(icon, m, entry); return; }
                                if (r === "done") return;
                            }
                            // tra mới lúc bấm (chắc ăn kể cả khi binding chưa kịp cập nhật)
                            const e = m.entryId ? DesktopEntries.byId(m.entryId) : entry;
                            if (m.cmd) Quickshell.execDetached(m.cmd);
                            else if (e) e.execute();
                            else if (m.cls) Quickshell.execDetached([m.cls.toLowerCase()]);
                            if (wins.length === 0) launchTimer.restart();
                            else icon.bounce();
                        }
                    }
                }
            }
        }
    }

    // ── Menu chuột phải của icon app (như macOS: Tuỳ chọn › Giữ trong Dock / Xoá khỏi Dock, Thoát) ──
    PopupWindow {
        id: dockMenu
        property bool open: false
        property Item anchorItem: null
        property var item: ({})
        property var wins: []
        property var entry: null
        readonly property bool pinnedItem: (item.key || "").startsWith("pin:")
        function show(it, m, w, e) { dock.closePreview(); anchorItem = it; item = m; wins = w; entry = e; open = true }
        visible: open
        color: "transparent"
        anchor.window: dock
        anchor.item: anchorItem
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Top
        anchor.margins.top: -6
        implicitWidth: 230
        implicitHeight: dmCol.implicitHeight + 10

        DeferredGrab {
            want: dockMenu.open
            windows: [dockMenu, dock]
            onCleared: dockMenu.open = false
        }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusMenu
            color: Theme.glassStrong
            LiquidGlass { radius: parent.radius }
            border.width: 1
            border.color: Theme.border
            Column {
                id: dmCol
                y: 5
                width: parent.width
                // cửa sổ đang mở của app
                Repeater {
                    model: dockMenu.open ? dockMenu.wins.slice(0, 8) : []
                    MenuItem {
                        required property var modelData
                        text: modelData.title || dockMenu.item.name || ""
                        checked: modelData.focusHistoryID === 0
                        reserveCheck: true
                        dim: Apps.isMinimized(modelData)
                        onTriggered: { dockMenu.open = false; Apps.bringHere(modelData) }
                    }
                }
                MenuItem { separator: true; visible: dockMenu.wins.length > 0 }
                MenuItem {
                    visible: dockMenu.entry !== null
                    text: Tr.t("New Window", "Cửa sổ mới")
                    onTriggered: { dockMenu.open = false; if (dockMenu.entry) dockMenu.entry.execute() }
                }
                MenuItem {
                    visible: dockMenu.pinnedItem
                    text: Tr.t("Remove from Dock", "Xoá khỏi Dock")
                    onTriggered: { dockMenu.open = false; Prefs.unpinFromDock(dockMenu.item.pinKey) }
                }
                MenuItem {
                    visible: !dockMenu.pinnedItem && (dockMenu.item.pinKey || "") !== ""
                    text: Tr.t("Keep in Dock", "Giữ trong Dock")
                    onTriggered: { dockMenu.open = false; Prefs.pinToDock(dockMenu.item.pinKey) }
                }
                MenuItem { separator: true; visible: dockMenu.wins.length > 0 }
                MenuItem {
                    visible: dockMenu.wins.length > 0
                    text: Tr.t("Quit", "Thoát")
                    onTriggered: {
                        dockMenu.open = false;
                        for (const w of dockMenu.wins) Apps.dispatch(`hl.dsp.window.close({ window = "address:${w.address}" })`);
                    }
                }
            }
        }
    }

    // ── Xem trước cửa sổ: rê chuột lên icon app đang chạy ~0,45 s → ảnh chụp từng cửa sổ phía trên icon.
    // Bấm ảnh → tới cửa sổ đó (Apps.bringHere), × → đóng cửa sổ. Ảnh chụp MỘT lần lúc mở (live: false),
    // không chụp liên tục (tốn CPU). Khi có cửa sổ vừa đóng thì tạm nhả mọi ảnh chụp 0,5 s: chụp đúng lúc
    // cửa sổ đang đóng có thể làm Quickshell crash (MacShell ghi nhận lỗi này với Hyprland 0.56).
    // Tắt trong Cài đặt → Màn hình nền & Dock → Xem trước cửa sổ.
    property Item pvIcon: null
    property var pvModel: null
    function iconHover(it, m, on, nWins) {
        if (on && Prefs.dockPreviews && m.kind === "app" && nWins > 0 && !dockMenu.open && !winPicker.open) {
            pvLeave.stop();
            dock.pvIcon = it; dock.pvModel = m;
            if (preview.open) preview.show(it, m);     // đang mở → chuyển ngay sang app khác
            else pvEnter.restart();
        } else {
            pvEnter.stop();
            if (preview.open) pvLeave.restart();
        }
    }
    function closePreview() { pvEnter.stop(); pvLeave.stop(); preview.open = false }
    Timer { id: pvEnter; interval: 450; onTriggered: if (dock.pvIcon && !dockMenu.open && !winPicker.open) preview.show(dock.pvIcon, dock.pvModel) }
    Timer { id: pvLeave; interval: 260; onTriggered: if (!pvHover.hovered) preview.open = false }
    function toplevelFor(addr) {
        const a = String(addr || "").replace(/^0x/, "");
        const t = Hyprland.toplevels.values.find(t => String(t.address || "").replace(/^0x/, "") === a);
        return t ? t.wayland : null;
    }
    property bool captureHold: false
    Timer { id: captureRelease; interval: 500; onTriggered: dock.captureHold = false }
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (ev.name === "closewindow") { dock.captureHold = true; captureRelease.restart() }
        }
    }

    PopupWindow {
        id: preview
        property bool open: false
        property Item anchorItem: null
        property var item: ({})
        readonly property var wins: { Apps.clients; return open ? dock.windowsFor(item).slice(0, 6) : [] }
        function show(it, m) { anchorItem = it; item = m; open = true }
        onWinsChanged: if (open && wins.length === 0) open = false
        visible: open
        color: "transparent"
        anchor.window: dock
        anchor.item: anchorItem
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Top
        anchor.margins.top: -10
        implicitWidth: Math.max(160, pvRow.implicitWidth + 24)
        implicitHeight: pvRow.implicitHeight + 24

        HoverHandler {
            id: pvHover
            onHoveredChanged: if (hovered) pvLeave.stop(); else pvLeave.restart()
        }
        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusPanel
            color: Theme.glassStrong
            LiquidGlass { radius: parent.radius }
            border.width: 1
            border.color: Theme.border

            Row {
                id: pvRow
                x: 12; y: 12
                spacing: 10
                Repeater {
                    model: preview.wins
                    delegate: Item {
                        id: card
                        required property var modelData
                        readonly property bool minimized: Apps.isMinimized(modelData)
                        readonly property real aspect: modelData.size && modelData.size[1] > 0 ? modelData.size[0] / modelData.size[1] : 1.6
                        readonly property int thumbH: 110
                        width: Math.round(Math.max(90, Math.min(220, thumbH * aspect)))
                        height: thumbH + 24

                        Rectangle {
                            id: thumb
                            width: parent.width; height: card.thumbH
                            radius: 8
                            clip: true
                            color: Theme.fg(0.06)
                            border.width: cma.containsMouse ? 2 : 1
                            border.color: cma.containsMouse ? Theme.accent : Theme.border
                            ScreencopyView {
                                id: shot
                                anchors.fill: parent
                                anchors.margins: 1
                                live: false
                                captureSource: preview.open && !card.minimized && !dock.captureHold
                                    ? dock.toplevelFor(card.modelData.address) : null
                            }
                            IconImage {
                                visible: !shot.hasContent
                                anchors.centerIn: parent
                                implicitSize: 44
                                source: Apps.iconFor(card.modelData.class)
                                opacity: card.minimized ? 0.6 : 1
                            }
                        }
                        Text {
                            textFormat: Text.PlainText
                            anchors.top: thumb.bottom; anchors.topMargin: 6
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: (card.minimized ? Tr.t("Minimized · ", "Đã thu nhỏ · ") : "") + (card.modelData.title || preview.item.name || "")
                            color: card.minimized ? Theme.textDim : Theme.text
                            font.family: Theme.font; font.pixelSize: 11
                        }
                        MouseArea {
                            id: cma
                            anchors.fill: thumb
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            onClicked: mouse => {
                                preview.open = false;
                                if (mouse.button === Qt.MiddleButton)
                                    Apps.dispatch(`hl.dsp.window.close({ window = "address:${card.modelData.address}" })`);
                                else Apps.bringHere(card.modelData);
                            }
                        }
                        // nút đóng (×) góc trên trái, hiện khi rê chuột lên ảnh
                        Rectangle {
                            visible: cma.containsMouse || xma.containsMouse
                            x: 6; y: 6
                            width: 18; height: 18; radius: 9
                            color: xma.containsMouse ? "#ff5f57" : Qt.rgba(0, 0, 0, 0.55)
                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: "white"
                                font.pixelSize: 14; font.bold: true
                            }
                            MouseArea {
                                id: xma
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: Apps.dispatch(`hl.dsp.window.close({ window = "address:${card.modelData.address}" })`)
                            }
                        }
                    }
                }
            }
        }
    }

    // IPC: mở bảng chọn cửa sổ của một app từ ngoài (phím tắt, kiểm thử):
    //   quickshell ipc call dock windows google-chrome     (id .desktop hoặc một phần tên app)
    IpcHandler {
        target: "dock"
        function windows(app: string): string {
            const q = app.toLowerCase();
            const i = dock.items.findIndex(m => m.kind === "app"
                && ((m.entryId || m.appKey || "").toLowerCase() === q || (m.name || "").toLowerCase().includes(q)));
            if (i < 0) return "not found";
            const cellItem = Array.from(row.children).find(c => c.modelData && c.modelData.key === dock.items[i].key);
            const it = cellItem ? Array.from(cellItem.children).find(c => c.wins !== undefined) : null;
            if (!it) return "no cell";
            if (it.wins.length < 2) return "windows: " + it.wins.length;
            winPicker.show(it, dock.items[i], it.entry);
            return "ok";
        }
        // quickshell ipc call dock previews code      (mở bảng xem trước như khi rê chuột; "" = đóng)
        function previews(app: string): string {
            if (app === "") { dock.closePreview(); return "closed"; }
            const q = app.toLowerCase();
            const i = dock.items.findIndex(m => m.kind === "app"
                && ((m.entryId || m.appKey || "").toLowerCase() === q || (m.name || "").toLowerCase().includes(q)));
            if (i < 0) return "not found";
            const cellItem = Array.from(row.children).find(c => c.modelData && c.modelData.key === dock.items[i].key);
            const it = cellItem ? Array.from(cellItem.children).find(c => c.wins !== undefined) : null;
            if (!it || it.wins.length === 0) return "no windows";
            dock.revealed = true;
            preview.show(it, dock.items[i]);
            return "windows: " + it.wins.length;
        }
    }

    // ── Bảng chọn cửa sổ (bấm trái icon của app có ≥ 2 cửa sổ), kính mờ ngay trên icon ──
    // Liệt kê mọi cửa sổ của app (kể cả ở Space khác / đã thu nhỏ). Chọn một → kéo về Space hiện
    // tại + focus đúng cửa sổ đó (Apps.bringHere → cupertino_bring / cupertino_restore).
    PopupWindow {
        id: winPicker
        property bool open: false
        property Item anchorItem: null
        property var item: ({})
        property var entry: null
        // danh sách sống: cập nhật khi cửa sổ đóng / đổi tiêu đề trong lúc bảng đang mở
        readonly property var wins: { Apps.clients; return open ? dock.windowsFor(item) : [] }
        function show(it, m, e) { dock.closePreview(); anchorItem = it; item = m; entry = e; open = true }
        onWinsChanged: if (open && wins.length === 0) open = false
        visible: open
        color: "transparent"
        anchor.window: dock
        anchor.item: anchorItem
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Top
        anchor.margins.top: -10
        implicitWidth: 320
        implicitHeight: wpCol.implicitHeight + 16

        DeferredGrab {
            want: winPicker.open
            windows: [winPicker, dock]
            onCleared: winPicker.open = false
        }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusPanel
            color: Theme.glassStrong
            LiquidGlass { radius: parent.radius }
            border.width: 1
            border.color: Theme.border

            Column {
                id: wpCol
                x: 8; y: 8
                width: parent.width - 16
                spacing: 2

                Text {
                    textFormat: Text.PlainText
                    leftPadding: 8; bottomPadding: 4; topPadding: 2
                    text: winPicker.item.name || ""
                    color: Theme.textDim
                    font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold
                }
                Repeater {
                    model: winPicker.wins.slice(0, 12)
                    delegate: Rectangle {
                        id: wrow
                        required property var modelData
                        readonly property bool minimized: Apps.isMinimized(modelData)
                        readonly property bool focused: modelData.focusHistoryID === 0 && !minimized
                        width: wpCol.width
                        height: 34
                        radius: 8
                        color: wma.containsMouse ? Theme.accent : "transparent"

                        IconImage {
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 20
                            source: Apps.iconFor(wrow.modelData.class)
                            opacity: wrow.minimized ? 0.55 : 1
                        }
                        Text {
                            textFormat: Text.PlainText
                            x: 36
                            width: parent.width - x - status.width - 16
                            anchors.verticalCenter: parent.verticalCenter
                            text: wrow.modelData.title || winPicker.item.name || ""
                            elide: Text.ElideRight
                            color: wma.containsMouse ? "white" : (wrow.minimized ? Theme.textDim : Theme.text)
                            font.family: Theme.font; font.pixelSize: 13
                            font.weight: wrow.focused ? Font.DemiBold : Font.Normal
                        }
                        // trạng thái: ● đang focus · "Đã thu nhỏ" · "Space N"
                        Text {
                            id: status
                            textFormat: Text.PlainText
                            anchors.right: parent.right; anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            readonly property int wsId: wrow.modelData.workspace ? wrow.modelData.workspace.id : 0
                            text: wrow.minimized ? Tr.t("Minimized", "Đã thu nhỏ")
                                : wrow.focused ? "●"
                                : wsId !== Apps.activeWsId() ? "Space " + wsId : ""
                            color: wma.containsMouse ? "white" : Theme.textDim
                            font.family: Theme.font; font.pixelSize: wrow.focused ? 8 : 11
                        }
                        MouseArea {
                            id: wma
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: { winPicker.open = false; Apps.bringHere(wrow.modelData) }
                        }
                    }
                }
                Rectangle { width: wpCol.width; height: 1; color: Theme.separator; visible: winPicker.entry !== null }
                Rectangle {
                    visible: winPicker.entry !== null
                    width: wpCol.width
                    height: 30
                    radius: 8
                    color: nwma.containsMouse ? Theme.accent : "transparent"
                    Text {
                        textFormat: Text.PlainText
                        x: 36
                        anchors.verticalCenter: parent.verticalCenter
                        text: Tr.t("New Window", "Cửa sổ mới")
                        color: nwma.containsMouse ? "white" : Theme.text
                        font.family: Theme.font; font.pixelSize: 13
                    }
                    MouseArea {
                        id: nwma
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: { winPicker.open = false; if (winPicker.entry) winPicker.entry.execute() }
                    }
                }
            }
        }
    }

    // ── Thùng rác (đầy / rỗng) + Tải về (icon Stack, lưới khi bấm) ──
    // scripts/dock-watch.py chờ sự kiện thay đổi thư mục (inotify) và in JSON khi có gì đổi:
    // không còn hỏi 10 giây một lần (mỗi lần ls + file cho từng tệp).
    property bool trashFull: false
    property var dlFiles: []
    Process {
        id: dockWatch
        running: true
        command: [SysInfo.scripts + "/dock-watch.py"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const j = JSON.parse(line);
                    dock.trashFull = j.trashFull === true;
                    if (JSON.stringify(j.dl) !== JSON.stringify(dock.dlFiles)) dock.dlFiles = j.dl || [];
                } catch (e) { console.warn("dock-watch:", e) }
            }
        }
        onExited: dockWatchRestart.restart()
    }
    Timer { id: dockWatchRestart; interval: 3000; onTriggered: dockWatch.running = true }

    // ── Downloads (lưới các file mới nhất) ──
    PopupWindow {
        id: downloadsPopup
        property Item anchorItem: null
        readonly property var files: dock.dlFiles
        function toggle() {
            if (visible) { visible = false; return; }
            visible = true;
        }
        visible: false
        color: "transparent"
        anchor.window: dock
        anchor.item: anchorItem
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Top
        anchor.margins.top: -12
        implicitWidth: 3 * 96 + 24
        implicitHeight: Math.max(1, Math.ceil(files.length / 3)) * 96 + 56

        DeferredGrab {
            want: downloadsPopup.visible
            windows: [downloadsPopup, dock]
            onCleared: downloadsPopup.visible = false
        }
        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusPanel
            color: Theme.glassStrong
            LiquidGlass { radius: parent.radius }
            border.width: 1
            border.color: Theme.border
            Text {
                textFormat: Text.PlainText
                x: 14; y: 10
                text: "Downloads"
                color: Theme.text
                font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Bold
            }
            Text {
                textFormat: Text.PlainText
                anchors.right: parent.right; anchors.rightMargin: 14; y: 10
                text: Tr.t("Open in Finder ›", "Mở trong Finder ›")
                color: Theme.accent
                font.family: Theme.font; font.pixelSize: 12
                MouseArea {
                    anchors.fill: parent
                    onClicked: { downloadsPopup.visible = false; Quickshell.execDetached(["sh", "-c", "exec \"$0\" --class org.gnome.Nautilus -- xdg-open \"$(xdg-user-dir DOWNLOAD)\"", Apps.openFrontScript]) }
                }
            }
            Grid {
                x: 12; y: 40
                columns: 3
                Repeater {
                    model: downloadsPopup.files
                    delegate: Item {
                        required property var modelData
                        width: 96; height: 96
                        Rectangle { anchors.fill: parent; anchors.margins: 3; radius: 10; color: fm.containsMouse ? Theme.hover : "transparent" }
                        Image {   // ảnh: thumbnail thật
                            readonly property bool isImage: /^image\/(png|jpe?g|webp|gif|bmp)$/.test(modelData.mime)
                            visible: isImage
                            width: 54; height: 48
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 10
                            source: isImage ? "file://" + modelData.path : ""
                            sourceSize.width: 120; sourceSize.height: 120
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }
                        IconImage {
                            visible: !/^image\/(png|jpe?g|webp|gif|bmp)$/.test(modelData.mime)
                            width: 48; height: 48
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 10
                            source: modelData.mime === "inode/directory" ? Quickshell.iconPath("folder")
                                : Quickshell.iconPath((modelData.mime || "").replace("/", "-"), Quickshell.iconPath("text-x-generic"))
                        }
                        Text {
                            textFormat: Text.PlainText
                            width: parent.width - 8
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 62
                            text: modelData.name
                            color: Theme.text
                            font.family: Theme.font; font.pixelSize: 11
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideMiddle
                            maximumLineCount: 2
                            wrapMode: Text.WrapAnywhere
                        }
                        MouseArea {
                            id: fm
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: { downloadsPopup.visible = false; Apps.openPath(modelData.path) }
                        }
                    }
                }
            }
        }
    }
}
