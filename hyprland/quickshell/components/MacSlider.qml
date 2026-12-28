import QtQuick
import qs

// Thanh trượt kiểu Control Center macOS: rãnh dày bo tròn, phần đã chọn màu trắng, icon bên trái.
Item {
    id: root
    property real value: 0.5          // 0..1
    property int iconCode: 0
    property bool iconClickable: false
    signal moved(real value)
    signal iconClicked()
    implicitHeight: 24
    implicitWidth: 200

    function clamp(v) {
        if (isNaN(v) || !isFinite(v)) return 0;
        return Math.max(0, Math.min(1, v));
    }

    // Giữ giá trị cục bộ khi đang kéo / vừa nhả chuột để tránh giật ngược do độ trễ PipeWire.
    property bool dragging: false
    property real localValue: 0
    property real lastEmitted: -1
    property real pendingEmit: -1
    readonly property real displayValue: (dragging || settleTimer.running) ? localValue : clamp(value)

    onValueChanged: {
        if (settleTimer.running && !dragging && Math.abs(clamp(value) - localValue) < 0.015) {
            settleTimer.stop();
        }
    }

    function emitNow(v) {
        const next = clamp(v);
        pendingEmit = -1;
        emitTimer.stop();
        if (lastEmitted >= 0 && Math.abs(next - lastEmitted) < 0.001) return;
        lastEmitted = next;
        root.moved(next);
    }

    function queueEmit(v) {
        const next = clamp(v);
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

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: Theme.fg(0.14)
        clip: true
        Rectangle {
            width: Math.max(track.height, track.width * root.displayValue)
            height: parent.height
            radius: height / 2
            color: Qt.rgba(1, 1, 1, 0.92)
            Behavior on width { enabled: !root.dragging && !settleTimer.running; NumberAnimation { duration: Theme.animFast } }
            // núm tròn
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: track.height; height: track.height; radius: width / 2
                color: "white"
                border.width: 0.5
                border.color: Qt.rgba(0, 0, 0, 0.15)
            }
        }
        Glyph {
            anchors.left: parent.left
            anchors.leftMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            code: root.iconCode
            size: 13
            color: Qt.rgba(0, 0, 0, 0.55)
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        preventStealing: true
        function valueAt(x) {
            return root.clamp(x / Math.max(1, width));
        }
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
            const v = valueAt(mouse.x);
            root.localValue = v;
            root.emitNow(v);
        }
        onPositionChanged: mouse => {
            if (!pressed) return;
            const v = valueAt(mouse.x);
            root.localValue = v;
            root.queueEmit(v);
        }
        onReleased: finish()
        onCanceled: finish()
        onWheel: wheel => {
            const next = root.clamp(root.displayValue + (wheel.angleDelta.y > 0 ? 0.05 : -0.05));
            if (Math.abs(next - root.displayValue) < 0.001) return;
            root.localValue = next;
            settleTimer.restart();
            root.moved(next);
        }
    }
    MouseArea {
        visible: root.iconClickable
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: track.height
        height: parent.height
        cursorShape: Qt.PointingHandCursor
        onClicked: root.iconClicked()
        onWheel: wheel => { wheel.accepted = false }
    }
}
