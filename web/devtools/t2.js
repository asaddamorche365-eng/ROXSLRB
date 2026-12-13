const run=require('./run2.js');
run(async p=>{
  await p.addStyleTag({content:'body > [id^=rx-]:not(#rx-style):not(script){display:none!important} .hidden{display:none!important} #error-screen{display:none!important}'});
  await p.evaluate(()=>{ document.querySelectorAll('[id^=rx-]').forEach(e=>{ if(e.tagName!=='SCRIPT'&&e.tagName!=='STYLE') e.style.display='none'; }); });
  // camera look at villa front
  await p.evaluate(()=>{ __dbg.playerState.position.set(-111,0,168); __dbg.worldState.camYaw=Math.PI; __dbg.worldState.camPitch=0.35; __dbg.worldState.camDistance=45; });
  await p.waitForTimeout(2500);
  await p.screenshot({path:'/home/claude/work/test/v1.png'});
  console.log(await p.evaluate(()=>__dbg.parkCycles.length));
});
