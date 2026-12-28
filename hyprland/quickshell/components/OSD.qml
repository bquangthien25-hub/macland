import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.services

// HUD âm lượng / độ sáng kiểu macOS: ô vuông kính mờ phía dưới giữa màn hình, icon lớn
// và thanh 16 nấc. Chỉ hiện khi bấm phím (Hyprland gửi sự kiện tuỳ chỉnh
// "cupertino:osd:<volume|mic|brightness|kbd>" từ hypr/conf/keybinds.lua), không hiện khi
// kéo thanh trượt trong Control Center.
Scope {
    id: root
    property string kind: "volume"      // volume | mic | brightness | kbd
    property real brightness: 0          // 0..1
    property real kbd: 0
    property bool active: false

    readonly property bool muted: kind === "volume" ? Audio.muted
                                : kind === "mic" ? Audio.inputMuted : false
    readonly property real value: {
        if (kind === "volume") return Audio.rawVolume;
        if (kind === "mic") return Audio.rawInputVolume;
        if (kind === "brightness") return brightness;
        return kbd;
    }
    readonly property int glyph: {
        if (kind === "brightness") return 0xF00E0;                       // mặt trời
        if (kind === "kbd") return 0xF030C;                              // bàn phím
        if (kind === "mic") return Audio.micIcon;
        return Audio.volumeIcon;
    }

    function show(k) {
        kind = k;
        if ((k === "brightness" || k === "kbd") && !readBrightness.running) {
            readBrightness.command = k === "kbd" ? ["brightnessctl", "-m", "-d", "*::kbd_backlight"] : ["brightnessctl", "-m"];
            readBrightness.running = true;
        }
        active = true;
        hideTimer.restart();
    }
    Timer { id: hideTimer; interval: 1400; onTriggered: root.active = false }

    // brightnessctl -m → "intel_backlight,backlight,240,25%,960"
    Process {
        id: readBrightness
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split("\n")[0].split(",");
                const v = f.length >= 5 ? parseInt(f[2]) / Math.max(1, parseInt(f[4])) : 0;
                if (root.kind === "kbd") root.kbd = v; else root.brightness = v;
            }
        }
    }
    // Phím giữ lặp: đọc lại sau khi brightnessctl kịp ghi
    Timer { id: reread; interval: 80; onTriggered: if (root.kind === "brightness" || root.kind === "kbd") root.show(root.kind) }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "custom") return;
            const d = event.data || "";
            if (!d.startsWith("cupertino:osd:")) return;
            root.show(d.slice(14));
            reread.restart();
        }
    }

    PanelWindow {
        id: win
        screen: ShellState.focusedScreen
        property bool shown: false
        visible: shown
        Connections { target: root; function onActiveChanged() { if (root.active) win.shown = true } }

        anchors { bottom: true }
        margins { bottom: Math.round((screen ? screen.height : 900) * 0.14) }
        exclusionMode: ExclusionMode.Ignore
        implicitWidth: 200
        implicitHeight: 200
        color: "transparent"
        mask: Region {}
        WlrLayershell.namespace: "quickshell:osd"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Rectangle {
            anchors.fill: parent
            radius: 22
            color: Theme.glass
            LiquidGlass { radius: parent.radius }
            border.width: 1
            border.color: Theme.border
            opacity: root.active ? 1 : 0
            scale: root.active ? 1 : 0.96
            Behavior on scale { NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic } }
            Behavior on opacity {
                NumberAnimation { duration: root.active ? 120 : 380; easing.type: Easing.OutCubic
                    onRunningChanged: if (!running && !root.active) win.shown = false }
            }

            Glyph {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 34
                code: root.glyph
                size: 88
                color: Theme.fg(0.92)
            }
            // 16 nấc như macOS
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 26
                spacing: 1
                Repeater {
                    model: 16
                    Rectangle {
                        required property int index
                        width: 8.5; height: 8
                        color: !root.muted && index < Math.round(root.value * 16) ? "white" : Theme.fg(0.18)
                        radius: index === 0 || index === 15 ? 2 : 0
                    }
                }
            }
        }
    }
}
