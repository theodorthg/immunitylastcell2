// End-to-End-Eingabetest im echten Browser (Chrome/Edge, DevTools-Protokoll):
// schickt ECHTE Browser-Tastenereignisse an den Web-Build und prüft über den
// Messmodus (?perf), dass jeder Druck bei der Spielfigur ankommt.
//   node tools/serve_web.js 8061   (zweites Terminal)
//   node tools/browser_input_check.js
const { spawn } = require('child_process');
const fs = require('fs'); const os = require('os'); const path = require('path');
const exe = ['C:/Program Files/Google/Chrome/Application/chrome.exe',
  'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', '/usr/bin/google-chrome', '/usr/bin/chromium']
  .find(p => fs.existsSync(p));
const port = 9334;
const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'ic2input-'));
const br = spawn(exe, [`--remote-debugging-port=${port}`, `--user-data-dir=${profile}`, '--no-first-run',
  '--window-size=1296,800', '--disable-background-timer-throttling', '--disable-renderer-backgrounding',
  '--disable-backgrounding-occluded-windows', 'http://localhost:8061/?perf&room=1'], { stdio: 'ignore' });
const sleep = ms => new Promise(r => setTimeout(r, ms));
let id = 10;
(async () => {
  let t;
  for (let i = 0; i < 40 && !t; i++) {
    await sleep(500);
    try { t = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(x => x.type === 'page' && x.url.includes('8061')); } catch (e) {}
  }
  const ws = new WebSocket(t.webSocketDebuggerUrl);
  const lines = [];
  ws.onmessage = ev => { const m = JSON.parse(ev.data);
    if (m.method === 'Runtime.consoleAPICalled') lines.push(m.params.args.map(a => a.value ?? '').join(' ')); };
  await new Promise(r => ws.onopen = r);
  const send = (method, params) => ws.send(JSON.stringify({ id: id++, method, params }));
  send('Runtime.enable', {});
  await sleep(9000);                       // laden, Raum aufbauen
  // Fokus auf das Spiel (Klick ins Bild)
  for (const type of ['mousePressed', 'mouseReleased'])
    send('Input.dispatchMouseEvent', { type, x: 640, y: 300, button: 'left', clickCount: 1 });
  await sleep(800);
  const key = (type, code, k, vk) => send('Input.dispatchKeyEvent', { type, code, key: k, windowsVirtualKeyCode: vk, nativeVirtualKeyCode: vk });
  const state = () => { const l = lines.filter(x => x.includes('Spieler')).pop() || '';
    const m = /x=(-?\d+) Zustand=(\w+) Drücke=(\d+)/.exec(l); return m ? { x: +m[1], st: m[2], n: +m[3] } : null; };
  await sleep(1200);
  const s0 = state();
  key('keyDown', 'KeyD', 'd', 68); await sleep(1000); key('keyUp', 'KeyD', 'd', 68);
  await sleep(300);
  // 20 sehr kurze Drücke: keyDown und keyUp direkt hintereinander (kürzer als ein Frame)
  const taps = 20;
  for (let i = 0; i < taps; i++) {
    const [code, k, vk] = i % 2 ? ['KeyL', 'l', 76] : ['KeyJ', 'j', 74];
    key('keyDown', code, k, vk); key('keyUp', code, k, vk);
    await sleep(120 + (i % 3) * 90);
  }
  await sleep(2500);
  const s1 = state();
  ws.close(); br.kill();
  console.log('vorher ', s0, '\nnachher', s1);
  // Mausklick oben zählt als Angriff (1 Druck)
  const got = s1.n - s0.n;
  const ok = s1.x - s0.x > 150 && got >= taps;
  console.log(`Gelaufen: ${s1.x - s0.x} px · angekommene Drücke: ${got} von ${taps} gesendeten (+ evtl. 1 Fokus-Klick)`);
  console.log(ok ? 'ERGEBNIS: bestanden' : 'ERGEBNIS: FEHLER');
  try { fs.rmSync(profile, { recursive: true, force: true }); } catch (e) {}
  process.exit(ok ? 0 : 1);
})();
