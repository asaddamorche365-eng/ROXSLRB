const run=require('./run2.js');
run(async p=>{ console.log(await p.evaluate(()=>document.body.innerText.slice(0,0)+ (document.getElementById('fatal-error-overlay')||{}).innerText)); });
