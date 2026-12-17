// Renders the 3D truck (truck.js) into the map marker's sprite sheet.
//   cd tool/truck_marker && npm install && npm run render
// Needs Google Chrome and cwebp (brew install webp). `npm run render -- --preview` also writes
// preview.png, large views of the model for checking a change.
// Keep SHEET and PITCHES in step with TruckSprite in lib/features/track/markers.dart.
import { execFileSync } from 'node:child_process';
import { createServer } from 'node:http';
import { readFile, writeFile, rm } from 'node:fs/promises';
import { extname, join, dirname, normalize } from 'node:path';
import { fileURLToPath } from 'node:url';
import puppeteer from 'puppeteer-core';

const SHEET = { frames: 48, cols: 8, cell: 224, span: 10.8 };
// One sheet per lean of the map's camera, in degrees from straight down: flat, 3D, drive view.
const PITCHES = [0, 40, 55];

const here = dirname(fileURLToPath(import.meta.url));
const out = (pitch) => join(here, `../../assets/illustrations/truck_marker_${pitch}.webp`);
const chrome = process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const types = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript' };

const server = createServer(async (req, res) => {
  let body;
  try {
    const path = normalize(join(here, decodeURIComponent(new URL(req.url, 'http://x').pathname)));
    if (!path.startsWith(here)) throw new Error('outside');
    body = await readFile(path);
    res.writeHead(200, { 'content-type': types[extname(path)] ?? 'application/octet-stream' });
  } catch {
    res.writeHead(404);
  }
  res.end(body);
});
await new Promise((ok) => server.listen(0, '127.0.0.1', ok));

const browser = await puppeteer.launch({
  executablePath: chrome,
  headless: true,
  args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--enable-unsafe-swiftshader'],
});
try {
  const page = await browser.newPage();
  page.on('pageerror', (e) => console.error('[page error]', e.message));
  await page.goto(`http://127.0.0.1:${server.address().port}/render.html`);
  await page.waitForFunction('window.ready === true', { timeout: 30000 });
  const png = async (fn, arg) =>
    Buffer.from((await page.evaluate(`${fn}(${JSON.stringify(arg)})`)).split(',')[1], 'base64');

  if (process.argv.includes('--preview')) {
    const views = [
      { azimuth: 35, elevation: 18, heading: 90 },
      { azimuth: 215, elevation: 22, heading: 90 },
      { azimuth: 0, elevation: 55, heading: 60, perspective: false },
      { azimuth: 0, elevation: 55, heading: 330, perspective: false },
    ];
    const files = [];
    for (const [i, v] of views.entries()) {
      files.push(join(here, `.view${i}.png`));
      await writeFile(files[i], await png('renderPreview', { size: 900, span: 10.8, ...v }));
    }
    const [a, b, c, d] = files;
    execFileSync('magick', ['(', a, b, '+append', ')', '(', c, d, '+append', ')', '-append', '-background', '#d8d4cc', '-alpha', 'remove', join(here, 'preview.png')]);
    await Promise.all(files.map((f) => rm(f)));
    console.log('Wrote preview.png');
  }

  const tmp = join(here, '.sheet.png');
  for (const pitch of PITCHES) {
    // Straight down is drawn a hair off vertical, so the camera still knows which way is up.
    await writeFile(tmp, await png('renderSheet', { ...SHEET, elevation: Math.min(90 - pitch, 89.9) }));
    execFileSync('cwebp', ['-quiet', '-q', '90', '-alpha_q', '100', '-m', '6', '-exact', tmp, '-o', out(pitch)]);
    console.log(`Wrote ${out(pitch)}`);
  }
  await rm(tmp);
} finally {
  await browser.close();
  server.close();
}
