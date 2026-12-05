pragma Singleton
import qs.modules.common
import Quickshell
import Quickshell.Io

/**
 * Live performance telemetry for the bar HUD: GPU load / temperature / VRAM,
 * CPU package temperature and the FPS reported by MangoHud's CSV log.
 * CPU and memory percentages come from ResourceUsage.
 */
Singleton {
    id: root

    readonly property bool enabled: Config.options?.bar?.perf?.enable ?? true
    readonly property string logDir: Config.options?.bar?.perf?.fpsLogDir ?? "/tmp/mangohud"

    property bool hasGpu: false
    property real gpuUsage: 0
    property real gpuTemp: 0
    property real vramUsed: 0 // MiB
    property real vramTotal: 0 // MiB
    property real cpuTemp: 0 // °C
    property real fps: -1 // -1 = no live MangoHud log

    Process {
        id: sampler
        running: root.enabled
        command: ["bash", Quickshell.shellPath("scripts/hudstats.sh"), root.logDir]

        stdout: SplitParser {
            onRead: line => {
                if (!line || line[0] !== "{")
                    return;
                try {
                    const data = JSON.parse(line);
                    root.hasGpu = data.hasGpu === 1;
                    root.gpuUsage = Number(data.gpu ?? 0);
                    root.gpuTemp = Number(data.gpuTemp ?? 0);
                    root.vramUsed = Number(data.vramUsed ?? 0);
                    root.vramTotal = Number(data.vramTotal ?? 0);
                    root.cpuTemp = Number(data.cpuTemp ?? 0);
                    root.fps = Number(data.fps ?? -1);
                } catch (e) {
                    // Ignore malformed lines, the next sample will be fine
                }
            }
        }
    }
}
