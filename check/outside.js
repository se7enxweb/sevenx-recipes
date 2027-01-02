// outside.js <base> <path>...: what a browser asks other hosts for, without the values of the addresses
const { chromium } = require('playwright');
(async () => {
  const [base, ...paths] = process.argv.slice(2); const b = await chromium.launch();
  for (const p of paths) {
    const page = await b.newPage(); const seen = {};
    page.on('request', r => { const u = new URL(r.url()); if (/^https?:$/.test(u.protocol) && u.hostname !== '127.0.0.1') { const k = `${r.resourceType()} ${u.hostname}${u.pathname}`.replace(/(G|GTM|UA)-[A-Z0-9-]{5,}/g, '<id>'); seen[k] = (seen[k] || 0) + 1; } });
    await page.goto(base + p, { waitUntil: 'load', timeout: 90000 }).catch(e => console.log('   ', e.message.split('\n')[0])); await page.waitForTimeout(4000);
    const k = Object.keys(seen); console.log(`OUTSIDE ${p}: ${k.length}`); k.slice(0, 15).forEach(x => console.log('   ', x.slice(0, 160))); await page.close();
  }
  await b.close();
})();
