// Offline walkability test for the sky castle colliders (no browser / three.js needed).
//   node web/devtools/sky_reach.js
// Loads web/sky_castle.js with a stub THREE, builds walls/keep/courtyard colliders, then BFS-walks from the road end
// (step-up 0.8, same rules as cbHit/cbFloor) and prints which areas are reachable. Every line below must say true.
const fs=require('fs'),path=require('path');
const src=fs.readFileSync(path.join(__dirname,'..','sky_castle.js'),'utf8');
const pre=`const SX=-110,SZ=193,SY=85,ISL_R=74;
const mk=()=>new Proxy(function(){},{get:(t,k)=>k==='then'?undefined:mk(),set:()=>true,apply:()=>mk(),construct:()=>mk()});
const THREE=mk(),root=mk(),L=c=>c,puffTex=()=>({}),document={createElement:()=>mk()},window={},AX=0,AZ=0;\n`;
let s=src.replace(/^const box=/m,'let box=');
const post=`
box=()=>{};put=()=>{};torch=()=>{};flag=()=>{};banner=()=>{};pyramid=()=>{};merlonLine=()=>{};slits=()=>{};door=()=>{};
curtainWalls();keep();courtyard();
const onDeck=(x,z)=>Math.hypot(x-SX,z-SZ)<ISL_R-.4;
const floorAt=(x,z,y)=>{let f=-1e9;if(onDeck(x,z)&&y>=SY-1.5)f=SY;const b=cbFloor(x,z,y);if(b>f)f=b;return f};
const ST=.5,key=(x,z,y)=>Math.round(x/ST)+','+Math.round(z/ST)+','+Math.round(y*10),start=[SX,SZ+64,SY],seen=new Map([[key(...start),start]]),q=[start];
while(q.length){const [x,z,y]=q.shift();for(const [dx,dz] of[[1,0],[-1,0],[0,1],[0,-1],[.7,.7],[-.7,.7],[.7,-.7],[-.7,-.7]]){const nx=x+dx*ST,nz=z+dz*ST;
 if(!onDeck(nx,nz)||cbHit(nx,nz,y))continue;const f=floorAt(nx,nz,y);if(f<-1e8||f>y+.8)continue;const k=key(nx,nz,f);if(seen.has(k))continue;seen.set(k,[nx,nz,f]);q.push([nx,nz,f])}}
const at=(x,z,h)=>[...seen.values()].some(p=>Math.abs(p[0]-x)<.6&&Math.abs(p[1]-z)<.6&&Math.abs(p[2]-SY-h)<.3);
const T={'courtyard':at(SX,SZ+15,0),'inside keep hall':at(SX,SZ-8,0),'throne dais':at(SX,SZ-12.2,.7),'outside by gate':at(SX+12,SZ+45,0),
 'wall-walk N':at(SX,SZ-34,9),'wall-walk E':at(SX+34,SZ,9),'wall-walk W':at(SX-34,SZ,9),'wall-walk S-right':at(SX+22,SZ+34,9),'wall-walk S-left':at(SX-22,SZ+34,9),
 'keep terrace':at(SX-9,SZ-8,9.2)&&at(SX+3,SZ-8,9.2)};
const BAD={'inside a wall (must be false)':at(SX+34,SZ-34,0),'inside a tower (must be false)':at(SX+34,SZ+34,0)};
let ok=true;for(const k in T){console.log(k.padEnd(30),T[k]);ok=ok&&T[k]}for(const k in BAD){console.log(k.padEnd(30),BAD[k]);ok=ok&&!BAD[k]}
console.log(ok?'ALL OK':'FAILED');process.exit(ok?0:1);`;
eval(pre+s+post);
