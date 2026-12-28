import QtQuick
import qs

// Khung widget kiểu macOS Sonoma: bo 22px, kính mờ. Cỡ "small" 164×164, "medium" 344×164, "large" 344×344.
Rectangle {
    id: root
    default property alias content: inner.data
    property string size: "small"
    property int pad: 14
    readonly property int unit: 164
    readonly property int gap: 16
    width: size === "medium" || size === "large" ? unit * 2 + gap : unit
    height: size === "large" ? unit * 2 + gap : unit
    radius: 22
    color: Theme.glass
    LiquidGlass { radius: parent.radius }
    border.width: 1
    border.color: Theme.fg(0.10)
    clip: true
    // Bấm được như widget macOS: nhấn = mở app tương ứng, chuột phải / giữ lâu = menu widget
    signal clicked()
    signal contextRequested(real x, real y)
    property bool interactive: true
    readonly property bool hovered: hover.hovered
    scale: area.pressed ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    Rectangle {   // lớp sáng khi rê chuột
        anchors.fill: parent
        radius: parent.radius
        color: Theme.fg(area.pressed ? 0.08 : 0.04)
        opacity: root.interactive && (root.hovered || area.pressed) ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 150 } }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.interactive
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        pressAndHoldInterval: 600
        onClicked: m => { if (m.button === Qt.RightButton) root.contextRequested(m.x, m.y); else root.clicked() }
        onPressAndHold: m => root.contextRequested(m.x, m.y)
    }
    Item {
        id: inner
        anchors.fill: parent
        anchors.margins: root.pad
    }
    HoverHandler { id: hover; enabled: root.interactive; cursorShape: Qt.PointingHandCursor }
}
