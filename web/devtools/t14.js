const run=require('./run2.js');
run(async p=>{
  console.log(JSON.stringify(await p.evaluate(()=>{const d=__dbg,A=ROX_ADDON,T=d.THREE,sc=d.scene; const out={};
   const regions={plaza:[A.PX-44,A.PX+44,A.PZ-33,A.PZ+33],villa:[A.VX-42,A.VX+42,A.VZ-27,A.VZ+66]};
   const mine=new Set(); sc.children.forEach(c=>{});
   for(const [k,r] of Object.entries(regions)){ const hits=[];
     sc.children.forEach(c=>{ if(c.isLight||c.isCamera) return; const b=new T.Box3().setFromObject(c); if(!isFinite(b.min.x)) return; const sx=b.max.x-b.min.x,sz=b.max.z-b.min.z; if(sx>300||sz>300) return; if(b.max.x<r[0]||b.min.x>r[1]||b.max.z<r[2]||b.min.z>r[3]) return; if(b.min.y>12) return;
       const own=(c===sc.userData.plaza)||(c.children&&c.children.length>20&&Math.abs(c.position.x-A.VX)<0.01&&Math.abs(c.position.z-A.VZ)<0.01);
       hits.push([c.type,c.children.length,+b.min.x.toFixed(0),+b.max.x.toFixed(0),+b.min.z.toFixed(0),+b.max.z.toFixed(0),+b.max.y.toFixed(1),own?'OWN':'']); });
     out[k]=hits.filter(h=>h[7]!=='OWN').slice(0,40);
     out[k+'_cols']=d.colliders.filter(c=>c.maxX>r[0]&&c.minX<r[1]&&c.maxZ>r[2]&&c.minZ<r[3]&&c.topY<90).length; }
   return out;})));
},{width:480,height:300});
