const run=require('./run2.js');
run(async p=>{
  await p.addStyleTag({content:'[id^=rx-]:not(#rx-style):not(script){display:none!important} .hidden{display:none!important} #error-screen{display:none!important}'});
  const shot=async(n,pos,yaw,pitch,dist)=>{ await p.evaluate(([pos,yaw,pitch,dist])=>{ __dbg.playerState.position.set(...pos); __dbg.worldState.camYaw=yaw; __dbg.worldState.camPitch=pitch; __dbg.worldState.camDistance=dist; },[pos,yaw,pitch,dist]); await p.waitForTimeout(6000); await p.screenshot({path:'/home/claude/work/test/'+n+'.png'}); };
  await p.evaluate(()=>{ const c=__dbg.cam; });
  await shot('top_villa',[-112,0,150],Math.PI,1.45,150);
  await shot('top_plaza',[-16,0,-128],Math.PI,1.45,150);
},{width:700,height:460});
