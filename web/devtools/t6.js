const run=require('./run2.js');
run(async p=>{ console.log(JSON.stringify(await p.evaluate(()=>[13,15].map(i=>{const s=ROX_ADDON.VSEATS[i];return {i,k:s.kind,lx:s.x-ROX_ADDON.VX,lz:s.z-ROX_ADDON.VZ,yaw:s.yaw}})))); },{width:480,height:300});
