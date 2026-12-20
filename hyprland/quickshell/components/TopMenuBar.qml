import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import qs
import qs.services

// Menu Bar macOS (28px): Apple ▸ tên app in đậm  …  GPU · VPN · bộ gõ · Wi-Fi · BT · Pin · CC · Đồng hồ
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData

    anchors { top: true; left: true; right: true }
    // có cửa sổ toàn màn hình: thêm dải thanh tiêu đề (🔴🟡🟢 + tên) dưới Menu Bar — hyprbars bị ẩn khi
    // toàn màn hình, như macOS đưa chuột lên mép trên thì hiện cả hai
    implicitHeight: Theme.barHeight + (fullscreenHere ? fsTitleH : 0)
    readonly property int fsTitleH: 30
    // Tự động ẩn và hiện (Cài đặt → Màn hình nền & Dock → Thanh menu), như macOS:
    //  never: luôn hiện · fullscreen (mặc định): ẩn khi Space có cửa sổ toàn màn hình ·
    //  always: luôn ẩn, cửa sổ dùng hết chiều cao (Zoom 🟢 lên tới mép trên).
    // Đã ẩn: chỉ giữ một dải 2 px ở mép trên nhận chuột — đưa chuột chạm mép là thanh trượt xuống
    // (ở lớp Overlay nên hiện cả trên video/game toàn màn hình), rời đi thì ẩn lại.
    exclusiveZone: Prefs.menuBarAutoHide === "always" ? 0 : Theme.barHeight
    color: "transparent"
    WlrLayershell.namespace: "quickshell:bar"
    // Overlay khi tự ẩn hoặc có cửa sổ toàn màn hình (lớp Top nằm dưới cửa sổ toàn màn hình)
    WlrLayershell.layer: autoHide || fullscreenHere ? WlrLayer.Overlay : WlrLayer.Top
    mask: Region { item: bar.shown ? content : hotEdge }

    readonly property var hMon: Hyprland.monitorFor(screen)
    // Có cửa sổ toàn màn hình trên Space đang mở của màn này? Đọc từ danh sách cửa sổ của hyprctl
    // (Apps.clients: cập nhật theo sự kiện + định kỳ), KHÔNG dùng activeWorkspace.hasFullscreen của
    // Quickshell: cờ đó có thể kẹt ở true sau khi cửa sổ toàn màn hình đóng / hyprctl reload → Menu Bar
    // ẩn mãi (chỉ còn thanh 🔴🟡🟢 của cửa sổ ở trên cùng) dù không còn gì toàn màn hình.
    readonly property bool fullscreenHere: {
        if (hMon === null || hMon.activeWorkspace === null) return false;
        const ws = hMon.activeWorkspace.id, mon = hMon.id;
        return Apps.clients.some(c => (c.fullscreen || 0) > 0 && !c.hidden && c.mapped !== false
                                      && c.workspace && c.workspace.id === ws && c.monitor === mon);
    }
    readonly property bool autoHide: Prefs.menuBarAutoHide === "always" || (Prefs.menuBarAutoHide === "fullscreen" && fullscreenHere)
    readonly property bool menusOpen: appMenus.openMenu !== "" || appleMenu.open || wifiMenu.open || btMenu.open
                                      || batteryMenu.open || cc.open
    property bool peek: false
    readonly property bool shown: !autoHide || peek || menusOpen
    onAutoHideChanged: peek = false
    onShownChanged: ShellState.setBarHidden(modelData ? modelData.name : "", !shown)
    Component.onCompleted: ShellState.setBarHidden(modelData ? modelData.name : "", !shown)

    // chạm mép trên ~0,1 s mới hiện (lướt chuột qua khi dùng app không bị bật lên)
    Item { id: hotEdge; width: parent.width; height: 2 }
    HoverHandler { id: hov }
    Timer { interval: 120; running: bar.autoHide && !bar.peek && hov.hovered; onTriggered: bar.peek = true }
    Timer { interval: 650; running: bar.peek && !hov.hovered && !bar.menusOpen; onTriggered: bar.peek = false }

    // Tên ứng dụng đang focus
    readonly property var activeTop: ToplevelManager.activeToplevel
    readonly property string appName: {
        const t = activeTop;
        if (!t || !t.appId) return "Finder";
        if (t.appId === "org.quickshell") return t.title || "Finder";   // cửa sổ của shell (System Settings)
        return Apps.nameFor(t.appId);
    }

    Connections {
        target: ShellState
        function onToggleControlCenter() { if (bar.screen === ShellState.focusedScreen) cc.open = !cc.open }
        function onToggleAppleMenu() { if (bar.screen === ShellState.focusedScreen) appleMenu.open = !appleMenu.open }
        function onToggleStatusMenu(name) {
            if (bar.screen !== ShellState.focusedScreen) return;
            const m = name === "wifi" ? wifiMenu : name === "bluetooth" ? btMenu : name === "battery" ? batteryMenu : null;
            if (m) m.open = !m.open;
            else appMenus.openMenu = appMenus.openMenu === name ? "" : name;   // app|file|edit|view|go|window|help
        }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    // "T6 6 Th12  11:14" (vi) · "Fri 6 Dec  11:14" (en)
    function barDate(d) {
        if (!Tr.vi) return Qt.locale("en_GB").toString(d, "ddd d MMM") + "  " + Qt.formatTime(d, "HH:mm");
        const days = ["CN", "T2", "T3", "T4", "T5", "T6", "T7"];
        return days[d.getDay()] + " " + d.getDate() + " Th" + (d.getMonth() + 1) + "  " + Qt.formatTime(d, "HH:mm");
    }

    Item {
    id: content
    width: parent.width
    height: bar.implicitHeight
    y: bar.shown ? 0 : -height
    Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    Rectangle { width: parent.width; height: Theme.barHeight; color: Theme.barBg }

    // Thanh tiêu đề của cửa sổ toàn màn hình (thao tác lên cửa sổ đang focus = cửa sổ toàn màn hình)
    Rectangle {
        visible: bar.fullscreenHere
        y: Theme.barHeight
        width: parent.width
        height: bar.fsTitleH
        color: Theme.dark ? "#2a2a2c" : "#e8e8ea"
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.hairline }
        TrafficLights {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            canMinimize: false
            onCloseClicked: Quickshell.execDetached(["hyprctl", "eval", "cupertino_close(hl.get_active_window())"])
            onZoomClicked: { bar.peek = false; Quickshell.execDetached(["hyprctl", "eval", "cupertino_fullscreen(hl.get_active_window())"]) }
        }
        Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - 240)
            elide: Text.ElideRight
            text: bar.activeTop ? bar.activeTop.title : ""
            color: Theme.textDim
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            font.weight: Font.DemiBold
        }
    }

    // Hàng Menu Bar (cao đúng barHeight; content cao hơn khi có dải thanh tiêu đề toàn màn hình)
    Item {
    width: parent.width
    height: Theme.barHeight

    // ── Trái ──
    // Có tai thỏ: menu app dừng trước tai thỏ (phần thừa bị cắt, như macOS ẩn menu không vừa)
    Item {
        anchors.left: parent.left
        anchors.leftMargin: 10
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        // Giới hạn bên phải: tai thỏ (nếu có) và cụm icon trạng thái — màn hẹp / phóng to nhiều / tên app
        // dài thì menu không vừa bị ẩn bớt (AppMenus.maxRight), không đè lên Wi-Fi, pin, đồng hồ.
        readonly property real limit: Math.min(ShellState.notchWidth > 0 ? (bar.width - ShellState.notchWidth) / 2 - 10 - 12 : Infinity,
                                               right.x - 10 - 16)
        width: Math.min(leftRow.implicitWidth, limit)
        clip: leftRow.implicitWidth > limit
    Row {
        id: leftRow
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        BarButton {
            id: appleBtn
            padding: 10
            active: appleMenu.open
            onClicked: appleMenu.open = !appleMenu.open
            // Logo: Apple · distro đang chạy · MacLand · ảnh tự chọn (Cài đặt → Màn hình nền & Dock → Thanh menu)
            MenuLogo { anchors.verticalCenter: parent.verticalCenter }
        }
        // Menu ứng dụng: [Tên app] Tệp Sửa Xem (Đi) Cửa sổ Trợ giúp
        AppMenus {
            id: appMenus
            anchors.verticalCenter: parent.verticalCenter
            maxRight: parent.parent.limit - x
            barWindow: bar
            appName: bar.appName
            appClass: bar.activeTop && bar.activeTop.appId ? bar.activeTop.appId : ""
        }
    }
    }

    // ── Phải ──
    Row {
        id: right
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0

        // Đang quay màn hình (scripts/screen-record.sh): ■ đỏ + thời gian, bấm để dừng — như macOS
        BarButton {
            id: recBtn
            visible: ShellState.recording
            property int secs: 0
            Timer {
                running: ShellState.recording; repeat: true; triggeredOnStart: true; interval: 1000
                onTriggered: recBtn.secs = Math.max(0, Math.floor(Date.now() / 1000 - ShellState.recordingSince))
            }
            onClicked: Quickshell.execDetached([SysInfo.scripts + "/screen-record.sh", "stop"])
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14; height: 14; radius: 7
                    color: Theme.red
                    Rectangle { anchors.centerIn: parent; width: 6; height: 6; radius: 1; color: "white" }
                }
                Text {
                    textFormat: Text.PlainText
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.floor(recBtn.secs / 60) + ":" + String(recBtn.secs % 60).padStart(2, "0")
                    color: Theme.text
                    font.family: Theme.font; font.pixelSize: 13
                    font.features: { "tnum": 1 }
                }
            }
        }
        // GPU rời: xanh = D3cold/OFF, đỏ = đang bật ngầm
        BarButton {
            visible: SysInfo.gpu !== "none"
            // trạng thái chi tiết hiện thành thông báo (trước đây mở Terminal chỉ để đọc vài dòng)
            onClicked: Quickshell.execDetached(["sh", "-c",
                "notify-send -a 'GPU' -i video-display \"$1\" \"$(\"$0\" -v 2>&1 | tail -n +2)\"",
                SysInfo.scripts + "/gpu-status.sh", Tr.t("Discrete GPU", "Card đồ hoạ rời")])
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                code: 0xF035B
                size: 15
                color: SysInfo.gpu === "on" ? Theme.red : SysInfo.gpu === "idle" ? Theme.orange : Theme.green
                property bool blink: false
                opacity: SysInfo.gpu === "on" && blink ? 0.35 : 1
                Behavior on opacity { NumberAnimation { duration: 600 } }
                Timer { running: SysInfo.gpu === "on"; interval: 700; repeat: true; onTriggered: parent.blink = !parent.blink }
            }
        }
        // IP VPN lab (chỉ hiện khi có tun0/wg0…)
        BarButton {
            visible: SysInfo.vpnIp !== ""
            onClicked: Quickshell.execDetached(["wl-copy", SysInfo.vpnIp])
            Glyph { anchors.verticalCenter: parent.verticalCenter; code: 0xF0582; size: 14; color: Theme.green }
            Text {
                textFormat: Text.PlainText
                anchors.verticalCenter: parent.verticalCenter
                text: SysInfo.vpnIp
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: 12
            }
        }
        // Bộ gõ: V / E (bấm để chuyển)
        BarButton {
            onClicked: SysInfo.toggleIme()
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 18; height: 16; radius: 4
                color: SysInfo.ime === "V" ? Theme.text : "transparent"
                border.width: 1.2
                border.color: Theme.text
                Text {
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: SysInfo.ime
                    color: SysInfo.ime === "V" ? (Theme.dark ? "#1c1c1e" : "white") : Theme.text
                    font.family: Theme.font
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }
            }
        }
        // Wi-Fi: bấm → menu Wi-Fi (như macOS)
        BarButton {
            id: wifiBtn
            active: wifiMenu.open
            onClicked: wifiMenu.open = !wifiMenu.open
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                size: 16
                code: SysInfo.ethernet && !SysInfo.ssid ? 0xF0200
                    : !SysInfo.wifiOn ? 0xF092D
                    : !SysInfo.ssid ? 0xF092F
                    : SysInfo.wifiSignal > 75 ? 0xF0928 : SysInfo.wifiSignal > 50 ? 0xF0925 : SysInfo.wifiSignal > 25 ? 0xF0922 : 0xF091F
                color: SysInfo.wifiOn || SysInfo.ethernet ? Theme.text : Theme.textFaint
            }
        }
        // Bluetooth
        BarButton {
            id: btBtn
            readonly property var adapter: Bluetooth.defaultAdapter
            visible: adapter !== null
            active: btMenu.open
            onClicked: btMenu.open = !btMenu.open
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                size: 15
                readonly property bool connected: btBtn.adapter && btBtn.adapter.devices.values.some(d => d.connected)
                code: !btBtn.adapter || !btBtn.adapter.enabled ? 0xF00B2 : connected ? 0xF00B1 : 0xF00AF
                color: btBtn.adapter && btBtn.adapter.enabled ? Theme.text : Theme.textFaint
            }
        }
        // Pin: % + công suất thực (W)
        BarButton {
            id: batBtn
            readonly property var bat: UPower.displayDevice
            readonly property real pct: bat ? (bat.percentage > 1 ? bat.percentage / 100 : bat.percentage) : 0
            readonly property bool charging: bat && (bat.state === UPowerDeviceState.Charging || bat.state === UPowerDeviceState.FullyCharged || bat.state === UPowerDeviceState.PendingCharge)
            visible: bat !== null && bat.isLaptopBattery
            active: batteryMenu.open
            onClicked: batteryMenu.open = !batteryMenu.open
            Text {
                textFormat: Text.PlainText
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(batBtn.pct * 100) + "%"
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 12
            }
            BatteryIcon {
                anchors.verticalCenter: parent.verticalCenter
                level: batBtn.pct
                charging: batBtn.charging
            }
            // pin đầy + cắm sạc thì không có dòng vào / ra (0 W) → ẩn
            Text {
                textFormat: Text.PlainText
                anchors.verticalCenter: parent.verticalCenter
                visible: batBtn.bat && Math.abs(batBtn.bat.changeRate) > 0.05
                text: batBtn.bat ? Math.abs(batBtn.bat.changeRate).toFixed(1) + "W" : ""
                color: Theme.textDim
                font.family: Theme.font
                font.pixelSize: 11
            }
        }
        // Control Center (biểu tượng 2 công tắc)
        BarButton {
            id: ccBtn
            active: cc.open
            onClicked: cc.open = !cc.open
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Repeater {
                    model: 2
                    delegate: Rectangle {
                        required property int index
                        width: 15; height: 6; radius: 3
                        color: "transparent"
                        border.width: 1.2
                        border.color: Theme.text
                        Rectangle {
                            width: 4; height: 4; radius: 2
                            anchors.verticalCenter: parent.verticalCenter
                            x: index === 0 ? parent.width - width - 1 : 1
                            color: Theme.text
                        }
                    }
                }
            }
        }
        // Spotlight
        BarButton {
            onClicked: ShellState.toggleSpotlight()
            Glyph { anchors.verticalCenter: parent.verticalCenter; code: 0xF002; size: 13 }
        }
        // Đồng hồ: bấm để mở Notification Center (như macOS). Mặt trăng = đang bật Tập trung.
        BarButton {
            active: ShellState.notificationCenterOpen
            onClicked: ShellState.toggleNotificationCenter()
            Glyph { visible: Notifs.dnd; anchors.verticalCenter: parent.verticalCenter; code: 0xF0594; size: 13; rightPadding: 6 }
            Text {
                textFormat: Text.PlainText
                anchors.verticalCenter: parent.verticalCenter
                text: bar.barDate(clock.date)
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
                font.weight: Font.Medium
            }
        }
    }

    }   // hàng Menu Bar
    }   // content

    // ── Apple menu ──
    PopupWindow {
        id: appleMenu
        property bool open: false
        visible: open
        color: "transparent"
        anchor.window: bar
        anchor.item: appleBtn
        anchor.edges: Edges.Bottom | Edges.Left
        anchor.gravity: Edges.Bottom | Edges.Right
        anchor.margins.top: 3
        implicitWidth: 250
        implicitHeight: menuCol.implicitHeight + 10

        DeferredGrab {
            want: appleMenu.open
            windows: [appleMenu, bar]
            onCleared: appleMenu.open = false
        }

        function run(cmd) { appleMenu.open = false; Quickshell.execDetached(cmd) }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusMenu
            color: Theme.glassStrong
            LiquidGlass { radius: parent.radius }
            border.width: 1
            border.color: Theme.border
            Column {
                id: menuCol
                y: 5
                width: parent.width
                MenuItem { text: Tr.t("About This Computer", "Giới thiệu về máy này"); onTriggered: { appleMenu.open = false; ShellState.aboutOpen = true } }
                MenuItem { separator: true }
                MenuItem { text: Tr.t("System Settings…", "Cài đặt hệ thống…"); onTriggered: { appleMenu.open = false; ShellState.openSettings("") } }
                MenuItem { text: "App Store…"; onTriggered: appleMenu.run(["gnome-software"]) }
                MenuItem { separator: true }
                MenuItem { text: Tr.t("Force Quit…", "Buộc thoát…"); shortcut: "Ctrl+Alt+Esc"; onTriggered: { appleMenu.open = false; Apps.dispatch("hl.dsp.window.kill()") } }
                MenuItem { separator: true }
                MenuItem { text: Tr.t("Sleep", "Ngủ"); onTriggered: appleMenu.run(["systemctl", "suspend"]) }
                MenuItem { text: Tr.t("Restart…", "Khởi động lại…"); onTriggered: appleMenu.run(["systemctl", "reboot"]) }
                MenuItem { text: Tr.t("Shut Down…", "Tắt máy…"); onTriggered: appleMenu.run(["systemctl", "poweroff"]) }
                MenuItem { separator: true }
                MenuItem { text: Tr.t("Lock Screen", "Khoá màn hình"); shortcut: "Super+L"; onTriggered: appleMenu.run(["sh", "-c", "pidof hyprlock || hyprlock"]) }
                MenuItem { text: Tr.t("Log Out ", "Đăng xuất ") + (About.fullName || Quickshell.env("USER") || "") + "…"; shortcut: "Ctrl+Alt+Del"; onTriggered: { appleMenu.open = false; Apps.dispatch("hl.dsp.exit()") } }
            }
        }
    }

    // ── Menu Wi-Fi ──
    PopupWindow {
        id: wifiMenu
        property bool open: false
        visible: open
        color: "transparent"
        anchor.window: bar
        anchor.item: wifiBtn
        anchor.edges: Edges.Bottom | Edges.Right
        anchor.gravity: Edges.Bottom | Edges.Left
        anchor.margins.top: 3
        implicitWidth: 290
        implicitHeight: wifiCol.implicitHeight + 10
        onOpenChanged: Wifi.users += open ? 1 : -1
        readonly property var others: Wifi.networks.filter(n => !n.active).slice(0, 10)

        DeferredGrab { want: wifiMenu.open; windows: [wifiMenu, bar]; onCleared: wifiMenu.open = false }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusMenu
            color: Theme.glassStrong
            LiquidGlass { radius: parent.radius }
            border.width: 1
            border.color: Theme.border
            Column {
                id: wifiCol
                y: 5
                width: parent.width
                Item {
                    width: parent.width; height: 30
                    Text {
                        textFormat: Text.PlainText
                        x: 15; anchors.verticalCenter: parent.verticalCenter
                        text: "Wi-Fi"; color: Theme.text
                        font.family: Theme.font; font.pixelSize: Theme.fontSize; font.weight: Font.DemiBold
                    }
                    MacSwitch {
                        anchors.right: parent.right; anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Wifi.enabled
                        onToggled: v => Wifi.setEnabled(v)
                    }
                }
                NetMenuRow {
                    visible: Wifi.current !== null
                    active: true
                    code: Wifi.current ? Wifi.glyph(Wifi.current) : 0
                    text: Wifi.current ? Wifi.current.ssid : ""
                    onClicked: { wifiMenu.open = false; ShellState.openSettings("wifi") }
                }
                MenuItem { separator: true; visible: Wifi.enabled }
                MenuItem { header: true; dim: true; visible: Wifi.enabled; text: wifiMenu.others.length > 0 ? Tr.t("Other Networks", "Mạng khác") : Tr.t("Searching…", "Đang tìm…") }
                Repeater {
                    model: Wifi.enabled ? wifiMenu.others : []
                    NetMenuRow {
                        required property var modelData
                        code: Wifi.glyph(modelData)
                        text: modelData.ssid
                        busy: Wifi.connecting === modelData.ssid
                        detail: modelData.known ? Tr.t("Saved", "Đã lưu") : ""
                        onClicked: {
                            // Mạng mới có mật khẩu: nhập trong System Settings → Wi-Fi
                            if (modelData.secure && !modelData.known) {
                                wifiMenu.open = false;
                                ShellState.settingsWifiTarget = modelData.ssid;
                                ShellState.openSettings("wifi");
                            } else Wifi.connect(modelData.ssid, "");
                        }
                    }
                }
                MenuItem { separator: true }
                MenuItem { text: Tr.t("Wi-Fi Settings…", "Cài đặt Wi-Fi…"); onTriggered: { wifiMenu.open = false; ShellState.openSettings("wifi") } }
            }
        }
    }

    // ── Menu Bluetooth ──
    PopupWindow {
        id: btMenu
        property bool open: false
        visible: open
        color: "transparent"
        anchor.window: bar
        anchor.item: btBtn
        anchor.edges: Edges.Bottom | Edges.Right
        anchor.gravity: Edges.Bottom | Edges.Left
        anchor.margins.top: 3
        implicitWidth: 290
        implicitHeight: btCol.implicitHeight + 10
        readonly property var adapter: Bluetooth.defaultAdapter
        readonly property var paired: adapter ? adapter.devices.values.filter(d => d.paired || d.connected) : []
        function devGlyph(d) {
            const i = d.icon || "";
            if (i.includes("audio") || i.includes("headset") || i.includes("headphone")) return 0xF02CB;
            if (i.includes("mouse")) return 0xF037D;
            if (i.includes("keyboard")) return 0xF030C;
            if (i.includes("phone")) return 0xF011C;
            if (i.includes("gaming") || i.includes("joystick")) return 0xF0EB5;
            return 0xF00AF;
        }

        DeferredGrab { want: btMenu.open; windows: [btMenu, bar]; onCleared: btMenu.open = false }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusMenu
            color: Theme.glassStrong
            LiquidGlass { radius: parent.radius }
            border.width: 1
            border.color: Theme.border
            Column {
                id: btCol
                y: 5
                width: parent.width
                Item {
                    width: parent.width; height: 30
                    Text {
                        textFormat: Text.PlainText
                        x: 15; anchors.verticalCenter: parent.verticalCenter
                        text: "Bluetooth"; color: Theme.text
                        font.family: Theme.font; font.pixelSize: Theme.fontSize; font.weight: Font.DemiBold
                    }
                    MacSwitch {
                        anchors.right: parent.right; anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        checked: btMenu.adapter ? btMenu.adapter.enabled : false
                        onToggled: v => SysInfo.setBluetooth(btMenu.adapter, v)
                    }
                }
                MenuItem { separator: true; visible: btMenu.paired.length > 0 && btMenu.adapter && btMenu.adapter.enabled }
                MenuItem { header: true; dim: true; visible: btMenu.paired.length > 0 && btMenu.adapter && btMenu.adapter.enabled; text: Tr.t("Devices", "Thiết bị") }
                Repeater {
                    model: btMenu.adapter && btMenu.adapter.enabled ? btMenu.paired : []
                    NetMenuRow {
                        required property var modelData
                        code: btMenu.devGlyph(modelData)
                        text: modelData.name || modelData.address
                        active: modelData.connected
                        busy: modelData.state === BluetoothDeviceState.Connecting || modelData.state === BluetoothDeviceState.Disconnecting
                        detail: modelData.batteryAvailable ? Math.round(modelData.battery * 100) + "%" : ""
                        onClicked: modelData.connected ? modelData.disconnect() : modelData.connect()
                    }
                }
                MenuItem { separator: true }
                MenuItem { text: Tr.t("Bluetooth Settings…", "Cài đặt Bluetooth…"); onTriggered: { btMenu.open = false; ShellState.openSettings("bluetooth") } }
            }
        }
    }

    // ── Menu Pin (bấm vào % pin), như macOS ──
    PopupWindow {
        id: batteryMenu
        property bool open: false
        visible: open
        color: "transparent"
        anchor.window: bar
        anchor.item: batBtn
        anchor.edges: Edges.Bottom | Edges.Right
        anchor.gravity: Edges.Bottom | Edges.Left
        anchor.margins.top: 3
        implicitWidth: 270
        implicitHeight: batCol.implicitHeight + 10

        readonly property var bat: UPower.displayDevice
        readonly property bool onAC: SysInfo.onAC
        function hm(sec) { const m = Math.round(sec / 60); return Math.floor(m / 60) + ":" + String(m % 60).padStart(2, "0") }
        readonly property string timeText: {
            if (!bat) return "";
            if (bat.state === UPowerDeviceState.FullyCharged) return Tr.t("Fully Charged", "Đã sạc đầy");
            if (batBtn.charging && bat.timeToFull > 0) return Tr.t("Fully charged in ", "Sạc đầy sau ") + hm(bat.timeToFull);
            if (!batBtn.charging && bat.timeToEmpty > 0) return hm(bat.timeToEmpty) + Tr.t(" remaining", " còn lại");
            return Tr.t("Calculating…", "Đang ước tính…");
        }
        onOpenChanged: if (open) SysInfo.refresh()

        DeferredGrab {
            want: batteryMenu.open
            windows: [batteryMenu, bar]
            onCleared: batteryMenu.open = false
        }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusMenu
            color: Theme.glassStrong
            LiquidGlass { radius: parent.radius }
            border.width: 1
            border.color: Theme.border
            Column {
                id: batCol
                property bool hasChecks: true
                y: 5
                width: parent.width
                MenuItem { header: true; bold: true; text: Tr.t("Battery", "Pin"); shortcut: Math.round(batBtn.pct * 100) + "%" }
                MenuItem { header: true; dim: true; text: Tr.t("Power Source: ", "Nguồn điện: ") + (batteryMenu.onAC ? Tr.t("Power Adapter", "Bộ sạc") : Tr.t("Battery", "Pin")) }
                MenuItem { header: true; dim: true; text: batteryMenu.timeText; visible: text !== "" }
                MenuItem { separator: true }
                MenuItem { header: true; dim: true; text: Tr.t("Energy Mode", "Chế độ năng lượng") }
                MenuItem { text: Tr.t("Low Power", "Tiết kiệm pin"); checked: SysInfo.powerMode === "low"; onTriggered: SysInfo.setPowerMode("low") }
                MenuItem { text: Tr.t("Automatic", "Tự động"); checked: SysInfo.powerMode === "balanced"; onTriggered: SysInfo.setPowerMode("balanced") }
                MenuItem {
                    text: Tr.t("High Power", "Hiệu năng cao") + (SysInfo.onAC ? "" : Tr.t(" — plug in", " — cần cắm sạc"))
                    dim: !SysInfo.onAC
                    checked: SysInfo.powerMode === "performance"
                    onTriggered: SysInfo.setPowerMode("performance")
                }
                MenuItem { separator: true; visible: SysInfo.conservation >= 0 }
                MenuItem {
                    visible: SysInfo.conservation >= 0
                    text: Tr.t("Limit Charging to 80%", "Giới hạn sạc 80%")
                    checked: SysInfo.conservation === 1
                    onTriggered: SysInfo.toggleConservation()
                }
                MenuItem { separator: true }
                MenuItem {
                    text: Tr.t("Battery Settings…", "Cài đặt pin…")
                    onTriggered: { batteryMenu.open = false; ShellState.openSettings("battery") }
                }
            }
        }
    }

    ControlCenter {
        id: cc
        bar: bar
        anchorItem: ccBtn
    }
}
