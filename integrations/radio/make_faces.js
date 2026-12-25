// Prints the hosts' portraits (web/hosts.js) as dots, for remote controls that have no page to draw them on. Run after
// changing hosts.js:  node make_faces.js      Needs Playwright. Writes systemma_fm/player/faces.json.
// One character per dot, row by row: 0 to f is the size of a light dot, g to n a dot in the second ink (the lit edge).
const { chromium } = require('playwright'), fs = require('fs'), D = __dirname + '/systemma_fm/';
(async () => {
  const b = await chromium.launch(), p = await b.newPage(); p.on('pageerror', e => { console.error(e); process.exit(1) });
  await p.addScriptTag({ content: fs.readFileSync(D + 'web/hosts.js', 'utf8') + ';window.HOSTS=HOSTS' });
  const faces = await p.evaluate(() => {
    const W = 56, H = 50, N = 640, out = {}, c = document.createElement('canvas'); c.width = c.height = N; const g = c.getContext('2d', { willReadFrequently: true });
    const h = (x, y) => { const v = Math.sin(x * 127.1 + y * 311.7) * 43758.5453; return v - Math.floor(v) };
    for (const id in HOSTS) out[id] = [0, .5, 1].map(m => {
      g.setTransform(.64, 0, 0, .64, 0, 0); g.fillStyle = '#000'; g.fillRect(0, 0, 1000, 1000); HOSTS[id](g, 1, m, Array(12).fill(.4)); const d = g.getImageData(0, 0, N, N).data;
      const at = (u, v) => { let x = 0, y = 0, n = 0; for (let j = -4; j <= 4; j += 2) for (let i = -4; i <= 4; i += 2) { const X = Math.round(u * N + i), Y = Math.round(v * N + j); n++; if (X < 0 || Y < 0 || X >= N || Y >= N) continue; const q = (Y * N + X) * 4; x += d[q]; y += d[q + 1] } return [x / n / 255, y / n / 255] };
      let s = ''; for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) { const u = (i + .5) / W, v = (j + .5) / W, [x, y] = at(u, v), body = Math.min(1, (x + y) * 1.7), r = Math.hypot(u - .36, (v - .3) * .8), pool = Math.max(0, Math.min(1, 1.35 - r * 1.05));
        const lite = (y * (1 - x * .72)) ** 1.2 * (.15 + 1.0 * pool * pool), e = at(u + .022, v + .004), rim = Math.max(0, body - Math.min(1, (e[0] + e[1]) * 1.7)), l = Math.round(Math.min(1, lite * 1.08) * 15);
        s += rim > .3 && l < 6 ? 'ghijklmn'[Math.min(7, Math.floor(rim * 8))] : l.toString(16) } return s });
    return { w: W, h: H, hosts: out } });
  fs.writeFileSync(D + 'player/faces.json', JSON.stringify(faces)); await b.close();
  // a sheet to look at
  if (process.argv[2]) { const b = await chromium.launch(), p = await b.newPage({ viewport: { width: 4 * 232, height: 4 * 208 } }); await p.setContent('<body style="margin:0;background:#0b0d10"><canvas width=928 height=832>');
    await p.evaluate(F => { const g = document.querySelector('canvas').getContext('2d'); Object.entries(F.hosts).forEach(([k, fr], n) => [0, 2].forEach((q, z) => { const X = n % 4 * 232, Y = (Math.floor(n / 4) * 2 + z) * 208; [...fr[q]].forEach((ch, i) => { const v = parseInt(ch, 36), rim = v > 15; if (!v) return; g.fillStyle = rim ? '#8a9099' : '#e8eaed'; const r = Math.sqrt(rim ? (v - 15) / 8 : v / 15) * 2.75; g.beginPath(); g.arc(X + i % F.w * 4 + 2, Y + Math.floor(i / F.w) * 4 + 2, r, 0, 6.3); g.fill() }) })) }, faces);
    await p.screenshot({ path: process.argv[2] }); await b.close() }
})();
