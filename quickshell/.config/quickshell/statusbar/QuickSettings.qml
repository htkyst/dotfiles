pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

PopupWindow {
    id: popup

    required property SystemUsage usageModel

    signal noticeToggleRequested()

    visible: false
    grabFocus: true
    implicitWidth: 320
    implicitHeight: settingsCard.implicitHeight + 6
    color: "transparent"

    component CircleButton: Button {
        id: button

        required property string description
        property bool active: false

        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: 44
        Layout.preferredHeight: 44
        padding: 0
        Accessible.name: description
        ToolTip.visible: hovered
        ToolTip.text: description
        ToolTip.delay: 400

        background: Rectangle {
            radius: height / 2
            color: !button.enabled ? "#302a33"
                : button.active ? "#37584f"
                : button.hovered ? "#514350" : "#393039"
            border.color: button.activeFocus ? "#c8f1e2" : "transparent"
        }

        contentItem: Text {
            text: button.text
            color: button.enabled ? "#fff0f5" : "#c1b5bf"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.pixelSize: 17
            font.weight: Font.DemiBold
        }
    }

    component LevelControl: RowLayout {
        id: control

        required property string label
        required property int level
        property int minimum: 0
        signal adjusted(int percent)

        spacing: 0

        Text {
            Layout.preferredWidth: 44
            text: control.label
            color: "#fff0f5"
        }

        Slider {
            Layout.fillWidth: true
            enabled: control.level >= 0
            from: control.minimum
            to: 100
            stepSize: 1
            value: Math.max(from, Math.min(to, control.level))
            palette.highlight: "#8dd9bf"
            Accessible.name: control.label
            onMoved: control.adjusted(Math.round(value))
        }

        Text {
            Layout.preferredWidth: 40
            horizontalAlignment: Text.AlignRight
            text: control.level < 0 ? "—" : qsTr("%1%").arg(control.level)
            color: "#e0d3dc"
        }
    }

    Rectangle {
        id: settingsCard

        anchors.fill: parent
        anchors.topMargin: 6
        implicitHeight: controls.implicitHeight + 10
        radius: 14
        color: "#66252128"
        border.color: "#49404a"

        ColumnLayout {
            id: controls

            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 14

                CircleButton {
                    enabled: popup.usageModel.wifiState >= 0 && !popup.usageModel.wifiChanging
                    active: popup.usageModel.wifiState === 1
                    description: active ? qsTr("Wi-Fi off") : qsTr("Wi-Fi on")
                    text: " "
                    onClicked: popup.usageModel.toggleWifi()
                }

                CircleButton {
                    enabled: popup.usageModel.bluetooth !== null
                    active: popup.usageModel.bluetooth?.enabled ?? false
                    description: active ? qsTr("Bluetooth off") : qsTr("Bluetooth on")
                    text: ""
                    onClicked: popup.usageModel.bluetooth.enabled = !active
                }

                CircleButton {
                    readonly property var audio: popup.usageModel.sink?.audio

                    enabled: !!audio
                    active: audio?.muted ?? false
                    description: active ? qsTr("Mute off") : qsTr("Mute on")
                    text: active ? "󰝟 " : " "
                    onClicked: audio.muted = !audio.muted
                }

                CircleButton {
                    readonly property var audio: popup.usageModel.source?.audio

                    enabled: !!audio
                    active: audio?.muted ?? false
                    description: active ? qsTr("Microphone on") : qsTr("Microphone off")
                    text: active ? " " : ""
                    onClicked: audio.muted = !audio.muted
                }
            }

            LevelControl {
                Layout.fillWidth: true
                label: qsTr(" ")
                level: popup.usageModel.sink?.audio ? popup.usageModel.volume : -1
                onAdjusted: percent => {
                    const audio = popup.usageModel.sink?.audio;
                    if (audio) {
                        audio.volume = percent / 100;
                        if (percent > 0 && audio.muted)
                            audio.muted = false;
                    }
                }
            }

            LevelControl {
                Layout.fillWidth: true
                label: qsTr("☀ ")
                minimum: 1
                level: popup.usageModel.brightness
                onAdjusted: percent => popup.usageModel.setBrightness(percent)
            }

            Text {
                Layout.fillWidth: true
                visible: text.length > 0
                text: [popup.usageModel.wifiError, popup.usageModel.brightnessError]
                    .filter(message => message.length > 0).join("\n")
                wrapMode: Text.Wrap
                color: "#f7acb1"
                font.pixelSize: 12
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 3

                CircleButton {
                    description: notificationLabel.text
                    text: ""
                    onClicked: {
                        popup.visible = false;
                        popup.noticeToggleRequested();
                    }
                }

                Text {
                    id: notificationLabel

                    Layout.alignment: Qt.AlignHCenter
                    color: "#fff0f5"
                    font.pixelSize: 12
                }
            }
        }
    }
}
