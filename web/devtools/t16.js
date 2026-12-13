const run=require('./run2.js');
run(async p=>{
  await p.addStyleTag({content:'[id^=rx-]:not(#rx-style):not(script){display:none!important} .hidden{display:none!important} #error-screen{display:none!important}'});
  const r=await p.evaluate(()=>{const d=__dbg,A=ROX_ADDON; const i=A.VSEATS.findIndex(s=>s.kind==='chair'&&s.cup); const s=A.VSEATS[i];
    d.onState('p1',{rd:['vseat',i,0,1],x:s.x,y:0.5,z:s.z,a:0,ry:s.yaw,ll:0,rl:0,la:0,ra:0,f:0,k:0,g:'female',s:0xf5cba7,o:0x7a2334,n:'Mira'});
    d.playerState.position.set(s.x,0.5,s.z+8); d.worldState.camYaw=0; d.worldState.camPitch=0.3; d.worldState.camDistance=12;
    return {i,seat:[s.x,s.z]};});
  console.log(JSON.stringify(r)); await p.waitForTimeout(3500);
  console.log(JSON.stringify(await p.evaluate(()=>{const o=__dbg.others.p1; const taken=__dbg.find(); return {pos:o.parts.group.position.toArray(),hand:!!o.parts._handCup&&o.parts._handCup.visible,near:taken&&taken.kind+':'+taken.index};})));
  await p.screenshot({path:'/home/claude/work/test/r1.png'});
},{width:640,height:380});
