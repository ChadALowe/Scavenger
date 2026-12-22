#!/usr/bin/env node
// Runs code inside the game in a hidden Chrome or Edge, for automated tests and screenshots. Needs `npm run dev` running.
//   node tools/play.mjs "pt.measure()"
//   node tools/play.mjs "at(70, 14); await shot('street.png')"
//   node tools/play.mjs --each 2,3,4 "pt.playthrough(N)"      one tab per value of N, at the same time
//   node tools/play.mjs --file test.js                        longer scripts; the last expression is printed
//   node tools/play.mjs "await map('street', 'street.png')"      a whole area as one picture
// Inside: pt = src/playtest.ts, S() = the running scene, at(x, y) = stand on a floor tile, shot(file) = screenshot.
import { spawn } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const args = process.argv.slice(2);
const option = (name, fallback) => { const i = args.indexOf(`--${name}`); return i < 0 ? fallback : args.splice(i, 2)[1]; };
const url = option('url', 'http://localhost:5188/');
const [width, height] = option('size', '1280x720').split('x').map(Number);
const each = option('each', '').split(',').filter(Boolean);
const file = option('file');
const seconds = Number(option('timeout', 110));
const code = file ? readFileSync(file, 'utf8') : args.join(' ');
if (!code) { console.error('Nothing to run. See the top of tools/play.mjs.'); process.exit(2); }

const chrome = [process.env.CHROME, 'C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '/usr/bin/google-chrome', '/usr/bin/chromium'].find(p => p && existsSync(p));
if (!chrome) throw Error('Chrome or Edge not found. Set CHROME to its path.');
const profile = mkdtempSync(join(tmpdir(), 'scavenger-test-')); // a throwaway profile, so nothing touches your own browser
const browser = spawn(chrome, ['--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profile}`, '--no-first-run',
  '--disable-extensions', '--mute-audio', '--hide-scrollbars', '--disable-background-timer-throttling', '--disable-renderer-backgrounding', 'about:blank'], { stdio: 'ignore' });

let ws, id = 0;
const waiting = new Map(), listeners = new Set();
const send = (method, params = {}, sessionId) => new Promise((resolve, reject) => {
  waiting.set(++id, { resolve, reject, method });
  ws.send(JSON.stringify({ id, method, params, sessionId }));
});
async function connect() {
  const port = join(profile, 'DevToolsActivePort');
  for (let i = 0; i < 200 && !(existsSync(port) && readFileSync(port, 'utf8').includes('\n')); i++) await new Promise(r => setTimeout(r, 50));
  const [number, path] = readFileSync(port, 'utf8').trim().split('\n');
  ws = new WebSocket(`ws://127.0.0.1:${number}${path}`);
  await new Promise((resolve, reject) => { ws.onopen = resolve; ws.onerror = reject; });
  ws.onmessage = m => {
    const msg = JSON.parse(m.data), w = waiting.get(msg.id);
    if (w) { waiting.delete(msg.id); if (msg.error) w.reject(Error(`${w.method}: ${msg.error.message}`)); else w.resolve(msg.result); } else for (const l of listeners) l(msg);
  };
}

async function run(N) {
  const { targetId } = await send('Target.createTarget', { url: 'about:blank' });
  const { sessionId } = await send('Target.attachToTarget', { targetId, flatten: true });
  const tab = (method, params) => send(method, params, sessionId);
  const problems = [];
  listeners.add(m => {
    if (m.sessionId !== sessionId) return;
    if (m.method === 'Runtime.exceptionThrown') problems.push(m.params.exceptionDetails.exception?.description ?? m.params.exceptionDetails.text);
    if (m.method === 'Runtime.consoleAPICalled' && m.params.type === 'error') problems.push(m.params.args.map(a => a.value ?? a.description).join(' '));
    if (m.method === 'Network.responseReceived' && m.params.response.status >= 400 && !m.params.response.url.endsWith('favicon.ico')) problems.push(`${m.params.response.status} ${m.params.response.url}`);
    if (m.method === 'Runtime.bindingCalled') void (async () => {
      const { n, name, bytes } = JSON.parse(m.params.payload);
      const { data } = bytes ? { data: bytes } : await tab('Page.captureScreenshot', { format: name.endsWith('.jpg') ? 'jpeg' : 'png', ...(name.endsWith('.jpg') ? { quality: 88 } : {}) });
      writeFileSync(name, Buffer.from(data, 'base64'));
      await tab('Runtime.evaluate', { expression: `__shots[${n}]()` });
    })();
  });
  await Promise.all([tab('Page.enable'), tab('Runtime.enable'), tab('Network.enable'), tab('Runtime.addBinding', { name: '__shot' })]);
  await tab('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: false });
  // The page must not reload when a source file changes half way through a test, nor pause because its window is not in front.
  await tab('Page.addScriptToEvaluateOnNewDocument', { source: 'window.WebSocket = class { addEventListener() {} send() {} close() {} }; window.__shots = []; addEventListener("blur", e => e.stopImmediatePropagation(), true);' });
  await tab('Page.navigate', { url });
  const evaluate = async expression => {
    const { result, exceptionDetails: e } = await tab('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true, replMode: true });
    if (e) throw Error((e.exception?.description ?? e.text) + (problems.length ? '\nEarlier: ' + problems.join('\n') : ''));
    return result.value;
  };
  for (let i = 0; ; i++) {
    if (await evaluate(`!!window.proto?.game.scene.getScene('game')?.player`).catch(() => false)) break;
    if (i === 200) await tab('Page.reload'); // the first load after a code change can be slow or get stuck
    if (i > 600) throw Error('The game did not start.\n' + problems.join('\n'));
    await new Promise(r => setTimeout(r, 50));
  }
  await evaluate(`
    window.pt = await import('/src/playtest.ts');
    window.S = () => proto.game.scene.getScene('game');
    window.at = pt.at;
    window.shot = name => new Promise(r => { __shot(JSON.stringify({ n: __shots.push(r) - 1, name })); });
    window.map = async (area, name, x0, x1) => { const bytes = pt.panorama(area, x0, x1).split(',')[1]; await new Promise(r => { __shot(JSON.stringify({ n: __shots.push(r) - 1, name, bytes })); }); };
    window.N = ${JSON.stringify(isNaN(N) ? N : Number(N)) ?? 'undefined'}; 0`);
  const value = await evaluate(code);
  await send('Target.closeTarget', { targetId });
  return { value, problems };
}

let failed = false;
const timer = setTimeout(() => { console.error(`Stopped after ${seconds} s.`); failed = true; void end(); }, seconds * 1000);
let ending;
const end = () => ending ??= (async () => {
  clearTimeout(timer);
  const gone = new Promise(r => browser.once('exit', r));
  await Promise.race([send('Browser.close').catch(() => {}), new Promise(r => setTimeout(r, 1500))]);
  await Promise.race([gone, new Promise(r => setTimeout(r, 1500))]);
  if (browser.exitCode === null) browser.kill();
  for (let i = 0; i < 20; i++) try { rmSync(profile, { recursive: true, force: true }); break; } catch { await new Promise(r => setTimeout(r, 150)); }
  process.exit(failed ? 1 : 0);
})();
try {
  await connect();
  await Promise.all((each.length ? each : [undefined]).map(async N => {
    try {
      const { value, problems } = await run(N);
      if (value !== undefined) console.log(typeof value === 'string' ? value : JSON.stringify(value));
      if (problems.length) { failed = true; console.error('Errors on the page:\n' + [...new Set(problems)].join('\n')); }
    } catch (e) { failed = true; console.error(`${N ?? ''} ${e.message}`); }
  }));
} catch (e) { failed = true; console.error(e); }
await end();
