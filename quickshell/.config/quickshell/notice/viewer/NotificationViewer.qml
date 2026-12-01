pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

Scope {
    id: root

    property bool popupVisible: false
    property ShellScreen targetScreen: null

    function addNotice(title, message) {
        notices.insert(0, {
            title: title,
            message: message
        })
    }

    ListModel {
        id: notices
    }

    // Widget
    PanelWindow {
        id: notificationWindow

        visible: root.popupVisible
        screen: root.targetScreen ?? Quickshell.screens[0] ?? null

        anchors {
            top: true
            right: true
            bottom: true
        }

        margins {
            top: 34
            right: 8
            bottom: 8
        }

        color: "transparent"

        implicitWidth: 350
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-notice-viewer"

        // Notification area
        Rectangle {
            anchors.fill: parent

            radius: 16
            color: "#ee252128"
            border.color: "#49404a"

            RowLayout {
                id: header

                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: 12
                }

                Text {
                    Layout.fillWidth: true
                    text: qsTr("通知履歴")
                    color: "#fff0f5"
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }

                Rectangle {
                    implicitWidth: 28
                    implicitHeight: 28
                    radius: height / 2
                    color: closeArea.containsMouse ? "#514350" : "#393039"
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("通知履歴を閉じる")
                    Accessible.onPressAction: root.popupVisible = false

                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        color: "#fff0f5"
                        font.pixelSize: 18
                    }

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.popupVisible = false
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: notices.count === 0
                text: qsTr("通知はありません")
                color: "#e0d3dc"
                font.pixelSize: 13
            }

            // Scroll window
            Flickable {
                id: flickable

                anchors {
                    top: header.bottom
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                    margins: 12
                }

                clip: true

                contentWidth: width
                contentHeight: noticeColumn.implicitHeight

                flickableDirection: Flickable.VerticalFlick
                boundsBehavior: Flickable.StopAtBounds

                // Notification item list
                Column {
                    id: noticeColumn

                    width: flickable.width
                    spacing: 15

                    Repeater {
                        model: notices

                        // Notification item
                        Rectangle {
                            id: noticeItem

                            required property string title
                            required property string message

                            property real expansionProgress: 0
                            readonly property bool showFullText: expansionProgress === 1
                            readonly property real collapsedHeight: preview.implicitHeight + 20
                            readonly property real expandedHeight: fullText.implicitHeight + 20

                            property color randomColor: Qt.rgba(
                                Math.random(),
                                Math.random(),
                                Math.random(),
                                0.5
                            )

                            property real brightness: 0.299 * randomColor.r + 0.587 * randomColor.g + 0.114 * randomColor.b

                            property color textColor: brightness > 0.5 ? "#000000" : "#ffffff"

                            width: noticeColumn.width
                            height: collapsedHeight + (expandedHeight - collapsedHeight) * expansionProgress
                            clip: true

                            radius: 20

                            color: randomColor

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 0
                                spacing: 5

                                // Image icon
                                Item {
                                    id: noticeIconContainer

                                    Layout.preferredWidth: 64
                                    Layout.fillHeight: true

                                    Item {
                                        id: noticeIconBox

                                        property real side: Math.min(
                                            noticeIconContainer.width,
                                            noticeIconContainer.height
                                        )

                                        width: side
                                        height: side

                                        anchors.centerIn: parent

                                        // Icon
                                        Image {
                                            id: noticeIcon

                                            anchors.fill: parent
                                            source: Quickshell.env("HOME") + "/faces/char-face-cool-up.png"
                                            sourceSize.width: 128
                                            sourceSize.height: 128
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true

                                            visible: false
                                        }

                                        Rectangle {
                                            id: noticeIconMask

                                            anchors.fill: parent
                                            radius: width / 2
                                            color: "white"

                                            visible: false
                                            layer.enabled: true
                                        }

                                        MultiEffect {
                                            anchors.fill: parent

                                            source: noticeIcon
                                            maskEnabled: true
                                            maskSource: noticeIconMask

                                            visible: noticeIcon.status == Image.Ready
                                        }
                                    }
                                }

                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    // Both columns keep the same wrapping width while hidden.
                                    Column {
                                        id: preview

                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        spacing: 6
                                        opacity: noticeItem.showFullText ? 0 : 1

                                        NoticeText {
                                            text: noticeItem.title
                                            font.pixelSize: 11
                                            font.bold: true
                                            maximumLineCount: 1
                                            elide: Text.ElideRight
                                        }

                                        NoticeText {
                                            text: noticeItem.message
                                            maximumLineCount: 2
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Column {
                                        id: fullText

                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        spacing: 6
                                        opacity: noticeItem.showFullText ? 1 : 0

                                        NoticeText {
                                            text: noticeItem.title
                                            font.pixelSize: 11
                                            font.bold: true
                                        }

                                        NoticeText {
                                            text: noticeItem.message
                                        }
                                    }
                                }
                            }

                            component NoticeText: Text {
                                width: parent.width
                                color: noticeItem.textColor
                                font.family: "Noto Serif"
                                font.pixelSize: 9
                                wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                            }

                            NumberAnimation {
                                id: resizeAnimation

                                target: noticeItem
                                property: "expansionProgress"

                                duration: 200
                                easing.type: Easing.InOutCubic
                            }

                            TapHandler {
                                onTapped: {
                                    if (resizeAnimation.running)
                                        return;

                                    resizeAnimation.to = noticeItem.showFullText ? 0 : 1;
                                    resizeAnimation.start();
                                }
                            }

                        } // Rectangle
                    } // Repeater
                } // ColumnLayout
            } // Flickable
        } // Rectangle
    } // PanelWindow
}
