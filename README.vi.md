<p align="center">
  <img src="docs/logo.png" width="120" alt="Logo MacLand">
</p>

<h1 align="center">MacLand</h1>

<p align="center">
  <b>Desktop giống Mac cho Fedora, chạy trên Hyprland.</b><br>
  Nhìn giống macOS, dùng cũng giống macOS.
</p>

<p align="center">
  🇬🇧 <a href="README.md">English</a> · 🇻🇳 Tiếng Việt ·
  <a href="https://github.com/bquangthien25-hub/macland/releases">Các bản phát hành</a>
</p>

<p align="center">
  <img src="docs/demo.gif" width="800" alt="Demo MacLand: màn hình chính, widget, Launchpad, Spotlight, Trung tâm điều khiển, Cài đặt">
</p>

## Cài đặt

Trên Fedora 44 hoặc 45, chạy bằng tài khoản thường (không dùng `sudo`):

```bash
curl -fsSL https://raw.githubusercontent.com/bquangthien25-hub/macland/master/get.sh | bash
```

Sau đó **đăng xuất** và chọn phiên **Hyprland** ở màn hình đăng nhập. Vậy là xong.

Bộ cài hỏi có dùng **màn hình đăng nhập MacLand** (thay GDM/SDDM) không. Đã cài mà chưa có thì chạy
`~/macland/hyprland/scripts/greeter.sh install`; muốn trả lại màn hình cũ: `greeter.sh uninstall`.

<details>
<summary>Muốn bấm chuột, hoặc muốn đọc script trước?</summary>

- **Không cần terminal:** trên GitHub bấm **Code → Download ZIP**, giải nén vào thư mục nhà (vd.
  `~/macland`), chuột phải `setup.sh` → **Run as a Program** rồi bấm **Install**.
- **Thủ công:** `git clone https://github.com/bquangthien25-hub/macland.git ~/macland && cd ~/macland && ./install.sh --all`

Đừng xoá thư mục sau khi cài: desktop chạy từ đó. Mọi file bị thay đều được sao lưu vào
`~/.config_backup_<thời gian>/`, và phiên GNOME/KDE cũ vẫn còn ở màn hình đăng nhập.
</details>

**Cập nhật:** mở app **MacLand** trong Launchpad rồi bấm **Update Now**. Cũng app đó để cài lại
hoặc gỡ MacLand.

## Có gì bên trong

| | |
|---|---|
| ![Màn hình chính](docs/screenshots/desktop.jpg) | ![Sửa widget](docs/screenshots/widgets.jpg) |
| **Widget trên màn hình** — đồng hồ, lịch, thời tiết, ghi chú, lời nhắc, chứng khoán, báo thức, pin | **Sửa widget** — kéo, đổi cỡ, thêm từ thư viện |
| ![Launchpad](docs/screenshots/launchpad.jpg) | ![Spotlight](docs/screenshots/spotlight.jpg) |
| **Launchpad** — mọi app, vuốt qua trang, gõ để tìm | **Spotlight** — app, file, tính toán, đổi đơn vị và tiền tệ |
| ![Trung tâm điều khiển](docs/screenshots/control-center.jpg) | ![Mission Control](docs/screenshots/mission-control.jpg) |
| **Trung tâm điều khiển** — Wi-Fi, Bluetooth, độ sáng, âm thanh, chế độ nguồn | **Mission Control** — xem mọi cửa sổ và Space |
| ![Cài đặt hệ thống](docs/screenshots/settings.jpg) | ![App MacLand](docs/screenshots/macland-app.jpg) |
| **Cài đặt hệ thống** — app riêng, theo kiểu macOS | **App MacLand** — cập nhật một chạm |
| ![App Đồng hồ](docs/screenshots/clock.jpg) | ![Giới thiệu về máy này](docs/screenshots/about.jpg) |
| **Đồng hồ** — giờ thế giới, báo thức, bấm giờ, hẹn giờ | **Giới thiệu về máy này** |

**Còn có:** Dock phóng to icon và thu nhỏ kiểu genie · ba nút đỏ-vàng-xanh dùng được trong mọi app ·
cử chỉ touchpad bám theo ngón tay · kiểu Liquid Glass hoặc Frosted · Sáng/Tối · màn hình đăng nhập
riêng · lịch sử clipboard (`Super V`) · chọn emoji (`Super .`) · chụp và quay màn hình ·
Quick Look (phím Space) · hình nền động · Night Shift · gõ tiếng Việt (Unikey) · giao diện tiếng Anh
và tiếng Việt.

## Nên biết

- **Fedora 44/45** dùng `dnf`. Distro khác dùng được cấu hình nhưng phải tự cài gói
  ([hyprland/packages.txt](hyprland/packages.txt)).
- **Phím tắt:** `Super` đóng vai ⌘. `Super Space` Spotlight · `Super A` Launchpad ·
  `Super ←/→` chia đôi cửa sổ. Copy/paste vẫn là `Ctrl C / Ctrl V`. Đổi được hết trong
  Cài đặt → Bàn phím.
- **Cập nhật an toàn:** cập nhật Fedora không đụng tới bộ Hyprland. `cupertino-update hyprland` nâng
  cấp nó, có chụp snapshot và tự quay lại nếu lỗi.
- **Giới hạn:** thanh menu hiện menu chuẩn, không phải menu riêng của từng app (app Wayland không
  xuất menu). Đang dùng hằng ngày trên một laptop Intel; rất cần báo lỗi từ máy NVIDIA và nhiều màn hình.

Toàn bộ phím tắt và kiến trúc: [hyprland/README.md](hyprland/README.md).

## Góp ý

Gặp lỗi hay có ý tưởng? [Mở issue](https://github.com/bquangthien25-hub/macland/issues).
Kèm phiên bản Fedora, Hyprland và kết quả `hyprctl configerrors` nhé.

## Giấy phép

[GPL-3.0-or-later](LICENSE). Theme, font và app bên thứ ba giữ giấy phép riêng và được tải từ nguồn
chính thức ([CREDITS.md](CREDITS.md)).
macOS và Apple là thương hiệu của Apple Inc. MacLand là dự án độc lập, không liên quan tới Apple.
