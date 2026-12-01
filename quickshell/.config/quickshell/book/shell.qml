pragma ComponentBehavior: Bound
import QtQuick
import QtCore
import Quickshell
import Quickshell.Wayland

ShellRoot {
    id: shell
    property bool pickerOpen: false
    property bool pageRestored: false

    Settings {
        id: readingState
        location: StandardPaths.writableLocation(StandardPaths.GenericStateLocation) + "/quickshell/book.ini"
    }

    Component.onCompleted: {
        const page = Number(readingState.value("lastPage", 1));
        book.currentPage = Number.isInteger(page) ? book.clamp(page, 1, book.pageCount) : 1;
        pageRestored = true;
    }

    // One entry per selectable page. Replace individual URLs as artwork arrives.
    readonly property var pageImages: [
        "assets/siori.png", "assets/siori.png", "assets/siori.png", "assets/siori.png",
        "assets/siori.png", "assets/siori.png", "assets/siori.png", "assets/siori.png"
    ]

    PanelWindow {
        id: bookWindow
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.keyboardFocus: shell.pickerOpen ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive

        Book {
            id: book
            anchors.fill: parent
            pageCount: shell.pageImages.length
            playOpening: true
            enabled: !shell.pickerOpen
            firstPageContent: Component {
                ConnectionSettings { pageActive: !book.opening && book.enabled && book.currentPage === 1 }
            }
            secondPageContent: Component {
                TaskManager { pageActive: !book.opening && book.enabled && (book.currentPage === 2 || book.enteringTaskPage) }
            }
            thirdPageContent: Component {
                DisplayLayout { pageActive: !book.opening && book.enabled
                    && (book.contentPage === 3 || book.adjacentContentPage === 3) }
            }
            onCurrentPageChanged: {
                if (shell.pageRestored) {
                    readingState.setValue("lastPage", currentPage);
                    readingState.sync();
                }
            }
            onPickerRequested: shell.pickerOpen = true
            onCloseRequested: Qt.quit()
        }
    }

    PanelWindow {
        visible: shell.pickerOpen
        screen: bookWindow.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        color: "transparent"

        PagePicker {
            anchors.fill: parent
            pageImages: shell.pageImages
            currentPage: book.currentPage
            onPageSelected: page => {
                shell.pickerOpen = false;
                book.openPage(page);
            }
            onCloseRequested: shell.pickerOpen = false
            onQuitRequested: Qt.quit()
        }
    }
}
