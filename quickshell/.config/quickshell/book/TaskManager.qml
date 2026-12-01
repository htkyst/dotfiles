pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

Item {
    id: manager

    property bool pageActive: false
    property var sample: null
    property bool sortByMemory: false
    property bool samplingFailed: false

    readonly property var gpu: sample?.gpu ?? null
    readonly property bool gpuShowsFrequency: gpu !== null && gpu.busy === null && gpu.frequency !== null
    readonly property string gpuMetric: gpu === null ? "" : gpuShowsFrequency ? gpu.card + ":frequency"
        : gpu.busy !== null ? gpu.card + ":busy" : ""

    function gpuDetails() {
        if (!sample) return "GPU の状態を計測中…";
        if (!gpu) return "GPU が見つかりません。";
        const details = [gpu.card];
        if (!gpuMetric) details.push("使用率を取得できません");
        if (gpu.temperature !== null) details.push(Math.round(gpu.temperature) + " °C");
        if (gpu.vramUsed !== null && gpu.vramTotal > 0) {
            const gib = 1024 * 1024 * 1024;
            details.push("VRAM " + (gpu.vramUsed / gib).toFixed(1) + " / "
                + (gpu.vramTotal / gib).toFixed(1) + " GiB");
        }
        return details.join("  ·  ");
    }

    onGpuMetricChanged: gpuGraph.clearHistory()
    onPageActiveChanged: if (pageActive) samplingFailed = false
    onSampleChanged: updateProcesses()
    onSortByMemoryChanged: updateProcesses()

    function updateProcesses() {
        if (!sample) return;
        const rows = sortByMemory ? sample.byMemory : sample.byCpu;
        for (let i = 0; i < rows.length; ++i) {
            processModel.set(i, rows[i]);
        }
        if (processModel.count > rows.length) {
            processModel.remove(rows.length, processModel.count - rows.length);
        }
    }

    ListModel { id: processModel }

    Process {
        id: sampler
        running: manager.pageActive
        command: ["python3", Quickshell.shellDir + "/task-samples.py"]
        stdout: SplitParser {
            onRead: line => {
                manager.sample = JSON.parse(line);
                cpuGraph.append(manager.sample.cpu);
                memoryGraph.append(manager.sample.memory);
                if (manager.gpuMetric) {
                    gpuGraph.append(manager.gpuShowsFrequency ? manager.gpu.frequency : manager.gpu.busy);
                }
            }
        }
        onExited: {
            if (manager.pageActive) manager.samplingFailed = true;
        }
    }

    component Ink: Text {
        color: "#3e2a1b"
        textFormat: Text.PlainText
        font.pixelSize: 23
    }

    component SortButton: Controls.Button {
        id: button
        font.pixelSize: 21
        palette.buttonText: "#3e2a1b"
        palette.highlightedText: "#3e2a1b"
        leftPadding: 13
        rightPadding: 13
        topPadding: 9
        bottomPadding: 9
        background: Rectangle {
            radius: 7
            color: button.checked || button.down ? "#d2b17b" : button.hovered ? "#f4dbac" : "#f8e7c4"
            border.color: "#96714f"
        }
    }

    component UsageGraph: ColumnLayout {
        id: graph

        required property string label
        required property color ink
        property string details
        property string unit: "%"
        property real maximum: 100
        property real value: 0
        property var history: []
        property real slide: 1

        function clearHistory() {
            scroll.stop();
            slide = 1;
            history = [];
            value = 0;
            plot.requestPaint();
        }

        function append(usage) {
            value = usage;
            history = history.slice(-30).concat([usage]);
            if (history.length > 1) {
                scroll.stop();
                slide = 0;
                scroll.start();
            }
            plot.requestPaint();
        }

        spacing: 6
        Behavior on value {
            NumberAnimation { duration: 430; easing.type: Easing.OutCubic }
        }
        NumberAnimation {
            id: scroll
            target: graph
            property: "slide"
            to: 1
            duration: 950
        }
        onSlideChanged: plot.requestPaint()

        RowLayout {
            Layout.fillWidth: true
            Ink {
                Layout.fillWidth: true
                text: graph.label
                font.bold: true
            }
            Ink {
                color: graph.ink
                font.bold: true
                text: graph.history.length ? Math.round(graph.value) + graph.unit : "—"
            }
        }

        Canvas {
            id: plot
            Layout.fillWidth: true
            Layout.preferredHeight: 108
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.fillStyle = Qt.rgba(1, 0.95, 0.83, 0.64);
                ctx.fillRect(0, 0, width, height);
                ctx.strokeStyle = Qt.rgba(0.38, 0.25, 0.14, 0.22);
                for (let line = 1; line <= 3; ++line) {
                    ctx.beginPath();
                    ctx.moveTo(0, height * line / 4);
                    ctx.lineTo(width, height * line / 4);
                    ctx.stroke();
                }

                const samples = graph.history;
                if (!samples.length) return;
                const step = width / 30;
                const firstX = width - step * (samples.length - 2 + graph.slide);
                const lastX = firstX + step * (samples.length - 1);
                ctx.beginPath();
                for (let i = 0; i < samples.length; ++i) {
                    const x = firstX + i * step;
                    const y = height - 2 - (height - 4) * Math.min(1, samples[i] / graph.maximum);
                    if (i === 0) ctx.moveTo(x, y);
                    else ctx.lineTo(x, y);
                }
                ctx.strokeStyle = graph.ink;
                ctx.lineWidth = 3;
                ctx.stroke();
                ctx.lineTo(lastX, height);
                ctx.lineTo(firstX, height);
                ctx.closePath();
                ctx.fillStyle = Qt.rgba(graph.ink.r, graph.ink.g, graph.ink.b, 0.18);
                ctx.fill();
            }
        }

        Ink {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: graph.details
            font.pixelSize: 17
        }
    }

    ColumnLayout {
        x: 235; y: 149
        width: 445
        spacing: 16

        Ink {
            text: "システムの負荷"
            font.pixelSize: 41
            font.bold: true
        }
        UsageGraph {
            id: cpuGraph
            Layout.fillWidth: true
            label: "CPU"
            ink: "#37684f"
            details: "全コアの平均使用率 · 過去30秒"
        }
        UsageGraph {
            id: memoryGraph
            Layout.fillWidth: true
            label: "メモリ"
            ink: "#8e4b39"
            details: manager.sample
                ? manager.sample.usedGiB.toFixed(1) + " / " + manager.sample.totalGiB.toFixed(1) + " GiB 使用中"
                : "使用量を計測中…"
        }
        UsageGraph {
            id: gpuGraph
            Layout.fillWidth: true
            label: manager.gpuShowsFrequency ? "GPU クロック" : "GPU 使用率"
            ink: "#4f5e92"
            unit: manager.gpuShowsFrequency ? " MHz" : "%"
            maximum: manager.gpuShowsFrequency ? manager.gpu.maxFrequency : 100
            details: manager.gpuDetails()
        }
        Ink {
            Layout.fillWidth: true
            visible: manager.samplingFailed || !manager.sample
            wrapMode: Text.Wrap
            font.pixelSize: 20
            text: manager.samplingFailed ? "使用状況の取得が停止しました。" : "最初の計測を待っています…"
        }
    }

    ColumnLayout {
        x: 835; y: 149
        width: 460; height: 676
        spacing: 10

        Ink {
            text: "プロセス"
            font.pixelSize: 41
            font.bold: true
        }
        RowLayout {
            Ink {
                Layout.fillWidth: true
                text: manager.sample ? manager.sample.processCount + " 件" : "—"
            }
            SortButton {
                text: "CPU順"
                checked: !manager.sortByMemory
                onClicked: manager.sortByMemory = false
            }
            SortButton {
                text: "メモリ順"
                checked: manager.sortByMemory
                onClicked: manager.sortByMemory = true
            }
        }
        RowLayout {
            spacing: 8
            Ink { Layout.fillWidth: true; text: "名前 / PID"; font.pixelSize: 19 }
            Ink { Layout.preferredWidth: 81; horizontalAlignment: Text.AlignRight; text: "CPU"; font.pixelSize: 19 }
            Ink { Layout.preferredWidth: 87; horizontalAlignment: Text.AlignRight; text: "メモリ"; font.pixelSize: 19 }
        }
        ListView {
            id: processes
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: processModel
            spacing: 4
            Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {}

            delegate: Item {
                id: processRow
                required property int pid
                required property string name
                required property real cpu
                required property real memory
                width: processes.width
                height: 55

                Rectangle {
                    anchors.fill: parent
                    radius: 5
                    color: Qt.rgba(1, 0.94, 0.79, 0.55)
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    spacing: 8
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Ink {
                            Layout.fillWidth: true
                            text: processRow.name
                            elide: Text.ElideRight
                            font.bold: true
                        }
                        Ink {
                            text: String(processRow.pid)
                            font.pixelSize: 16
                        }
                    }
                    Ink {
                        Layout.preferredWidth: 81
                        horizontalAlignment: Text.AlignRight
                        text: processRow.cpu.toFixed(1) + "%"
                        font.pixelSize: 19
                    }
                    Ink {
                        Layout.preferredWidth: 87
                        horizontalAlignment: Text.AlignRight
                        text: processRow.memory.toFixed(1) + "%"
                        font.pixelSize: 19
                    }
                }
            }
        }
    }
}
