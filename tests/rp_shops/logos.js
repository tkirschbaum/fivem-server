// Zeichnet die Ladenlogos (eigene Entwürfe): node logos.js <Zielordner>
const pp = require('puppeteer-core'); const OUT = process.argv[2];
const t = (s, x, y, size, fill, extra = '') => `<text x="${x}" y="${y}" font-size="${size}" font-weight="900" text-anchor="middle" fill="${fill}" ${extra}>${s}</text>`;
const bar = (fill, y = 0, h = 80, r = 10) => `<rect x="2" y="${y + 2}" width="116" height="${h - 4}" rx="${r}" fill="${fill}"/>`;
const fit = (w) => `textLength="${w}" lengthAdjust="spacingAndGlyphs"`;
const L = {
  // 247.webp ist das Bild von Tobias und wird hier nicht gezeichnet
  ltd: `${bar('#c8242f')}<rect x="2" y="54" width="116" height="24" fill="#fff"/>${t('LTD', 60, 46, 44, '#fff', fit(88) + ' font-style="italic"')}${t('TANKSTELLE', 60, 72, 14, '#1d3f8f', fit(100))}`,
  rob: `${bar('#5b1f2b')}<rect x="7" y="7" width="106" height="66" rx="6" fill="none" stroke="#e6b65c" stroke-width="2"/>${t('ROBS', 60, 44, 34, '#f3d28b', fit(84) + ' font-family="DejaVu Serif,serif"')}${t('GETRÄNKEMARKT', 60, 63, 11, '#f3d28b', fit(90))}`,
  apotheke: `${bar('#f4f7f5')}<path d="M50 8h20v14h14v20H70v14H50V42H36V22h14z" fill="#1f9d57"/>${t('APOTHEKE', 60, 72, 13, '#14683a', fit(92))}`,
  baumarkt: `${bar('#f2b21b')}<path d="M34 12h38l12 12-8 2-6-4h-6v32H54V22H34z" fill="#1c1f24"/>${t('BAUMARKT', 60, 71, 14, '#1c1f24', fit(98))}`,
  youtool: `${bar('#e4661b')}${t('YOU', 60, 37, 32, '#fff', fit(78))}<rect x="2" y="43" width="116" height="35" fill="#1c1f24"/>${t('TOOL', 60, 71, 30, '#fff', fit(90))}`,
  ammu: `${bar('#14171c')}<rect x="5" y="5" width="110" height="70" rx="7" fill="none" stroke="#d6322e" stroke-width="3"/>${t('AMMU', 60, 38, 28, '#fff', fit(90))}${t('NATION', 60, 65, 24, '#d6322e', fit(90))}`,
};
(async () => { const b = await pp.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'], headless: true }); const p = await b.newPage(); await p.setViewport({ width: 120, height: 80, deviceScaleFactor: 3 });
  for (const k in L) { await p.setContent(`<body style="margin:0"><svg width="120" height="80" viewBox="0 0 120 80" font-family="Inter,'Liberation Sans','DejaVu Sans',sans-serif" style="display:block">${L[k]}</svg>`); await p.screenshot({ path: `${OUT}/${k}.webp`, type: 'webp', quality: 92, omitBackground: true }); } await b.close(); })();
