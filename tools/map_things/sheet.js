// The comic sheets for Guy: node sheet.js <shots dir> <out dir> [sheet ...]. Hebrew is for him only and never enters the game.
const { chromium } = require('/opt/node22/lib/node_modules/playwright');
const fs = require('fs'), path = require('path');
const [shots, out, ...only] = process.argv.slice(2);
const S = JSON.parse(fs.readFileSync(path.join(__dirname, 'sheets.json'), 'utf8'));
const pic = (n, k, cap, cls, pos) => `<figure class="${cls}"><img src="file://${path.resolve(shots)}/${n}.png" style="object-position:${pos || '50% 50%'}"><b>${k}</b><figcaption>${cap}</figcaption></figure>`;
(async () => {
  const b = await chromium.launch(), p = await b.newPage({ viewport: { width: 1920, height: 700 } });
  for (const [id, s] of Object.entries(S)) {
    if (only.length && !only.includes(id)) continue;
    const five = s.pictures.length > 4;
    const row = (l, c) => `<div class="row ${c}">${l.join('')}</div>`;
    const f = s.pictures.map((q, i) => pic(q.shot, five ? ['1', '2', '', '3', '4'][i] : i + 1, q.say, five && i === 2 ? 'small' : '', q.at));
    const html = `<!doctype html><html dir="rtl" lang="he"><meta charset="utf-8"><style>
*{box-sizing:border-box;margin:0}body{width:1920px;background:#14131a;color:#f3ecdc;font-family:"DejaVu Sans","Liberation Sans",sans-serif;padding:26px 26px 20px}
header{display:flex;align-items:baseline;gap:26px;padding:0 6px 18px}h1{font-size:46px;font-weight:700}h2{font-size:28px;font-weight:400;color:#d8b878;flex:1}
.row{display:flex;gap:18px;margin-bottom:18px}figure{position:relative;flex:1 1 0;background:#f3ecdc;border-radius:5px;overflow:hidden;display:flex;flex-direction:column}
img{display:block;width:100%;height:${five ? 'var(--h)' : '617px'};object-fit:cover}figcaption{color:#1b1820;font-size:27px;line-height:1.35;padding:13px 20px 15px;flex:1}
b{position:absolute;top:0;right:0;background:#f3ecdc;color:#1b1820;font-size:30px;padding:6px 18px 8px;border-bottom-left-radius:8px}b:empty{display:none}
.a{--h:617px}.b{--h:520px}.b figure{flex:780 1 0}.b .small{flex:380 1 0}.b figcaption{font-size:25px}
footer{font-size:20px;color:#9a93a0;padding:0 6px;text-align:left}</style><header><h1>${s.title}</h1><h2>${s.kind}</h2></header>
${row(f.slice(0, 2), 'a')}${row(f.slice(2), five ? 'b' : 'a')}<footer>ציור, עוד לא במשחק</footer></html>`;
    const file = path.join(out, '_' + id + '.html'); fs.writeFileSync(file, html);
    await p.goto('file://' + path.resolve(file)); await p.waitForTimeout(150);
    await p.screenshot({ path: path.join(out, id + '.png'), fullPage: true }); fs.unlinkSync(file); console.log(id);
  }
  await b.close();
})();
