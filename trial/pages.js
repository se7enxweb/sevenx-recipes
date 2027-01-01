// pages.js <base> <sign-in file> <picture folder> <admin path> [login]: the sign-in page by click and by Enter, then the administration pages; tells what is printed before the page
const { chromium } = require('playwright'), fs = require('fs');
(async () => {
  const [base, file, out, adm, only] = process.argv.slice(2), who = JSON.parse(fs.readFileSync(file)), b = await chromium.launch();
  const early = h => { const i = h.search(/<!doctype/i); return i < 0 ? null : h.slice(0, i).replace(/<!--[\s\S]*?-->/g, '').trim(); };
  const words = h => h.replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ').trim().slice(0, 90);
  const open = async () => { const c = await b.newContext({ viewport: { width: 1440, height: 1000 } }), p = await c.newPage(); const r = await p.goto(base + adm + '/login', { waitUntil: 'load' }); await p.fill('[name=_username]', who.l); await p.locator('[name=_password]').pressSequentially(who.p); return [p, r]; };
  const left = p => p.waitForURL(u => !/\/login$/.test(u.pathname), { timeout: 20000, waitUntil: 'commit' }).then(() => true, () => false);
  let [p, r] = await open(); const e = early(await r.text()) || ''; console.log('  sign-in page: HTTP', r.status() + ', printed before the page:', e ? e.length + ' characters (' + words(e) + ')' : 'nothing');
  const f = await p.evaluate(() => { const x = document.querySelector('.ibexa-login__btn--sign-in'); return x ? 'inside the form: ' + !!x.closest('form') + ', type ' + x.type : 'not there'; }); console.log('  button "Sign in":', f);
  await p.screenshot({ path: out + '/sign-in.png' });
  let w = left(p); await p.click('.ibexa-login__btn--sign-in').catch(() => {}); const click = await w; console.log('  click signs in:', click);
  let q = (await open())[0]; w = left(q); await q.press('[name=_password]', 'Enter'); const enter = await w; console.log('  Enter key signs in:', enter);
  if (only) { await b.close(); process.exit(click && !e ? 0 : e ? 3 : 1); }
  let s = click ? p : enter ? q : null; if (!s) { s = (await open())[0]; w = left(s); await s.evaluate(() => HTMLFormElement.prototype.submit.call(document.querySelector('[name=_password]').form)); if (!await w) { console.log('FAIL no way in'); process.exit(1); } console.log('  (the other pages: form sent by script)'); }
  await s.waitForLoadState('load'); const seen = new Set(), list = [adm + '/dashboard'], bad = [], other = {}; let n = 0;
  const key = u => u.replace(/\d+/g, 'N').replace(/[?#].*/, '');
  seen.add(key(list[0]));
  while (list.length && n < 70) { const u = list.shift(); let r; try { r = await s.goto(base + u, { waitUntil: 'domcontentloaded', timeout: 60000 }); } catch (x) { continue; } if (!r || !/html/.test(r.headers()['content-type'] || '')) continue; n++; if (r.status() !== 200) { (other[r.status()] = other[r.status()] || []).push(key(u)); continue; }
    const h = await r.text().catch(() => ''), e = early(h); if (e) bad.push([key(u), (e.match(/<[a-z]/g) || []).length, words(e)]); if (u.endsWith('/dashboard')) await s.screenshot({ path: out + '/dashboard.png' });
    for (const a of await s.$$eval('a[href]', l => l.map(x => x.getAttribute('href')))) { if (!a.startsWith(adm + '/') || /logout|delete|remove|download|\/_|legacy|cancel|publish/.test(a) || seen.has(key(a))) continue; seen.add(key(a)); list.push(a); } }
  console.log('  administration pages opened:', n + ', with pieces before the page:', bad.length); for (const x of bad) console.log('    ', x.join(' | ')); for (const k in other) console.log('   HTTP', k, other[k].join(' '));
  await b.close(); process.exit(click && !e && !bad.length ? 0 : e || bad.length ? 3 : 1);
})().catch(e => { console.log('FAIL', e.message.slice(0, 400)); process.exit(1); });
