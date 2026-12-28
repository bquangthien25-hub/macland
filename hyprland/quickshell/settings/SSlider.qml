import QtQuick
import qs
import qs.components

// Thanh trượt kiểu System Settings macOS: rãnh mảnh 4px, phần đã chọn màu nhấn, núm tròn trắng có bóng.
// Tuỳ chọn: vạch chia (ticks) bên dưới, chữ hai đầu ("Chậm" … "Nhanh"), icon nhỏ / lớn hai bên
// (độ sáng, âm lượng), bắt dính theo bước (steps). Thanh dày kiểu Control Center: components/MacSlider.qml.
Item {
    id: root
    property real value: 0.5          // 0..1
    property int ticks: 0              // số vạch (0 = không vẽ)
    property int steps: 0              // > 1: giá trị bắt dính vào steps mức
    property string minLabel: ""
    property string maxLabel: ""
    property int minIcon: 0            // glyph nhỏ bên trái
    property int maxIcon: 0            // glyph lớn bên phải
    signal moved(real value)

    readonly property bool hasBelow: ticks > 1 || minLabel !== "" || maxLabel !== ""
    readonly property int iconPad: minIcon > 0 ? 22 : 0
    readonly property int iconPadR: maxIcon > 0 ? 24 : 0
    function clamp(val) {
        if (isNaN(val) || !isFinite(val)) return 0;
        return Math.max(0, Math.min(1, val));
    }

    // Giữ giá trị cục bộ khi đang kéo / vừa nhả chuột để tránh giật ngược do độ trễ backend.
    property bool dragging: false
    property real localValue: 0
    property real lastEmitted: -1
    property real pendingEmit: -1
    readonly property real v: (dragging || settleTimer.running) ? localValue : clamp(value)
    implicitWidth: 240
    implicitHeight: hasBelow ? 40 : 22

    onValueChanged: {
        if (settleTimer.running && !dragging && Math.abs(clamp(value) - localValue) < 0.015) {
            settleTimer.stop();
        }
    }

    function valueAt(x) {
        let t = clamp((x - bar.x) / Math.max(1, bar.width));
        if (steps > 1) t = Math.round(t * (steps - 1)) / (steps - 1);
        return t;
    }

    function emitNow(val) {
        const next = clamp(val);
        pendingEmit = -1;
        emitTimer.stop();
        if (lastEmitted >= 0 && Math.abs(next - lastEmitted) < 0.001) return;
        lastEmitted = next;
        root.moved(next);
    }

    function queueEmit(val) {
        const next = clamp(val);
        if (lastEmitted >= 0 && Math.abs(next - lastEmitted) < 0.001) return;
        pendingEmit = next;
        if (!emitTimer.running) emitTimer.start();
    }

    Timer {
        id: emitTimer
        interval: 20
        onTriggered: {
            if (root.pendingEmit >= 0) root.emitNow(root.pendingEmit);
        }
    }

    Timer {
        id: settleTimer
        interval: 180
    }

    Glyph {
        visible: root.minIcon > 0
        x: 0; y: 11 - height / 2
        code: root.minIcon; size: 12
        color: Theme.textDim
    }
    Glyph {
        visible: root.maxIcon > 0
        x: root.width - 18; y: 11 - height / 2
        code: root.maxIcon; size: 17
        color: Theme.textDim
    }

    Item {
        id: bar
        x: root.iconPad + 10
        width: root.width - root.iconPad - root.iconPadR - 20
        height: 22
        Rectangle {   // rãnh
            anchors.verticalCenter: parent.verticalCenter
            x: -6; width: parent.width + 12; height: 4; radius: 2
            color: Theme.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.12)
        }
        Rectangle {   // phần đã chọn
            anchors.verticalCenter: parent.verticalCenter
            x: -6; width: 6 + parent.width * root.v; height: 4; radius: 2
            color: Theme.accent
        }
        Repeater {    // vạch chia
            model: root.ticks > 1 ? root.ticks : 0
            Rectangle {
                required property int index
                x: Math.round(bar.width * index / (root.ticks - 1)) - 1
                y: 17
                width: 2; height: 5; radius: 1
                color: Theme.fg(0.28)
            }
        }
        Rectangle {   // bóng núm
            x: knob.x; y: knob.y + 1
            width: knob.width; height: knob.height; radius: width / 2
            color: Qt.rgba(0, 0, 0, Theme.dark ? 0.45 : 0.16)
        }
        Rectangle {
            id: knob
            x: bar.width * root.v - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: 20; height: 20; radius: 10
            color: ma.pressed ? "#f2f2f2" : "white"
            border.width: 0.5
            border.color: Qt.rgba(0, 0, 0, 0.2)
            Behavior on x { enabled: !root.dragging && !settleTimer.running; NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        }
    }
    Text {
        visible: root.minLabel !== ""
        x: bar.x - 6; y: 25
        textFormat: Text.PlainText
        text: root.minLabel
        color: Theme.textDim; font.family: Theme.font; font.pixelSize: 10
    }
    Text {
        visible: root.maxLabel !== ""
        x: bar.x + bar.width + 6 - width; y: 25
        textFormat: Text.PlainText
        text: root.maxLabel
        color: Theme.textDim; font.family: Theme.font; font.pixelSize: 10
    }

    MouseArea {
        id: ma
        x: bar.x - 10; width: bar.width + 20; height: 22
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        function finish() {
            if (root.pendingEmit >= 0) root.emitNow(root.pendingEmit);
            emitTimer.stop();
            root.dragging = false;
            root.lastEmitted = -1;
            settleTimer.restart();
        }
        onPressed: mouse => {
            root.dragging = true;
            root.lastEmitted = -1;
            const val = root.valueAt(mouse.x + x);
            root.localValue = val;
            root.emitNow(val);
        }
        onPositionChanged: mouse => {
            if (!pressed) return;
            const val = root.valueAt(mouse.x + x);
            root.localValue = val;
            root.queueEmit(val);
        }
        onReleased: finish()
        onCanceled: finish()
        onWheel: wheel => {
            const d = root.steps > 1 ? 1 / (root.steps - 1) : 0.05;
            const next = root.clamp(root.v + (wheel.angleDelta.y > 0 ? d : -d));
            if (Math.abs(next - root.v) < 0.001) return;
            root.localValue = next;
            settleTimer.restart();
            root.moved(next);
        }
    }
}
