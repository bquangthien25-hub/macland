pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Trạng thái âm thanh dùng chung (Control Center, OSD, System Settings → Âm thanh).
// Giữ duy nhất một PwObjectTracker cho defaultAudioSink / defaultAudioSource xuyên suốt phiên
// để đồng bộ 2 chiều tức thì với PipeWire / WirePlumber (wpctl, pactl, pavucontrol, phím media).
Singleton {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource

    // Một tracker duy nhất sống cùng shell: không bị mất theo dõi khi đóng Control Center / Settings.
    PwObjectTracker {
        objects: [root.sink, root.source]
    }

    function clamp(v) {
        if (isNaN(v) || !isFinite(v)) return 0;
        return Math.max(0, Math.min(1, v));
    }

    function roundStep(v) {
        return Math.round(clamp(v) * 100) / 100;
    }

    readonly property bool ready: Pipewire.ready && !!sink && !!sink.ready && !!sink.audio
    readonly property bool sourceReady: Pipewire.ready && !!source && !!source.ready && !!source.audio

    // Âm lượng thực tế của hệ thống (luôn giới hạn 0..1)
    readonly property real rawVolume: ready ? clamp(sink.audio.volume) : 0
    readonly property bool muted: ready ? !!sink.audio.muted : false
    // Giá trị hiển thị trên thanh trượt Control Center (0 khi đang tắt tiếng)
    readonly property real volume: muted ? 0 : rawVolume

    readonly property real rawInputVolume: sourceReady ? clamp(source.audio.volume) : 0
    readonly property bool inputMuted: sourceReady ? !!source.audio.muted : false
    readonly property real inputVolume: inputMuted ? 0 : rawInputVolume

    readonly property int volumeIcon: (muted || rawVolume <= 0) ? 0xF075F
        : rawVolume < 0.34 ? 0xF057F
        : rawVolume < 0.67 ? 0xF0580
        : 0xF057E

    readonly property int micIcon: inputMuted ? 0xF036D : 0xF036C

    function setVolume(v) {
        if (!ready) return;
        const next = roundStep(v);
        const eps = 0.001;
        if (next <= eps) {
            if (Math.abs(sink.audio.volume) > eps) sink.audio.volume = 0;
            if (!sink.audio.muted) sink.audio.muted = true;
            return;
        }
        // Đặt mức âm lượng trước khi bỏ tắt tiếng để tránh vọt tiếng ở mức cũ.
        if (Math.abs(sink.audio.volume - next) > eps) sink.audio.volume = next;
        if (sink.audio.muted) sink.audio.muted = false;
    }

    function setMuted(m) {
        if (!ready) return;
        const next = !!m;
        if (sink.audio.muted !== next) sink.audio.muted = next;
    }

    function toggleMute() {
        if (!ready) return;
        sink.audio.muted = !sink.audio.muted;
    }

    function setInputVolume(v) {
        if (!sourceReady) return;
        const next = roundStep(v);
        const eps = 0.001;
        if (next <= eps) {
            if (Math.abs(source.audio.volume) > eps) source.audio.volume = 0;
            if (!source.audio.muted) source.audio.muted = true;
            return;
        }
        if (Math.abs(source.audio.volume - next) > eps) source.audio.volume = next;
        if (source.audio.muted) source.audio.muted = false;
    }

    function setInputMuted(m) {
        if (!sourceReady) return;
        const next = !!m;
        if (source.audio.muted !== next) source.audio.muted = next;
    }

    function toggleInputMute() {
        if (!sourceReady) return;
        source.audio.muted = !source.audio.muted;
    }

    function setDefaultSink(node) {
        if (node) Pipewire.preferredDefaultAudioSink = node;
    }

    function setDefaultSource(node) {
        if (node) Pipewire.preferredDefaultAudioSource = node;
    }
}
