const run=require('./run2.js');
run(async p=>{
  console.log(JSON.stringify(await p.evaluate(()=>{const d=__dbg,A=ROX_ADDON,o=[];
   for(let x=-36;x<=-10;x+=2){const X=A.PX+x,Z=A.PZ; o.push([x,d.cww(X,Z,0.9),+d.cfh(X,Z,0.9).toFixed(2)]);} 
   return {path:o,slopes:A.SLOPES.map(s=>[+(s.x0-A.PX).toFixed(1),+(s.x1-A.PX).toFixed(1),+(s.z0-A.PZ).toFixed(1),+(s.z1-A.PZ).toFixed(1)])};})));
},{width:480,height:300});
