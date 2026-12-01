import Quickshell
import "./notice"
import "./sidebar"
import "./statusbar"

ShellRoot {
    Notice {
        id: notice
    }

    Sidebar {
        id: sidebar

        onNoticeToggleRequested: notice.toggle()
    }

    Statusbar {
        id: statusbar

        onNoticeToggleRequested: screen => notice.toggleOn(screen)
    }
}
