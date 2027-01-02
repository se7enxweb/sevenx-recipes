// admin.js: signs in to both administrations of the new project with the demo account of the README and opens pages
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch(), B = 'http://127.0.0.1:8080'; let bad = 0;
  for (const [n, login, user, pass, pages] of [
    ['Platform', '/adminui/login', 'input[name="_username"]', 'input[name="_password"]', ['/adminui/dashboard', 'MENU', '/adminui/contenttypegroup/list']],
    ['Exponential', '/legacy_admin/user/login', 'input[name="Login"]', 'input[name="Password"]', ['/legacy_admin/content/view/full/2', '/legacy_admin/class/grouplist']]]) {
    const c = await b.newContext(), p = await c.newPage(); p.setDefaultTimeout(120000); const err = []; p.on('pageerror', e => err.push(e.message.slice(0, 150)));
    await p.goto(B + login); await p.fill(user, 'admin'); await p.fill(pass, 'publish'); await Promise.all([p.waitForNavigation(), p.press(pass, 'Enter')]);
    console.log(n, 'after sign-in:', new URL(p.url()).pathname, '|', await p.title()); if (/login/.test(p.url())) bad = 1;
    for (let u of pages) { if (u === 'MENU') { u = await p.$$eval('a[href*="/view/content/"]', l => l.map(x => new URL(x.href).pathname)[0]); if (!u) { console.log('no link to content in the menu'); bad = 1; continue; } } const r = await p.goto(B + u); const gone = /login/.test(p.url()); console.log(n, u, r.status(), '|', await p.title(), gone ? '| back at the sign-in' : ''); if (r.status() !== 200 || gone) bad = 1; }
    console.log(n, 'errors in the browser:', err.length, err.slice(0, 3).join(' / ')); await c.close();
  }
  await b.close(); process.exit(bad);
})().catch(e => { console.log(String(e).slice(0, 400)); process.exit(1); });
