// Captures the screenshots used in the product overview from a running web
// build (default http://127.0.0.1:8767). Needs Node 22+ (built-in WebSocket)
// and Google Chrome. Usage:
//   node docs/product-overview/capture_screenshots.mjs [baseUrl]
import { spawn } from 'node:child_process';
import { mkdtempSync, writeFileSync, mkdirSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const base = process.argv[2] ?? 'http://127.0.0.1:8767';
const outDir = join(dirname(fileURLToPath(import.meta.url)), 'img');
mkdirSync(outDir, { recursive: true });

const chrome =
  process.env.CHROME ??
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const port = 9333;

// name, path, width, height, mobile, dark, wait ms
const shots = [
  ['home_wide', '/', 1280, 860, false, false, 12000],
  ['chart_phone', '/detail/chart/3550', 390, 844, true, false, 14000],
  ['chart_wide', '/detail/chart/3550', 1366, 860, false, true, 16000],
];

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const proc = spawn(chrome, [
  '--headless=new',
  '--disable-gpu',
  '--hide-scrollbars',
  '--lang=en-US',
  `--remote-debugging-port=${port}`,
  `--user-data-dir=${mkdtempSync(join(tmpdir(), 'flo-shots-'))}`,
  'about:blank',
]);

async function targetWs() {
  for (let i = 0; i < 50; i++) {
    try {
      const list = await (await fetch(`http://127.0.0.1:${port}/json`)).json();
      const page = list.find((t) => t.type === 'page');
      if (page) return page.webSocketDebuggerUrl;
    } catch {}
    await sleep(200);
  }
  throw new Error('Chrome did not start');
}

const ws = new WebSocket(await targetWs());
await new Promise((r) => ws.addEventListener('open', r, { once: true }));
let seq = 0;
const pending = new Map();
ws.addEventListener('message', (e) => {
  const msg = JSON.parse(e.data);
  if (msg.id && pending.has(msg.id)) {
    pending.get(msg.id)(msg);
    pending.delete(msg.id);
  }
});
const send = (method, params = {}) =>
  new Promise((resolve) => {
    const id = ++seq;
    pending.set(id, resolve);
    ws.send(JSON.stringify({ id, method, params }));
  });

await send('Page.enable');
// English UI regardless of the machine locale (navigator.languages).
await send('Emulation.setLocaleOverride', { locale: 'en-US' });
const { result: version } = await send('Browser.getVersion');
await send('Network.setUserAgentOverride', {
  userAgent: version.userAgent.replace('HeadlessChrome', 'Chrome'),
  acceptLanguage: 'en-US,en',
});
for (const [name, path, width, height, mobile, dark, wait] of shots) {
  await send('Emulation.setDeviceMetricsOverride', {
    width,
    height,
    deviceScaleFactor: 2,
    mobile,
  });
  await send('Emulation.setEmulatedMedia', {
    features: [{ name: 'prefers-color-scheme', value: dark ? 'dark' : 'light' }],
  });
  await send('Page.navigate', { url: 'about:blank' });
  await sleep(300);
  await send('Page.navigate', { url: base + path });
  await sleep(wait);
  const res = await send('Page.captureScreenshot', { format: 'png' });
  writeFileSync(join(outDir, `${name}.png`), Buffer.from(res.result.data, 'base64'));
  console.log(`${name}.png ${width}x${height}`);
}
ws.close();
proc.kill();
