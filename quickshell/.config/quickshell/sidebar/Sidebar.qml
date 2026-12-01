import Quickshell
import "./components"

Scope {
    id: root

    signal noticeToggleRequested()

    SidebarClosed {}

    SidebarOpened {
        onNoticeToggleRequested: root.noticeToggleRequested()
    }
}
