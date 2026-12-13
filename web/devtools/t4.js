const run=require('./run2.js');
run(async p=>{
  await p.addStyleTag({content:'[id^=rx-]:not(#rx-style):not(script){display:none!important} .hidden{display:none!important} #error-screen{display:none!important}'});
  const shot=async(n,pos,yaw,pitch,dist)=>{ await p.evaluate(([pos,yaw,pitch,dist])=>{ __dbg.playerState.position.set(...pos); __dbg.worldState.camYaw=yaw; __dbg.worldState.camPitch=pitch; __dbg.worldState.camDistance=dist; },[pos,yaw,pitch,dist]); await p.waitForTimeout(1800); await p.screenshot({path:'/home/claude/work/test/'+n+'.png'}); };
  await shot('g_far',[0,0,0],Math.PI,0.35,17);
  await shot('g_villa_side',[-60,0,128],Math.PI/2*3,0.3,17);
});
