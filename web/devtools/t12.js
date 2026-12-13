const run=require('./run2.js');
run(async p=>{
  await p.addStyleTag({content:'[id^=rx-]:not(#rx-style):not(script){display:none!important} .hidden{display:none!important} #error-screen{display:none!important}'});
  console.log('cycles',await p.evaluate(()=>__dbg.parkCycles.length));
  const info=await p.evaluate(()=>{const d=__dbg,A=ROX_ADDON; const b=d.parkCycles.filter(c=>c.board); const c=b[b.length-1];
    // stand next to the last plaza board, mount
    d.playerState.position.set(c.mesh.position.x+1,0,c.mesh.position.z+1); return {n:b.length,pos:c.mesh.position.toArray()};});
  console.log(JSON.stringify(info));
  await p.waitForTimeout(1500);
  console.log(JSON.stringify(await p.evaluate(()=>{const n=__dbg.find(); __dbg.toggle(); return {k:n&&n.kind,riding:!!__dbg.worldState.ridingCycle,ride:__dbg.myRide()};})));
  // ride towards half-pipe west ramp by teleporting the board at its base and pushing forward
  await p.evaluate(()=>{const d=__dbg,A=ROX_ADDON,c=d.worldState.ridingCycle; c.mesh.position.set(A.PX-23,0,A.PZ-12); c.mesh.rotation.y=Math.PI; d.worldState.camYaw=Math.PI/2*0; });
  await p.waitForTimeout(500);
  const ys=[];
  for(let i=0;i<8;i++){ await p.evaluate(()=>{__dbg.pressedKeys['KeyW']=true;}); await p.waitForTimeout(900); ys.push(await p.evaluate(()=>{const c=__dbg.worldState.ridingCycle;return [+(c.mesh.position.z-ROX_ADDON.PZ).toFixed(1),+c.mesh.position.y.toFixed(2),+(c.slopeP||0).toFixed(2),+(c.vel||0).toFixed(2)];})); }
  console.log(JSON.stringify(ys));
  await p.screenshot({path:'/home/claude/work/test/b1.png'});
},{width:640,height:380});
