import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import Quickshell.Bluetooth

Scope {
    id: root

    property int cpuPercent: -1
    property int ramPercent: -1

    property real previousTotal: 0
    property real previousIdle: 0

    property int brightness: -1
    property int pendingBrightness: -1
    property string brightnessError: ""
    property int wifiState: -1
    property string wifiError: ""
    readonly property bool wifiChanging: wifiCommand.running || wifiProbe.running
    readonly property BluetoothAdapter bluetooth: Bluetooth.defaultAdapter

    readonly property UPowerDevice battery: UPower.displayDevice
    readonly property bool hasBattery: battery !== null 
                && battery.isPresent 
                && battery.type === UPowerDeviceType.Battery
    readonly property bool isCharging: hasBattery && battery.state === UPowerDeviceState.Charging

    property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    property int volume: Math.round((sink?.audio?.volume ?? 0) * 100)
    property bool muted: sink?.audio?.muted ?? false

    function toggleWifi(): void {
        if (wifiState < 0 || wifiChanging)
            return;

        wifiError = "";
        wifiCommand.command = ["nmcli", "radio", "wifi", wifiState === 1 ? "off" : "on"];
        wifiCommand.running = true;
    }

    function setBrightness(percent: int): void {
        brightnessError = "";
        brightness = percent;
        pendingBrightness = percent;
        brightnessDelay.restart();
    }

    function update(sample: string): void {
        const cpu = sample.match(/^cpu\s+((?:\d+\s+){7}\d+)/m);
        if (cpu) {
            const ticks = cpu[1].split(/\s+/).map(Number);
            const total = ticks.reduce((sum, value) => sum + value, 0);
            const idle = ticks[3] + ticks[4];
            const elapsed = total - previousTotal;

            if (previousTotal > 0 && elapsed > 0) {
                const busy = 1 - (idle - previousIdle) / elapsed;
                cpuPercent = Math.round(Math.max(0, Math.min(1, busy)) * 100);
            }

            previousTotal = total;
            previousIdle = idle;
        }

        const totalRam = sample.match(/^MemTotal:\s+(\d+)/m);
        const availableRam = sample.match(/^MemAvailable:\s+(\d+)/m);
        ramPercent = totalRam && availableRam && Number(totalRam[1]) > 0
            ? Math.round(100 * (1 - Number(availableRam[1]) / Number(totalRam[1])))
            : -1;
    }

    PwObjectTracker {
        objects: [root.sink, root.source].filter(node => node !== null)
    }

    Process {
        id: sampleProcess

        command: ["cat", "/proc/stat", "/proc/meminfo"]
        stdout: StdioCollector {
            onStreamFinished: root.update(text)
        }
    }

    Process {
        id: brightnessProcess

        command: ["brightnessctl", "-c", "backlight", "-m"]
        stdout: SplitParser {
            onRead: data => {
                const percent = data.trim().split(",")[3];
                if (!brightnessWrite.running && root.pendingBrightness < 0 && /^\d+%$/.test(percent))
                    root.brightness = parseInt(percent);
            }
        }
    }

    Process {
        id: brightnessWrite

        onExited: code => {
            if (code !== 0)
                root.brightnessError = qsTr("画面の明るさを変更できませんでした。");

            if (root.pendingBrightness >= 0)
                brightnessDelay.restart();
            else
                brightnessProcess.running = true;
        }
    }

    Timer {
        id: brightnessDelay
        interval: 90
        onTriggered: {
            if (brightnessWrite.running)
                return;

            brightnessWrite.command = ["brightnessctl", "-q", "-c", "backlight", "set",
                root.pendingBrightness + "%"];
            root.pendingBrightness = -1;
            brightnessWrite.running = true;
        }
    }

    Process {
        id: wifiProbe

        command: ["nmcli", "-t", "radio", "wifi"]
        environment: ({ "LC_ALL": "C" })
        stdout: StdioCollector {
            onStreamFinished: {
                const state = text.trim();
                root.wifiState = state === "enabled" ? 1 : state === "disabled" ? 0 : -1;
            }
        }
    }

    Process {
        id: wifiCommand

        onExited: code => {
            if (code !== 0)
                root.wifiError = qsTr("Wi-Fi を切り替えられませんでした。");

            wifiProbe.running = true;
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: sampleProcess.running = true
    }

    Timer {
        interval: 700
        repeat: true
        running: true
        triggeredOnStart: true

        onTriggered: {
            if (!brightnessWrite.running && root.pendingBrightness < 0)
                brightnessProcess.running = true;
        }
    }

    Timer {
        interval: 2500
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            if (!wifiCommand.running)
                wifiProbe.running = true;
        }
    }
}
