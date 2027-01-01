// round.js <base> <admin path> <file for the address of the content page> <picture folder> <"type field">: front page, content page, sign-in by click, publish, search. Exit 1: something is not as it should be
const { chromium } = require('playwright'), fs = require('fs');
(async () => {
  const [base, adm, keep, out, tf, kf] = process.argv.slice(2), first = !fs.existsSync(kf), known = new Set(first ? [] : JSON.parse(fs.readFileSync(kf))), b = await chromium.launch(), c = await b.newContext({ viewport: { width: 1440, height: 1000 } }), p = await c.newPage(); let bad = 0, where = '';
  const say = (g, t) => { if (!g) bad++; console.log('   ', g ? 'PASS' : 'FAIL', t); return g; };
  p.on('pageerror', e => say(false, where + ', script error: ' + e.message.split('\n')[0].slice(0, 200)));
  p.on('response', r => { const u = new URL(r.url()); if (u.origin === base && r.status() >= 400 && r.request().resourceType() !== 'document') { const t = where + ', HTTP ' + r.status() + ' for ' + u.pathname; if (first) { known.add(t); console.log('    NOTE before the update already: ' + t); } else if (known.has(t)) console.log('    NOTE as before the update: ' + t); else say(r.status() < 500 && !/^\/(assets|bundles)/.test(u.pathname), t); } });
  const shot = n => p.screenshot({ path: out + '/' + n + '.png' }).catch(() => {});
  const broken = h => /Whoops|exception_message|Uncaught|Fatal error|An exception has been thrown|An unexpected error/i.test(h);
  const early = h => { const i = h.search(/<!doctype/i); return i < 0 ? '' : h.slice(0, i).replace(/<!--[\s\S]*?-->/g, '').trim(); };
  const look = async (n, u) => { where = n; const r = await p.goto(base + u, { waitUntil: 'load', timeout: 90000 }), h = await r.text(); say(r.status() === 200 && !broken(h) && !early(h), n + ': ' + u + ' HTTP ' + r.status() + ', ' + h.length + ' characters, title "' + (await p.title()).trim().slice(0, 60) + '"' + (early(h) ? ', pieces before the page' : '') + (broken(h) ? ', shows an error' : '')); await shot(n.replace(/\W/g, '-')); };
  await look('front page', '/');
  let u = fs.existsSync(keep) ? fs.readFileSync(keep, 'utf8') : '';
  if (!u) { const l = [...new Set(await p.$$eval('a[href]', (l, o) => l.filter(x => x.origin === o && x.pathname.length > 2).map(x => x.pathname), base))].filter(a => !/login|logout|register|user|admin|search|\.\w+$|_|api/i.test(a)); for (const a of [...l.slice(0, 12), '/view/content/1/full/1/2']) { const r = await c.request.get(base + a); if (r.status() === 200 && /html/.test(r.headers()['content-type'] || '')) { u = a; break; } } if (u) fs.writeFileSync(keep, u); }
  if (u) await look('content page', u); else say(false, 'no content page found');
  if (adm === '/admin') { await look('site of Exponential', '/legacy_site/'); await look('administration of Exponential', '/legacy_admin/user/login'); }
  await look('sign-in page', adm + '/login'); await p.fill('[name=_username]', 'admin'); await p.locator('[name=_password]').pressSequentially('publish');
  const k = p.locator('.ibexa-login__btn--sign-in, form button[type=submit]').first(), w = p.waitForURL(x => !/\/login$/.test(x.pathname), { timeout: 40000, waitUntil: 'load' }).then(() => true, () => false); await k.click({ timeout: 15000 }).catch(() => {});
  if (say(await w, 'sign-in by click, now at ' + new URL(p.url()).pathname)) {
    await look('dashboard', adm + '/dashboard');
    const [type, field] = tf.split(' '), word = 'Trialword' + Date.now().toString(36), title = word + ' page';
    await look('editor', `${adm}/content/create/nodraft/${type}/eng-GB/2`);
    where = 'publish'; const f = p.locator(`[name$="[fieldsData][${field}][value]"]`).first(); await f.fill(title);
    const g = p.waitForURL(x => !/\/content\/create\//.test(x.pathname), { timeout: 60000, waitUntil: 'load' }).then(() => true, () => false);
    const v = p.locator('button[id$="publish-tab"], button[data-click$="_publish"], .ibexa-edit-header button:has-text("Publish"), .ibexa-context-menu button:has-text("Publish")').first(); let how = 'click';
    await v.click({ timeout: 10000 }).catch(async () => { how = 'the button of the form, clicked by script'; await p.evaluate(() => document.querySelector('button[name$="[publish]"]').click()); });
    const there = await g, h = await p.content(); say(there && h.includes(title) && !broken(h), 'publish by ' + how + ', now at ' + new URL(p.url()).pathname); await shot('published');
    where = 'search'; const r = await p.goto(base + adm + '/search?' + new URLSearchParams({ 'search[query]': word }), { waitUntil: 'load', timeout: 60000 });
    const n = await p.locator('a', { hasText: title }).count(); say(r.status() === 200 && n > 0, 'search for the new content: HTTP ' + r.status() + ', links to it: ' + n); await shot('search');
    const z = await p.goto(base + adm + '/search?' + new URLSearchParams({ 'search[query]': 'nothinghasthisword' }), { waitUntil: 'load' }); say(z.status() === 200 && await p.locator('a', { hasText: title }).count() === 0, 'search for a word nothing has: HTTP ' + z.status());
  }
  if (first) fs.writeFileSync(kf, JSON.stringify([...known]));
  await b.close(); process.exit(bad ? 1 : 0);
})().catch(e => { console.log('    FAIL', e.message.slice(0, 400)); process.exit(1); });
