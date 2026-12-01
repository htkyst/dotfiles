pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Hyprland

Scope {
    id: root

    signal noticeToggleRequested(ShellScreen screen)

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    SystemUsage {
        id: usage
    }

    component Island: Rectangle {
        height: 24
        radius: height / 2
        color: "#70252128"
        border.color: "#49404a"
    }

    component Readout: Text {
        color: "#fff0f5"
        font.pixelSize: 12
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: panel

            required property ShellScreen modelData

            screen: modelData
            anchors {
                top: true
                left: true
                right: true
            }

            implicitHeight: 28
            exclusionMode: ExclusionMode.Auto
            color: "transparent"
            mask: Region {
                item: workspaceIsland
                Region {
                    item: metricsIsland
                    intersection: Intersection.Combine
                }
            }

            Island {
                id: workspaceIsland

                readonly property var workspaces: Hyprland.workspaces.values
                    .filter(workspace => workspace.monitor?.name === panel.modelData.name
                        && workspace.name !== "special" && !workspace.name.startsWith("special:"))
                    .sort((first, second) => first.id - second.id)

                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(workspaceRow.implicitWidth + 8,
                    Math.max(0, clockIsland.x - x - 8))
                visible: workspaces.length > 0

                Flickable {
                    anchors.fill: parent
                    anchors.margins: 4
                    contentWidth: workspaceRow.implicitWidth
                    contentHeight: height
                    flickableDirection: Flickable.HorizontalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    Row {
                        id: workspaceRow
                        spacing: 3

                        Repeater {
                            model: workspaceIsland.workspaces

                            delegate: Button {
                                id: workspaceButton

                                required property HyprlandWorkspace modelData

                                text: modelData.name
                                width: Math.max(24, implicitWidth)
                                height: 16
                                leftPadding: 2
                                rightPadding: 2
                                topPadding: 0
                                bottomPadding: 0
                                onClicked: modelData.activate()

                                background: Rectangle {
                                    radius: height / 2
                                    color: workspaceButton.modelData.active ? "#707fffd4"
                                        : workspaceButton.hovered ? "#514350" : "#393039"
                                    border.color: workspaceButton.activeFocus ? "#fff0f5" : "transparent"
                                }

                                contentItem: Readout {
                                    text: workspaceButton.text
                                    color: workspaceButton.modelData.active ? "#2b1724" : "#fff0f5"
                                    font.bold: workspaceButton.modelData.active
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                        }
                    }
                }
            }

            Island {
                id: clockIsland

                anchors.centerIn: parent
                width: clockLabel.implicitWidth + 24

                Readout {
                    id: clockLabel

                    anchors.centerIn: parent
                    text: Qt.locale().toString(clock.date, "M/d ddd  HH:mm")
                    font.weight: Font.DemiBold
                }
            }

            Island {
                id: metricsIsland

                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                width: metrics.implicitWidth + 24
                color: settings.visible || settingsTrigger.containsMouse ? "#514350" : "#70252128"

                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Quick")
                Accessible.onPressAction: settings.visible = !settings.visible

                MouseArea {
                    id: settingsTrigger

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: settings.visible = !settings.visible
                }

                Row {
                    id: metrics

                    anchors.centerIn: parent
                    spacing: 12

                    Readout {
                        text: usage.brightness >= 0 
                            ? qsTr("%1")
                                .arg(
                                    ["", "", "", "", "", "", "", "", ""]
                                    [Math.min(8, Math.floor(usage.brightness * 9 / 101))]
                                )
                            : qsTr("")
                    }

                    Readout {
                        text: usage.muted
                            ? "󰝟 "
                            : qsTr("%1 %2%")
                                .arg(["", " ", " "][Math.min(2, Math.floor(usage.volume / 34))])
                                .arg(usage.volume)
                    }

                    Readout {
                        text: usage.cpuPercent >= 0 ? qsTr("  %1%").arg(usage.cpuPercent) : qsTr("  —")
                    }

                    Readout {
                        text: usage.ramPercent >= 0 ? qsTr("  %1%").arg(usage.ramPercent) : qsTr("  —")
                    }

                    Readout {
                        color: usage.isCharging 
                            ? "#7cfc00" : usage.hasBattery && usage.battery.percentage * 100 <= 10
                            ? "#FF0000" : "#fff0f5"

                        text: usage.hasBattery
                            ? qsTr("%1 %2%")
                                .arg(
                                    usage.isCharging
                                    ? "󰂄"
                                    : [" ", " ", " ", " ", " "]
                                      [Math.min(4, Math.floor(usage.battery.percentage * 5))]
                                )
                                .arg(Math.round(usage.battery.percentage * 100))
                            : qsTr("-")
                    }

                }
            }

            QuickSettings {
                id: settings

                usageModel: usage
                onNoticeToggleRequested: root.noticeToggleRequested(panel.modelData)
                anchor.item: metricsIsland
                anchor.edges: Edges.Bottom | Edges.Right
                anchor.gravity: Edges.Bottom | Edges.Left
            }
        }
    }
}
