import QtQuick
import qs.services

// LyricsRuler — measures words without showing them: the largest size that fits a box, and the narrowest width that keeps
// a wrapped line's number of rows, so that it breaks into even parts and no word is left alone on the last row.
Item {
    id: ruler
    readonly property real leading: 0.88
    visible: false
    Text {
        id: probe
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        lineHeight: ruler.leading
        font { family: Theme.fontDisplay; weight: Font.ExtraBold }
    }
    function _set(text, width, px) { probe.font.pixelSize = px; probe.font.letterSpacing = -px * 0.02; probe.width = width; probe.text = text }
    function even(text, width, px) {
        _set(text, width, px)
        const rows = probe.lineCount
        if (rows < 2 || width < 2) return width
        let lo = width / 2, hi = width
        for (let i = 0; i < 6; i++) {
            const mid = (lo + hi) / 2
            probe.width = mid
            if (probe.lineCount > rows || probe.contentWidth > mid) lo = mid; else hi = mid
        }
        return Math.ceil(hi)
    }
    // { px, w, h }: w and h are the painted size
    function fit(text, width, height, max) {
        let lo = 10, hi = Math.max(11, Math.round(max))
        const fits = px => { _set(text, width, px); return probe.contentHeight <= height && probe.contentWidth <= width }
        if (fits(hi)) lo = hi
        else while (hi - lo > 1) { const mid = (lo + hi) >> 1; if (fits(mid)) lo = mid; else hi = mid }
        const w = even(text, width, lo)
        _set(text, w, lo)
        return { px: lo, w: w, h: Math.ceil(probe.contentHeight) }
    }
}
