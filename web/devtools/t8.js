const run=require('./run2.js');
run(async p=>{ console.log(JSON.stringify(await p.evaluate(()=>{const d=__dbg,A=ROX_ADDON;const o=[];let y=0;
 for(let x=10;x<=34;x+=0.25){const X=A.PX+x,Z=A.PZ+22.5; const b=d.cww(X,Z,y); if(b){o.push(['BLOCK',x,y]);break;} y=d.cfh(X,Z,y); if(Math.abs(x-Math.round(x))<0.01&&x%2==0)o.push([x,+y.toFixed(2)]);}
 return o;}))); },{width:480,height:300});
