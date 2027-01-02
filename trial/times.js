// times.js <base> <pictures>: how long the pages of the administration take, each one twice
const { chromium } = require('playwright');
(async () => {
  const [base, out] = process.argv.slice(2), b = await chromium.launch(), p = await b.newPage({ viewport: { width: 1440, height: 1100 } }), open = new Map(); let bad = 0, n = 0;
  const path = r => `${r.method()} ${new URL(r.url()).pathname.slice(0, 90)}`;
  p.on('request', r => open.set(r, Date.now())); p.on('requestfinished', r => { const t = Date.now() - open.get(r); open.delete(r); if (t > 3000) console.log(`    slow: ${path(r)} ${t} ms`); }); p.on('requestfailed', r => open.delete(r)); p.on('pageerror', e => console.log('    script error: ' + e.message.split('\n')[0].slice(0, 200)));
  const step = async (name, f) => { const t = Date.now(); let g = true; try { await f(); } catch (e) { g = false; bad++; console.log('    ' + e.message.split('\n')[0].slice(0, 200)); } console.log(`${g ? 'PASS' : 'FAIL'} ${name}: ${Date.now() - t} ms, now at ${new URL(p.url()).pathname}`); for (const [r, s] of open) if (Date.now() - s > 3000) console.log(`    still waiting: ${path(r)} ${Date.now() - s} ms`); await p.screenshot({ path: `${out}/${++n}.png` }).catch(() => {}); };
  const go = (u, t) => p.goto(base + u, { waitUntil: 'load', timeout: t || 300000 }).then(r => { if (r.status() !== 200) throw new Error('HTTP ' + r.status()); });
  await step('sign-in page', () => go('/admin/login')); await step('sign-in page, again', () => go('/admin/login'));
  await step('sign in', async () => { await p.fill('[name=_username]', 'admin'); await p.fill('[name=_password]', 'publish'); await Promise.all([p.waitForURL(u => !/\/login/.test(u.pathname), { timeout: 300000, waitUntil: 'load' }), p.locator('.ibexa-login__btn--sign-in').first().click()]); });
  await step('dashboard, again', () => go('/admin/dashboard')); const form = '/admin/content/create/nodraft/article/eng-GB/2';
  for (const k of ['', ', again']) { await step('form of a new article' + k, () => go(form)); await p.waitForTimeout(3000);
    await step('publish' + k, async () => { const t = p.locator('.ibexa-field-edit--ezstring input[type=text], .ibexa-field-edit--ibexa_string input[type=text]'); for (let i = 0; i < await t.count(); i++) await t.nth(i).fill('Times'); const e = p.locator('.ck-editor__editable'); for (let i = 0; i < await e.count(); i++) { await e.nth(i).click(); await p.keyboard.type('Text'); }
      await Promise.all([p.waitForURL(u => !/content\/create/.test(u.pathname), { timeout: 300000, waitUntil: 'load' }), p.evaluate(() => document.querySelector('button[id$="_publish"], button.ibexa-btn--publish, [data-click$="_publish"]').click())]); }); const u = new URL(p.url()).pathname; if (/view/.test(u)) await step('the published page, again', () => go(u)); }
  await b.close(); process.exit(bad ? 1 : 0);
})().catch(e => { console.log('FAIL', e.message.slice(0, 400)); process.exit(1); });
