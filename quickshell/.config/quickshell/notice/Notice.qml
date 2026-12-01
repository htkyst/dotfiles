import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "./popup"
import "./viewer"

Scope {
    id: root

    function toggle(): void {
        toggleOn(null)
    }

    function toggleOn(screen: ShellScreen): void {
        if (!notificationViewer.popupVisible)
            notificationViewer.targetScreen = screen
        notificationViewer.popupVisible = !notificationViewer.popupVisible
    }

    NotificationPopup {
        id: notificationPopup
    }

    NotificationViewer {
        id: notificationViewer
    }

    NotificationServer {
        keepOnReload: false
        bodySupported: true

        onNotification: notification => {
            notification.tracked = true;
            notificationPopup.addNotification(notification.appName, notification.summary, notification.body);
            notificationViewer.addNotice(notification.summary, notification.body);
        }
    }

    IpcHandler {
        target: "notice"

        function toggle(): void {
            root.toggle()
        }

        function show(): void {
            notificationViewer.popupVisible = true
        }

        function hide(): void {
            notificationViewer.popupVisible = false
        }
    }
}
