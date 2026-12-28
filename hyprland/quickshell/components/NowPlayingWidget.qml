import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import qs
import qs.services

// Widget Đang phát (cỡ vừa): ảnh bìa, tên bài, ca sĩ, lùi / phát / tới, thanh thời gian và
// lời bài hát chạy theo nhạc (scripts/lyrics.py, từ LRCLIB). Không có trình phát nào thì ẩn.
// Bấm vào widget: đưa app đang phát lên trước. Tắt lời: Cài đặt → Màn hình nền & Dock.
WidgetCard {
    id: root
    size: "medium"
    pad: 14

    readonly property var players: Mpris.players.values.filter(p => (p.trackTitle || "") !== "")
    readonly property var player: players.find(p => p.isPlaying) || players[0] || null
    // Không có gì phát: vẫn hiện (đã đặt trên màn hình nền), ghi "Không phát"
    onClicked: { if (player && player.canRaise) player.raise() }

    // Vị trí phát không tự cập nhật trong Quickshell: hỏi lại mỗi nửa giây khi đang phát
    property real pos: 0
    Timer {
        interval: 500
        repeat: true
        running: root.visible && root.player !== null && root.player.isPlaying && !seekMa.pressed
        triggeredOnStart: true
        onTriggered: { root.player.positionChanged(); root.pos = root.player.position }
    }
    readonly property real len: player && player.lengthSupported ? player.length : 0
    function clock(s) {
        s = Math.max(0, Math.floor(s));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    // ── Lời bài hát ──
    property var synced: []
    property string plain: ""
    readonly property string trackKey: player ? (player.trackArtist || "") + "\n" + player.trackTitle : ""
    onTrackKeyChanged: { synced = []; plain = ""; pos = 0; lyricsDelay.restart() }
    Timer {   // đổi bài liên tục (tua nhanh qua playlist) thì chỉ hỏi bài cuối
        id: lyricsDelay
        interval: 600
        onTriggered: {
            if (!Prefs.lyrics || !root.player || root.trackKey === "") return;
            lyricsProc.forKey = root.trackKey;
            lyricsProc.command = [SysInfo.scripts + "/lyrics.py", root.player.trackArtist || "", root.player.trackTitle,
                                  root.player.trackAlbum || "", String(Math.round(root.len))];
            lyricsProc.running = true;
        }
    }
    Connections {
        target: Prefs
        function onLyricsChanged() { root.synced = []; root.plain = ""; lyricsDelay.restart() }
    }
    Process {
        id: lyricsProc
        property string forKey: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (lyricsProc.forKey !== root.trackKey) return;
                try { const d = JSON.parse(text); root.synced = d.synced || []; root.plain = d.plain || "" }
                catch (e) { root.synced = []; root.plain = "" }
            }
        }
    }
    readonly property int line: {
        let i = -1;
        for (let k = 0; k < synced.length; k++) { if (synced[k][0] <= pos + 0.3) i = k; else break; }
        return i;
    }
    readonly property string lineNow: line >= 0 ? synced[line][1] : ""
    readonly property string lineNext: line + 1 < synced.length ? synced[line + 1][1] : ""

    // ── Đầu: ảnh bìa, tên bài, nút ──
    Rectangle {
        id: art
        width: 52; height: 52; radius: 10
        color: Theme.controlBg
        clip: true
        Image {
            anchors.fill: parent
            source: root.player ? root.player.trackArtUrl : ""
            visible: status === Image.Ready
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 104
            asynchronous: true
        }
        Glyph { anchors.centerIn: parent; visible: !root.player || root.player.trackArtUrl === ""; code: 0xF075A; size: 22; color: Theme.textDim }
    }
    Column {
        anchors.left: art.right; anchors.leftMargin: 10
        anchors.right: controls.left; anchors.rightMargin: 8
        anchors.verticalCenter: art.verticalCenter
        spacing: 1
        Text {
            textFormat: Text.PlainText
            width: parent.width; elide: Text.ElideRight
            text: root.player ? root.player.trackTitle : Tr.t("Not Playing", "Không phát")
            color: Theme.text
            font.family: Theme.font; font.pixelSize: 14; font.weight: Font.DemiBold
        }
        Text {
            textFormat: Text.PlainText
            width: parent.width; elide: Text.ElideRight
            text: root.player ? (root.player.trackArtist || root.player.identity) : ""
            color: Theme.textDim
            font.family: Theme.font; font.pixelSize: 12
        }
    }
    Row {
        id: controls
        anchors.right: parent.right
        anchors.verticalCenter: art.verticalCenter
        spacing: 2
        Repeater {
            model: [
                { code: 0xF04AE, act: "prev" },
                { code: root.player && root.player.isPlaying ? 0xF03E4 : 0xF040A, act: "play" },
                { code: 0xF04AD, act: "next" }
            ]
            delegate: Rectangle {
                id: btn
                required property var modelData
                width: 28; height: 28; radius: 14
                color: btnMa.containsMouse ? Theme.hover : "transparent"
                Glyph { anchors.centerIn: parent; code: btn.modelData.code; size: btn.modelData.act === "play" ? 18 : 15; color: Theme.text }
                MouseArea {
                    id: btnMa
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    acceptedButtons: Qt.LeftButton
                    enabled: root.player !== null
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const p = root.player;
                        if (!p) return;
                        if (btn.modelData.act === "prev") p.previous();
                        else if (btn.modelData.act === "next") p.next();
                        else p.togglePlaying();
                    }
                }
            }
        }
    }

    // ── Giữa: lời bài hát (dòng đang hát + dòng kế), hoặc album ──
    Item {
        id: mid
        anchors { left: parent.left; right: parent.right; top: art.bottom; bottom: bar.top; topMargin: 6; bottomMargin: 4 }
        clip: true
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            spacing: 2
            visible: root.synced.length > 0
            Text {
                id: now
                textFormat: Text.PlainText
                width: parent.width
                text: root.lineNow !== "" ? root.lineNow : "♪"
                color: Theme.text
                elide: Text.ElideRight
                font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold
                // dòng mới hiện dần lên, như Apple Music
                onTextChanged: { opacity = 0.2; fadeIn.restart() }
                NumberAnimation on opacity { id: fadeIn; to: 1; duration: 260; easing.type: Easing.OutCubic }
            }
            Text {
                textFormat: Text.PlainText
                width: parent.width
                text: root.lineNext
                color: Theme.textFaint
                elide: Text.ElideRight
                font.family: Theme.font; font.pixelSize: 12
            }
        }
        Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            visible: root.synced.length === 0
            text: root.player && root.player.trackAlbum ? root.player.trackAlbum : ""
            color: Theme.textDim
            elide: Text.ElideRight
            font.family: Theme.font; font.pixelSize: 12
        }
    }

    // ── Cuối: thanh thời gian ──
    Item {
        id: bar
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 14
        visible: root.len > 0
        Text {
            id: tNow
            textFormat: Text.PlainText
            anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
            text: root.clock(root.pos)
            color: Theme.textDim
            font.family: Theme.font; font.pixelSize: 10; font.features: { "tnum": 1 }
        }
        Text {
            id: tLen
            textFormat: Text.PlainText
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            text: "-" + root.clock(root.len - root.pos)
            color: Theme.textDim
            font.family: Theme.font; font.pixelSize: 10; font.features: { "tnum": 1 }
        }
        Item {
            id: seekWrap
            readonly property bool canSeek: root.player !== null && root.player.canSeek && root.player.positionSupported && root.len > 0
            readonly property real ratio: Math.max(0, Math.min(1, root.len > 0 ? root.pos / root.len : 0))
            anchors { left: tNow.right; right: tLen.left; leftMargin: 8; rightMargin: 8; verticalCenter: parent.verticalCenter }
            height: 14
            Rectangle {
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                height: seekMa.containsMouse || seekMa.pressed ? 6 : 4
                radius: height / 2
                color: Theme.fg(0.15)
                Behavior on height { NumberAnimation { duration: 100 } }
                Rectangle {
                    width: parent.width * seekWrap.ratio
                    height: parent.height
                    radius: height / 2
                    color: Theme.text
                    opacity: 0.85
                }
            }
            MouseArea {
                id: seekMa
                anchors.fill: parent
                enabled: seekWrap.canSeek
                hoverEnabled: true
                preventStealing: true
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                function posAt(mx) {
                    const t = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                    return t * root.len;
                }
                onPressed: m => { root.pos = posAt(m.x) }
                onPositionChanged: m => { if (pressed) root.pos = posAt(m.x) }
                onReleased: m => {
                    const p = root.player;
                    const target = posAt(m.x);
                    root.pos = target;
                    if (p && p.canSeek && p.positionSupported) p.position = target;
                }
            }
        }
    }
}
