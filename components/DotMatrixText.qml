import QtQuick
import qs.services

// DotMatrixText — crisp 5x7 CMF/Nothing-inspired hardware dot-matrix typography renderer.
// Repaints strictly on text/color/size property changes (zero continuous animation or idle burn).
Item {
    id: root

    property string text: "00:00"
    property real dotSize: 3.0
    property real dotGap: 1.8
    property real charGap: 4.5
    property color color: Theme.text
    property color offColor: Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.16)
    property bool showOffDots: false

    readonly property real pitch: dotSize + dotGap
    readonly property int charCount: Math.max(1, text.length)
    readonly property real glyphW: 5 * dotSize + 4 * dotGap
    readonly property real glyphH: 7 * dotSize + 6 * dotGap

    readonly property var _glyphs: ({
        "0": ["01110","10001","10011","10101","11001","10001","01110"],
        "1": ["00100","01100","00100","00100","00100","00100","01110"],
        "2": ["01110","10001","00001","00110","01000","10000","11111"],
        "3": ["11110","00001","00001","01110","00001","00001","11110"],
        "4": ["00010","00110","01010","10010","11111","00010","00010"],
        "5": ["11111","10000","11110","00001","00001","10001","01110"],
        "6": ["01110","10000","11110","10001","10001","10001","01110"],
        "7": ["11111","00001","00010","00100","01000","01000","01000"],
        "8": ["01110","10001","10001","01110","10001","10001","01110"],
        "9": ["01110","10001","10001","01111","00001","00010","01100"],
        ":": ["000","010","010","000","010","010","000"],
        ".": ["000","000","000","000","000","010","010"],
        "-": ["00000","00000","00000","11111","00000","00000","00000"],
        "+": ["00000","00100","00100","11111","00100","00100","00000"],
        "/": ["00001","00010","00100","00100","01000","10000","00000"],
        "|": ["010","010","010","010","010","010","010"],
        "°": ["010","101","010","000","000","000","000"],
        "%": ["11001","11010","00100","00100","01011","10011","00000"],
        " ": ["000","000","000","000","000","000","000"],
        "A": ["01110","10001","10001","11111","10001","10001","10001"],
        "B": ["11110","10001","10001","11110","10001","10001","11110"],
        "C": ["01110","10001","10000","10000","10000","10001","01110"],
        "D": ["11110","10001","10001","10001","10001","10001","11110"],
        "E": ["11111","10000","10000","11110","10000","10000","11111"],
        "F": ["11111","10000","10000","11110","10000","10000","10000"],
        "G": ["01110","10001","10000","10111","10001","10001","01110"],
        "H": ["10001","10001","10001","11111","10001","10001","10001"],
        "I": ["01110","00100","00100","00100","00100","00100","01110"],
        "J": ["00111","00010","00010","00010","10010","10010","01100"],
        "K": ["10001","10010","10100","11000","10100","10010","10001"],
        "L": ["10000","10000","10000","10000","10000","10000","11111"],
        "M": ["10001","11011","10101","10101","10001","10001","10001"],
        "N": ["10001","11001","10101","10011","10001","10001","10001"],
        "O": ["01110","10001","10001","10001","10001","10001","01110"],
        "P": ["11110","10001","10001","11110","10000","10000","10000"],
        "Q": ["01110","10001","10001","10001","10101","10010","01101"],
        "R": ["11110","10001","10001","11110","10100","10010","10001"],
        "S": ["01111","10000","10000","01110","00001","00001","11110"],
        "T": ["11111","00100","00100","00100","00100","00100","00100"],
        "U": ["10001","10001","10001","10001","10001","10001","01110"],
        "V": ["10001","10001","10001","10001","10001","01010","00100"],
        "W": ["10001","10001","10001","10101","10101","11011","10001"],
        "X": ["10001","10001","01010","00100","01010","10001","10001"],
        "Y": ["10001","10001","01010","00100","00100","00100","00100"],
        "Z": ["11111","00001","00010","00100","01000","10000","11111"]
    })

    function _totalWidth() {
        const s = String(text || "").toUpperCase()
        if (s.length === 0) return 0
        let w = 0
        for (let i = 0; i < s.length; i++) {
            const g = _glyphs[s[i]] || _glyphs[" "]
            const cols = g[0].length
            w += cols * dotSize + Math.max(0, cols - 1) * dotGap
            if (i < s.length - 1) w += charGap
        }
        return Math.ceil(w)
    }

    implicitWidth: _totalWidth()
    implicitHeight: Math.ceil(glyphH)

    onTextChanged: dotCanvas.requestPaint()
    onColorChanged: dotCanvas.requestPaint()
    onOffColorChanged: dotCanvas.requestPaint()
    onDotSizeChanged: dotCanvas.requestPaint()
    onDotGapChanged: dotCanvas.requestPaint()
    onShowOffDotsChanged: dotCanvas.requestPaint()

    Canvas {
        id: dotCanvas
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.clearRect(0, 0, width, height)
            const s = String(root.text || "").toUpperCase()
            if (!s.length) return
            const r = root.dotSize * 0.5
            const p = root.pitch
            let xOff = 0
            for (let ci = 0; ci < s.length; ci++) {
                const g = root._glyphs[s[ci]] || root._glyphs[" "]
                const cols = g[0].length
                for (let row = 0; row < 7; row++) {
                    const line = g[row]
                    for (let col = 0; col < cols; col++) {
                        const on = line[col] === "1"
                        if (!on && !root.showOffDots) continue
                        ctx.beginPath()
                        ctx.arc(xOff + col * p + r, row * p + r, r, 0, Math.PI * 2)
                        ctx.fillStyle = on ? String(root.color) : String(root.offColor)
                        ctx.fill()
                    }
                }
                xOff += cols * root.dotSize + Math.max(0, cols - 1) * root.dotGap + root.charGap
            }
        }
    }
}
