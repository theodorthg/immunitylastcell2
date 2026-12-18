// Misst die Bildrate des Web-Exports in einem echten Browser (Edge/Chrome)
// über das DevTools-Protokoll – ohne zusätzliche npm-Pakete (Node >= 22).
//
//   node tools/serve_web.js 8061            (in einem zweiten Terminal)
//   node tools/browser_perf.js [raum] [sekunden] [browser.exe]
//
// Startet den Browser mit eigenem Profil, öffnet index.html?perf&room=N
// (Messmodus von scripts/ui/perf_overlay.gd) und sammelt die "[perf]"-Zeilen
// aus der Konsole. Hintergrund-Drosselung ist abgeschaltet, damit ein
// verdecktes Fenster die Messung nicht verfälscht.
const { spawn } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const room = Number(process.argv[2] || 9);
const seconds = Number(process.argv[3] || 25);
const candidates = [process.argv[4],
  'C:/Program Files/Google/Chrome/Application/chrome.exe',
  'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
  '/usr/bin/google-chrome', '/usr/bin/chromium'].filter(Boolean);
const exe = candidates.find(p => fs.existsSync(p));
if (!exe) { console.error('Kein Chrome/Edge gefunden'); process.exit(2); }
const port = 9333;
const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'ic2perf-'));
const off = process.env.PERF_OFF ? `&off=${process.env.PERF_OFF}` : '';
const url = `http://localhost:8061/?perf&room=${room}${off}`;
const br = spawn(exe, [`--remote-debugging-port=${port}`, `--user-data-dir=${profile}`,
  '--no-first-run', '--no-default-browser-check', '--window-size=1296,800',
  '--disable-background-timer-throttling', '--disable-renderer-backgrounding',
  '--disable-backgrounding-occluded-windows', url], { stdio: 'ignore' });

const sleep = ms => new Promise(r => setTimeout(r, ms));
(async () => {
  let target;
  for (let i = 0; i < 40 && !target; i++) {
    await sleep(500);
    try {
      const list = await (await fetch(`http://127.0.0.1:${port}/json`)).json();
      target = list.find(t => t.type === 'page' && t.url.includes('8061'));
    } catch (e) { /* Browser startet noch */ }
  }
  if (!target) { console.error('Keine Verbindung zum Browser'); br.kill(); process.exit(3); }
  const ws = new WebSocket(target.webSocketDebuggerUrl);
  const lines = [];
  ws.onmessage = ev => {
    const m = JSON.parse(ev.data);
    if (m.method === 'Runtime.consoleAPICalled') {
      const text = m.params.args.map(a => a.value ?? a.description ?? '').join(' ');
      if (text.includes('[perf]') || text.includes('OpenGL')) { lines.push(text); console.log(text); }
    }
  };
  await new Promise(r => ws.onopen = r);
  ws.send(JSON.stringify({ id: 1, method: 'Runtime.enable' }));
  await sleep(seconds * 1000);
  const expr = "(()=>{const g=document.createElement('canvas').getContext('webgl2');" +
    "const d=g&&g.getExtension('WEBGL_debug_renderer_info');return d?g.getParameter(d.UNMASKED_RENDERER_WEBGL):'?'})()";
  ws.send(JSON.stringify({ id: 2, method: 'Runtime.evaluate', params: { expression: expr, returnByValue: true } }));
  const gpu = await new Promise(r => {
    const old = ws.onmessage;
    ws.onmessage = ev => { const m = JSON.parse(ev.data); if (m.id === 2) r(m.result.result.value); else old(ev); };
  });
  console.log('WebGL-Renderer:', gpu);
  ws.send(JSON.stringify({ id: 3, method: 'Page.captureScreenshot', params: { format: 'png' } }));
  const shot = await new Promise(r => {
    const old = ws.onmessage;
    ws.onmessage = ev => { const m = JSON.parse(ev.data); if (m.id === 3) r(m.result && m.result.data); else old(ev); };
  });
  if (shot) {
    const out = path.join(__dirname, '..', 'build', `perf_raum${room}.png`);
    fs.writeFileSync(out, Buffer.from(shot, 'base64'));
    console.log('Bildschirmfoto:', out);
  }
  ws.close();
  br.kill();
  // Auswertung: die ersten 5 Sekunden (Laden/Shader) auslassen
  const fps = lines.map(l => /FPS (\d+)/.exec(l)).filter(Boolean).map(m => Number(m[1])).slice(5);
  const mx = lines.map(l => /max ([\d.]+)/.exec(l)).filter(Boolean).map(m => Number(m[1])).slice(5);
  if (fps.length) {
    const avg = fps.reduce((a, b) => a + b, 0) / fps.length;
    console.log(`\nRaum ${room}: FPS Mittel ${avg.toFixed(1)}, min ${Math.min(...fps)}, ` +
      `schlechtester Frame ${Math.max(...mx).toFixed(1)} ms (über ${fps.length} s)`);
  }
  try { fs.rmSync(profile, { recursive: true, force: true }); } catch (e) { /* gesperrt */ }
})();
