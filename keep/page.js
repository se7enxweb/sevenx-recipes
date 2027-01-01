// page.js <base> <file with the ids> <picture folder>: what a visitor sees of each text
const { chromium } = require('playwright'), fs = require('fs');
(async () => {
  const [base, file, out] = process.argv.slice(2), ids = JSON.parse(fs.readFileSync(file)), b = await chromium.launch(); fs.mkdirSync(out, { recursive: true }); const p = await b.newPage({ viewport: { width: 1200, height: 900 } });
  for (const [n, id] of Object.entries(ids)) { if (/one letter/.test(n)) continue; const r = await p.goto(`${base}/view/content/${id}/full/1`, { waitUntil: 'load' }); const s = await p.evaluate(() => { const e = [...document.querySelectorAll('li')].filter(x => /Next item/.test(x.textContent)).map(x => x.closest('ul')).pop() || document.querySelector('main') || document.body; return { t: e.innerText.replace(/\s+/g, ' ').trim().slice(0, 130), h: e.outerHTML.replace(/\s+/g, ' ').slice(0, 420) }; }); console.log('  page,', n.replace(', untouched', '') + ': HTTP', r.status(), '|', s.t); if (/one paragraph|nested list in the/.test(n)) console.log('    html:', s.h); if (/tag in a list item|tag alone/.test(n)) await p.screenshot({ path: `${out}/page-${n.replace(/ /g, '-')}.png` }); }
  await b.close();
})().catch(e => { console.log('  FAIL', e.message.slice(0, 300)); process.exit(1); });
