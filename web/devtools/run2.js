const { chromium } = require('playwright');
module.exports = async function (fn, vp) {
  const b = await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist','--use-gl=angle']});
  const p = await b.newPage({viewport: vp||{width:900,height:520}});
  const errs=[];
  p.on('console',m=>{ if(['error','warning','log'].includes(m.type())) {errs.push(m.text().slice(0,300)); console.log('[page err]',m.text().slice(0,300));} });
  p.on('pageerror',e=>{errs.push(e.message); console.log('[pageerror]',e.message.slice(0,300));});
  await p.goto('file:///home/claude/work/test.html');
  await p.waitForTimeout(2500);
  await p.evaluate(()=>{['rx-gate'].forEach(i=>{const g=document.getElementById(i); if(g) g.remove();});});
  const r = await p.evaluate(()=>{ try { return window.RXG ? window.RXG.enter(10,null) : 'noRXG'; } catch(e){ return 'ERR '+e.message; } });
  console.log('enter', r);
  await p.waitForTimeout(6000);
  try { await fn(p); } catch(e){ console.log('TEST ERR', e.message); }
  await b.close();
};
