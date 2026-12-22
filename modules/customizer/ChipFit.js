.pragma library
// ChipFit — how many grid columns a strip of chips gets. One row while every caption fits in it; otherwise the most
// equal columns whose widest chip still fits, preferring evenly filled rows. `cell` is the equal column width, or 0 when
// the chips only fit in one row at their own widths.
//   widths: what each chip needs; avail: strip width; gap: column spacing
function fit(widths, avail, gap) {
    var n = widths.length
    if (n < 1 || !(avail > 0)) return { columns: Math.max(1, n), cell: 0 }
    var sum = gap * (n - 1), widest = 0
    for (var i = 0; i < n; i++) { sum += widths[i]; widest = Math.max(widest, widths[i]) }
    var most = Math.max(1, Math.min(n, Math.floor((avail + gap) / (widest + gap))))
    if (most < n && sum <= avail) return { columns: n, cell: 0 }
    var cols = Math.ceil(n / Math.ceil(n / most))
    return { columns: cols, cell: Math.floor((avail + gap) / cols - gap) }
}
