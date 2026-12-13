const run=require('./run2.js');
run(async p=>{
  console.log(JSON.stringify(await p.evaluate(()=>({n:window.__dbg&&window.__dbg.scene.children.length, cyc:__dbg.parkCycles.length, seats:ROX_ADDON.VSEATS.length, slopes:ROX_ADDON.SLOPES.length, pos:__dbg.playerState.position.toArray(), zones:__dbg.TELEPORT_ZONES.length}))));
  await p.screenshot({path:'/home/claude/work/test/s1.png'});
});
