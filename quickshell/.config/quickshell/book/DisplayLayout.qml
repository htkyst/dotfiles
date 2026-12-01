pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: layout

    property bool pageActive: false
    property var original: []
    property var displays: []
    property string selectedName: ""
    property string status: ""
    property var applying: []
    readonly property bool busy: query.running || apply.running || verify.running
    readonly property var selected: displays.find(display => display.name === selectedName)
    readonly property var changes: displays.filter((display, index) =>
        display.x !== original[index]?.x || display.y !== original[index]?.y)
    readonly property bool overlaps: displays.some((display, index) =>
        displays.slice(index + 1).some(other =>
            display.x < other.x + other.logicalWidth && other.x < display.x + display.logicalWidth
            && display.y < other.y + other.logicalHeight && other.y < display.y + display.logicalHeight))

    onPageActiveChanged: if (pageActive && !displays.length && !busy) query.running = true

    function load(text) {
        const outputs = JSON.parse(text);
        if (!Array.isArray(outputs)) throw new Error("Expected monitor list");
        const next = outputs.filter(output => !output.disabled && (!output.mirrorOf || output.mirrorOf === "none")
            && Number.isFinite(output.scale) && output.scale > 0 && output.width > 0 && output.height > 0)
            .map(output => {
                const rotated = output.transform % 2 === 1;
                return {
                    name: output.name, description: output.description ?? "",
                    width: output.width, height: output.height, refresh: output.refreshRate,
                    scale: output.scale, transform: output.transform,
                    x: output.x, y: output.y,
                    logicalWidth: Math.round((rotated ? output.height : output.width) / output.scale),
                    logicalHeight: Math.round((rotated ? output.width : output.height) / output.scale)
                };
            });
        status = next.length ? "" : "配置できるディスプレイが見つかりません。";
        if (applying.length) {
            const matches = applying.every(target => next.some(output =>
                output.name === target.name && output.x === target.x && output.y === target.y));
            status = matches ? "配置を適用しました。" : "一部の配置を適用できませんでした。現在の配置を表示しています。";
        }
        original = next;
        displays = next;
        if (!selected) selectedName = next[0]?.name ?? "";
    }

    function snap(value, size, axis, moved) {
        let best = value;
        let distance = 18 / map.factor;
        for (const other of displays) {
            if (other.name === moved.name) continue;
            const start = other[axis];
            const end = start + (axis === "x" ? other.logicalWidth : other.logicalHeight);
            for (const candidate of [start, end, start - size, end - size]) {
                const delta = Math.abs(candidate - value);
                if (delta < distance) {
                    best = candidate;
                    distance = delta;
                }
            }
        }
        return Math.round(best);
    }

    function move(index, x, y) {
        const moved = displays[index];
        const next = displays.slice();
        next[index] = Object.assign({}, moved, {
            x: snap(x, moved.logicalWidth, "x", moved),
            y: snap(y, moved.logicalHeight, "y", moved)
        });
        displays = next;
        status = "";
    }

    function applyLayout() {
        if (!changes.length || overlaps || busy) return;
        if (!displays.every(output => /^[A-Za-z0-9_.-]+$/.test(output.name)
                && [output.width, output.height, output.refresh, output.scale,
                    output.transform, output.x, output.y].every(Number.isFinite))) {
            status = "ディスプレイの設定値を読み取れません。";
            return;
        }
        // An unchanged output can still be configured as "auto". Pin every
        // position together so Hyprland cannot relocate one around a moved output.
        applying = displays;
        const rules = applying.map(output => "hl.monitor({output=" + JSON.stringify(output.name)
            + ",mode=\"" + output.width + "x" + output.height + "@" + output.refresh + "\""
            + ",position=\"" + output.x + "x" + output.y + "\""
            + ",scale=" + output.scale + ",transform=" + output.transform + "})");
        apply.command = ["hyprctl", "eval", rules.join("\n")];
        apply.running = true;
    }

    Process {
        id: query
        command: ["hyprctl", "-j", "monitors"]
        stdout: StdioCollector { id: reply }
        onExited: exitCode => {
            try {
                if (exitCode !== 0) throw new Error("hyprctl failed");
                layout.load(reply.text);
            } catch (error) {
                layout.status = "Hyprland のディスプレイ情報を取得できません。";
            }
            layout.applying = [];
        }
    }

    Process {
        id: apply
        stdout: StdioCollector { id: applyReply }
        onExited: exitCode => {
            if (exitCode !== 0 || applyReply.text.trim() !== "ok") {
                layout.status = "配置の適用に失敗しました。現在の配置を確認してください。";
                layout.applying = [];
                return;
            }
            verify.restart();
        }
    }

    Timer {
        id: verify
        interval: 350
        onTriggered: query.running = true
    }

    component Ink: Text {
        color: "#3e2a1b"
        font.pixelSize: 23
        textFormat: Text.PlainText
    }

    component Action: Controls.Button {
        id: action
        font.pixelSize: 22
        padding: 10
        palette.buttonText: "#3e2a1b"
        background: Rectangle {
            radius: 7
            color: action.down || action.hovered ? "#e1c18e" : "#f8e7c4"
            border.color: "#96714f"
            opacity: action.enabled ? 1 : 0.5
        }
    }

    ColumnLayout {
        x: 201; y: 149
        width: 502
        spacing: 14

        Ink { text: "ディスプレイの配置"; font.pixelSize: 39; font.bold: true }
        Ink {
            Layout.fillWidth: true
            text: "ディスプレイをドラッグして並べ替えます。"
            wrapMode: Text.Wrap
        }

        Rectangle {
            id: map
            Layout.fillWidth: true
            Layout.preferredHeight: 420
            radius: 8
            clip: true
            color: "#f4e4c3"
            border.color: "#ab8c62"

            readonly property real minX: layout.displays.length ? Math.min(...layout.displays.map(display => display.x)) : 0
            readonly property real minY: layout.displays.length ? Math.min(...layout.displays.map(display => display.y)) : 0
            readonly property real spanX: layout.displays.length ? Math.max(...layout.displays.map(display => display.x + display.logicalWidth)) - minX : 0
            readonly property real spanY: layout.displays.length ? Math.max(...layout.displays.map(display => display.y + display.logicalHeight)) - minY : 0
            readonly property real factor: layout.displays.length
                ? Math.min((width - 168) / Math.max(1, spanX), (height - 148) / Math.max(1, spanY)) : 1
            readonly property real offsetX: (width - spanX * factor) / 2 - minX * factor
            readonly property real offsetY: (height - spanY * factor) / 2 - minY * factor

            Repeater {
                model: layout.displays
                delegate: Rectangle {
                    id: tile
                    objectName: "displayTile-" + modelData.name
                    required property var modelData
                    required property int index
                    readonly property real baseX: map.offsetX + modelData.x * map.factor
                    readonly property real baseY: map.offsetY + modelData.y * map.factor
                    x: baseX + (drag.active ? drag.activeTranslation.x : 0)
                    y: baseY + (drag.active ? drag.activeTranslation.y : 0)
                    width: modelData.logicalWidth * map.factor
                    height: modelData.logicalHeight * map.factor
                    z: drag.active || layout.selectedName === modelData.name ? 1 : 0
                    radius: 4
                    color: layout.selectedName === modelData.name ? "#92704d" : "#d8c19a"
                    border.color: "#755839"

                    Ink {
                        anchors.centerIn: parent
                        width: Math.max(0, tile.width - 8)
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: tile.modelData.name
                        color: layout.selectedName === tile.modelData.name ? "#fff5e4" : "#3e2a1b"
                        font.pixelSize: Math.max(11, Math.min(21, tile.height / 2))
                    }

                    TapHandler { onTapped: layout.selectedName = tile.modelData.name }
                    DragHandler {
                        id: drag
                        target: null
                        enabled: !layout.busy && layout.displays.length > 1
                        onActiveChanged: {
                            if (active) layout.selectedName = tile.modelData.name;
                        }
                        onActiveTranslationChanged: {
                            if (active) {
                                release.x = tile.modelData.x + activeTranslation.x / map.factor;
                                release.y = tile.modelData.y + activeTranslation.y / map.factor;
                            }
                        }
                        onGrabChanged: (transition, point) => {
                            if (transition === PointerDevice.UngrabExclusive)
                                Qt.callLater(layout.move, tile.index, release.x, release.y);
                        }
                    }
                    QtObject { id: release; property real x: tile.modelData.x; property real y: tile.modelData.y }
                }
            }
        }
    }

    ColumnLayout {
        x: 835; y: 149
        width: 460
        spacing: 15

        Ink { text: "配置の確認"; font.pixelSize: 39; font.bold: true }
        Ink {
            visible: !!layout.selected
            text: layout.selected?.name ?? ""
            font.bold: true
        }
        Ink {
            Layout.fillWidth: true
            visible: text.length > 0
            text: layout.selected?.description ?? ""
            wrapMode: Text.Wrap
        }
        Ink {
            visible: !!layout.selected
            text: layout.selected ? layout.selected.width + " × " + layout.selected.height
                + "  ·  拡大率 " + layout.selected.scale + "×" : ""
        }
        Ink {
            visible: !!layout.selected
            text: layout.selected ? "位置  X " + layout.selected.x + " / Y " + layout.selected.y : ""
        }
        RowLayout {
            Action { text: "再読み込み"; enabled: !layout.busy; onClicked: query.running = true }
            Action {
                text: "元に戻す"
                enabled: layout.changes.length > 0 && !layout.busy
                onClicked: { layout.displays = layout.original; layout.status = ""; }
            }
            Action {
                text: "適用"
                enabled: layout.changes.length > 0 && !layout.overlaps && !layout.busy
                onClicked: layout.applyLayout()
            }
        }
        Ink {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: layout.busy ? "ディスプレイの配置を確認中…" : layout.overlaps
                ? "ディスプレイが重なっています。辺が接するように配置してください。" : layout.status
        }
    }
}
