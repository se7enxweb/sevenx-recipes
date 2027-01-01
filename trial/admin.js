// admin.js <base> <file with the sign-in> <picture folder>: signs in and opens pages of the administration in Chromium
const { chromium } = require('playwright'), fs = require('fs');
(async () => {
  const [base, file, out] = process.argv.slice(2), who = JSON.parse(fs.readFileSync(file)), b = await chromium.launch(), p = await b.newPage({ viewport: { width: 1440, height: 900 } }); let bad = 0, where = '', seen = new Set();
  const no = t => { bad++; console.log('FAIL', where, t); };
  p.on('pageerror', e => no('script error: ' + e.message.slice(0, 200))); p.on('response', r => { const u = new URL(r.url()); if (u.pathname.startsWith('/assets') || u.pathname.startsWith('/bundles')) seen.add(u.pathname); if (r.status() >= 400 && u.origin === new URL(base).origin) no(r.status() + ' ' + u.pathname); });
  where = 'sign-in'; await p.goto(base + '/admin/login'); await p.fill('[name=_username]', who.l); await p.locator('[name=_password]').pressSequentially(who.p); await p.screenshot({ path: out + '/sign-in.png' }); await Promise.all([p.waitForURL(u => !/\/login$/.test(u.pathname), { timeout: 60000 }), p.click('.ibexa-login__btn--sign-in')]);
  /\/login/.test(p.url()) ? no('not signed in') : console.log('PASS signed in');
  for (const [n, u, sel] of [['dashboard', '/admin/dashboard', '.ibexa-main-container, .ibexa-dashboard'], ['content tree', '/admin/view/content/1/full/1/2', '.ibexa-content-tree-container, .c-tb-tree, .ibexa-main-container'], ['content types', '/admin/contenttypegroup/list', 'table'], ['editor', '/admin/content/create/nodraft/article/eng-GB/2', '.ck-content, .ck-editor__editable']]) {
    where = n; const r = await p.goto(base + u, { waitUntil: 'load' }); try { await p.waitForSelector(sel, { timeout: 30000, state: 'attached' }); console.log('PASS', n, 'HTTP', r.status()); } catch { no('HTTP ' + r.status() + ', nothing found for ' + sel + ' at ' + new URL(p.url()).pathname); }
    await p.waitForTimeout(1500); await p.screenshot({ path: out + '/' + n.replace(' ', '-') + '.png' }); }
  console.log('asset files loaded:', seen.size, 'problems:', bad); await b.close(); process.exit(bad ? 1 : 0);
})().catch(e => { console.log('FAIL', e.message.slice(0, 400)); process.exit(1); });
