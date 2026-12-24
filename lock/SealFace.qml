// SealFace — what one screen shows: the background, the ring with the time in it, the question, and the quiet corners.
// The same face sits on the lock surface and on the window that pours over the desktop, so the change-over can't be seen.
import QtQuick
import Quickshell
import "Seal.js" as S

Item {
    id: face
    required property var look           // the lock root: colours, sizes, state
    required property InkSeal seal
    required property LockAuth auth
    property var screenRef: null
    property bool typing: false          // this face takes the keyboard
    property bool pouring: false         // this face is drawn over the desktop
    signal drawn()
    Connections { target: face.pouring ? face.Window.window : null; function onFrameSwapped() { if (!face.seal.sleeper || figure.ready || !face.seal.inked) face.drawn() } }
    // no graphics card: the plain clock and a ring that fills
    GraphicsInfo.onApiChanged: face.gpuCheck()
    Component.onCompleted: face.gpuCheck()
    function gpuCheck() { if (GraphicsInfo.api === GraphicsInfo.Software) seal.gpu = false }
    readonly property var place: S.layout(width, height, seal.shownText)
    readonly property real big: Math.max(1, Math.min(2, height / 760))      // words grow with the screen, like the clock
    readonly property bool bad: look.phase === "bad"
    readonly property real quiet: (1 - seal.rest) * seal.face * told
    readonly property point drift: Qt.point(seal.shift.x * width * 0.05 * seal.rest, seal.shift.y * height * 0.03 * seal.rest)
    readonly property string snapshot: !look.preview && look.attemptDir && screenRef ? "file://" + look.attemptDir + "/snap-" + screenRef.name + ".jpg" : ""

    readonly property int sizeNote: Math.round(look.sizeNote * big)
    readonly property int sizeBody: Math.round(look.sizeBody * big)
    readonly property int sizeTitle: Math.round(look.sizeTitle * big)

    // ── background: the wallpaper sunk in the base colour (or the frozen desktop, when lock.capture_background is on) ──
    Item {
        id: back
        anchors.fill: parent
        Rectangle { anchors.fill: parent; color: face.look.cBase }
        Image {
            anchors.fill: parent; asynchronous: true
            source: face.look.wallpaper; sourceSize: Qt.size(face.width, face.height)
            fillMode: Image.PreserveAspectCrop
            visible: snap.status !== Image.Ready
            opacity: 0.18
        }
        Image { id: snap; anchors.fill: parent; source: face.snapshot; fillMode: Image.PreserveAspectCrop; cache: false; opacity: 0.1 }
    }
    ShaderEffectSource { id: backTex; width: 1; height: 1; visible: false; sourceItem: cover.visible || breath.out ? back : null; hideSource: cover.visible || breath.out }
    ShaderEffect {
        id: cover
        visible: face.pouring && face.seal.inked && face.seal.kind > 0
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("inkseal-cover.frag.qsb")
        readonly property var back: backTex
        readonly property vector2d res: Qt.vector2d(width, height)
        readonly property real q: face.seal.q
        readonly property real ph: face.seal.ph
        readonly property real kind: face.seal.kind
    }

    // ── the Sleeper: the frozen desktop goes into him, the background comes out of him again ──
    Image {
        id: frozen
        visible: false; cache: false
        source: face.seal.breath === "in" && !face.pouring && face.screenRef ? "file://" + face.look.attemptDir + "/breath-" + face.screenRef.name + ".ppm" : ""
    }
    SleeperBreath {
        id: breath
        anchors.fill: parent
        readonly property bool out: face.seal.breath === "out" && face.pouring && face.seal.inked
        mode: out ? "out" : face.seal.breath === "in" && frozen.status === Image.Ready && face.seal.inked ? "in" : ""
        picture: out ? backTex : frozen
        q: face.seal.bq
        share: face.seal.inkLevel === "light" ? 0.5 : 1
        mouth: figure.mouth; glint: figure.glint
    }
    SleeperFigure {
        id: figure
        anchors.fill: parent
        visible: face.seal.sleeper && !face.seal.still
        locked: true; led: true; share: face.seal.inkLevel === "light" ? 0.5 : 1; tones: face.look.sleeperTones
        _s: face.seal.sleep; beat: face.seal.beat
        onAsked: face.seal.wake()
        mode: face.seal.breath; q: face.seal.bq
        size: Math.min(height * 0.32, width * 0.32)
        centreY: face.place.cy + face.place.r * 0.45 + size * 0.047
        bed: 16
    }
    // the time comes when the desktop is gone, and goes before the desktop comes back
    readonly property real told: seal.veiled ? 0 : seal.breath === "out" ? Math.max(0, 1 - seal.bq * 8) : 1

    // ── the time and the ring ──
    component Digits: Row {              // the hour, and a smaller AM or PM when the format has one
        id: digits
        property string text: ""
        readonly property var parts: S.split(text)
        Repeater {
            model: 2
            Text {
                required property int index
                anchors.baseline: index ? digits.children[0].baseline : undefined
                textFormat: Text.PlainText; color: face.look.cText; text: digits.parts[index]; visible: text !== ""
                leftPadding: index ? face.place.font * 0.14 : 0
                font { family: face.look.font; pixelSize: Math.max(8, Math.round(face.place.font * (index ? S.SMALL : 1))); weight: Font.Bold; features: { "tnum": 1 } }
            }
        }
    }
    readonly property rect clockArea: Qt.rect(Math.round(place.cx - real.width / 2 - 4), Math.round(place.cy - place.font * 0.43),
                                              Math.ceil(real.width) + 8, Math.ceil(place.font * 0.86))
    Item { id: nowPic; x: face.clockArea.x; y: face.clockArea.y; width: face.clockArea.width; height: face.clockArea.height; clip: true
           visible: face.seal.inked; Digits { anchors.centerIn: parent; text: face.seal.shownText } }
    Item { id: wasPic; x: nowPic.x; y: nowPic.y; width: nowPic.width; height: nowPic.height; clip: true
           visible: face.seal.inked; Digits { anchors.centerIn: parent; text: face.seal.wasText } }
    readonly property rect fingerArea: Qt.rect(Math.round(place.cx - place.r * 0.38), Math.round(place.cy - place.r * 0.56), Math.round(place.r * 0.76), Math.round(place.r * 0.94))
    Item { id: fingerPic; x: face.fingerArea.x; y: face.fingerArea.y; width: face.fingerArea.width; height: face.fingerArea.height
           visible: face.seal.inked && face.seal.fingerShow > 0; SealFinger { anchors.fill: parent; color: face.look.cText } }

    Item {
        id: inks
        x: face.drift.x; y: face.drift.y; width: parent.width; height: parent.height
        opacity: (1 - 0.52 * face.seal.rest) * face.told
        Digits {
            id: real
            x: face.clockArea.x + (face.clockArea.width - width) / 2; y: face.clockArea.y + (face.clockArea.height - height) / 2
            text: face.seal.shownText
            opacity: face.seal.sharp * (1 - face.seal.fingerShow)
            Accessible.role: Accessible.StaticText; Accessible.name: text
        }
        SealFinger {
            x: fingerPic.x; y: fingerPic.y; width: fingerPic.width; height: fingerPic.height; color: face.look.cText
            opacity: face.seal.fingerShow >= 1 ? face.seal.sharp : 0
        }
        SealPicture {
            anchors.fill: parent; visible: face.seal.inked
            seal: face.seal; look: face.look; place: face.place; area: face.clockArea; now: nowPic; before: wasPic
            show: 1 - face.seal.fingerShow
            sharpness: show < 1 ? 0 : face.seal.sharp
            ptr: Qt.vector2d(stir.point.position.x, stir.point.position.y)
            ptrK: stir.hovered && !face.seal.still ? 1 : 0
            Behavior on ptrK { enabled: !face.seal.still; NumberAnimation { duration: 180 } }
        }
        Loader {
            anchors.fill: parent; active: face.seal.inked && face.seal.fingerShow > 0
            sourceComponent: SealPicture { seal: face.seal; look: face.look; place: face.place; area: face.fingerArea; now: fingerPic; show: face.seal.fingerShow
                                           sharpness: show < 1 ? 0 : face.seal.sharp }
        }
    }
    SealRing { anchors.fill: parent; opacity: face.told; seal: face.seal; look: face.look; place: face.place }

    // ── words ──
    component Words: Text {
        textFormat: Text.PlainText; color: face.look.cText
        font { family: face.look.font; pixelSize: face.sizeNote; weight: Font.Medium; features: { "tnum": 1 } }
    }
    Words {
        anchors.horizontalCenter: parent.horizontalCenter
        y: face.place.cy + face.place.font * 0.43 + face.place.r * 0.06 + (face.place.r * 0.06) * face.seal.fingerShow
        text: face.look.dateText; opacity: face.quiet * (1 - face.seal.fingerShow)
        font.pixelSize: face.sizeBody
    }
    Words {
        anchors.horizontalCenter: parent.horizontalCenter
        y: face.place.cy + face.place.r * 0.46
        text: face.seal.shownText; opacity: face.quiet * face.seal.fingerShow
        font.pixelSize: face.sizeBody
    }
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: face.place.cy + face.place.r + 24
        width: Math.min(parent.width - 48, 640 * face.big)
        spacing: 12
        opacity: face.quiet
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 12
            visible: say.text !== ""
            Stripes { visible: face.bad }
            Words {
                id: say
                z: -1                    // the dark patch stays under the stripes beside it
                Rectangle {              // he comes close when the password is wrong: the words need something dark behind them
                    visible: face.bad && figure.visible && figure.ready
                    z: -1; anchors.centerIn: parent; width: parent.width + 88; height: parent.height + 18; radius: height / 2
                    color: face.look.cBase; opacity: 0.9
                }
                width: Math.min(implicitWidth, 520 * face.big); wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter
                font.pixelSize: face.sizeBody
                color: face.bad ? face.look.cWarn : face.look.cText
                text: face.look.message
                Accessible.role: Accessible.AlertMessage; Accessible.name: text
            }
            Stripes { visible: face.bad }
        }
        Words {     // a question whose answer may be shown
            anchors.horizontalCenter: parent.horizontalCenter
            visible: face.look.pamPrompt !== "" && face.look.pamEcho && text !== ""
            text: face.look.pass
            font { pixelSize: face.sizeTitle; weight: Font.Bold; letterSpacing: 2 }
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property bool can: !face.look.busy && face.look.phase !== "ok" && (face.look.pass !== "" || face.look.pamPrompt !== "")
            visible: can
            width: goText.implicitWidth + 52 * face.big; height: 44 * face.big; radius: height / 2
            color: face.look.cSignal
            Accessible.role: Accessible.Button; Accessible.name: goText.text; Accessible.onPressAction: face.auth.submit()
            Words { id: goText; anchors.centerIn: parent; text: face.look.pamPrompt !== "" ? "Continue" : "Unlock"; color: face.look.cBase; font { pixelSize: face.sizeBody; weight: Font.Bold } }
            MouseArea { anchors.fill: parent; z: 3; cursorShape: Qt.PointingHandCursor; onClicked: face.auth.submit() }
        }
    }
    component Stripes: Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5
        Repeater { model: 4; Rectangle { width: 5; height: 12; color: face.look.cWarn; rotation: 30; antialiasing: true } }
    }

    // ── corners ──
    Column {
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: 28; bottomMargin: 24 }
        opacity: face.quiet
        Words { anchors.right: parent.right; visible: face.look.unread > 0; text: face.look.unread + (face.look.unread === 1 ? " new message" : " new messages") }
        Words { anchors.right: parent.right; text: face.look.battText; color: face.look.cTextSecondary }
    }

    // ── input ──
    HoverHandler { id: stir; onPointChanged: if (hovered) { face.seal.poke(); if (figure.visible) figure.touch(point.position.x, point.position.y) } else figure.away() }
    TextInput {
        id: input
        anchors.fill: parent
        opacity: 0
        enabled: face.typing
        focus: face.typing
        echoMode: TextInput.Password
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
        text: face.look.pass
        onTextChanged: { face.look.pass = text; if (face.look.phase === "bad" && text.length) face.look.phase = "idle" }
        Keys.onPressed: event => { face.seal.poke(); face.look.caps = S.capsFrom(event.text, (event.modifiers & Qt.ShiftModifier) !== 0, face.look.caps); event.accepted = false }
        Keys.onReturnPressed: face.auth.submit()
        Keys.onEnterPressed: face.auth.submit()
        Keys.onEscapePressed: face.look.cancel()
        Component.onCompleted: if (face.typing) forceActiveFocus()
    }
    SealMusic {
        anchors { left: parent.left; bottom: parent.bottom; leftMargin: 16; bottomMargin: 18 }
        look: face.look; size: face.sizeNote
        opacity: face.quiet
    }
}
