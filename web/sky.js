/* ===== Sky: floating island with the Loarre castle, clouds, (later) angel staircase + rideable dragon ===== */
(function(){
const SX=-110,SZ=193,SY=85,ISL_R=74,CASTLE_W=104;     /* island centre, deck height, island radius, castle width */
const L=c=>new THREE.Color(c).convertSRGBToLinear(),lam=(c,o)=>new THREE.MeshLambertMaterial(Object.assign({color:L(c)},o||{}));
let root=null,clouds=[],rocks=[],castle=null,done=false;

/* soft cloud puff texture */
function puffTex(){const c=document.createElement('canvas');c.width=c.height=128;const g=c.getContext('2d'),r=g.createRadialGradient(64,64,4,64,64,64);
 r.addColorStop(0,'rgba(255,255,255,.95)');r.addColorStop(.5,'rgba(255,255,255,.55)');r.addColorStop(1,'rgba(255,255,255,0)');g.fillStyle=r;g.fillRect(0,0,128,128);return new THREE.CanvasTexture(c)}

/*@include sky_castle.js@*/

/* island: rock face + rocky inverted cone below + floating rocks (the walkable top, trees and grass come from sky_castle.js) */
function island(){
 const deck=new THREE.Mesh(new THREE.CylinderGeometry(ISL_R,ISL_R-1.5,2.4,56,1,true),new THREE.MeshLambertMaterial({map:textures().rock}));   /* rock face + grass drips; the grass top is meadow()'s disc */
 deck.position.set(SX,SY-1.2,SZ);deck.receiveShadow=true;root.add(deck);
 /* rocky underside, jittered cone */
 const D=58,g=new THREE.ConeGeometry(ISL_R-1.5,D,40,9,true).toNonIndexed(),p=g.attributes.position,col=[];
 for(let i=0;i<p.count;i++){const x=p.getX(i),y=p.getY(i),z=p.getZ(i),t=(y+D/2)/D,a=Math.atan2(z,x),
   j=1+.14*Math.sin(a*5+y*.3)+.09*Math.sin(a*11-y*.5)+.05*Math.sin(a*23+y);
  p.setXYZ(i,x*j,y+(t<.98?Math.sin(a*3+y)*1.2:0),z*j);
  const k=.55+.35*Math.sin(a*7+y*.4)*Math.sin(y*.2)+.2*t,c=new THREE.Color().setHSL(.07,.18,Math.max(.22,Math.min(.55,k*.55))).convertSRGBToLinear();col.push(c.r,c.g,c.b)}
 g.setAttribute('color',new THREE.Float32BufferAttribute(col,3));g.computeVertexNormals();
 const rock=new THREE.Mesh(g,new THREE.MeshLambertMaterial({vertexColors:true}));rock.rotation.x=Math.PI;rock.position.set(SX,SY-2.4-D/2,SZ);root.add(rock);
 /* hanging stalactites + small floating rocks */
 for(let i=0;i<9;i++){const a=i*.7+.3,r=ISL_R*(.2+.5*((i*37)%10)/10),s=2+((i*53)%7);const m=new THREE.Mesh(new THREE.IcosahedronGeometry(s,0),lam(0x6b5c4e));
  m.position.set(SX+Math.cos(a)*r,SY-D+6-((i*29)%9),SZ+Math.sin(a)*r);m.scale.y=1.8;root.add(m)}
 for(let i=0;i<7;i++){const a=i*.9+2,r=ISL_R+10+((i*31)%14),s=2.5+((i*17)%5),m=new THREE.Mesh(new THREE.IcosahedronGeometry(s,0),lam(0x7a6a58));
  m.position.set(SX+Math.cos(a)*r,SY-6+((i*41)%16)-8,SZ+Math.sin(a)*r);m.userData={y:m.position.y,p:i};root.add(m);rocks.push(m)}
}

/* cloud ring under/around the island */
function cloudRing(){
 const tx=puffTex(),n=26;
 for(let i=0;i<n;i++){const m=new THREE.SpriteMaterial({map:tx,transparent:true,opacity:.55+.3*((i*7)%4)/4,depthWrite:false,fog:false}),s=new THREE.Sprite(m),
   a=i/n*6.283,r=ISL_R*(.6+.7*((i*13)%7)/7),sc=34+((i*19)%6)*9;
  s.scale.set(sc,sc*.5,1);s.position.set(SX+Math.cos(a)*r,SY-22-((i*23)%7)*4,SZ+Math.sin(a)*r);s.userData={a,r,y:s.position.y,sp:.012+((i*5)%4)*.004};root.add(s);clouds.push(s)}
}

/* the castle model (photo-scan, unlit/baked): auto-fit to CASTLE_W and stand it on the deck */
function loadCastle(){
 new THREE.GLTFLoader().load(window.SKY_CASTLE_GLB||'sky_castle.glb',g=>{
  const m=g.scene;m.traverse(n=>{if(n.isMesh){n.frustumCulled=true;if(n.material){n.material.side=THREE.FrontSide}}});
  const b=new THREE.Box3().setFromObject(m),sz=b.getSize(new THREE.Vector3()),s=CASTLE_W/Math.max(sz.x,sz.z);
  m.scale.multiplyScalar(s);m.updateMatrixWorld(true);const b2=new THREE.Box3().setFromObject(m),c=b2.getCenter(new THREE.Vector3());
  m.position.set(SX-c.x,SY-b2.min.y-sz.y*s*.18,SZ-c.z);   /* lower 18% of the hill sinks under the deck */
  root.add(m);castle=m;window.SKY.castle=m;
 },undefined,e=>console.error('sky castle',e));
}


/* ================= ANGEL STAIRCASE: floating marble steps spiralling from the ground up to the island rim ================= */
const RISER=.5,N=Math.round(SY/RISER),SR=13,SW=5.4,TURNS=2.75,SA=Math.PI*2*TURNS/N,AX=SX,AZ=SZ+ISL_R+SR,PHI0=Math.PI-(N-1)*SA-SA/2;   /* last step points at the island centre */
let wings=[],halos=[],sparks=null,pillar=null,climb={ph:0,on:false,px:0,pz:0};
const phiOf=i=>PHI0+(i+.5)*SA;
const rotYof=phi=>Math.atan2(-Math.cos(phi),Math.sin(phi));       /* local +X -> radial outward */
function merge(gs){let n=0;gs.forEach(g=>n+=g.attributes.position.count);const P=new Float32Array(n*3),Nn=new Float32Array(n*3);let o=0;
 gs.forEach(g=>{P.set(g.attributes.position.array,o*3);Nn.set(g.attributes.normal.array,o*3);o+=g.attributes.position.count});
 const m=new THREE.BufferGeometry();m.setAttribute('position',new THREE.BufferAttribute(P,3));m.setAttribute('normal',new THREE.BufferAttribute(Nn,3));return m}
/* one angel wing: three fanned layers of feathers, shoulder at the origin, reaching along +X and up */
function wingGeo(){const parts=[],ly=[{n:8,len:[5.2,9.5],w:.95,a0:70,a1:-18,z:0},{n:7,len:[3.2,6.2],w:.8,a0:78,a1:-5,z:.05},{n:6,len:[1.8,3.4],w:.6,a0:86,a1:10,z:.1}];
 ly.forEach(l=>{for(let j=0;j<l.n;j++){const f=j/(l.n-1),ang=(l.a0+(l.a1-l.a0)*f)*Math.PI/180,len=l.len[0]+(l.len[1]-l.len[0])*Math.sin(Math.PI*(.25+.75*f)),sh=new THREE.Shape();
  sh.moveTo(0,0);sh.quadraticCurveTo(l.w,len*.45,.12,len);sh.quadraticCurveTo(-l.w*.5,len*.5,0,0);
  const g=new THREE.ShapeGeometry(sh,4).toNonIndexed();g.rotateZ(ang-Math.PI/2);g.translate(0,0,l.z+f*.02);parts.push(g)}});return merge(parts)}
const spark=()=>{const c=document.createElement('canvas');c.width=c.height=32;const g=c.getContext('2d'),r=g.createRadialGradient(16,16,0,16,16,16);r.addColorStop(0,'rgba(255,250,220,1)');r.addColorStop(.4,'rgba(255,225,140,.6)');r.addColorStop(1,'rgba(255,225,140,0)');g.fillStyle=r;g.fillRect(0,0,32,32);return new THREE.CanvasTexture(c)};

function stairs(){
 const g=new THREE.Group();root.add(g);
 const marble=new THREE.MeshLambertMaterial({color:L(0xf7f3ff),emissive:L(0x3a3354)}),gold=new THREE.MeshLambertMaterial({color:L(0xffd36b),emissive:L(0x9a6c10)});
 const tread=SA*SR*1.1,step=new THREE.InstancedMesh(new THREE.BoxGeometry(SW,.45,tread),marble,N),trim=new THREE.InstancedMesh(new THREE.BoxGeometry(SW+.3,.1,tread+.1),gold,N),d=new THREE.Object3D();
 for(let i=0;i<N;i++){const f=phiOf(i);d.position.set(AX+Math.sin(f)*SR,(i+1)*RISER-.225,AZ+Math.cos(f)*SR);d.rotation.set(0,rotYof(f),0);d.updateMatrix();step.setMatrixAt(i,d.matrix);
  d.position.y=(i+1)*RISER-.02;d.updateMatrix();trim.setMatrixAt(i,d.matrix);step.setColorAt(i,L(i%2?0xffffff:0xf1ecff))}
 step.castShadow=true;step.frustumCulled=trim.frustumCulled=false;g.add(step,trim);
 /* gold handrails on both sides (helix tubes) + thin posts */
 for(const side of[-1,1]){const r=SR+side*(SW/2+.15),pts=[];for(let i=0;i<=N;i+=2){const f=PHI0+i*SA;pts.push(new THREE.Vector3(AX+Math.sin(f)*r,i*RISER+1.15,AZ+Math.cos(f)*r))}
  g.add(new THREE.Mesh(new THREE.TubeGeometry(new THREE.CatmullRomCurve3(pts),N*2,.09,5,false),gold))}
 const posts=new THREE.InstancedMesh(new THREE.CylinderGeometry(.06,.06,1.1,5),gold,Math.ceil(N/3)*2);let q=0;
 for(let i=0;i<N;i+=3)for(const side of[-1,1]){const f=phiOf(i),r=SR+side*(SW/2+.15);d.position.set(AX+Math.sin(f)*r,(i+1)*RISER+.5,AZ+Math.cos(f)*r);d.rotation.set(0,0,0);d.updateMatrix();posts.setMatrixAt(q++,d.matrix)}
 posts.frustumCulled=false;g.add(posts);
 /* central pillar of light + drifting sparkles */
 pillar=new THREE.Mesh(new THREE.CylinderGeometry(2.4,2.4,SY+40,24,1,true),new THREE.MeshBasicMaterial({color:0xfff0b8,transparent:true,opacity:.2,side:THREE.DoubleSide,depthWrite:false,blending:THREE.AdditiveBlending,fog:false}));
 pillar.position.set(AX,(SY+40)/2,AZ);g.add(pillar);
 const core=new THREE.Mesh(new THREE.CylinderGeometry(.5,.5,SY+40,8,1,true),new THREE.MeshBasicMaterial({color:0xffffff,transparent:true,opacity:.5,depthWrite:false,blending:THREE.AdditiveBlending,fog:false}));core.position.copy(pillar.position);g.add(core);
 const NP=170,pp=new Float32Array(NP*3);sparks=new THREE.Points(new THREE.BufferGeometry(),new THREE.PointsMaterial({map:spark(),size:1.6,transparent:true,depthWrite:false,blending:THREE.AdditiveBlending,color:0xfff2c0,fog:false}));
 sparks.geometry.setAttribute('position',new THREE.BufferAttribute(pp,3));sparks.frustumCulled=false;sparks.userData.ph=Array.from({length:NP},(_,i)=>({a:i*2.399,r:4+((i*37)%13),y:(i*53%97)/97,s:.025+((i*7)%5)*.01}));g.add(sparks);
 /* wings: a big gate pair at the first step, a pair at the top, small pairs along the rails; halos above both gates */
 const wg=wingGeo(),wm=new THREE.MeshLambertMaterial({color:0xffffff,emissive:L(0x6a6a88),side:THREE.DoubleSide});
 const addWings=(i,sc,lift,gate)=>{const f=phiOf(i),u=[Math.sin(f),Math.cos(f)],base=new THREE.Vector3(AX+u[0]*SR,(i+1)*RISER+lift,AZ+u[1]*SR);
  for(const side of[-1,1]){const w=new THREE.Mesh(wg,wm),o=SW/2+(gate?1.3:.5);w.position.set(base.x+u[0]*side*o,base.y,base.z+u[1]*side*o);
   w.scale.set(sc,sc,sc);w.rotation.y=rotYof(f)+(side<0?Math.PI:0);w.userData={base:side*(.12+.05*Math.random()),ph:i*.3+side,amp:gate?.16:.22};g.add(w);wings.push(w)}};
 addWings(1,1.55,2.6,true);addWings(N-2,1.55,2.6,true);
 for(let i=14;i<N-10;i+=14)addWings(i,.3,1.25,false);
 for(const i of[1,N-2]){const f=phiOf(i),h=new THREE.Mesh(new THREE.TorusGeometry(2.8,.16,8,40),new THREE.MeshBasicMaterial({color:0xffe28a,fog:false}));
  h.position.set(AX+Math.sin(f)*SR,(i+1)*RISER+9,AZ+Math.cos(f)*SR);h.rotation.x=Math.PI/2;g.add(h);halos.push(h)}
 /* soft glow disc at the foot of the stairs */
 const gl=new THREE.Mesh(new THREE.CircleGeometry(SR+6,40),new THREE.MeshBasicMaterial({map:puffTex(),transparent:true,opacity:.6,depthWrite:false,blending:THREE.AdditiveBlending,fog:false}));
 gl.rotation.x=-Math.PI/2;gl.position.set(AX,.12,AZ);g.add(gl);
}
/* floor under (x,z): the highest stair top that is at most 0.8 above y, else -1 */
function stairTop(x,z,y){const dx=x-AX,dz=z-AZ,r=Math.hypot(dx,dz);if(Math.abs(r-SR)>SW/2+.05)return -1;
 const phi=Math.atan2(dx,dz);let best=-1;for(let k=-4;k<=4;k++){const idx=Math.floor((phi+k*6.2832-PHI0)/SA);if(idx<0||idx>=N)continue;const top=(idx+1)*RISER;if(top<=y+.8&&top>best)best=top}return best}
/* rails: stand on the edge band while on the stairs and you bump into the rail instead of falling off */
function railHit(x,z,y){const dx=x-AX,dz=z-AZ,r=Math.hypot(dx,dz),e=Math.abs(r-SR)-SW/2;if(e<-.02||e>.55)return false;
 const phi=Math.atan2(dx,dz);for(let k=-4;k<=4;k++){const idx=Math.floor((phi+k*6.2832-PHI0)/SA);if(idx<0||idx>=N)continue;const top=(idx+1)*RISER;if(y>=top-.8&&y<top+1.0)return true}return false}
/* island deck: walkable at deck height; a low invisible fence on the rim (open where the stairs arrive) so nobody steps off by accident */
const onDeck=(x,z)=>Math.hypot(x-SX,z-SZ)<ISL_R-.4;
const rimHit=(x,z,y)=>{if(y<SY-1.2||y>SY+2.5)return false;const r=Math.hypot(x-SX,z-SZ);return r>ISL_R-.5&&r<ISL_R+8&&!(Math.abs(x-SX)<9&&z>SZ+ISL_R-12)};
const _cf=computeFloorHeight;computeFloorHeight=function(x,z,y){let f=_cf(x,z,y);const t=stairTop(x,z,y);if(t>f)f=t;if(y>=SY-1.5&&onDeck(x,z)){if(SY>f)f=SY;const b=cbFloor(x,z,y);if(b>f)f=b}return f};
const _cw=collidesWithWorld;collidesWithWorld=function(x,z,y){return _cw(x,z,y)||railHit(x,z,y)||rimHit(x,z,y)||cbHit(x,z,y)};

/* ================= DRAGON: hovers near the foot of the stairs; press Ride (E) next to it to climb on, then fly it ================= */
const DR={pivot:null,cal:null,mixer:null,saddle:null,toes:[],snapped:false,idx:-1,riding:false,x:SX-7,z:SZ+15,y:SY,yaw:.35,speed:0,vy:0,roll:0,pitch:0,camPrev:null,v:new THREE.Vector3(),sad:new THREE.Vector3()};
const isDragon=i=>i===DR.idx&&DR.idx>=0;
function loadDragon(){
 new THREE.GLTFLoader().load(window.SKY_DRAGON_GLB||'dragon_fly.glb',g=>{
  const m=g.scene;m.traverse(n=>{if(n.isMesh){n.frustumCulled=false;const mt=n.material;if(mt){mt.transparent=true;mt.depthWrite=true;mt.alphaTest=.08;mt.side=THREE.DoubleSide;if(mt.metalness!==undefined){mt.metalness=Math.min(mt.metalness,.15);mt.roughness=Math.max(mt.roughness,.75)}}}});
  m.updateMatrixWorld(true);const b=new THREE.Box3().setFromObject(m),sz=b.getSize(new THREE.Vector3()),sc=36/Math.max(sz.x,sz.z);   /* wingspan 36 */
  m.scale.multiplyScalar(sc);m.updateMatrixWorld(true);const b2=new THREE.Box3().setFromObject(m);m.position.sub(b2.getCenter(new THREE.Vector3()));m.updateMatrixWorld(true);
  /* find which way the head points (pelvis -> head) and turn the model so that is +Z */
  const head=m.getObjectByName('Bip01_Head_9'),pel=m.getObjectByName('Bip01_Pelvis_3'),a=new THREE.Vector3(),c=new THREE.Vector3();
  let yaw0=0;if(head&&pel){head.getWorldPosition(a);pel.getWorldPosition(c);yaw0=Math.atan2(a.x-c.x,a.z-c.z)}
  DR.cal=new THREE.Group();DR.cal.rotation.y=-yaw0;DR.cal.add(m);DR.pivot=new THREE.Group();DR.pivot.add(DR.cal);root.add(DR.pivot);
  DR.saddle=m.getObjectByName('Dummy_Saddle_63')||pel||m;DR.wing=['L','R'].map(n=>{const f=p=>{let r=null;m.traverse(o=>{if(!r&&o.name.startsWith('Bip01_'+n+'_'+p))r=o});return r};return{side:n==='L'?1:-1,u:f('UpperArm'),f:f('Forearm'),h:f('Hand'),t:f('Finger0'),x:(f('Forearm')||{children:[]}).children.filter(c=>/^Bone/.test(c.name)&&c.children[0])}}).filter(w=>w.u&&w.f&&w.h&&w.t);
  DR.seq=0;DR.toes=TOE_NAMES.map(n=>m.getObjectByName(n)).filter(Boolean);
  DR.mixer=new THREE.AnimationMixer(m);if(g.animations&&g.animations[0]){const act=DR.mixer.clipAction(g.animations[0]);act.play()}
  DR.idx=window.BENCH.length;window.BENCH.push({x:DR.x,z:DR.z,ry:0,dragon:true});window.SKY.dragon=DR;
 },undefined,e=>console.error('sky dragon',e));
}
/* the dragon lives on the ground for good: it walks (never flies), its feet are pinned to the floor, and it is blocked by buildings and the angel stairs */
const gFloor=(x,z)=>Math.hypot(x-SX,z-SZ)<ISL_R+2?SY:_cf(x,z,.6);   /* on the island the floor is the deck, not the ground far below */
const TOE_NAMES=['Bip01_L_Toe0Nub_83','Bip01_L_Toe1Nub_86','Bip01_L_Toe2Nub_89','Bip01_R_Toe0Nub_70','Bip01_R_Toe1Nub_73','Bip01_R_Toe2Nub_76'];
const dragonBlocked=(x,z)=>{if(Math.hypot(x-AX,z-AZ)<SR+SW/2+9)return true;
 const r=Math.hypot(x-SX,z-SZ);if(r<ISL_R+2){if(r>ISL_R-7)return true;const y=SY+.6,k=3.5;return cbHit(x,z,y)||cbHit(x+k,z,y)||cbHit(x-k,z,y)||cbHit(x,z+k,y)||cbHit(x,z-k,y)}
 return _cw(x,z,.6)};
/* in the air only the castle wall square is solid below roof height (you can circle inside the yard, not cross the walls) */
const flyBlocked=(x,z)=>{const ins=(a,b)=>Math.abs(a-SX)<CW+3&&Math.abs(b-SZ)<CW+3;return DR.y<SY+32&&ins(x,z)!==ins(DR.x,DR.z)};
function dragonStep(dt,t){
 if(!DR.pivot)return;
 const sit=worldState.sit,rid=!!(sit&&sit.kind==='bench'&&isDragon(sit.index));
 if(rid&&!DR.riding){DR.wingUntil=t+2.5;DR.riding=true;DR.camPrev=worldState.camDistance;worldState.camDistance=Math.max(worldState.camDistance,26);showToast('Dragon! Joystick = move, hold JUMP = fly up, let go = glide down, Exit = get off')}
 if(!rid&&DR.riding){DR.riding=false;worldState.camDistance=DR.camPrev||worldState.camDistance;DR.speed=0;
  let ox=DR.x+Math.cos(DR.yaw)*8,oz=DR.z-Math.sin(DR.yaw)*8;
  for(const [rr,aa] of[[8,0],[8,Math.PI],[10,.7],[10,-.7],[10,2.4],[10,-2.4],[12,1.5],[12,-1.5]]){const cx=DR.x+Math.cos(DR.yaw+aa)*rr,cz=DR.z-Math.sin(DR.yaw+aa)*rr;if(!_cw(cx,cz,gFloor(cx,cz)+.1)&&!cbHit(cx,cz,gFloor(cx,cz)+.1)){ox=cx;oz=cz;break}}
  DR.vy=0;const hi=DR.y-gFloor(DR.x,DR.z);
  if(hi>2.5){playerState.position.set(DR.x+Math.cos(DR.yaw)*6,DR.y,DR.z-Math.sin(DR.yaw)*6);playerState.velocity.set(0,0,0);if(!worldState.isFlying)toggleFlyMode()}
  else{playerState.position.set(ox,gFloor(ox,oz),oz);playerState.velocity.set(0,0,0)}}
 const bound=WORLD_LIMIT-8;let ts=.25;
 const flown=others_().some(s=>s.rd&&s.rd[0]==='bench'&&isDragon(s.rd[1])&&s.rd[2]===0);
 if(DR.riding&&social.seat===1&&!flown){DR.orph=(DR.orph||0)+dt;if(DR.orph>1.5){social.seat=0;DR.orph=0;showToast('You are steering the dragon now')}}else DR.orph=0;
 if(DR.riding&&social.seat===0){
  if(DR.goal||!DR.mine){DR.seq+=1;DR.goal=null;DR.mine=true}
  const ax=getMoveAxes(),cf=[Math.sin(worldState.camYaw),Math.cos(worldState.camYaw)],mx=cf[0]*ax.forward-cf[1]*ax.right,mz=cf[1]*ax.forward+cf[0]*ax.right,mag=Math.min(1,Math.hypot(mx,mz));
  DR.dyaw=0;if(mag>.08){const ty=Math.atan2(mx,mz);let d=ty-DR.yaw;while(d<-Math.PI)d+=6.2832;while(d>Math.PI)d-=6.2832;DR.dyaw=d*Math.min(1,dt*2.6)/Math.max(dt,.001);DR.yaw+=d*Math.min(1,dt*2.6)}
  const air0=DR.y>gFloor(DR.x,DR.z)+1.5;DR.speed+=((mag>.08?(air0?30:15)*mag:0)-DR.speed)*Math.min(1,dt*(air0?1.6:2.2));
  const nx=Math.max(-bound,Math.min(bound,DR.x+Math.sin(DR.yaw)*DR.speed*dt)),nz=Math.max(-bound,Math.min(bound,DR.z+Math.cos(DR.yaw)*DR.speed*dt));
  const blk=air0?flyBlocked:dragonBlocked;
  if(!blk(nx,nz)){DR.x=nx;DR.z=nz}else if(!blk(nx,DR.z))DR.x=nx;else if(!blk(DR.x,nz))DR.z=nz;else DR.speed=0;
  {const f=gFloor(DR.x,DR.z);let up=0;if(pressedKeys['Space']||touchFlyAltitude.up)up=1;else if(pressedKeys['ShiftLeft']||pressedKeys['ShiftRight']||touchFlyAltitude.down)up=-1;
   DR.vy+=((up?up*16:(DR.y>f+.3?-5:0))-DR.vy)*Math.min(1,dt*2.5);
   if(DR.vy>.2||DR.y>f+.05){DR.y=Math.min(f+260,DR.y+DR.vy*dt);if(DR.y<=f){DR.y=f;DR.vy=0;DR.snapped=false}}
   if(up>0)DR.wingUntil=t+.3}
  ts=air0?.9+DR.speed/38+Math.max(0,DR.vy)/40:.4+DR.speed/22;
 }else{DR.mine=false;DR.speed*=1-Math.min(1,dt*3);netDragon(dt);const f=gFloor(DR.x,DR.z);
  if(DR.ty!=null&&DR.ty>f+1.2){DR.y+=(DR.ty-DR.y)*Math.min(1,dt*6);DR.vy=0}else if(DR.y>f+.05){DR.y=Math.max(f,DR.y-7*dt);if(DR.y<=f)DR.snapped=false}
  ts=DR.y>f+1.2?.9:.25+DR.speed/22}
 if(DR.y>gFloor(DR.x,DR.z)+1.5){DR.pitch+=(-Math.atan2(DR.vy,Math.max(10,DR.speed))*.7-DR.pitch)*Math.min(1,dt*3);DR.roll+=(Math.max(-.6,Math.min(.6,-(DR.dyaw||0)*.32))-DR.roll)*Math.min(1,dt*3)}
 else{DR.pitch*=1-Math.min(1,dt*4);DR.roll*=1-Math.min(1,dt*4)}
 const B=window.BENCH[DR.idx];B.x=DR.x;B.z=DR.z;
 DR.pivot.position.set(DR.x,DR.y,DR.z);DR.pivot.rotation.set(0,DR.yaw,0,'YXZ');
 const airN=DR.y>gFloor(DR.x,DR.z)+1.2;DR.mixer.update(dt*ts);DR.pivot.updateMatrixWorld(true);if(!airN)fold(t);
 /* pin the lowest toe to the ground (the animation moves the body up and down, the feet stay planted) */
 let lo=1e9;for(const b of DR.toes){b.getWorldPosition(DR.v);if(DR.v.y<lo)lo=DR.v.y}
 if(!airN&&DR.vy<.5&&lo<1e8){const e=gFloor(DR.x,DR.z)-lo;DR.y+=DR.snapped?e*Math.min(1,dt*8):e;DR.snapped=true;DR.pivot.position.y=DR.y;DR.pivot.updateMatrixWorld(true)}
 DR.saddle.getWorldPosition(DR.sad);
}
/* standing/walking dragon: aim the wing bones so the wings lie folded along the back */
const Q1=new THREE.Quaternion(),Q2=new THREE.Quaternion(),V1=new THREE.Vector3(),V2=new THREE.Vector3(),UP=new THREE.Vector3(0,1,0);
function aim(bone,child,x,y,z){bone.updateWorldMatrix(true,true);bone.getWorldPosition(V1);child.getWorldPosition(V2);V2.sub(V1).normalize();V1.set(x,y,z).normalize().applyAxisAngle(UP,DR.yaw);
 Q1.setFromUnitVectors(V2,V1);bone.getWorldQuaternion(Q2);Q1.multiply(Q2);bone.parent.getWorldQuaternion(Q2);bone.quaternion.copy(Q2.invert().multiply(Q1));bone.updateWorldMatrix(false,true)}
function fold(t){if(!DR.wing)return;const b=Math.sin(t*1.3)*.03;for(const w of DR.wing){const k=w.side;aim(w.u,w.f,k*.3,.22+b,-.93);aim(w.f,w.h,k*.14,.12+b,.98);aim(w.h,w.t,k*.12,-.22,-1);w.x.forEach((q,i)=>aim(q,q.children[0],k*(.14+.05*i),.12-.12*i+b,-1))}}
/* online: the seat-0 rider walks the dragon; its resting spot travels in every player's state as dg=[x,z,yaw,seq] (highest seq wins) */
const others_=()=>Object.keys(others).filter(id=>id!=='bot').map(id=>others[id].st).filter(Boolean);
const turn=(a,b)=>{let d=b-a;while(d<-Math.PI)d+=6.2832;while(d>Math.PI)d-=6.2832;return d};
window.SKY_DG=()=>DR.seq?[Math.round(DR.x*100)/100,Math.round(DR.z*100)/100,Math.round(DR.yaw*100)/100,DR.seq,Math.round(DR.y*10)/10]:0;
function netDragon(dt){let top=null;for(const s of others_()){const d=s.dg;if(Array.isArray(d)&&d.every(Number.isFinite)&&(!top||d[3]>top[3]))top=d}
 if(top&&top[3]>DR.seq){DR.seq=top[3];DR.goal=top}else if(top&&top[3]===DR.seq&&DR.goal)DR.goal=top;
 const g=DR.goal;if(!g)return;DR.ty=Number.isFinite(g[4])?g[4]:null;const k=Math.min(1,dt*9),dx=g[0]-DR.x,dz=g[1]-DR.z,far=Math.hypot(dx,dz);DR.speed=Math.min(15,far*9);
 if(far>25){DR.x=g[0];DR.z=g[1];DR.snapped=false}else{DR.x+=dx*k;DR.z+=dz*k}DR.yaw+=turn(DR.yaw,g[2])*k}
/* rider pose: sit astride the saddle (a second rider sits behind) */
const _sa=seatAvatar;seatAvatar=function(parts,kind,index,seat,t){
 if(!(kind==='bench'&&isDragon(index)))return _sa.apply(this,arguments);
 const g=parts.group;g.scale.set(1,1,1);g.rotation.set(DR.pitch*.5,DR.yaw,DR.roll*.4,'YXZ');g.position.set(0,0,0);g.updateWorldMatrix(true,true);
 const have=new THREE.Vector3(),want=new THREE.Vector3(),o=new THREE.Vector3();
 parts.leftLeg.getWorldPosition(have);parts.rightLeg.getWorldPosition(o);have.add(o).multiplyScalar(.5);
 want.copy(DR.sad);want.y+=.5;if(seat){want.x-=Math.sin(DR.yaw)*2.6;want.z-=Math.cos(DR.yaw)*2.6}
 g.position.copy(want).sub(have);
 const k=Math.sin(t*3)*.05;parts.leftLeg.rotation.set(-1.15,0,.6);parts.rightLeg.rotation.set(-1.15,0,-.6);
 parts.leftArm.rotation.set(-1.05+k,0,.18);parts.rightArm.rotation.set(-1.05-k,0,-.18);g.updateWorldMatrix(true,true)};
const _myr=myRide;myRide=function(){const r=_myr();if(r&&r[0]==='bench'&&isDragon(r[1]))return null;return r};   /* the dragon is local-only for now */
const _url=updateRideButtonLabel;updateRideButtonLabel=function(){_url();if(DR.riding){const b=document.getElementById('btn-hud-drive');if(b)b.textContent='Get off [E]'}};

/* wing sound: loops while the dragon moves (and for a moment after you climb on); quiet, fades with distance, off when the game sound is muted */
let wingA=null;
function wingSound(t,dt){
 const muted=(document.getElementById('btn-hud-sound')||{}).textContent==='Muted';
 if(!wingA){wingA=new Audio(window.SKY_WING||'dragon_wings.mp3');wingA.loop=true;wingA.volume=0;wingA.preload='auto'}
 let v=0;
 if(DR.pivot&&!muted&&(DR.speed>1.5||t<(DR.wingUntil||0))){const d=Math.hypot(DR.x-playerState.position.x,DR.z-playerState.position.z);
  v=DR.riding?.16+.1*Math.min(1,DR.speed/15):.22*Math.max(0,1-d/70)}
 wingA.volume=Math.max(0,Math.min(1,wingA.volume+(v-wingA.volume)*Math.min(1,dt*4)));
 if(v>.01){if(wingA.paused&&performance.now()-(wingA._try||0)>1000){wingA._try=performance.now();wingA.play().catch(()=>{})}}
 else if(!wingA.paused&&wingA.volume<.01)wingA.pause()}
function build(){root=new THREE.Group();root.userData.dyn=true;worldScene.add(root);island();cloudRing();buildCastle();meadow();if(window.SKY_SCAN_CASTLE)loadCastle();stairs();loadDragon()}
const _i=initWorldOnce;initWorldOnce=function(){_i();if(!done&&worldInitialized){done=true;try{build()}catch(e){console.error('sky',e)}}};
const _u=updateWorldEntities;updateWorldEntities=function(dt,t){TW.value=t;dragonStep(dt,t);try{wingSound(t,dt)}catch(e){}_u(dt,t);
 for(const c of clouds){const u=c.userData;u.a+=u.sp*dt;c.position.x=SX+Math.cos(u.a)*u.r;c.position.z=SZ+Math.sin(u.a)*u.r}
 for(const r of rocks){r.position.y=r.userData.y+Math.sin(t*.6+r.userData.p)*1.4;r.rotation.y+=dt*.1}
 /* angel stairs life: wings flap, halos spin, sparkles rise */
 for(const w of wings){const u=w.userData;w.rotation.z=u.base+Math.sin(t*1.6+u.ph)*u.amp}
 for(const h of halos)h.rotation.z+=dt*1.2;
 if(sparks){const pa=sparks.geometry.attributes.position,H=SY+34;sparks.userData.ph.forEach((s,i)=>{const yy=((s.y+t*s.s)%1)*H,a=s.a+t*.35+yy*.05;pa.setXYZ(i,AX+Math.cos(a)*s.r,yy,AZ+Math.sin(a)*s.r)});pa.needsUpdate=true}
 if(pillar)pillar.material.opacity=.17+.05*Math.sin(t*1.3);
 /* climbing animation: high knees, forward lean, arm pump while walking up the stairs */
 const P=playerState,pr=P.parts;
 if(pr&&P.onGround&&!worldState.isFlying&&!worldState.sit&&!worldState.drivingVehicle&&!worldState.sailingBoat&&!worldState.ridingCycle&&!worldState.ridingSwing&&stairTop(P.position.x,P.position.z,P.position.y)>0&&Math.abs(P.position.y-stairTop(P.position.x,P.position.z,P.position.y))<.3){
  const mv=Math.hypot(P.position.x-climb.px,P.position.z-climb.pz)/Math.max(dt,.001);
  if(mv>2){climb.ph+=dt*11;const s=Math.sin(climb.ph),c=Math.cos(climb.ph);
   pr.leftLeg.rotation.x=-.55-.75*Math.max(0,s);pr.rightLeg.rotation.x=-.55-.75*Math.max(0,-s);
   pr.leftArm.rotation.x=-.5*s;pr.rightArm.rotation.x=.5*s;pr.group.rotation.x=.18;pr.torso.position.y=2.82+Math.abs(c)*.12}
  else{pr.group.rotation.x=0}
 }
 climb.px=playerState.position.x;climb.pz=playerState.position.z;
};

window.SKY={x:SX,y:SY,z:SZ,R:ISL_R,
 stairsBase:[AX,AZ],go(){if(worldState.sit||worldState.drivingVehicle||worldState.sailingBoat||worldState.ridingCycle||worldState.ridingSwing)toggleInteraction();
  if(worldState.isFlying)toggleFlyMode();playerState.position.set(SX,SY+.5,SZ+ISL_R-10);playerState.velocity.set(0,0,0);showToast('Sky Castle')}};
})();
