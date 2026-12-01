pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth as Bt
import Quickshell.Networking
import Quickshell.Io

Item {
    id: settings

    property bool pageActive: false
    property string selectedSetting: "Bluetooth"
    readonly property bool bluetoothSelected: selectedSetting === "Bluetooth"
    readonly property bool wifiSelected: selectedSetting === "Wi-Fi"
    readonly property bool usbSelected: selectedSetting === "USB"
    property string usbOutput: ""
    property string usbStatus: "USB device checking ..."
    readonly property Bt.BluetoothAdapter adapter: Bt.Bluetooth.defaultAdapter
    readonly property var wifiDevices: Networking.devices.values.filter(device => device.type === DeviceType.Wifi)
    readonly property WifiDevice wifiDevice: wifiDevices[wifiAdapter.currentIndex] ?? null
    property WifiNetwork passwordNetwork: null
    property string wifiMessage: ""

    function clearPassword() {
        password.clear();
        passwordNetwork = null;
    }

    function connectWifi(network) {
        wifiMessage = "";
        if (network.connected) {
            network.disconnect();
        } else if (network.known || network.security === WifiSecurityType.Open
                   || network.security === WifiSecurityType.Owe) {
            clearPassword();
            network.connect();
        } else if ([WifiSecurityType.Sae, WifiSecurityType.Wpa2Psk, WifiSecurityType.WpaPsk].includes(network.security)) {
            clearPassword();
            passwordNetwork = network;
            password.forceActiveFocus();
        } else {
            wifiMessage = "このネットワークの認証方式は、システムの Wi-Fi 設定で構成してください。";
        }
    }

    function submitPassword() {
        if (!passwordNetwork || !password.length) return;
        passwordNetwork.connectWithPsk(password.text);
        clearPassword();
    }

    onPageActiveChanged: {
        if (!pageActive) {
            clearPassword();
            bluetoothScan.stop();
        }
    }
    onWifiDeviceChanged: clearPassword()
    onSelectedSettingChanged: {
        clearPassword();
        bluetoothScan.stop();
    }

    Timer {
        interval: 2000
        repeat: true
        triggeredOnStart: true
        running: settings.pageActive && settings.usbSelected
        onTriggered: usbReader.running = true
    }

    Process {
        id: usbReader
        command: ["sh", Quickshell.shellDir + "/list-usb.sh"]
        stdout: StdioCollector { id: usbStdout }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0 || exitStatus !== 0) {
                settings.usbOutput = "";
                settings.usbStatus = "USB デバイスの一覧を取得できません。";
            } else {
                settings.usbOutput = usbStdout.text.trim();
                settings.usbStatus = settings.usbOutput ? "" : "接続されている USB デバイスはありません。";
            }
        }
    }

    Timer {
        id: bluetoothScan
        interval: 15000
    }

    Binding {
        target: settings.adapter
        property: "discovering"
        value: true
        when: settings.pageActive && settings.bluetoothSelected && settings.adapter?.enabled === true && bluetoothScan.running
    }

    Binding {
        target: settings.wifiDevice
        property: "scannerEnabled"
        value: true
        when: settings.pageActive && settings.wifiSelected && Networking.wifiEnabled && settings.wifiDevice !== null
    }

    component SettingButton: Controls.Button {
        id: button
        font.pixelSize: 24
        leftPadding: 14
        rightPadding: 14
        topPadding: 9
        bottomPadding: 9
        palette.buttonText: "#352316"
        palette.highlightedText: "#352316"
        background: Rectangle {
            radius: 7
            color: button.checked || button.down ? "#d1aa72" : button.hovered ? "#f2dbab" : "transparent"
            border.color: button.visualFocus ? "#51321b" : "#9a7449"
            opacity: button.enabled ? 1 : 0.55
        }
    }

    component SettingLabel: Text {
        color: "#392619"
        font.pixelSize: 23
        textFormat: Text.PlainText
    }

    component DeviceRow: Item {
        id: deviceRow
        property string name
        property string detail
        property string actionText
        property bool actionEnabled: true
        signal actionRequested()

        width: ListView.view.width
        implicitHeight: row.implicitHeight

        RowLayout {
            id: row
            anchors.fill: parent
            spacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                SettingLabel {
                    Layout.fillWidth: true
                    text: deviceRow.name
                    elide: Text.ElideRight
                    font.bold: true
                }
                SettingLabel {
                    Layout.fillWidth: true
                    text: deviceRow.detail
                    font.pixelSize: 19
                    elide: Text.ElideRight
                }
            }
            SettingButton {
                text: deviceRow.actionText
                enabled: deviceRow.actionEnabled
                onClicked: deviceRow.actionRequested()
            }
        }
    }

    ColumnLayout {
        x: 235; y: 160
        width: 445
        spacing: 14

        SettingLabel {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            text: "Settings"
            font.pixelSize: 44
            font.bold: true
            bottomPadding: 10
        }
        SettingButton {
            Layout.fillWidth: true
            text: "Bluetooth"
            checked: settings.bluetoothSelected
            onClicked: settings.selectedSetting = "Bluetooth"
        }
        SettingButton {
            Layout.fillWidth: true
            text: "Wi-Fi"
            checked: settings.wifiSelected
            onClicked: settings.selectedSetting = "Wi-Fi"
        }
        SettingButton {
            Layout.fillWidth: true
            text: "USB Device"
            checked: settings.usbSelected
            onClicked: settings.selectedSetting = "USB"
        }
    }

    ColumnLayout {
        x: 835; y: 150
        width: 460; height: 676
        spacing: 12

        SettingLabel {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            text: settings.selectedSetting
            font.pixelSize: 40
            font.bold: true
        }

        RowLayout {
            Layout.fillWidth: true
            visible: !settings.usbSelected
            SettingButton {
                visible: settings.bluetoothSelected
                enabled: settings.adapter !== null
                text: settings.adapter?.enabled ? "オフにする" : "オンにする"
                onClicked: {
                    bluetoothScan.stop();
                    settings.adapter.enabled = !settings.adapter.enabled;
                }
            }
            SettingButton {
                visible: settings.bluetoothSelected
                enabled: settings.adapter?.enabled === true
                text: bluetoothScan.running ? "検索を停止" : "機器を検索"
                onClicked: bluetoothScan.running ? bluetoothScan.stop() : bluetoothScan.start()
            }
            SettingButton {
                visible: settings.wifiSelected
                enabled: settings.wifiDevice !== null && Networking.wifiHardwareEnabled
                text: Networking.wifiEnabled ? "オフにする" : "オンにする"
                onClicked: {
                    settings.clearPassword();
                    settings.wifiMessage = "";
                    Networking.wifiEnabled = !Networking.wifiEnabled;
                }
            }
        }

        Controls.ComboBox {
            id: wifiAdapter
            Layout.fillWidth: true
            visible: settings.wifiSelected && settings.wifiDevices.length > 1
            model: settings.wifiDevices
            textRole: "name"
            font.pixelSize: 23
            onActivated: settings.wifiMessage = ""
        }

        SettingLabel {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: {
                if (settings.usbSelected) return settings.usbStatus;
                if (settings.bluetoothSelected) {
                    if (!settings.adapter) return "Bluetooth アダプターが見つかりません。";
                    if (!settings.adapter.enabled) return "Bluetooth はオフです。";
                    if (bluetoothScan.running) return "周辺の機器を検索中…";
                    return bluetoothList.count ? "" : "機器を検索してください。";
                }
                if (Networking.backend !== NetworkBackendType.NetworkManager) return "NetworkManager に接続できません。";
                if (!settings.wifiDevice) return "Wi-Fi アダプターが見つかりません。";
                if (!Networking.wifiHardwareEnabled) return "Wi-Fi がハードウェアで無効になっています。";
                if (!Networking.wifiEnabled) return "Wi-Fi はオフです。";
                return wifiList.count ? "" : "ネットワークを検索中…";
            }
            visible: text.length > 0
        }

        ListView {
            id: bluetoothList
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: settings.bluetoothSelected && settings.adapter?.enabled === true
            model: settings.adapter?.devices ?? null
            clip: true
            spacing: 8
            Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {}
            delegate: DeviceRow {
                id: bluetoothRow
                required property Bt.BluetoothDevice modelData
                name: modelData.name || modelData.address
                detail: modelData.pairing ? "ペアリング中…" : modelData.connected ? "接続済み"
                    : modelData.paired ? "ペアリング済み" : "未登録"
                actionText: modelData.connected ? "切断" : modelData.paired ? "接続" : "ペアリング"
                actionEnabled: !modelData.pairing && modelData.state !== Bt.BluetoothDeviceState.Connecting
                    && modelData.state !== Bt.BluetoothDeviceState.Disconnecting
                onActionRequested: {
                    if (bluetoothRow.modelData.connected) bluetoothRow.modelData.disconnect();
                    else if (bluetoothRow.modelData.paired) bluetoothRow.modelData.connect();
                    else bluetoothRow.modelData.pair();
                }
            }
        }

        ListView {
            id: wifiList
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: settings.wifiSelected && Networking.wifiEnabled && settings.wifiDevice !== null
            model: settings.wifiDevice?.networks ?? null
            clip: true
            spacing: 8
            Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {}
            delegate: DeviceRow {
                id: wifiRow
                required property WifiNetwork modelData
                name: modelData.name || "非公開ネットワーク"
                detail: modelData.stateChanging ? "接続状態を変更中…" : modelData.connected ? "接続済み"
                    : WifiSecurityType.toString(modelData.security)
                actionText: modelData.connected ? "切断" : "接続"
                actionEnabled: !!modelData.name && !modelData.stateChanging
                onActionRequested: settings.connectWifi(wifiRow.modelData)
                Connections {
                    target: wifiRow.modelData
                    function onConnectionFailed() {
                        settings.wifiMessage = wifiRow.modelData.name + " に接続できませんでした。";
                    }
                }
            }
        }

        ListView {
            id: usbList
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: settings.usbSelected
            model: settings.usbOutput ? settings.usbOutput.split("\n") : []
            clip: true
            spacing: 12
            Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {}

            delegate: Column {
                id: usbRow
                required property string modelData
                readonly property var fields: modelData.split("\t")
                width: usbList.width - 12
                spacing: 3

                SettingLabel {
                    width: usbRow.width
                    text: usbRow.fields.slice(2).join(" ").trim() || "USB デバイス"
                    wrapMode: Text.WrapAnywhere
                    font.bold: true
                }
                SettingLabel {
                    text: usbRow.fields[1] + "  ·  ポート " + usbRow.fields[0]
                    font.pixelSize: 19
                }
            }
        }

        Item {
            Layout.fillHeight: true
            visible: !bluetoothList.visible && !wifiList.visible && !usbList.visible
        }

        RowLayout {
            Layout.fillWidth: true
            visible: settings.wifiSelected && Networking.wifiEnabled && settings.passwordNetwork !== null
            Controls.TextField {
                id: password
                Layout.fillWidth: true
                font.pixelSize: 23
                echoMode: TextInput.Password
                placeholderText: "Wi-Fi パスワード"
                Accessible.name: "Wi-Fi パスワード"
                onAccepted: settings.submitPassword()
            }
            SettingButton {
                text: "接続"
                enabled: password.length > 0
                onClicked: settings.submitPassword()
            }
            SettingButton {
                text: "取消"
                onClicked: settings.clearPassword()
            }
        }

        SettingLabel {
            Layout.fillWidth: true
            visible: settings.passwordNetwork !== null || (settings.wifiSelected && settings.wifiMessage.length > 0)
            text: settings.passwordNetwork?.name ?? settings.wifiMessage
            wrapMode: Text.Wrap
        }

        SettingButton {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: settings.bluetoothSelected && settings.adapter?.enabled === true
            text: "Open Bluetooth Manager"
            onClicked: Quickshell.execDetached(["blueman-manager"])
        }
    }
}
