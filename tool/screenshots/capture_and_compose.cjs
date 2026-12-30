const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const BASE_URL = process.argv[2] || 'http://127.0.0.1:8099';
const OUT_ROOT = process.argv[3] || path.resolve(__dirname, '../../store_assets');

const SLIDES = [
  {
    key: 'home',
    file: '01_home.png',
    eyebrow: 'QUIET PERSONAL LIBRARY',
    title: '静かな個人書庫を、手元に。',
    sub: '今月の読了数も、いま読んでいる本もひと目で',
  },
  {
    key: 'calendar',
    file: '02_calendar.png',
    eyebrow: 'READING CALENDAR',
    title: '読了した本が並ぶ、書影カレンダー。',
    sub: '月別・年別で、読書の記憶を静かにふり返る',
  },
  {
    key: 'bookshelf',
    file: '03_bookshelf.png',
    eyebrow: 'MY LIBRARY',
    title: '読みたい・積読・読書中・読了を整理。',
    sub: '検索・並び替え・再読バッジで蔵書を見やすく',
  },
  {
    key: 'detail',
    file: '04_detail.png',
    eyebrow: 'READING TIMELINE',
    title: '再読のあゆみも、ひとことメモも。',
    sub: '開始日から読了日まで、何度読んでも記録できる',
  },
  {
    key: 'settings',
    file: '05_settings.png',
    eyebrow: 'LOCAL & CSV BACKUP',
    title: '広告なし。CSVでいつでも手元に保存。',
    sub: 'アカウント不要・端末内完結でずっと安心',
  },
];

const TARGETS = [
  { dir: '6.7-inch', w: 1290, h: 2796, source: 'phone' },
  { dir: '6.5-inch', w: 1284, h: 2778, source: 'phone' },
  { dir: 'ipad-13inch', w: 2048, h: 2732, source: 'ipad' },
];

function buildComposeHtml({ target, slide, imgDataUri }) {
  const isPhone = target.source === 'phone';
  const headH = isPhone ? Math.round(target.h * 0.19) : Math.round(target.h * 0.19);
  const availH = target.h - headH - (isPhone ? 90 : 100);
  const aspect = isPhone ? 430 / 932 : 1024 / 1366;
  let screenH = availH;
  let screenW = Math.round(screenH * aspect);
  const maxW = isPhone ? Math.round(target.w * 0.80) : Math.round(target.w * 0.80);
  if (screenW > maxW) {
    screenW = maxW;
    screenH = Math.round(screenW / aspect);
  }
  const bezel = isPhone ? 22 : 28;
  const outerR = isPhone ? 88 : 54;
  const innerR = isPhone ? 68 : 32;
  const titleSize = isPhone ? 68 : 88;
  const subSize = isPhone ? 36 : 44;
  const eyeSize = isPhone ? 22 : 26;

  return `<!doctype html>
<html lang="ja">
<head>
<meta charset="utf-8">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Noto+Sans+JP:wght@500;700&family=Noto+Serif+JP:wght@600;700&display=swap" rel="stylesheet">
<style>
  * { margin: 0; padding: 0; box-sizing: border-box; }
  html, body {
    width: ${target.w}px;
    height: ${target.h}px;
    background: #F3F0E8;
    overflow: hidden;
    font-family: 'Noto Sans JP', 'Noto Sans CJK JP', sans-serif;
    -webkit-font-smoothing: antialiased;
  }
  .top-rule {
    position: absolute;
    top: 0; left: 0; right: 0;
    height: 10px;
    background: #294B40;
  }
  .head {
    position: absolute;
    top: 26px; left: 0; right: 0;
    height: ${headH - 26}px;
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    padding: 0 72px;
    text-align: center;
  }
  .eyebrow {
    font-size: ${eyeSize}px;
    font-weight: 700;
    color: #B75B3D;
    letter-spacing: 0.22em;
    margin-bottom: 18px;
  }
  .title {
    font-family: 'Noto Serif JP', 'Noto Serif CJK JP', serif;
    font-size: ${titleSize}px;
    font-weight: 700;
    color: #24231F;
    line-height: 1.25;
    letter-spacing: -0.01em;
    word-break: keep-all;
  }
  .sub {
    margin-top: 20px;
    font-size: ${subSize}px;
    font-weight: 500;
    color: #767168;
    line-height: 1.4;
  }
  .frame-wrap {
    position: absolute;
    top: ${headH}px;
    left: 0; right: 0;
    display: flex;
    justify-content: center;
  }
  .device {
    width: ${screenW + bezel * 2}px;
    height: ${screenH + bezel * 2}px;
    background: #1C1B18;
    border-radius: ${outerR}px;
    padding: ${bezel}px;
    border: 2px solid #D9D4C8;
    box-shadow: 0 28px 60px rgba(36, 35, 31, 0.14);
  }
  .screen {
    position: relative;
    width: ${screenW}px;
    height: ${screenH}px;
    border-radius: ${innerR}px;
    overflow: hidden;
    background: #F3F0E8;
  }
  .screen img {
    width: 100%;
    height: 100%;
    display: block;
    object-fit: cover;
  }
  .island {
    position: absolute;
    top: 20px; left: 50%;
    transform: translateX(-50%);
    width: 240px; height: 58px;
    background: #1C1B18;
    border-radius: 30px;
  }
</style>
</head>
<body>
  <div class="top-rule"></div>
  <div class="head">
    <div class="eyebrow">${slide.eyebrow}</div>
    <div class="title">${slide.title}</div>
    <div class="sub">${slide.sub}</div>
  </div>
  <div class="frame-wrap">
    <div class="device">
      <div class="screen">
        <img src="${imgDataUri}" alt="">
        ${isPhone ? '<div class="island"></div>' : ''}
      </div>
    </div>
  </div>
</body>
</html>`;
}

async function captureScreen(browser, { width, height, dsf, screen, outPath }) {
  const context = await browser.newContext({
    locale: 'ja-JP',
    viewport: { width, height },
    deviceScaleFactor: dsf,
    reducedMotion: 'reduce',
  });
  const page = await context.newPage();
  page.on('pageerror', (err) => console.error(`PAGEERROR[${screen}]:`, err.message));
  await page.goto(`${BASE_URL}/?screen=${encodeURIComponent(screen)}`, {
    waitUntil: 'domcontentloaded',
    timeout: 60000,
  });
  await page.waitForSelector('flutter-view, flt-glass-pane, canvas', { timeout: 60000 });
  await page.evaluate(() => document.fonts.ready);
  // Allow Flutter Web CanvasKit + animations/bottom sheets to finish settling.
  await page.waitForTimeout(4500);
  await page.screenshot({ path: outPath, omitBackground: false });
  await context.close();
  console.log(`Captured ${screen} (${width * dsf}x${height * dsf}) -> ${outPath}`);
}

async function main() {
  const rawPhone = path.join(OUT_ROOT, 'raw', 'phone');
  const rawIpad = path.join(OUT_ROOT, 'raw', 'ipad');
  const iapDir = path.join(OUT_ROOT, 'iap_review');
  fs.mkdirSync(rawPhone, { recursive: true });
  fs.mkdirSync(rawIpad, { recursive: true });
  fs.mkdirSync(iapDir, { recursive: true });
  for (const t of TARGETS) {
    fs.mkdirSync(path.join(OUT_ROOT, t.dir), { recursive: true });
  }

  const browser = await chromium.launch({
    headless: true,
    args: ['--no-sandbox', '--disable-setuid-sandbox', '--use-gl=angle', '--use-angle=swiftshader'],
  });

  try {
    // Capture phone screens + Plus IAP review screenshot.
    for (const key of [...SLIDES.map((s) => s.key), 'plus']) {
      const outPath =
        key === 'plus'
          ? path.join(iapDir, 'plus_sheet.png')
          : path.join(rawPhone, `${key}.png`);
      await captureScreen(browser, {
        width: 430,
        height: 932,
        dsf: 3,
        screen: key,
        outPath,
      });
    }

    // Capture iPad screens.
    for (const slide of SLIDES) {
      await captureScreen(browser, {
        width: 1024,
        height: 1366,
        dsf: 2,
        screen: slide.key,
        outPath: path.join(rawIpad, `${slide.key}.png`),
      });
    }

    // Compose editorial Warm Paper store screenshots.
    for (const target of TARGETS) {
      for (const slide of SLIDES) {
        const srcPath = path.join(
          target.source === 'phone' ? rawPhone : rawIpad,
          `${slide.key}.png`,
        );
        const b64 = fs.readFileSync(srcPath).toString('base64');
        const page = await browser.newPage({
          viewport: { width: target.w, height: target.h },
          deviceScaleFactor: 1,
        });
        await page.setContent(
          buildComposeHtml({
            target,
            slide,
            imgDataUri: `data:image/png;base64,${b64}`,
          }),
          { waitUntil: 'networkidle', timeout: 60000 },
        );
        await page.evaluate(() => document.fonts.ready);
        await page.waitForTimeout(800);
        const outPath = path.join(OUT_ROOT, target.dir, slide.file);
        await page.screenshot({ path: outPath, omitBackground: false });
        await page.close();
        console.log(`Composed ${target.dir}/${slide.file}`);
      }
    }
  } finally {
    await browser.close();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
