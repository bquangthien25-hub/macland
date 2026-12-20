# MacLand — phiên Hyprland (Fedora) · beta

> **Bản thử nghiệm.** Xem danh sách đã/chưa kiểm chứng và giới hạn đã biết trong
> [README chính](../README.vi.md#giới-hạn-hiện-tại).

Desktop Wayland mang trải nghiệm macOS Sonoma/Sequoia: Menu Bar, Dock nổi,
Control Center, Spotlight, Mission Control, phím `Command`, vuốt 3 ngón 1:1.
Chạy song song với GNOME: GNOME không bị thay đổi.

> Thử nghiệm trên Fedora 45 · Hyprland **0.57** (cấu hình **Lua**) · Quickshell **0.2.1** ·
> hyprlock 0.9 · hypridle 0.1.8 · kitty 0.48 · fcitx5-unikey.

## Cài đặt

**Bằng giao diện:** chạy `setup.sh` ở thư mục gốc repo → Cài đặt.
Sau khi cài: *Cài đặt hệ thống → Giới thiệu → Cập nhật hoặc gỡ…*,
hoặc mở app **MacLand** trong Launchpad.

**Bằng dòng lệnh:**

```bash
# từ thư mục gốc của repo:
./install.sh --all       # gói DNF (sudo) + bộ app + font Office + theme + symlink
./install.sh --apps      # chỉ bộ app như macOS (App Store, Mail, Maps, ONLYOFFICE…) + font
./install.sh -y          # chỉ symlink (chạy lại bao nhiêu lần cũng được)
./install.sh --dry-run   # xem trước, không thay đổi gì
./install.sh update               # git pull rồi cài lại
./install.sh uninstall            # gỡ (--purge xoá cả tuỳ chọn; ./hyprland/uninstall.sh --dry-run xem trước)
```

### Bộ ứng dụng (`--apps`)

`scripts/install-apps.sh` cài sẵn các app tương đương app có sẵn của macOS và ghim lên Dock:
App Store (GNOME Software + Flathub), Firefox, Mail (Thunderbird), Maps, Photos (Loupe),
Calendar, Contacts, Notes (Text Editor), Preview (Papers), QuickTime (Showtime), Music
(Decibels), Photo Booth (Snapshot), Calculator, Clock, Weather, Activity Monitor, Disk
Utility và **ONLYOFFICE** thay Pages/Numbers/Keynote. ONLYOFFICE được đặt làm app mặc định
cho `.docx/.xlsx/.pptx`; LibreOffice có sẵn của Fedora được đề nghị gỡ (chỉ giữ một bộ Office).

`scripts/install-fonts.sh [thư mục]` cài font để văn bản Office hiển thị đúng: Carlito/Caladea/
Liberation (cùng kích thước Calibri/Cambria/Arial/Times) và Microsoft Core Fonts (tải theo
giấy phép của Microsoft). Font thương mại khác (bộ font của Office, `C:\Windows\Fonts`…) repo
**không kèm** vì không được phép phát hành lại: nếu bạn có, chỉ cần
`scripts/install-fonts.sh /đường/dẫn/thư-mục-font` (hoặc đặt `CUPERTINO_FONTS_DIR` trước khi chạy
`--apps`).

### Cài & gỡ ứng dụng như macOS

| Việc | Cách làm |
|---|---|
| Cài app từ kho | **App Store** trên Dock (Fedora + Flathub). File `.rpm`, `.flatpakref` tải về cũng mở bằng App Store |
| Cập nhật hệ thống | App Store › Cập nhật › **Khởi động lại & Cập nhật** (cập nhật offline lúc khởi động). Cần `scripts/session-manager.py` (tự chạy): App Store gọi `org.gnome.SessionManager.Reboot`, Hyprland không có gnome-session |
| Cài AppImage | Nhấp đúp file `.AppImage` → **Chuyển vào Ứng dụng** (như kéo app vào Applications): file được chuyển vào `~/Applications`, có icon trong Launchpad/Spotlight. Chọn **Mở** để chạy thử không cài |
| Gỡ app | Launchpad → **giữ chuột** trên một icon → các icon rung → bấm **✕** → **Xoá**. App Flatpak, AppImage và app RPM đều gỡ được; app RPM hỏi mật khẩu quản trị, và không gỡ nếu phần mềm khác cần nó. App lõi (Finder, App Store, Cài đặt, Terminal…) không có ✕. Tài liệu và cài đặt của người dùng được giữ lại |
| Gỡ AppImage trong Finder | Kéo file trong thư mục **Ứng dụng** (thanh bên Finder) vào Thùng rác: mục Launchpad tự biến mất |

Script: `scripts/appimage.sh`, `scripts/uninstall-app.sh`; giao diện: `quickshell/components/InstallDialog.qml`,
`quickshell/components/Launchpad.qml`, `quickshell/services/Installer.qml`.

Cấu hình cũ bị thay được chuyển vào `~/.config_backup_<thời gian>/`.
Sau đó đăng xuất và chọn session **"Hyprland"** ở màn hình đăng nhập
(không chọn "Hyprland (uwsm)").

### Màn hình đăng nhập MacLand (tuỳ chọn)

Thay GDM bằng màn hình đăng nhập kiểu macOS, cùng bố cục với màn hình khoá: hình nền của bạn
làm mờ, ngày + giờ lớn, ảnh đại diện + tên + ô mật khẩu (gõ sai thì ô rung), nút Ngủ / Khởi động
lại / Tắt máy, chọn phiên ở góc phải (mặc định Hyprland; GNOME vẫn chọn được). Máy nhiều tài
khoản thì hiện danh sách người dùng như macOS, kèm "Người dùng khác…".

```bash
scripts/greeter.sh test        # chạy thử ngay trong phiên này (greetd giả, mật khẩu: test)
scripts/greeter.sh test --nested   # giống hệt lúc khởi động, trong một Hyprland con
scripts/greeter.sh install     # cài + bật (sudo) — hoặc ./install.sh --login-screen
scripts/greeter.sh uninstall   # trả lại GDM/SDDM như trước
```

- Chạy bằng [greetd](https://sr.ht/~kennylevinsen/greetd/) + một Hyprland tối giản
  (`greeter/hyprland.lua`, đúng scale HiDPI, mỗi màn hình một lớp phủ) + Quickshell; mã ở `greeter/`, được chép vào `/usr/share/cupertino-plasma/greeter` (greetd chạy bằng tài khoản
  riêng, không đọc được thư mục nhà).
- Hình nền + ảnh đại diện (`~/.face`) được chép sang `/var/lib/cupertino-greeter/<bạn>/` mỗi lần
  đăng nhập, đổi hình nền hay đổi ảnh trong Cài đặt (`greeter.sh sync`).
- GDM không bị gỡ, chỉ thôi được dùng. Greeter lỗi thì tự rơi về đăng nhập dạng chữ (`agreety`).
  Muốn quay lại: `Ctrl Alt F3` → đăng nhập → `scripts/greeter.sh uninstall`.

| Nguồn trong `hyprland/` | Liên kết tới |
|---|---|
| `hypr/` | `~/.config/hypr` |
| `quickshell/` | `~/.config/quickshell` |
| `kitty/` | `~/.config/kitty` |
| `fuzzel/` | `~/.config/fuzzel` |
| `fcitx5/` | `~/.config/fcitx5` |
| `autostart/org.fcitx.Fcitx5.desktop` | `~/.config/autostart/` (ẩn fcitx5 trong GNOME) |
| `scripts/vscode-wayland-ime.sh` | sinh `~/.local/share/applications/<VS Code>.desktop` từ bản đang cài (RPM hoặc Flatpak), thêm cờ IME Wayland để gõ tiếng Việt |
| `environment.d/envvars.conf` | **không liên kết**. `hypr/conf/env.lua` đọc file này, nên biến chỉ áp dụng cho Hyprland |

## Kiến trúc

```text
 GDM / greeter/ (greetd) ──► session "Hyprland"   (GNOME vẫn nguyên vẹn, chọn được ở màn hình đăng nhập)
          │
          ▼
 ┌──────────────────────── Hyprland 0.57 (hypr/hyprland.lua) ────────────────────────┐
 │ conf/env.lua ◄── environment.d/envvars.conf  (fcitx5, Wayland, cursor, GTK theme) │
 │ conf/look + animations   bo góc 12 · blur 2 passes · bezier macOS                 │
 │ conf/input               Alt⇄Super · touchpad · vuốt 3 ngón                       │
 │ conf/keybinds + mackeys  phím tắt kiểu Linux · lệnh Menu Bar → phím tắt của app      │
 │ conf/rules               fcitx5 · VirtualBox→Space 4 · Burp/Ghidra/Wireshark→3    │
 │ conf/plugins             hyprbars: 🔴🟡🟢 bên trái                                │
 │ conf/autostart ─┬─► quickshell ─► shell.qml                                       │
 │                 │     ├─ TopMenuBar ── ControlCenter (Wi-Fi/BT/VPN/tuned/80%)     │
 │                 │     ├─ FloatingDock (ghim · đang chạy · Downloads/Thùng rác) │
 │                 │     ├─ SpotlightModal · Launchpad · MissionControl              │
 │                 │     ├─ AppSwitcher (Alt+Tab) · OSD (HUD âm lượng/độ sáng)          │
 │                 │     ├─ DesktopWidgets (lưới, sửa widget; widgets.json)            │
 │                 │     ├─ DesktopIcons (~/Desktop: đổi tên, Xem nhanh, kéo thả)      │
 │                 │     ├─ ClockApp + AlarmAlert (services/Clock) · LiveWallpaper     │
 │                 │     ├─ ClipboardPanel · EmojiPicker                               │
 │                 │     └─ NotificationPopup + NotificationCenter (services/Notifs) │
 │                 │        services/: SysInfo ◄── scripts/qs-status.sh (5s)         │
 │                 ├─► hyprpaper  (hình nền, hypr/wallpaper.conf)                    │
 │                 ├─► hypridle ──► hyprlock (màn hình khoá Sonoma)                  │
 │                 ├─► fcitx5 -d (Unikey) · hyprpolkitagent · cliphist               │
 └─────────────────┴─────────────────────────────────────────────────────────────────┘
   kitty (Wayland native trong Hyprland, XWayland trong GNOME) · fuzzel (dự phòng Spotlight)
   scripts/: spotlight · mission-control · macos-screenshot · gpu-status ·
             toggle-conservation · vpn-toggle · clipboard-history · clipboard.py · emoji-picker · set-wallpaper (ảnh/video)
             stocks.py (Yahoo Finance) · tzoffsets.py (giờ thế giới) · lyrics.py (LRCLIB)
```

## Phím tắt

Giao diện kiểu macOS nhưng **phím tắt kiểu Linux / Windows**: phím giữ đúng như in trên bàn
phím, **Super** = phím Windows. Sao chép, dán, hoàn tác… do từng app lo như bình thường
(`Ctrl C / V / X / Z / A / S`, terminal: `Ctrl Shift C / V`). Các phím có dấu \* đổi được trong
**Cài đặt hệ thống → Bàn phím → Phím tắt**.

### Hệ thống & cửa sổ

| Phím | Tác dụng |
|---|---|
| `Super Space` \* | Spotlight (tìm app · tệp theo tên & nội dung · tính toán · đổi đơn vị/tiền tệ · `>` lệnh shell) |
| `Super A` \* | Launchpad |
| `Ctrl Alt T` \* | Terminal (kitty) |
| `Super E` | Trình quản lý tệp |
| `Super I` | Cài đặt hệ thống |
| `Alt Tab` / `Alt Shift Tab` | Chuyển ứng dụng (giữ Alt để chọn trong dải icon, nhả Alt để chuyển; `Alt Esc` huỷ) |
| `Alt F4` | Đóng cửa sổ |
| `Super ↑` | Phóng to vừa màn hình / trả cỡ cũ (như nút xanh) |
| `Super ←` / `Super →` | Xếp cửa sổ sang nửa trái / phải màn hình; bấm lại cùng phía trả cỡ cũ (cũng có trong menu Cửa sổ) |
| `Super ↓` / `Super H` / `Super M` | Thu nhỏ cửa sổ xuống Dock (hiệu ứng Genie) |
| `Super F` | Toàn màn hình |
| `Super Shift F` | Thả nổi / xếp lát |
| `Super` + kéo chuột trái / phải | Di chuyển / đổi kích thước cửa sổ |
| `Super V` \* | Lịch sử clipboard: tìm, xem trước (cả ảnh), Enter dán vào app, ⇧Enter chỉ sao chép, Delete xoá mục |
| `Super .` \* | Emoji: tìm bằng tiếng Anh hoặc tiếng Việt (không dấu cũng được), Enter chèn vào app |
| `Ctrl Alt Esc` \* | Buộc thoát cửa sổ bị treo |
| `Super L` \* | Khoá màn hình |
| `Ctrl Alt Delete` | Đăng xuất |
| `Super Shift R` | Nạp lại Hyprland |
| Bấm **đồng hồ** trên Menu Bar | Notification Center (thông báo + widget, nút Tập trung) |
| Chuột phải widget → **Sửa widget…** | Kéo để dời, kéo góc để đổi cỡ, "−" để gỡ, bảng dưới để thêm; Esc / Xong để thoát (`quickshell ipc call widgets edit`) |
| Bấm widget Đồng hồ / Báo thức | App Đồng hồ: giờ thế giới, báo thức, bấm giờ, hẹn giờ (`quickshell ipc call clock open alarms`) |
| Tệp trên màn hình nền: `Space` · `F2` · `Ctrl ⌫` | Xem nhanh · đổi tên · vào Thùng rác |
| Phím âm lượng / độ sáng | Đổi mức kèm HUD giữa màn hình như macOS |

### Spaces & Mission Control

| Phím / cử chỉ | Tác dụng |
|---|---|
| Vuốt **3 hoặc 4 ngón trái/phải** · `Ctrl Alt ←/→` · `Super 1..9` | Chuyển Space: xoay khối lập phương (khi nhấc tay). Tắt hiệu ứng khối thì Space trượt bám tay 1:1 |
| Vuốt **3 hoặc 4 ngón lên** · `Super Tab` \* · `Ctrl Alt ↑` | Mission Control |
| Vuốt **3 hoặc 4 ngón xuống** · `Ctrl Alt ↓` | Cửa sổ đã ẩn (App Exposé) |
| **Chụm 4 ngón** (ngón cái + 3 ngón) | Launchpad |
| Vuốt **2 ngón trái/phải** | Lùi / tiến trong Firefox, Chrome (app tự xử lý). Hyprland không bắt được 2 ngón (libinput gửi thành cuộn), nên với app khác hãy gán **Lùi lại / Tiến tới** (gửi `Alt ←/→`) cho cử chỉ 3–4 ngón trong Cài đặt → Trackpad |
| `Super 1..9` | Tới Space 1..9 |
| `Super Shift 1..9` | Chuyển cửa sổ sang Space 1..9 |

### Chụp màn hình (`~/Pictures/Screenshots` + clipboard)

| Phím | Tác dụng |
|---|---|
| `Print` \* | Toàn màn hình |
| `Shift Print` \* | Vùng chọn bằng chuột |
| `Super Shift S` | Vùng chọn (như `Shift Print`) |
| `Ctrl Shift Print` \* | Vùng chọn + chú thích (satty) |

Chụp xong không mở cửa sổ nào: ảnh lưu và copy sẵn; muốn vẽ chú thích thì bấm **Chú thích** trên
thông báo (`scripts/macos-screenshot.sh`).

`Ctrl Space`: bật/tắt tiếng Việt (fcitx5).

Phím cứng của laptop: âm lượng, mic, độ sáng, media hoạt động cả khi đang khoá màn hình.

### Menu Bar

Bên trái Menu Bar có menu của app đang dùng như macOS: **[Tên app] · Tệp · Sửa · Xem · (Đi) ·
Cửa sổ · Trợ giúp**. App Linux trên Wayland không xuất menu toàn cục, nên đây là bộ menu chuẩn
của macOS: mỗi mục gửi phím tắt tương ứng tới cửa sổ đang dùng (`cupertino_menu()` trong
`hypr/conf/mackeys.lua`). Menu **Cửa sổ** liệt kê các cửa sổ của app; menu **Đi** (khi ở
màn hình nền/Finder) mở nhanh Tài liệu, Tải về, Ứng dụng, Thùng rác…

Một số app có bộ menu riêng với phím tắt thật của app (`cupertino_keys()`, nhận cả hợp âm như
Ctrl+K Ctrl+O): **VS Code / VSCodium / Cursor** (Tệp · Sửa · Vùng chọn · Xem · Đi · Chạy ·
Terminal) và **trình duyệt** Firefox / Chrome / Brave / Edge (Tệp · Sửa · Xem · Lịch sử · Dấu trang).

### Cửa sổ

🟡 / Super ↓ / Super H / Super M thu nhỏ: cửa sổ bay vào ô của nó trên Dock; bấm ô đó để cửa sổ nở ra
về đúng chỗ cũ, trên Space đang xem (workspace gốc được ghi lại: `cupertino_restore(addr, …, true)`).

Bấm icon app trên Dock, theo số cửa sổ của app (cửa sổ được nhận theo .desktop, khớp **chính xác**
id / StartupWMClass — Chrome không bao giờ bị tính là Firefox). Mỗi cửa sổ một chấm dưới icon (tối
đa 4); cửa sổ thu nhỏ không có ô riêng mà nằm chung icon app (hiệu ứng Genie bay vào đúng icon đó):
* **0** — mở app, icon nảy tới khi cửa sổ đầu tiên hiện ra.
* **1** — đã thu nhỏ hoặc ở Space khác: kéo về Space hiện tại + focus; đang bị che: đưa lên trên;
  đang focus sẵn: thu nhỏ xuống Dock.
* **≥ 2** — bảng chọn cửa sổ kính mờ ngay trên icon (tiêu đề, ● đang focus, "Đã thu nhỏ",
  "Space N", Cửa sổ mới); chọn một cửa sổ → kéo về Space hiện tại + focus đúng cửa sổ đó.
  Từ ngoài: `quickshell ipc call dock windows <app>`.
* Chuột phải: các cửa sổ · Cửa sổ mới · Giữ trong Dock / Xoá khỏi Dock · Thoát. Chuột giữa: cửa sổ mới.
🟢 / nhấp đúp thanh tiêu đề: phóng vừa vùng làm việc (chừa Menu Bar, kéo sát đáy — Dock tự ẩn, không toàn màn hình);
bấm lần nữa trả về kích thước & vị trí cũ. Toàn màn hình thật: Super F. (`hypr/conf/windowfx.lua`)

Kéo tệp từ Tệp/trình duyệt thả lên Dock (`scripts/dock-drop.py`): lên icon app → mở tệp bằng app đó
(icon nảy); lên Thùng rác → chuyển vào thùng rác; lên Tải về → chuyển vào `~/Downloads`. Icon Tải về
hiện chồng 3 tệp mới nhất (ảnh thì xem trước), như Stacks.

Spotlight tìm tệp qua chỉ mục LocalSearch có sẵn của Fedora (`scripts/spotlight-search.py`; không có thì
dùng plocate): tên tệp trước, rồi nội dung tài liệu kèm đoạn trích. Enter mở, Shift Enter hiện trong
Tệp. Đổi đơn vị/tiền tệ ở `quickshell/components/convert.js` (kiểm thử: `gjs hyprland/tests/convert.test.js`);
tỷ giá từ open.er-api.com, lưu đệm 12 giờ ở `~/.cache/cupertino-plasma/rates.json`.

### Hiệu ứng kiểu Compiz

Bật sẵn; tắt từng cái trong Cài đặt → Màn hình nền & Dock → Hiệu ứng (`fx.cube`,
`switcher.style` trong `system.conf`). Hyprland (`hypr/conf/windowfx.lua`) phát sự kiện, Quickshell vẽ
bằng hình chụp cửa sổ (`components/FxCube.qml`, `AppSwitcher.qml`).

| Hiệu ứng | Khi nào | Ghi chú |
|---|---|---|
| Khối lập phương | `Ctrl Alt ←/→`, `Super 1..9`, vuốt ngang | Space đích được ghép từ hình nền + hình chụp từng cửa sổ |
| Cover Flow | Alt Tab | Cửa sổ mới nhất của mỗi app, chụp trực tiếp |

Hyprland 0.57 không báo lúc bắt đầu / kết thúc kéo cửa sổ, nên chưa có cửa sổ dẻo (wobbly).

### Idle (hypridle)

Mặc định 3 phút giảm sáng → 5 phút khoá → 7 phút tắt màn hình → 15 phút ngủ (chỉ khi
dùng pin). Video đang phát sẽ chặn idle. Đổi trong **Cài đặt → Màn hình khoá** (từng mốc, hoặc
"Không bao giờ"): lưu `idle.*` trong `system.conf`, `scripts/idle-config.sh` sinh
`~/.config/cupertino-plasma/hypridle.conf` rồi khởi động lại hypridle — áp dụng ngay.

## Chữ & Quick Look

- **Chữ trong mọi app** (`fontconfig/conf.d/60-cupertino.conf`): font hệ thống là Inter, font đơn cách
  DejaVu Sans Mono (Menlo của macOS được làm từ font này); trang web đòi `-apple-system`, SF Pro,
  Helvetica Neue, SF Mono, Menlo… đều được thay bằng hai font đó. Chữ vẽ thang xám như macOS.
- **Quick Look**: trong Finder (Nautilus) chọn tệp rồi bấm **Space** để xem nhanh ảnh, PDF, video,
  văn bản; bấm Space hoặc Esc để đóng. Cửa sổ tự vừa cỡ nội dung, nằm giữa màn hình.

## Góc nóng

Đưa con trỏ chạm góc màn hình để làm một việc (như macOS). Mặc định: **góc dưới trái** mở
Mission Control, **góc dưới phải** hiện màn hình nền (cửa sổ trượt ra hai mép, chạm lần nữa để
trả về). Đổi trong **Cài đặt → Màn hình nền & Dock → Góc nóng**: Mission Control, cửa sổ đã ẩn,
màn hình nền, Trung tâm thông báo, Trung tâm điều khiển, Launchpad, Spotlight, khoá màn hình.

## Cập nhật Fedora an toàn

Hyprland đổi nhanh: bản mới có thể đổi cách viết cấu hình Lua hoặc làm plugin thanh tiêu đề
lệch phiên bản. Lệnh `cupertino-update` (đã link vào `~/.local/bin`) giữ cho bản đang chạy ổn
không bị update kéo theo:

```bash
cupertino-update setup      # MỘT LẦN: khóa phiên bản bộ Hyprland + Quickshell,
                            # bật snapshot Btrfs tự động trước/sau mỗi lần dnf (snapper)
cupertino-update            # thay cho "sudo dnf upgrade": cập nhật mọi thứ khác, bộ Hyprland đứng yên
cupertino-update hyprland   # khi muốn lên Hyprland mới: nâng → kiểm tra cấu hình → build lại plugin;
                            # cấu hình không hợp lệ thì tự quay về bản cũ
cupertino-update rollback   # update làm hỏng gì đó: trả gói hệ thống về trước lần dnf gần nhất
cupertino-update status     # gói đang khóa, snapshot gần đây
```

Nếu đăng nhập Hyprland bị lỗi: ở màn hình đăng nhập chọn phiên **GNOME** (hoặc `Ctrl Alt F3`
để vào TTY), chạy `cupertino-update rollback`, khởi động lại. Nâng bản Fedora (ví dụ 45 → 46):
đợi COPR `sdegler/hyprland` có bản build cho Fedora mới rồi hẵng nâng.

## Tuỳ biến nhanh

| Muốn đổi | Sửa ở đâu |
|---|---|
| Hầu hết tuỳ chọn (Wi-Fi, Bluetooth, Pin, Âm thanh, **Giao diện Sáng/Tối/Tự động**, Hình nền, Dock, Widget, Ngôn ngữ…) | **System Settings** (menu  › System Settings…, hoặc `quickshell ipc call settings open <mục>`) |
| Hình nền (Desktop + màn hình khoá) | System Settings › Hình nền, hoặc `scripts/set-wallpaper.sh <ảnh>` → lưu ở `~/.config/cupertino-plasma/wallpaper.conf` |
| Tuỳ chọn shell (ngôn ngữ, thời tiết, widget, phóng to Dock, banner, giao diện, hiện app KDE) | `~/.config/cupertino-plasma/shell.json` (System Settings ghi file này) |
| Avatar màn hình khoá | thay file `~/.face` |
| App ghim trên Dock | `pinnedSpec` đầu `quickshell/components/FloatingDock.qml` |
| Màu / bo góc / font của shell | `quickshell/Theme.qml` |
| Chuột, bàn di chuột, lặp phím, độ phân giải / tần số quét / tỉ lệ màn hình, Night Shift, phím tắt Spotlight/Launchpad/chụp màn hình… | **System Settings** → lưu `~/.config/cupertino-plasma/system.conf`, Hyprland áp dụng ngay (`hypr/conf/user.lua`) |
| Phím tắt khác | `hypr/conf/keybinds.lua`, `hypr/conf/mackeys.lua` |
| Window rules | `hypr/conf/rules.lua` |
| Biến môi trường (chỉ Hyprland) | `environment.d/envvars.conf` |

## Debug nhanh

```bash
# Hyprland
Hyprland --verify-config -c ~/.config/hypr/hyprland.lua   # kiểm tra cú pháp (ngoài session)
hyprctl configerrors                                       # lỗi khi đang chạy
hyprctl reload                                             # hoặc Super Shift R

# Quickshell (Menu Bar, Dock, Spotlight…)
qs log                                       # xem log của instance đang chạy
qs kill; quickshell                          # chạy lại ở foreground để thấy lỗi QML
less ~/.local/state/cupertino-plasma/quickshell.log  # các lần crash (scripts/quickshell-session.sh tự chạy lại)
quickshell ipc call spotlight toggle         # thử IPC: spotlight|launchpad|missioncontrol|controlcenter|applemenu
quickshell ipc call spotlight search firefox # mở Spotlight với truy vấn; 'spotlight top' = kết quả đầu, 'spotlight accept' = Enter

# Bộ gõ tiếng Việt
fcitx5-diagnose | less                       # chẩn đoán toàn bộ
fcitx5-remote -n                             # bộ gõ hiện tại (keyboard-us / unikey)
fcitx5 -rd                                   # khởi động lại fcitx5
env | grep -E 'IM_MODULE|XMODIFIERS'          # biến IM trong terminal của Hyprland

# GPU rời NVIDIA (laptop hybrid, D3cold)
~/.local/share/cupertino-plasma/hyprland/scripts/gpu-status.sh -v          # none | off | idle | on + chi tiết
cat /sys/bus/pci/devices/*/power_state 2>/dev/null | sort | uniq -c
lspci -d 10de: -k                            # card có trên bus PCI / driver nào

# Giới hạn sạc 80% (Lenovo conservation_mode hoặc charge_control_end_threshold)
~/.local/share/cupertino-plasma/hyprland/scripts/toggle-conservation.sh status   # on | off | unsupported

# Màn hình khoá / idle / hình nền
hyprlock                                     # thử ngay (mở khoá bằng mật khẩu)
pkill hypridle; hypridle                     # xem log các listener
pkill hyprpaper; hyprpaper                   # xem log hình nền
```

Nếu hyprlock bị treo và không mở khoá được: chuyển sang TTY (`Ctrl Alt F3`),
đăng nhập rồi chạy `pkill -USR1 hyprlock` (tín hiệu mở khoá của hyprlock).

## Giao diện độc lập với GNOME

Hyprland **không đọc, không ghi** dconf/gsettings của GNOME. Đổi theme hay xoá cấu hình
bên GNOME không ảnh hưởng Hyprland (và ngược lại).

| Lớp | Nguồn cấu hình (trong hyprland/) |
|---|---|
| GSettings của mọi app trong Hyprland | `GSETTINGS_BACKEND=keyfile` → `~/.config/glib-2.0/settings/keyfile`, ghi mỗi lần khởi động bởi `scripts/hypr-appearance.sh` (cursor, font, nút trái) |
| Sáng / Tối | System Settings › Giao diện → `scripts/cupertino-appearance.sh light\|dark`: theme GTK MacTahoe-Light/Dark (dự phòng WhiteSur), icon WhiteSur-light/dark, `color-scheme`, `gtk-4.0/gtk.css` cho libadwaita, bảng màu qt6ct/qt5ct, thanh tiêu đề hyprbars; kitty tự đổi qua `kitty/*-theme.auto.conf` |
| GTK3 / GTK4 | `gtk-3.0/settings.ini`, `gtk-4.0/settings.ini` (sinh bản sao, không symlink, vì chế độ Sáng/Tối ghi vào) + `GTK_THEME` trong `hypr/conf/env.lua` |
| Portal | `xdg-desktop-portal/hyprland-portals.conf` (hyprland: chia sẻ/chụp màn hình; gtk: hộp thoại file, Settings; không dùng backend gnome). `systemd/xdg-desktop-portal-gtk.service.d/` cho portal-gtk đọc keyfile **chỉ khi** phiên là Hyprland |
| Qt | `qt6ct/`, `qt5ct/` (bảng màu `macOS-Light`/`macOS-Dark`, icon WhiteSur, font Inter, nút hộp thoại kiểu Mac). Dùng khi đã cài `qt6ct qt5ct`; chưa cài thì tự dùng cầu nối `gtk3` |
| Phiên | `XDG_CURRENT_DESKTOP=Hyprland` (không giả GNOME). Cài đặt hệ thống là app riêng (Quickshell): Wi-Fi, Bluetooth, Mạng, Âm thanh, Màn hình, Bàn phím, Chuột, Máy in… — không cần gnome-control-center hay KDE |
| Cài đặt tự làm, không mở app khác | **Dung lượng** (`scripts/storage-info.py`, thay baobab) · **Cập nhật phần mềm** (`scripts/software-update.py`: app Flatpak cập nhật ngay; gói hệ thống tải về rồi cài khi khởi động lại, giữ nguyên bộ Hyprland/Quickshell — thay GNOME Software) · **Báo cáo hệ thống** (`scripts/system-report.py`, thay fastfetch) · **Đổi mật khẩu** (`scripts/change-password.py`, passwd trong pty, mật khẩu qua stdin) · **Gõ tiếng Việt** (`scripts/ime-settings.py`, cấu hình fcitx5/Unikey qua D-Bus, thay fcitx5-configtool) · **VPN** (nhập .conf WireGuard / .ovpn OpenVPN bằng nmcli; bấm một kết nối để sửa TCP/IP, DNS, proxy, MTU — thay nm-connection-editor) · **Thêm máy in** (tìm bằng lpinfo / nhập IP, in không cần driver; hàng đợi in ngay trong trang) · chọn tệp qua portal chuẩn (`scripts/pick-file.py`, thay zenity) |

Đổi Sáng/Tối: System Settings › Giao diện (shell đổi ngay; app GTK 4, Firefox, kitty đổi ngay;
app GTK 3 / Qt đang mở đổi ở lần mở sau). Đổi font, cursor: sửa biến đầu `scripts/hypr-appearance.sh`,
rồi đăng nhập lại hoặc chạy `scripts/hypr-appearance.sh && systemctl --user restart xdg-desktop-portal-gtk`.

## Ghi chú

* **Thanh tiêu đề 🔴🟡🟢 (hyprbars)**: gói `hyprland-plugins` của COPR thường build cho
  bản Hyprland cũ hơn và báo *Version mismatch*. `scripts/build-hyprbars.sh` tự build
  bản khớp phiên bản (không cần sudo) vào `~/.local/lib/hyprland/`. `install.sh` tự
  chạy script này khi cần; **sau mỗi lần nâng cấp Hyprland hãy chạy lại `./install.sh`**.
* **Mọi cửa sổ đều có 🔴🟡🟢**:
  * App tự vẽ thanh tiêu đề (GTK3/4, libadwaita, Chrome, Electron…) dùng nút của theme
    MacTahoe. App xin compositor vẽ viền (kitty, app Qt, VS Code…) nhận thanh hyprbars.
    Plugin nhỏ `plugins/cupertino-minimize` (build cùng `scripts/build-hyprbars.sh`) tự
    phân biệt hai loại theo giao thức xdg-decoration, nên không bao giờ có 2 bộ nút
    và không cần danh sách app.
  * Plugin này cũng làm nút 🟡 chạy với **mọi** app Wayland: báo khả năng "thu nhỏ" (GTK4
    mới bật nút), và vì Hyprland 0.57 nhận nhưng bỏ qua yêu cầu `set_minimized` (Chrome,
    Firefox, Electron, Qt tưởng đã thu nhỏ, ngừng vẽ → "đơ"), plugin tự phát sự kiện
    `window.minimize` → `cupertino_minimize()` — cùng đường với 🟡 hyprbars và Super H/M/↓.
  * Firefox: `scripts/firefox-macos.sh` (chạy mỗi lần đăng nhập) thay nút − ▢ × bằng
    🔴🟡🟢 qua `userChrome.css` của từng profile.
  * VS Code/Cursor: `install.sh` đặt `"window.titleBarStyle": "native"`.
  * Thunderbird: `scripts/thunderbird-macos.sh` (chạy mỗi lần đăng nhập) ghim khung cửa sổ hệ
    thống (`mail.tabs.drawInTitlebar = false`) → chỉ một bộ 🔴🟡🟢 do hyprbars vẽ.
  * ONLYOFFICE: `scripts/onlyoffice-macos.sh` (chạy mỗi lần đăng nhập) bật khung cửa sổ hệ
    thống, thay khung − ▢ × tự vẽ (bị viền xám khi chạy qua XWayland).
  * App Flatpak (cài từ Software/Flathub): `scripts/flatpak-theme.sh` đặt override Flatpak
    toàn cục (gọi từ `cupertino-appearance.sh`) cho mọi app — kể cả app cài sau — đọc theme
    MacTahoe (`~/.themes`, `~/.config/gtk-4.0`, icon) và `GTK_THEME` theo chế độ Sáng/Tối,
    nên app GTK/libadwaita có 🔴🟡🟢 như bản cài bằng dnf. Mở lại app đang chạy để thấy.
  * Telegram, Vesktop/Discord tự vẽ nút kiểu riêng: bật *Use system window frame* /
    *native title bar* trong cài đặt của app để có thanh 🔴🟡🟢.
* **System Settings** là app riêng viết bằng Quickshell (`quickshell/settings/`), tự vẽ
  đèn giao thông nên hyprbars bỏ qua lớp `org.quickshell`. Mạng có dây, Người dùng,
  Bàn di chuột, Máy in vẫn mở trang tương ứng của GNOME Settings.
* **App KDE**: máy có cài KDE Plasma (vd. Fedora KDE) sẽ có nhiều app KDE. Thành phần hệ thống của
  Plasma (System Settings, Discover, Kvantum…) luôn ẩn khỏi Launchpad/Spotlight; app KDE trùng
  chức năng với bộ app kiểu macOS cũng ẩn. Bật lại: System Settings › Màn hình nền & Dock ›
  *Hiện app của KDE Plasma*.
* **Hình nền**: `scripts/ensure-wallpaper.sh` (chạy trước hyprpaper) tự chọn hình nền mặc định
  của Fedora khi chưa có `wallpaper.conf`, để hyprpaper và màn hình khoá không bị lỗi.
* **Giới hạn inotify**: `scripts/install-system-packages.sh` nâng `fs.inotify.max_user_instances`
  lên 1024 (`/etc/sysctl.d/90-cupertino-inotify.conf`); mặc định 128 không đủ khi mở nhiều app
  GTK (lỗi *Unable to find default local file monitor type*).
* **Cảnh báo "started without start-hyprland"**: chỉ xuất hiện khi chạy `Hyprland` trực tiếp.
  Phiên "Hyprland" ở màn hình đăng nhập đã dùng `start-hyprland`.
* **input-remapper**: không dùng preset `Super→Ctrl` vì Hyprland đã xử lý
  theo từng cửa sổ (xem `input-remapper-2/README.md`).
* **Hyprland 0.57** dùng cấu hình Lua. Tài liệu `hyprland.conf` cũ trên mạng
  không còn áp dụng. Tham chiếu API: `/usr/share/hypr/stubs/hl.meta.lua`.
* Nhật ký triển khai và những chỗ khác với đặc tả: `CLAUDE.md` §4.
