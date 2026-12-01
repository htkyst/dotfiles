pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: root
    // All three PNGs use the same 1536 x 1024 coordinate system.
    property real progress: 0
    property real bendY: 0
    property int direction: 1
    property bool turning: false
    property int pageCount: 8
    property bool playOpening: false
    property int currentPage: 1
    property bool opening: playOpening
    property real coverProgress: 0
    readonly property bool coverOpening: opening && coverProgress < 1
    property Component firstPageContent
    property Component secondPageContent
    property Component thirdPageContent
    readonly property bool returningToContent: turning && direction === -1
        && ((currentPage === 2 && firstPageContent !== null)
            || (currentPage === 3 && secondPageContent !== null)
            || (currentPage === 4 && thirdPageContent !== null))
    readonly property int contentPage: returningToContent ? currentPage - 1 : currentPage
    readonly property bool enteringTaskPage: !opening && turning && currentPage + direction === 2
        && secondPageContent !== null
    readonly property int adjacentContentPage: {
        if (opening || !turning) return 0;
        const upper = Math.max(currentPage, currentPage + direction);
        if (upper === 2 && firstPageContent && secondPageContent) return 2;
        if (upper === 3 && secondPageContent && thirdPageContent) return 3;
        return 0;
    }
    readonly property bool drawingTurn: sheet.visible && sheet.status !== ShaderEffect.Error
    signal closeRequested()
    signal pickerRequested()

    Shortcut {
        sequence: "Esc"
        enabled: root.enabled && root.visible
        autoRepeat: false
        onActivated: root.closeRequested()
    }

    function cancelTurn() {
        landing.stop();
        coverTurn.stop();
        opening = false;
        turning = false;
        progress = 0;
        bendY = 0;
    }

    function openPage(page) {
        cancelTurn();
        currentPage = clamp(Math.round(page), 1, pageCount);
    }

    // The cover overlaps the bookmark up to this row in book.png.
    readonly property real bookmarkEdgeY: 51
    readonly property real bookAreaHeight: Math.max(0, height - pageStatus.height - 4)
    // Fit the full image and the part of the bookmark above its top edge.
    readonly property real bookScale: Math.max(0, Math.min(
        width / 1536,
        bookAreaHeight / 1024,
        (bookAreaHeight - bookmark.height - 6) / (1024 - bookmarkEdgeY)
    ))
    readonly property real bookX: (width - 1536 * bookScale) / 2
    readonly property real bookY: Math.max(
        (bookAreaHeight - 1024 * bookScale) / 2,
        bookmark.height + 6 - bookmarkEdgeY * bookScale
    )

    function clamp(value, low, high) { return Math.max(low, Math.min(high, value)); }

    function settle() {
        landing.to = progress >= 0.5 ? 1 : 0;
        landing.duration = 180 + 260 * Math.abs(landing.to - progress);
        landing.start();
    }

    Item {
        id: bookmark
        objectName: "bookmark"
        width: Math.min(64, 100 * root.width / 1536, root.height / 12)
        height: width * 1.5
        clip: true
        x: root.bookX + 1335 * root.bookScale - width / 2
        y: root.bookY + root.bookmarkEdgeY * root.bookScale - height
        z: -1

        Image {
            width: parent.width
            height: parent.height * 2
            source: "assets/siori.png"
            smooth: true
        }
    }

    Image {
        visible: !root.coverOpening
        x: root.bookX; y: root.bookY
        width: 1536 * root.bookScale; height: 1024 * root.bookScale
        source: "assets/book.png"
        smooth: true
    }

    // Image textures are uploaded once. Keep their original, full-canvas UVs.
    Image {
        id: rightTexture
        source: "assets/page-right.png"
        visible: false
        smooth: true
    }
    Image {
        id: leftTexture
        source: "assets/page-left.png"
        visible: false
        smooth: true
    }

    ShaderEffectSource {
        id: settingsTexture
        sourceItem: settingsUi
        textureSize: Qt.size(1536, 1024)
        hideSource: root.drawingTurn
        visible: false
    }

    ShaderEffectSource {
        id: taskTexture
        sourceItem: taskUi
        textureSize: Qt.size(1536, 1024)
        hideSource: root.drawingTurn
        visible: false
    }

    ShaderEffectSource {
        id: displayTexture
        sourceItem: displayUi
        textureSize: Qt.size(1536, 1024)
        hideSource: root.drawingTurn
        visible: false
    }

    ShaderEffect {
        id: sheet
        objectName: "pageShader"
        x: root.bookX; y: root.bookY - 160 * root.bookScale
        width: 1536 * root.bookScale; height: 1280 * root.bookScale
        visible: root.turning && rightTexture.status === Image.Ready && leftTexture.status === Image.Ready
        property var rightPage: rightTexture
        property var leftPage: leftTexture
        property var pageContent: root.contentPage === 3 ? displayTexture
            : root.contentPage === 2 ? taskTexture : settingsTexture
        property var adjacentContent: root.adjacentContentPage === 3 ? displayTexture : taskTexture
        // The right page UI is the front on forward turns and the back on return.
        property real contentFace: root.contentPage === 1 && settingsUi.active
                || root.contentPage === 2 && taskUi.active
                || root.contentPage === 3 && displayUi.active
            ? (root.returningToContent ? -1 : 1) : 0
        property real adjacentTransition: root.adjacentContentPage ? root.direction : 0
        property real progress: root.progress
        property real direction: root.direction
        property real bendY: root.bendY
        fragmentShader: "shaders/page.frag.qsb"
        onStatusChanged: {
            if (status === ShaderEffect.Error) console.error("Book shader:", log);
        }
    }

    Loader {
        id: cover
        active: root.coverOpening
        x: root.bookX
        y: root.bookY
        width: 1536
        height: 1024
        scale: root.bookScale
        transformOrigin: Item.TopLeft

        sourceComponent: OpeningCover {}
    }

    component CurvedSurface: ShaderEffect {
        width: 768
        height: 1024
        mesh: GridMesh { resolution: Qt.size(80, 10) }
        required property var coverArt
        required property var spreadArt
        property real openAmount: root.coverProgress
        property real spring: Math.sin(2 * Math.PI * root.coverProgress)
        property real support: 0
        vertexShader: "shaders/cover.vert.qsb"
        fragmentShader: "shaders/cover.frag.qsb"
    }

    component OpeningCover: Item {
        readonly property bool ready: closed.status === Image.Ready && spread.status === Image.Ready
        readonly property bool failed: closed.status === Image.Error || spread.status === Image.Error
            || base.status === ShaderEffect.Error || lid.status === ShaderEffect.Error

        Image {
            id: spread
            source: "assets/book.png"
            visible: false
        }

        Image {
            id: closedTexture
            source: "assets/cover.png"
            visible: false
        }
        CurvedSurface { id: base; support: 1; coverArt: closedTexture; spreadArt: spread }
        CurvedSurface { id: lid; coverArt: closedTexture; spreadArt: spread }

        Image {
            id: closed
            anchors.fill: parent
            source: closedTexture.source
            opacity: Math.max(0, 1 - root.coverProgress * 6)
        }
    }

    Timer {
        interval: 180
        readonly property OpeningCover art: cover.item as OpeningCover
        running: root.coverOpening && root.coverProgress === 0 && !coverTurn.running
            && root.visible && root.bookScale > 0
            && (art?.ready === true || art?.failed === true)
        onTriggered: {
            if (art.failed) root.cancelTurn();
            else coverTurn.start();
        }
    }

    NumberAnimation {
        id: coverTurn
        target: root
        property: "coverProgress"
        to: 1
        duration: 740
        easing.type: Easing.InOutSine
        onFinished: root.opening = false
    }

    NumberAnimation {
        id: landing
        target: root
        property: "progress"
        easing.type: Easing.InOutCubic
        onFinished: {
            if (landing.to === 1) {
                root.currentPage = root.clamp(root.currentPage + root.direction, 1, root.pageCount);
            }
            root.turning = false;
            root.progress = 0;
            root.bendY = 0;
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: !root.opening
        hoverEnabled: true
        preventStealing: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property real startX: 0
        property real startY: 0
        property real startProgress: 0
        property real startBend: 0
        onPressed: mouse => {
            const px = (mouse.x - root.bookX) / root.bookScale;
            const py = (mouse.y - root.bookY) / root.bookScale;
            if (px < 161 || px > 1379 || py < 55 || py > 941) {
                mouse.accepted = false;
                return;
            }
            if (!root.turning) {
                root.direction = px >= 768 ? 1 : -1;
                if (root.currentPage + root.direction < 1 || root.currentPage + root.direction > root.pageCount) {
                    mouse.accepted = false;
                    return;
                }
                root.progress = 0;
                root.bendY = 0;
            }
            landing.stop();
            startX = mouse.x;
            startY = mouse.y;
            startProgress = root.progress;
            startBend = root.bendY;
            root.turning = true;
        }
        onPositionChanged: mouse => {
            if (!pressed) return;
            root.progress = root.clamp(startProgress + root.direction * (startX - mouse.x) / (1220 * root.bookScale), 0, 1);
            root.bendY = root.clamp(startBend + (mouse.y - startY) / root.bookScale, -100, 100);
        }
        onReleased: root.settle()
        onCanceled: root.settle()
    }

    Loader {
        id: settingsUi
        x: root.bookX
        y: root.bookY
        width: 1536
        height: 1024
        transformOrigin: Item.TopLeft
        scale: root.bookScale
        active: !root.opening && root.contentPage === 1 && root.firstPageContent !== null
        visible: active && (root.currentPage === 1 || root.drawingTurn)
        enabled: !root.turning && !root.opening
        sourceComponent: root.firstPageContent
    }

    Loader {
        id: taskUi
        x: root.bookX
        y: root.bookY
        width: 1536
        height: 1024
        transformOrigin: Item.TopLeft
        scale: root.bookScale
        active: root.secondPageContent !== null
        visible: active && !root.opening && (root.currentPage === 2 || (root.enteringTaskPage && root.drawingTurn))
        enabled: !root.turning && !root.opening
        sourceComponent: root.secondPageContent
    }

    Loader {
        id: displayUi
        x: root.bookX
        y: root.bookY
        width: 1536
        height: 1024
        transformOrigin: Item.TopLeft
        scale: root.bookScale
        active: root.thirdPageContent !== null
        visible: active && !root.opening && (root.currentPage === 3
            || ((root.contentPage === 3 || root.adjacentContentPage === 3) && root.drawingTurn))
        enabled: !root.turning && !root.opening
        sourceComponent: root.thirdPageContent
    }

    MouseArea {
        anchors.fill: bookmark
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.cancelTurn();
            root.pickerRequested();
        }
    }

    Text {
        id: pageStatus
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        text: sheet.status === ShaderEffect.Error
            ? "シェーダーを読み込めません。READMEの再ビルド手順を確認してください。"
            : "ページ " + root.currentPage + " / " + root.pageCount + "  ·  左右をドラッグしてめくる  ·  しおりでページ一覧"
        color: "#cdbb98"
        font.pixelSize: 13
    }

    Rectangle {
        z: 2
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 8
        width: 36; height: 36
        radius: 18
        color: closeMouse.containsMouse ? "#67503a" : "#3d3023"
        Text { anchors.centerIn: parent; text: "×"; color: "#e3c995"; font.pixelSize: 24 }
        MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.closeRequested()
        }
    }
}
