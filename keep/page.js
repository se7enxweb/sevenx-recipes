// page.js <base> <file with the ids> <picture folder> [after]: what a visitor sees of each text; with "after" it is compared with what was there before the editor published it
const { chromium } = require('playwright'), fs = require('fs');
(async () => {
  const [base, file, out, after] = process.argv.slice(2), ids = JSON.parse(fs.readFileSync(file)), b = await chromium.launch(); fs.mkdirSync(out, { recursive: true }); const p = await b.newPage({ viewport: { width: 1200, height: 900 } }), keep = `${out}/html.json`, was = after ? JSON.parse(fs.readFileSync(keep)) : {}, now = {};
  for (const [n, id] of Object.entries(ids)) {
    if (/one letter/.test(n) && !/caption/.test(n)) continue;
    const r = await p.goto(`${base}/view/content/${id}/full/1`, { waitUntil: 'load' });
    const s = await p.evaluate(() => { document.querySelectorAll('details').forEach(d => { d.open = true; }); const q = [...document.querySelectorAll('p')].filter(x => /^Another paragraph/.test(x.textContent)).pop(); if (!q) return null; const e = q.parentElement; return { t: e.innerText.replace(/\s+/g, ' ').trim(), h: e.innerHTML.replace(/>\s+</g, '><').replace(/\s+/g, ' ').trim(), y: Math.round(e.getBoundingClientRect().height) }; });
    if (!s) { console.log('  page,', n + ': HTTP', r.status(), '| the text was NOT found on the page'); continue; } now[n] = s;
    const m = n.replace(', untouched', '');
    if (!after) { console.log('  page,', m + ': HTTP', r.status(), '|', s.t.slice(0, 160)); console.log('    html:', s.h.slice(0, 500)); } else { const o = was[n] || {}; console.log('  page after publishing,', m + ':', o.h === s.h ? 'the same HTML' : 'other HTML', '|', o.t === s.t ? 'the same words' : 'OTHER WORDS: ' + s.t.slice(0, 160), '| height', o.y, s.y); if (o.h !== s.h) console.log('    html:', s.h.slice(0, 500)); }
    if (/list item|caption/.test(n)) await p.screenshot({ path: `${out}/page-${after ? 'after' : 'before'}-${n.replace(/[ ,]+/g, '-')}.png`, fullPage: true });
  }
  if (!after) fs.writeFileSync(keep, JSON.stringify(now)); await b.close();
})().catch(e => { console.log('  FAIL', e.message.slice(0, 300)); process.exit(1); });
