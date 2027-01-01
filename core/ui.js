// ui.js <base> <admin path> <Node|Subtree> look|save|replace <pictures>: the role in the administration
const { chromium } = require('playwright');
(async () => {
  const [base, adm, kind, act, out] = process.argv.slice(2), b = await chromium.launch(), p = await (await b.newContext({ viewport: { width: 1440, height: 1100 } })).newPage(); let bad = 0;
  const say = (g, t) => { if (!g) bad++; console.log('   ', g ? 'PASS' : 'FAIL', t); return g; }, note = t => console.log('    NOTE', t);
  const shot = n => p.screenshot({ path: `${out}/${kind}-${act}-${n}.png`, fullPage: true }).catch(() => {});
  p.on('pageerror', e => note('script error: ' + e.message.split('\n')[0].slice(0, 160)));
  const said = async () => { const l = (await p.$$eval('.ibexa-alert, .alert, .ibexa-notifications-container', l => l.map(x => x.textContent.replace(/\s+/g, ' ').trim()))).filter(Boolean); if (l.length) note('message: ' + [...new Set(l)].join(' | ').slice(0, 300)); };
  const press = async (sel, t) => { const w = p.waitForNavigation({ timeout: 40000, waitUntil: 'load' }).then(() => true, () => false); let how = 'click'; const l = p.locator(sel).first(); await l.click({ timeout: 8000 }).catch(async e => { how = 'script (' + e.message.split('\n')[0].slice(0, 80) + ')'; await l.evaluate(x => x.click()).catch(() => {}); }); say(await w, `${t}, by ${how}, now at ${new URL(p.url()).pathname}`); await said(); };
  await p.goto(base + adm + '/login'); await p.fill('[name=_username]', 'admin'); await p.locator('[name=_password]').pressSequentially('publish'); await press('.ibexa-login__btn--sign-in, form button[type=submit]', 'signed in');
  await p.goto(base + adm + '/role/list?limit=50', { waitUntil: 'load' }); const a = p.locator('a[href*="/role/"]', { hasText: 'Trial ' + kind }).first(); const href = await a.getAttribute('href', { timeout: 15000 });
  const open = async () => { const r = await p.goto(base + href, { waitUntil: 'load' }); say(r.status() === 200, `role page ${href}: HTTP ${r.status()}`); };
  await open(); await shot('role');
  const row = () => p.locator('tr', { has: p.locator('input[name*="[policies]"]') }).filter({ hasText: /state/i }).first();
  say(await row().count() > 0, 'the list of policies has the row: ' + (await row().innerText().catch(() => '')).replace(/\s+/g, ' ').trim().slice(0, 200));
  const edit = await row().locator('a[href*="/policy/"]').first().getAttribute('href').catch(() => null); note('edit link: ' + edit);
  if ((act === 'look' || act === 'save') && edit) {
    const r = await p.goto(base + edit, { waitUntil: 'load' }); say(r.status() === 200, 'edit page: HTTP ' + r.status()); await shot('edit');
    note('the form offers: ' + [...new Set(await p.$$eval('[name*="[limitations]"]', l => l.map(x => x.name.replace(/\[\]$/, ''))))].join(' ')); note('labels: ' + (await p.$$eval('form .ibexa-label, form label', l => l.map(x => x.textContent.trim()).filter(Boolean))).join(', ').slice(0, 300));
    note('the page names the stored limitation: ' + /subtree|location|inside/i.test(await p.locator('form[name]').last().innerText().catch(() => '')));
    if (act === 'save') { const s = await p.$$eval('.ibexa-context-menu button, .ibexa-edit-header button', l => l.map(x => x.id + ':' + x.textContent.trim())); note('buttons: ' + s.join(', ')); await press('.ibexa-context-menu button:has-text("Save"), .ibexa-edit-header button:has-text("Save")', 'saved without a change'); await open(); note('row now: ' + (await row().innerText().catch(() => '')).replace(/\s+/g, ' ').trim()); await shot('after'); }
  }
  if (act === 'replace' || act === 'delete') {
    await row().locator('input[type=checkbox]').first().check({ force: true }); await p.waitForTimeout(400); await shot('marked');
    const t = p.locator('button[data-bs-target*="policies"], button[data-bs-target*="polic"]').first(); await t.click({ timeout: 8000 }).catch(e => note('delete button: ' + e.message.split('\n')[0])); await p.waitForTimeout(900); await shot('question');
    await press('.modal.show button[data-click], .modal.show .btn--trigger, .modal.show button:has-text("Delete")', 'policy deleted'); await open(); say(await row().count() === 0, 'the policy is gone from the list');
  }
  if (act === 'replace') {
    const id = href.match(/role\/(\d+)/)[1]; const add = await p.locator(`a[href*="/role/${id}/policy/create"]`).first().getAttribute('href').catch(() => null); say(!!add, 'link to add a policy: ' + add);
    await p.goto(base + (add || `${adm}/role/${id}/policy/create`), { waitUntil: 'load' }); const v = await p.$$eval('select option', l => l.map(x => [x.value, x.textContent.trim()]).filter(x => /state.*assign/i.test(x[0]))); note('choice: ' + JSON.stringify(v));
    await p.evaluate(x => { const o = [...document.querySelectorAll('select option')].find(o => o.value === x), s = o.closest('select'); s.value = x; s.dispatchEvent(new Event('change', { bubbles: true })); }, v[0][0]); await shot('add');
    await press('.ibexa-context-menu button:not(.ibexa-btn--ghost):not([data-bs-toggle]), .ibexa-context-menu button', 'policy chosen'); await shot('limits');
    const sec = await p.$$eval('select[name*="[limitations]"] option', l => l.filter(x => x.textContent.trim() === 'Standard').map(x => x.closest('select').name)); note('sections offered in: ' + sec.join(' '));
    await p.evaluate(() => { const o = [...document.querySelectorAll('select[name*="[limitations]"] option')].find(x => x.textContent.trim() === 'Standard'); o.selected = true; o.closest('select').dispatchEvent(new Event('change', { bubbles: true })); });
    await press('.ibexa-context-menu button:not(.ibexa-btn--ghost):not([data-bs-toggle]), .ibexa-context-menu button', 'policy with the section added'); await open(); say(/Standard/.test(await row().innerText().catch(() => '')), 'row now: ' + (await row().innerText().catch(() => '')).replace(/\s+/g, ' ').trim()); await shot('after');
  }
  if (act === 'clear') {
    const id = href.match(/role\/(\d+)/)[1]; await p.goto(`${base}${adm}/role/${id}/policy/create`, { waitUntil: 'load' });
    await p.evaluate(() => { const o = [...document.querySelectorAll('select option')].find(o => o.value === 'setup|system_info'), s = o.closest('select'); s.value = o.value; s.dispatchEvent(new Event('change', { bubbles: true })); });
    await press('.ibexa-context-menu button:not(.ibexa-btn--ghost):not([data-bs-toggle]), .ibexa-context-menu button', 'a policy without limitations added');
  }
  await b.close(); process.exit(bad ? 1 : 0);
})().catch(e => { console.log('    FAIL', e.message.slice(0, 400)); process.exit(1); });
