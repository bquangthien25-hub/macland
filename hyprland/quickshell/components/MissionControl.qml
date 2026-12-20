import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Widgets
import qs
import qs.services

// Mission Control (vuốt 3 ngón lên / Ctrl+↑): dải Spaces phía trên + lưới cửa sổ của Space hiện tại
// (ảnh chụp trực tiếp qua ScreencopyView). Bấm cửa sổ để chuyển tới, Esc để thoát.
PanelWindow {
    id: win
    visible: ShellState.missionControlOpen
    screen: ShellState.focusedScreen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Qt.rgba(0, 0, 0, 0.35)
    WlrLayershell.namespace: "quickshell:missioncontrol"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property var hmon: screen ? Hyprland.monitorFor(screen) : null
    readonly property int wsId: hmon && hmon.activeWorkspace ? hmon.activeWorkspace.id : -1
    readonly property var wins: Apps.clients.filter(c => c.workspace && c.workspace.id === wsId && c.mapped !== false)
    // Cửa sổ đã thu nhỏ xuống Dock (special:minimized) — hiện thành hàng riêng ở cuối, như App Exposé
    readonly property var minWins: Apps.clients.filter(c => Apps.isMinimized(c) && c.mapped !== false)
    readonly property var spaces: Hyprland.workspaces.values.filter(w => w.id > 0).sort((a, b) => a.id - b.id)

    onVisibleChanged: if (visible) { Apps.refresh(); keyCatcher.forceActiveFocus(); }

    function close() { ShellState.missionControlOpen = false }
    // Xoá Desktop: dồn cửa sổ sang Desktop bên trái (Desktop đầu tiên thì sang bên phải) — windowfx.lua
    function removeSpace(id) {
        const ids = spaces.map(w => w.id);
        const i = ids.indexOf(id);
        if (i < 0 || ids.length < 2) return;
        const target = i > 0 ? ids[i - 1] : ids[i + 1];
        Quickshell.execDetached(["hyprctl", "eval", `cupertino_space_remove(${id}, ${target})`]);
    }
    function toplevelFor(addr) {
        const a = (addr || "").replace(/^0x/, "");
        return Hyprland.toplevels.values.find(t => (t.address || "").replace(/^0x/, "") === a) || null;
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: win.close()
        Keys.onPressed: event => {
            if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                Apps.dispatch(`hl.dsp.focus({ workspace = ${event.key - Qt.Key_0} })`);
            }
        }
    }
    MouseArea { anchors.fill: parent; onClicked: win.close() }

    // ── Spaces (như macOS: mỗi Desktop là ảnh thu nhỏ có hình nền + cửa sổ đúng vị trí) ──
    // ảnh nền hiện tại (scripts/set-wallpaper.sh ghi tệp này — giống FxCube.qml)
    property string wallpaper: ""
    FileView {
        path: Quickshell.env("HOME") + "/.config/cupertino-plasma/wallpaper.conf"
        watchChanges: true
        printErrors: false   // chưa có tệp (mới cài): không đọc được là bình thường
        onFileChanged: reload()
        onLoaded: {
            const m = text().match(/^\$wallpaper\s*=\s*(.+)$/m);
            win.wallpaper = m ? m[1].trim() : "";
        }
    }
    // khung màn hình (toạ độ logic) của Desktop: màn hình đang giữ nó, không có thì màn hình hiện tại
    function monGeom(ws) {
        const m = ws && ws.monitor ? ws.monitor : win.hmon;
        const o = m && m.lastIpcObject ? m.lastIpcObject : null;
        const sc = (o && o.scale) || (m && m.scale) || 1;
        const w = o ? o.width : (m ? m.width : 0), h = o ? o.height : (m ? m.height : 0);
        if (w > 0 && h > 0)
            return { x: o ? o.x : m.x, y: o ? o.y : m.y, w: w / sc, h: h / sc };
        return { x: 0, y: 0, w: win.width, h: win.height };
    }
    readonly property int thumbH: 112

    Row {
        id: spacesRow
        anchors.horizontalCenter: parent.horizontalCenter
        y: 22
        spacing: 18
        Repeater {
            model: win.spaces
            delegate: Column {
                id: space
                required property var modelData
                readonly property var g: win.monGeom(modelData)
                readonly property real s: win.thumbH / Math.max(1, g.h)
                readonly property bool current: modelData.id === win.wsId
                readonly property var spaceWins: Apps.clients.filter(c => c.workspace && c.workspace.id === modelData.id
                                                                       && c.mapped !== false && !Apps.isMinimized(c))
                spacing: 7

                Item {
                    width: Math.round(space.g.w * space.s); height: win.thumbH

                    // viền xanh quanh Desktop đang xem / viền trắng mờ khi rê chuột
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -4
                        radius: 12
                        color: "transparent"
                        border.width: 3
                        border.color: space.current ? Theme.accent : Qt.rgba(1, 1, 1, 0.55)
                        visible: space.current || spaceHover.hovered
                    }
                    ClippingRectangle {
                        id: thumb
                        anchors.fill: parent
                        radius: 8
                        color: "#1c1c1e"
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.14)

                        Image {
                            anchors.fill: parent
                            source: win.wallpaper !== "" ? "file://" + win.wallpaper : ""
                            sourceSize.width: 480          // ảnh nhỏ, nạp nhanh
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                        }
                        // cửa sổ thu nhỏ, đúng vị trí & tỉ lệ như trên màn hình
                        Repeater {
                            model: space.spaceWins
                            delegate: Item {
                                id: mini
                                required property var modelData
                                readonly property var tl: win.toplevelFor(modelData.address)
                                x: (modelData.at[0] - space.g.x) * space.s
                                y: (modelData.at[1] - space.g.y) * space.s
                                width: Math.max(8, modelData.size[0] * space.s)
                                height: Math.max(6, modelData.size[1] * space.s)
                                Rectangle {   // bóng đổ nhẹ
                                    anchors.fill: parent
                                    anchors.margins: -1
                                    anchors.topMargin: 0; anchors.bottomMargin: -2
                                    radius: 4
                                    color: Qt.rgba(0, 0, 0, 0.35)
                                }
                                ClippingRectangle {
                                    anchors.fill: parent
                                    radius: 3
                                    color: Qt.rgba(0.17, 0.17, 0.18, 0.95)
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.12)
                                    ScreencopyView {
                                        id: shot
                                        anchors.fill: parent
                                        captureSource: mini.tl && win.visible ? mini.tl.wayland : null
                                        live: false
                                    }
                                    IconImage {   // chưa chụp được (cửa sổ ở Desktop khác chưa vẽ) → icon app
                                        visible: !shot.hasContent
                                        anchors.centerIn: parent
                                        width: Math.min(22, parent.width * 0.5, parent.height * 0.6); height: width
                                        source: Apps.iconFor(mini.modelData.class)
                                    }
                                }
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: Apps.dispatch(`hl.dsp.focus({ workspace = ${space.modelData.id} })`)
                    }
                    // ✕ xoá Desktop (rê chuột vào mới hiện; không có khi chỉ còn một Desktop)
                    HoverHandler { id: spaceHover }
                    Rectangle {
                        visible: spaceHover.hovered && win.spaces.length > 1
                        x: -9; y: -9
                        width: 22; height: 22; radius: 11
                        color: closeArea.containsMouse ? "#5a5a5e" : "#3a3a3c"
                        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.25)
                        Glyph { anchors.centerIn: parent; code: 0xF00D; size: 11; color: "white" }
                        MouseArea {
                            id: closeArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: win.removeSpace(space.modelData.id)
                        }
                    }
                }
                Text {
                    textFormat: Text.PlainText
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Desktop " + space.modelData.id
                    color: Theme.text
                    font.family: Theme.font; font.pixelSize: 12
                    font.weight: space.current ? Font.DemiBold : Font.Normal
                }
            }
        }
        // + Desktop mới
        Rectangle {
            width: 64; height: win.thumbH; radius: 8
            color: plusArea.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.18)
            Glyph { anchors.centerIn: parent; code: 0xF067; size: 20; color: Theme.text }
            MouseArea {
                id: plusArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: Apps.dispatch(`hl.dsp.focus({ workspace = "emptynm" })`)
            }
        }
    }

    // ── Lưới cửa sổ ──
    Item {
        id: area
        anchors.fill: parent
        anchors.topMargin: 190   // dưới dải Spaces (thumbH 112 + nhãn)
        anchors.bottomMargin: win.minWins.length > 0 ? 200 : 60
        anchors.leftMargin: 60
        anchors.rightMargin: 60

        readonly property int n: win.wins.length
        readonly property int cols: Math.max(1, Math.min(n, Math.ceil(Math.sqrt(n * width / Math.max(1, height) * 0.75))))
        readonly property int rows: Math.max(1, Math.ceil(n / cols))
        readonly property real cellW: width / cols
        readonly property real cellH: height / rows

        Text {
            textFormat: Text.PlainText
            visible: area.n === 0
            anchors.centerIn: parent
            text: Tr.t("No windows on this Desktop", "Không có cửa sổ nào trên Desktop này")
            color: Theme.textDim
            font.family: Theme.font; font.pixelSize: 16
        }

        Repeater {
            model: win.wins
            delegate: Item {
                id: card
                required property var modelData
                required property int index
                readonly property var tl: win.toplevelFor(modelData.address)
                readonly property real ar: modelData.size[0] / Math.max(1, modelData.size[1])
                readonly property real maxW: area.cellW - 36
                readonly property real maxH: area.cellH - 44
                width: Math.min(maxW, maxH * ar)
                height: width / ar
                x: (index % area.cols) * area.cellW + (area.cellW - width) / 2
                y: Math.floor(index / area.cols) * area.cellH + (area.cellH - 28 - height) / 2

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -3
                    radius: 12
                    color: "transparent"
                    border.width: 3
                    border.color: Theme.accent
                    visible: cm.containsMouse
                }
                ClippingRectangle {
                    anchors.fill: parent
                    radius: 10
                    color: Theme.fg(0.08)
                    border.width: 1
                    border.color: Theme.border
                    ScreencopyView {
                        anchors.fill: parent
                        captureSource: card.tl && win.visible ? card.tl.wayland : null
                        live: false
                    }
                    IconImage {
                        visible: !card.tl
                        anchors.centerIn: parent
                        width: 64; height: 64
                        source: Apps.iconFor(card.modelData.class)
                    }
                }
                IconImage {
                    width: 34; height: 34
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.bottom
                    source: Apps.iconFor(card.modelData.class)
                }
                Text {
                    textFormat: Text.PlainText
                    anchors.top: parent.bottom
                    anchors.topMargin: 20
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(implicitWidth, parent.width)
                    visible: cm.containsMouse
                    text: card.modelData.title
                    elide: Text.ElideRight
                    color: Theme.text
                    font.family: Theme.font; font.pixelSize: 12
                }
                MouseArea {
                    id: cm
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.MiddleButton) {
                            Apps.dispatch(`hl.dsp.window.close({ window = "address:${card.modelData.address}" })`);
                            return;
                        }
                        win.close();                                  // đóng lớp phủ trước, rồi mới focus
                        Apps.focusAddress(card.modelData.address);
                    }
                }
            }
        }
    }

    // ── Đã thu nhỏ ──
    Column {
        visible: win.minWins.length > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        spacing: 8
        Rectangle {   // vạch ngăn cách với lưới cửa sổ
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(minRow.width, 240); height: 1
            color: Theme.border
        }
        Text {
            textFormat: Text.PlainText
            anchors.horizontalCenter: parent.horizontalCenter
            text: Tr.t("Minimized", "Đã thu nhỏ")
            color: Theme.textDim
            font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold
        }
        Row {
            id: minRow
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 18
            Repeater {
                model: win.minWins.slice(0, Math.max(1, Math.floor((win.width - 120) / 178)))
                delegate: Item {
                    id: mcard
                    required property var modelData
                    readonly property var tl: win.toplevelFor(modelData.address)
                    readonly property real ar: modelData.size[0] / Math.max(1, modelData.size[1])
                    width: 160; height: 126
                    Rectangle {
                        anchors.fill: mthumb
                        anchors.margins: -3
                        radius: 10
                        color: "transparent"
                        border.width: 3
                        border.color: Theme.accent
                        visible: mm.containsMouse
                    }
                    ClippingRectangle {
                        id: mthumb
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(160, 90 * mcard.ar); height: width / mcard.ar
                        radius: 8
                        color: Theme.fg(0.08)
                        border.width: 1
                        border.color: Theme.border
                        ScreencopyView {
                            id: mshot
                            anchors.fill: parent
                            captureSource: mcard.tl && win.visible ? mcard.tl.wayland : null
                            live: false
                        }
                        // không chụp được (cửa sổ ẩn không có hình) → icon app lớn
                        IconImage {
                            visible: !mshot.hasContent
                            anchors.centerIn: parent
                            width: 48; height: 48
                            source: Apps.iconFor(mcard.modelData.class)
                        }
                    }
                    IconImage {
                        width: 28; height: 28
                        anchors.horizontalCenter: mthumb.horizontalCenter
                        anchors.verticalCenter: mthumb.bottom
                        source: Apps.iconFor(mcard.modelData.class)
                    }
                    Text {
                        textFormat: Text.PlainText
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(implicitWidth, parent.width)
                        text: Apps.nameFor(mcard.modelData.class)
                        elide: Text.ElideRight
                        color: Theme.text
                        font.family: Theme.font; font.pixelSize: 11
                    }
                    MouseArea {
                        id: mm
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.MiddleButton) {
                                Apps.dispatch(`hl.dsp.window.close({ window = "address:${mcard.modelData.address}" })`);
                                return;
                            }
                            win.close();
                            Apps.restore(mcard.modelData);         // nở ra từ Dock về Space hiện tại
                        }
                    }
                }
            }
        }
    }
}
