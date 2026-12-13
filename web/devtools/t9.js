const run=require('./run2.js');
run(async p=>{ console.log(JSON.stringify(await p.evaluate(()=>{const d=__dbg,A=ROX_ADDON;const o={};
 for(const x of [17.25,17.5,17.6,17.75]){const X=A.PX+x,Z=A.PZ+22.5;o[x]={cols:d.colliders.filter(c=>X>=c.minX&&X<=c.maxX&&Z>=c.minZ&&Z<=c.maxZ).map(c=>[+(c.minX-A.PX).toFixed(2),+(c.maxX-A.PX).toFixed(2),+c.topY.toFixed(2)]),f:d.cfh(X,Z,2.13),b:d.cww(X,Z,2.13)};}
 return o;}))); },{width:480,height:300});
