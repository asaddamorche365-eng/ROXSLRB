const run=require('./run2.js');
run(async p=>{
  await p.addStyleTag({content:'[id^=rx-]:not(#rx-style):not(script){display:none!important} .hidden{display:none!important} #error-screen{display:none!important}'});
  // wall fade: player inside living room, camera behind the front/ east wall
  await p.evaluate(()=>{const d=__dbg,A=ROX_ADDON; d.playerState.position.set(A.VX+20,0.5,A.VZ-8); d.worldState.camYaw=Math.PI/2; d.worldState.camPitch=0.3; d.worldState.camDistance=22;});
  await p.waitForTimeout(9000);
  await p.screenshot({path:'/home/claude/work/test/w1.png'});
  // piano
  const r=await p.evaluate(()=>{const d=__dbg,A=ROX_ADDON; const i=A.VSEATS.findIndex(s=>s.kind==='piano'); const s=A.VSEATS[i]; d.playerState.position.set(s.x-1.5,0.5,s.z); d.worldState.camYaw=Math.PI*1.5; d.worldState.camPitch=0.25; d.worldState.camDistance=12; return i;});
  await p.waitForTimeout(1200);
  console.log(JSON.stringify(await p.evaluate(()=>{const n=__dbg.find(); __dbg.toggle(); return {k:n&&n.kind,sit:__dbg.worldState.sit};})));
  await p.waitForTimeout(2500);
  console.log(JSON.stringify(await p.evaluate(()=>[...document.querySelectorAll('.social-btn')].map(b=>b.textContent))));
  await p.evaluate(()=>{[...document.querySelectorAll('.social-btn')].find(b=>b.textContent.includes('Play')).click();});
  await p.waitForTimeout(3000);
  console.log(JSON.stringify(await p.evaluate(()=>({ride:__dbg.myRide(),btns:[...document.querySelectorAll('.social-btn')].map(b=>b.textContent)}))));
  await p.screenshot({path:'/home/claude/work/test/pi1.png'});
  await p.evaluate(()=>__dbg.toggle()); await p.waitForTimeout(1200);
  console.log(JSON.stringify(await p.evaluate(()=>({sit:__dbg.worldState.sit,arm:__dbg.playerState.parts.leftArm.rotation.z,head:__dbg.playerState.parts.headGroup.rotation.x}))));
},{width:640,height:380});
