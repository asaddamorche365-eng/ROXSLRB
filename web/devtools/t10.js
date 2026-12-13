const run=require('./run2.js');
run(async p=>{
  await p.addStyleTag({content:'[id^=rx-]:not(#rx-style):not(script){display:none!important} .hidden{display:none!important} #error-screen{display:none!important}'});
  const shot=async(n,pos,yaw,pitch,dist)=>{ await p.evaluate(([pos,yaw,pitch,dist])=>{ __dbg.playerState.position.set(...pos); __dbg.worldState.camYaw=yaw; __dbg.worldState.camPitch=pitch; __dbg.worldState.camDistance=dist; },[pos,yaw,pitch,dist]); await p.waitForTimeout(7000); await p.screenshot({path:'/home/claude/work/test/'+n+'.png'}); };
  const VX=-112,VZ=128;
  await shot('i_dining',[VX+22,0.5,VZ-3],Math.PI,0.55,15); await shot('i_kitchen',[VX+22,0.5,VZ+6],0,0.5,16);
},{width:640,height:380});
