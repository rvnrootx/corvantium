pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// PipeWire endpoints and streams through Quickshell's native service.
Scope {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var sinkAudio: sink && sink.audio ? sink.audio : null
    readonly property var sourceAudio: source && source.audio ? source.audio : null

    readonly property bool available: sink !== null || source !== null
    readonly property real volume: sinkAudio ? sinkAudio.volume : 0
    readonly property bool muted: sinkAudio ? sinkAudio.muted : false
    readonly property real micVolume: sourceAudio ? sourceAudio.volume : 0
    readonly property bool micMuted: sourceAudio ? sourceAudio.muted : false
    readonly property string sinkName: sink ? (sink.description || sink.name || "") : ""

    readonly property var sinks: {
        const nodes = Pipewire.nodes.values;
        return nodes.filter(node => node.isSink === true && node.audio !== null);
    }
    readonly property var sources: {
        const nodes = Pipewire.nodes.values;
        return nodes.filter(node => node.isSource === true && node.audio !== null);
    }
    readonly property var streams: {
        const nodes = Pipewire.nodes.values;
        return nodes.filter(node => node.isStream === true && node.audio !== null);
    }

    function setVolume(value) {
        if (!root.sinkAudio)
            return;
        const clamped = Math.max(0, Math.min(1.5, value));
        root.sinkAudio.volume = clamped;
        Ui.osd("volume", clamped / 1.5, Math.round(clamped * 100) + "%");
    }

    function nudgeVolume(delta) {
        root.setVolume(root.volume + delta);
    }

    function toggleMute() {
        if (!root.sinkAudio)
            return;
        root.sinkAudio.muted = !root.sinkAudio.muted;
        Ui.osd("volume", root.sinkAudio.muted ? 0 : root.volume / 1.5, root.sinkAudio.muted ? "Muted" : "");
    }

    function setMicVolume(value) {
        if (root.sourceAudio)
            root.sourceAudio.volume = Math.max(0, Math.min(1.5, value));
    }

    function toggleMicMute() {
        if (!root.sourceAudio)
            return;
        root.sourceAudio.muted = !root.sourceAudio.muted;
        Ui.osd("microphone", root.sourceAudio.muted ? 0 : 1, root.sourceAudio.muted ? "Microphone muted" : "Microphone live");
    }

    function isDefaultSink(node) {
        return node !== null && Pipewire.defaultAudioSink === node;
    }

    function isDefaultSource(node) {
        return node !== null && Pipewire.defaultAudioSource === node;
    }

    function makeDefault(node) {
        if (!node)
            return;
        defaultProcess.exec(["wpctl", "set-default", String(node.id)]);
    }

    function setNodeVolume(node, value) {
        if (node && node.audio)
            node.audio.volume = Math.max(0, Math.min(1.5, value));
    }

    function setNodeMuted(node, muted) {
        if (node && node.audio)
            node.audio.muted = muted;
    }

    Process {
        id: defaultProcess
    }

    // Keeps the default endpoints alive for as long as the shell runs.
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }
}
