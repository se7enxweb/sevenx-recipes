// round.js <base> <admin path> <file for the address of the content page> <picture folder>: front page, one content page, sign-in by click. Exit 1: a page is not as it should be
const { chromium } = require('playwright'), fs = require('fs');
(async () => {
  const [base, adm, keep, out] = process.argv.slice(2), b = await chromium.launch(), c = await b.newContext({ viewport: { width: 1440, height: 1000 } }), p = await c.newPage(); let bad = 0;
  const shot = o => p.screenshot(o).catch(e => console.log('    no picture (does not count):', e.message.split('\n')[0].slice(0, 120)));
  const broken = h => /Whoops|exception_message|Uncaught|Fatal error|An exception has been thrown|An unexpected error/i.test(h);
  const early = h => { const i = h.search(/<!doctype/i); return i < 0 ? '' : h.slice(0, i).replace(/<!--[\s\S]*?-->/g, '').trim(); };
  const look = async (n, u) => { const r = await p.goto(base + u, { waitUntil: 'load', timeout: 90000 }), h = await r.text(), good = r.status() === 200 && !broken(h) && !early(h); if (!good) bad++; console.log('   ', good ? 'PASS' : 'FAIL', n + ':', u, 'HTTP', r.status() + ',', h.length, 'characters, title "' + (await p.title()).slice(0, 60) + '"' + (early(h) ? ', pieces before the page' : '') + (broken(h) ? ', shows an error' : '')); return r; };
  await look('front page', '/'); await shot({ path: out + '/front.png' });
  let u = fs.existsSync(keep) ? fs.readFileSync(keep, 'utf8') : '';
  if (!u) { const l = [...new Set(await p.$$eval('a[href]', (l, o) => l.filter(x => x.origin === o && x.pathname.length > 2).map(x => x.pathname), base))].filter(a => !/login|logout|register|user|admin|search|\.\w+$|_|api/i.test(a)); for (const a of [...l.slice(0, 12), '/view/content/1/full/1/2']) { const r = await c.request.get(base + a); if (r.status() === 200 && /html/.test(r.headers()['content-type'] || '')) { u = a; break; } } if (u) fs.writeFileSync(keep, u); }
  if (u) await look('content page', u); else { bad++; console.log('    FAIL no content page found'); }
  await look('sign-in page', adm + '/login'); await p.fill('[name=_username]', 'admin'); await p.locator('[name=_password]').pressSequentially('publish');
  const k = p.locator('.ibexa-login__btn--sign-in, form button[type=submit]').first(), w = p.waitForURL(x => !/\/login$/.test(x.pathname), { timeout: 40000, waitUntil: 'commit' }).then(() => true, () => false); await k.click({ timeout: 15000 }).catch(() => {}); const inn = await w; if (!inn) bad++; console.log('   ', inn ? 'PASS' : 'FAIL', 'sign-in by click, now at', new URL(p.url()).pathname);
  await shot({ path: out + '/after-sign-in.png' }); if (inn) { await look('dashboard', adm + '/dashboard'); await shot({ path: out + '/dashboard.png' }); }
  await b.close(); process.exit(bad ? 1 : 0);
})().catch(e => { console.log('    FAIL', e.message.slice(0, 400)); process.exit(1); });
