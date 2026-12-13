const run=require('./run2.js');
run(async p=>{ console.log(JSON.stringify(await p.evaluate(()=>{const d=__dbg,A=ROX_ADDON,o={};
 o.door=[18,20,21,21.4,22,23,25].map(z=>[z,d.cww(A.VX+1,A.VZ+z,0.5),d.cww(A.VX+1,A.VZ+z,0)]);
 // colliders at the door point
 o.cols=d.colliders.filter(c=>A.VX+1>=c.minX&&A.VX+1<=c.maxX&&A.VZ+21.4>=c.minZ&&A.VZ+21.4<=c.maxZ).map(c=>[c.minX-A.VX,c.maxX-A.VX,c.minZ-A.VZ,c.maxZ-A.VZ,c.topY]);
 // lookout: stairs path
 const L=[];for(let x=11;x<=24;x+=1){L.push([x,+d.cfh(A.PX+x,A.PZ+22.5,0).toFixed(2)]);} o.stairs=L;
 const M=[];for(let x=22;x<=37;x+=3){M.push([x,d.cww(A.PX+x,A.PZ+22.5,d.cfh(A.PX+x,A.PZ+22.5,5))]);} o.lookTop=M;
 return o;}))); },{width:480,height:300});
