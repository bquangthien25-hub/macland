import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import qs
import qs.services

// Control Center macOS: lưới thẻ kính mờ thả xuống từ góc phải Menu Bar.
PopupWindow {
    id: root
    required property var bar           // PanelWindow của Menu Bar
    required property Item anchorItem   // nút mở trên Menu Bar
    property bool open: false

    // Hiện/ẩn tự quản: "open || fade.running" thoáng bằng false lúc đóng (trước khi
    // animation kịp chạy) → popup bị huỷ rồi tạo lại = giật. Ẩn hẳn khi fade xong.
    property bool shown: false
    visible: shown
    color: "transparent"
    implicitWidth: 340
    implicitHeight: panel.implicitHeight + 2

    anchor.window: bar
    anchor.item: anchorItem
    anchor.edges: Edges.Bottom | Edges.Right
    anchor.gravity: Edges.Bottom | Edges.Left
    anchor.margins.top: 5

    onOpenChanged: if (open) { shown = true; SysInfo.refresh() }

    DeferredGrab {
        want: root.open
        windows: [root, root.bar]
        onCleared: root.open = false
    }

    readonly property var adapter: Bluetooth.defaultAdapter
    // Mở mục tương ứng trong System Settings (tên mục kiểu GNOME → tên trang của mình) rồi đóng panel
    function openSettings(panel) {
        const map = { power: "battery", display: "displays", wifi: "wifi", bluetooth: "bluetooth", sound: "sound",
                      network: "network", mouse: "trackpad", keyboard: "keyboard", printers: "printers" };
        root.open = false;
        ShellState.openSettings(map[panel] || "");
    }
    readonly property var player: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null

    Rectangle {
        id: panel
        width: parent.width
        implicitHeight: col.implicitHeight + 24
        radius: Theme.radiusPanel
        color: Theme.glass
        LiquidGlass { radius: parent.radius }
        border.width: 1
        border.color: Theme.border
        opacity: root.open ? 1 : 0
        transform: Translate { y: root.open ? 0 : -8; Behavior on y { NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic } } }
        Behavior on opacity { NumberAnimation { id: fade; duration: Theme.animFast; onRunningChanged: if (!running && !root.open) root.shown = false } }

        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            // ── Hàng 1: Kết nối | Nguồn ──
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                CCTile {
                    Layout.preferredWidth: 152
                    Layout.preferredHeight: 136
                    Column {
                        anchors.fill: parent
                        spacing: 4
                        CCToggle {
                            iconCode: SysInfo.wifiOn ? 0xF05A9 : 0xF05AA
                            label: "Wi-Fi"
                            sublabel: !SysInfo.wifiOn ? Tr.t("Off", "Tắt") : (SysInfo.ssid || (SysInfo.ethernet ? "Ethernet" : Tr.t("Not connected", "Chưa kết nối")))
                            checked: SysInfo.wifiOn
                            onToggled: SysInfo.setWifi(!SysInfo.wifiOn)
                            onLabelClicked: { root.openSettings("wifi") }
                        }
                        CCToggle {
                            iconCode: 0xF00AF
                            label: "Bluetooth"
                            readonly property var conn: root.adapter ? root.adapter.devices.values.filter(d => d.connected) : []
                            sublabel: !root.adapter ? Tr.t("Unavailable", "Không khả dụng") : !root.adapter.enabled ? Tr.t("Off", "Tắt")
                                : conn.length > 0 ? conn[0].name : Tr.t("On", "Bật")
                            checked: root.adapter ? root.adapter.enabled : false
                            enabledState: root.adapter !== null
                            onToggled: { if (root.adapter) SysInfo.setBluetooth(root.adapter, !root.adapter.enabled); else Quickshell.execDetached(["blueman-manager"]) }
                            onLabelClicked: { root.openSettings("bluetooth") }
                        }
                        CCToggle {
                            iconCode: 0xF0582
                            label: "VPN"
                            sublabel: SysInfo.vpnIp !== "" ? SysInfo.vpnIf + " · " + SysInfo.vpnIp : Tr.t("Not connected", "Không kết nối")
                            checked: SysInfo.vpnIp !== ""
                            onToggled: { Quickshell.execDetached([SysInfo.scripts + "/vpn-toggle.sh"]); SysInfo.refreshSoon() }
                            onLabelClicked: { root.openSettings("network") }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 136
                    spacing: 10

                    // Tuned power profile
                    CCTile {
                        Layout.fillWidth: true
                        Layout.preferredHeight: SysInfo.conservation >= 0 ? 76 : 136
                        pad: 8
                        Text {
                            textFormat: Text.PlainText
                            id: pmTitle
                            text: Tr.t("Power Mode", "Chế độ năng lượng")
                            color: Theme.text
                            font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold
                            width: parent.width; elide: Text.ElideRight
                        }
                        Text {
                            textFormat: Text.PlainText
                            anchors.top: pmTitle.bottom
                            width: parent.width; elide: Text.ElideRight
                            text: SysInfo.needACHint ? Tr.t("Plug in to use High Power", "Cắm sạc để bật Hiệu năng cao")
                                : SysInfo.powerMode === "low" ? Tr.t("Low Power", "Tiết kiệm pin")
                                : SysInfo.powerMode === "performance" ? Tr.t("High Power", "Hiệu năng cao")
                                : Tr.t("Automatic", "Tự động")
                            color: Theme.textDim
                            font.family: Theme.font; font.pixelSize: 11
                        }
                        Row {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            spacing: 4
                            Repeater {
                                model: [
                                    { mode: "low", icon: 0xF06C, label: Tr.t("Low Power", "Tiết kiệm") },
                                    { mode: "balanced", icon: 0xF24E, label: Tr.t("Automatic", "Tự động") },
                                    { mode: "performance", icon: 0xF0E7, label: Tr.t("High Power", "Hiệu năng") }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: SysInfo.powerMode === modelData.mode
                                    width: (parent.width - 8) / 3
                                    height: SysInfo.conservation >= 0 ? 24 : 40
                                    radius: height / 2
                                    color: sel ? Theme.accent : (pm.containsMouse ? Theme.tileHover : Theme.fg(0.06))
                                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                    // chỉ biểu tượng (tên chế độ hiện ở dòng phụ phía trên) — không tràn khung
                                    // Hiệu năng cao chỉ khi cắm sạc: chưa cắm thì mờ (bấm vào sẽ nhắc cắm sạc)
                                    opacity: modelData.mode === "performance" && !SysInfo.onAC ? 0.4 : 1
                                    Glyph { anchors.centerIn: parent; code: modelData.icon; size: 13; color: sel ? "white" : Theme.text }
                                    MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onClicked: SysInfo.setPowerMode(modelData.mode) }
                                }
                            }
                        }
                    }

                    // Giới hạn sạc (Lenovo conservation mode hoặc charge_control_end_threshold; máy không hỗ trợ: ẩn)
                    CCTile {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: SysInfo.conservation >= 0
                        pad: 8
                        color: SysInfo.conservation === 1 ? Qt.rgba(0.19, 0.82, 0.35, 0.22) : (cm.containsMouse ? Theme.tileHover : Theme.tile)
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            Glyph { code: 0xF0084; size: 18; color: SysInfo.conservation === 1 ? Theme.green : Theme.text; anchors.verticalCenter: parent.verticalCenter }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                Text { textFormat: Text.PlainText; text: Tr.t("Charge Limit 80%", "Giới hạn sạc 80%"); color: Theme.text; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
                                Text { textFormat: Text.PlainText; text: SysInfo.conservation === 1 ? Tr.t("On", "Bật") : Tr.t("Off", "Tắt"); color: Theme.textDim; font.family: Theme.font; font.pixelSize: 11 }
                            }
                        }
                        MouseArea { id: cm; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; enabled: SysInfo.conservation >= 0; onClicked: SysInfo.toggleConservation() }
                    }
                }
            }

            // ── Độ sáng ──
            CCTile {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                visible: SysInfo.brightness >= 0
                Text { textFormat: Text.PlainText; text: Tr.t("Display", "Màn hình"); color: Theme.text; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
                MacSlider {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    iconCode: 0xF00E0
                    value: SysInfo.brightness / 100
                    onMoved: v => SysInfo.setBrightness(v * 100)
                }
            }

            // ── Âm lượng ──
            CCTile {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                Text {
                    textFormat: Text.PlainText
                    anchors.left: parent.left; anchors.right: parent.right
                    text: Tr.t("Sound", "Âm thanh")
                    elide: Text.ElideRight
                    color: Theme.text; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold
                }
                MacSlider {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    iconCode: Audio.volumeIcon
                    iconClickable: true
                    value: Audio.volume
                    onMoved: v => Audio.setVolume(v)
                    onIconClicked: Audio.toggleMute()
                }
            }

            // ── Đang phát (MPRIS) ──
            CCTile {
                Layout.fillWidth: true
                Layout.preferredHeight: 58
                visible: root.player !== null
                Row {
                    anchors.fill: parent
                    spacing: 10
                    Rectangle {
                        width: 38; height: 38; radius: 8
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.fg(0.1)
                        clip: true
                        Image { anchors.fill: parent; source: root.player ? (root.player.trackArtUrl || "") : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                    }
                    Column {
                        width: parent.width - 38 - 10 - controls.width - 10
                        anchors.verticalCenter: parent.verticalCenter
                        Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: root.player ? (root.player.trackTitle || root.player.identity) : ""; color: Theme.text; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
                        Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: root.player ? (root.player.trackArtist || "") : ""; color: Theme.textDim; font.family: Theme.font; font.pixelSize: 11 }
                    }
                    Row {
                        id: controls
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10
                        Glyph { code: 0xF04AE; size: 16; MouseArea { anchors.fill: parent; onClicked: root.player.previous() } }
                        Glyph { code: root.player && root.player.isPlaying ? 0xF03E4 : 0xF040A; size: 18; MouseArea { anchors.fill: parent; onClicked: root.player.togglePlaying() } }
                        Glyph { code: 0xF04AD; size: 16; MouseArea { anchors.fill: parent; onClicked: root.player.next() } }
                    }
                }
            }

            // ── Chân: GPU + Pin ──
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 16
                Text {
                    textFormat: Text.PlainText
                    anchors.left: parent.left
                    visible: SysInfo.gpu !== "none"
                    text: Tr.t("dGPU: ", "GPU rời: ") + (SysInfo.gpu === "off" ? Tr.t("off", "tắt") : SysInfo.gpu === "idle" ? "D3hot" : Tr.t("ACTIVE", "ĐANG BẬT"))
                    color: SysInfo.gpu === "on" ? Theme.red : Theme.textDim
                    font.family: Theme.font; font.pixelSize: 11
                }
                Text {
                    textFormat: Text.PlainText
                    anchors.right: parent.right
                    readonly property var bat: UPower.displayDevice
                    text: bat && bat.isPresent ? (Tr.t("Battery ", "Pin ") + Math.round((bat.percentage > 1 ? bat.percentage : bat.percentage * 100)) + "% · " + Math.abs(bat.changeRate).toFixed(1) + " W") : ""
                    color: Theme.textDim
                    font.family: Theme.font; font.pixelSize: 11
                }
            }
        }
    }
}
