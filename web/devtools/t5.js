const run=require('./run2.js');
run(async p=>{
  const res=await p.evaluate(()=>{
    const d=__dbg, A=ROX_ADDON, out={};
    const step=0.5;
    function bfs(sx,sz,x0,x1,z0,z1){
      const key=(i,j)=>i+','+j, seen=new Map(); const q=[[Math.round(sx/step),Math.round(sz/step),d.cfh(sx,sz,0.0)]]; seen.set(key(q[0][0],q[0][1]),q[0][2]);
      while(q.length){ const [i,j,y]=q.shift(); for(const [a,b] of [[1,0],[-1,0],[0,1],[0,-1]]){ const ni=i+a,nj=j+b,x=ni*step+0.13,z=nj*step+0.07; if(x<x0||x>x1||z<z0||z>z1) continue; const k=key(ni,nj); if(seen.has(k)) continue; if(d.cww(x,z,y)) continue; const ny=d.cfh(x,z,y); if(ny-y>1.3) continue; seen.set(k,ny); q.push([ni,nj,ny]); } }
      return seen;
    }
    // villa from garden
    const sx=A.VX+1, sz=A.VZ+50; const seen=bfs(sx,sz,A.VX-60,A.VX+60,A.VZ-40,A.VZ+70);
    const reach=(x,z)=>seen.has(Math.round(x/step)+','+Math.round(z/step));
    out.seats=A.VSEATS.map((s,i)=>{ const dx=Math.sin(s.yaw),dz=Math.cos(s.yaw); const pts=[[s.x-dx*3.6,s.z-dz*3.6],[s.x-dx*2.3,s.z-dz*2.3],[s.x+dx*3.4,s.z+dz*3.4],[s.x+dz*3.6,s.z-dx*3.6],[s.x-dz*3.6,s.z+dx*3.6]]; return pts.some(([x,z])=>reach(x,z))?1:0; }).join('');
    out.seatCount=A.VSEATS.length;
    out.rooms={living:reach(A.VX-12,A.VZ-4),office:reach(A.VX-20,A.VZ+8),dining:reach(A.VX+22,A.VZ-3),kitchen:reach(A.VX+22,A.VZ+4),hall:reach(A.VX+1,A.VZ),terrace:reach(A.VX-12,A.VZ+30),pianoStool:reach(A.VX-18,A.VZ-16.5)};
    out.floorInside=d.cfh(A.VX+1,A.VZ+10,0.5); out.wallBlock=d.cww(A.VX-20,A.VZ+21.4,0.5); out.doorFree=d.cww(A.VX+1,A.VZ+21.4,0.5);
    out.floorFromGround=d.cfh(A.VX+1,A.VZ+24,0);
    // plaza: walk from gate up lookout
    const pz=bfs(A.PX,A.PZ+36,A.PX-45,A.PX+45,A.PZ-32,A.PZ+36);
    let maxy=0,mc=0; pz.forEach(v=>{ if(v>maxy)maxy=v; if(v>0.5)mc++; });
    out.plazaMaxY=maxy; out.plazaElevatedCells=mc; out.plazaCells=pz.size; out.slopes=A.SLOPES.length;
    out.cycles=d.parkCycles.length;
    return out;
  });
  console.log(JSON.stringify(res,null,1));
},{width:480,height:300});
