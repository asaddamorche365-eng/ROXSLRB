/* ===== Sky: floating island with the Loarre castle, clouds, (later) angel staircase + rideable dragon ===== */
(function(){
const SX=-110,SZ=193,SY=85,ISL_R=74,CASTLE_W=104;     /* island centre, deck height, island radius, castle width */
const L=c=>new THREE.Color(c).convertSRGBToLinear(),lam=(c,o)=>new THREE.MeshLambertMaterial(Object.assign({color:L(c)},o||{}));
let root=null,clouds=[],rocks=[],castle=null,done=false;

/* soft cloud puff texture */
function puffTex(){const c=document.createElement('canvas');c.width=c.height=128;const g=c.getContext('2d'),r=g.createRadialGradient(64,64,4,64,64,64);
 r.addColorStop(0,'rgba(255,255,255,.95)');r.addColorStop(.5,'rgba(255,255,255,.55)');r.addColorStop(1,'rgba(255,255,255,0)');g.fillStyle=r;g.fillRect(0,0,128,128);return new THREE.CanvasTexture(c)}

/* island: grass deck + rocky inverted cone below */
function island(){
 const deck=new THREE.Mesh(new THREE.CylinderGeometry(ISL_R,ISL_R-1.5,2.4,56,1),[lam(0x6e5a48),lam(0x78b04e),lam(0x5a4a3c)]);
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
 /* a few trees + grass tufts on the rim so the deck feels alive */
 const trunk=lam(0x6b4428),leaf=lam(0x4f8f2e);
 for(let i=0;i<26;i++){const a=i/26*6.283+((i*13)%5)*.05,r=ISL_R-5-((i*7)%4),tx=SX+Math.cos(a)*r,tz=SZ+Math.sin(a)*r,s=.8+((i*11)%5)*.12;
  const t=new THREE.Mesh(new THREE.CylinderGeometry(.35*s,.5*s,3.2*s,6),trunk);t.position.set(tx,SY+1.6*s,tz);root.add(t);
  const c=new THREE.Mesh(new THREE.IcosahedronGeometry(2.6*s,0),leaf);c.position.set(tx,SY+4.4*s,tz);root.add(c)}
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
 step.castShadow=true;g.add(step,trim);
 /* gold handrails on both sides (helix tubes) + thin posts */
 for(const side of[-1,1]){const r=SR+side*(SW/2+.15),pts=[];for(let i=0;i<=N;i+=2){const f=PHI0+i*SA;pts.push(new THREE.Vector3(AX+Math.sin(f)*r,i*RISER+1.15,AZ+Math.cos(f)*r))}
  g.add(new THREE.Mesh(new THREE.TubeGeometry(new THREE.CatmullRomCurve3(pts),N*2,.09,5,false),gold))}
 const posts=new THREE.InstancedMesh(new THREE.CylinderGeometry(.06,.06,1.1,5),gold,Math.ceil(N/3)*2);let q=0;
 for(let i=0;i<N;i+=3)for(const side of[-1,1]){const f=phiOf(i),r=SR+side*(SW/2+.15);d.position.set(AX+Math.sin(f)*r,(i+1)*RISER+.5,AZ+Math.cos(f)*r);d.rotation.set(0,0,0);d.updateMatrix();posts.setMatrixAt(q++,d.matrix)}
 g.add(posts);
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
const _cf=computeFloorHeight;computeFloorHeight=function(x,z,y){let f=_cf(x,z,y);const t=stairTop(x,z,y);if(t>f)f=t;if(y>=SY-1.5&&onDeck(x,z)&&SY>f)f=SY;return f};
const _cw=collidesWithWorld;collidesWithWorld=function(x,z,y){return _cw(x,z,y)||railHit(x,z,y)||rimHit(x,z,y)};

/* ================= DRAGON: hovers near the foot of the stairs; press Ride (E) next to it to climb on, then fly it ================= */
const DR={pivot:null,cal:null,mixer:null,saddle:null,idx:-1,riding:false,x:AX+36,z:AZ-26,y:6,yaw:Math.PI*.75,speed:0,vy:0,roll:0,pitch:0,camPrev:null,v:new THREE.Vector3(),sad:new THREE.Vector3()};
const isDragon=i=>i===DR.idx&&DR.idx>=0;
/* online: the seat-0 rider flies the dragon and broadcasts it inside their ride field: ['bench',idx,0,x,y,z,yaw,pitch,roll,speed]; everyone else just follows it */
const remotePilot=()=>{for(const id of Object.keys(others)){const r=others[id].st&&others[id].st.rd;if(r&&r[0]==='bench'&&isDragon(r[1])&&r[2]===0&&r.length>=10)return r}return null};
const shortest=(a,b)=>{let d=b-a;while(d<-Math.PI)d+=6.2832;while(d>Math.PI)d-=6.2832;return d};
function loadDragon(){
 new THREE.GLTFLoader().load(window.SKY_DRAGON_GLB||'dragon_fly.glb',g=>{
  const m=g.scene;m.traverse(n=>{if(n.isMesh){n.frustumCulled=false;const mt=n.material;if(mt){mt.transparent=true;mt.depthWrite=true;mt.alphaTest=.08;mt.side=THREE.DoubleSide;if(mt.metalness!==undefined){mt.metalness=Math.min(mt.metalness,.15);mt.roughness=Math.max(mt.roughness,.75)}}}});
  m.updateMatrixWorld(true);const b=new THREE.Box3().setFromObject(m),sz=b.getSize(new THREE.Vector3()),sc=36/Math.max(sz.x,sz.z);   /* wingspan 36 */
  m.scale.multiplyScalar(sc);m.updateMatrixWorld(true);const b2=new THREE.Box3().setFromObject(m);m.position.sub(b2.getCenter(new THREE.Vector3()));m.updateMatrixWorld(true);
  /* find which way the head points (pelvis -> head) and turn the model so that is +Z */
  const head=m.getObjectByName('Bip01_Head_9'),pel=m.getObjectByName('Bip01_Pelvis_3'),a=new THREE.Vector3(),c=new THREE.Vector3();
  let yaw0=0;if(head&&pel){head.getWorldPosition(a);pel.getWorldPosition(c);yaw0=Math.atan2(a.x-c.x,a.z-c.z)}
  DR.cal=new THREE.Group();DR.cal.rotation.y=-yaw0;DR.cal.add(m);DR.pivot=new THREE.Group();DR.pivot.add(DR.cal);root.add(DR.pivot);
  DR.saddle=m.getObjectByName('Dummy_Saddle_63')||pel||m;
  DR.mixer=new THREE.AnimationMixer(m);if(g.animations&&g.animations[0]){const act=DR.mixer.clipAction(g.animations[0]);act.play()}
  DR.idx=window.BENCH.length;window.BENCH.push({x:DR.x,z:DR.z,ry:0,dragon:true});window.SKY.dragon=DR;
 },undefined,e=>console.error('sky dragon',e));
}
const altBox=on=>{const b=document.getElementById('touch-fly-altitude');if(!b)return;if(on){b.classList.remove('hidden');b.classList.add('flex')}else if(!worldState.isFlying){b.classList.add('hidden');b.classList.remove('flex')}};
function dragonStep(dt,t){
 if(!DR.pivot)return;
 const sit=worldState.sit,rid=!!(sit&&sit.kind==='bench'&&isDragon(sit.index));
 if(rid&&!DR.riding){DR.riding=true;DR.camPrev=worldState.camDistance;worldState.camDistance=Math.max(worldState.camDistance,30);altBox(true);showToast(social.seat?'Riding behind your partner. Hold on! Exit = get off':'Dragon! WASD / Joystick = fly, Space = up, Shift = down, Exit = get off')}
 if(!rid&&DR.riding){DR.riding=false;worldState.camDistance=DR.camPrev||worldState.camDistance;DR.speed=0;
  playerState.position.set(DR.x+Math.cos(DR.yaw)*5,Math.max(0,DR.y-2),DR.z-Math.sin(DR.yaw)*5);playerState.velocity.set(0,0,0);
  if(DR.y>7&&!worldState.isFlying)toggleFlyMode();else altBox(false)}
 const bound=WORLD_LIMIT-8;let ts=.6;
 const rp=remotePilot();
 if(DR.riding&&social.seat===1&&!rp){DR.orph=(DR.orph||0)+dt;if(DR.orph>1.5){social.seat=0;DR.orph=0;showToast('You are flying the dragon now')}}else DR.orph=0;
 const pilot=DR.riding&&social.seat===0;
 if(pilot){
  const ax=getMoveAxes(),cf=[Math.sin(worldState.camYaw),Math.cos(worldState.camYaw)],mx=cf[0]*ax.forward-cf[1]*ax.right,mz=cf[1]*ax.forward+cf[0]*ax.right,mag=Math.min(1,Math.hypot(mx,mz));
  let dy=0;if(mag>.08){const ty=Math.atan2(mx,mz);let d=ty-DR.yaw;while(d<-Math.PI)d+=6.2832;while(d>Math.PI)d-=6.2832;const st=d*Math.min(1,dt*2.4);DR.yaw+=st;dy=st/Math.max(dt,.001)}
  DR.speed+=((mag>.08?34*mag:0)-DR.speed)*Math.min(1,dt*1.6);
  let up=0;if(pressedKeys['Space']||touchFlyAltitude.up)up+=1;if(pressedKeys['ShiftLeft']||pressedKeys['ShiftRight']||touchFlyAltitude.down)up-=1;
  DR.vy+=(up*16-DR.vy)*Math.min(1,dt*2.5);
  DR.x=Math.max(-bound,Math.min(bound,DR.x+Math.sin(DR.yaw)*DR.speed*dt));DR.z=Math.max(-bound,Math.min(bound,DR.z+Math.cos(DR.yaw)*DR.speed*dt));
  const fl=Math.max(computeFloorHeight(DR.x,DR.z,1000),onDeck(DR.x,DR.z)?SY:0)+3.5;DR.y=Math.max(fl,Math.min(200,DR.y+DR.vy*dt));
  DR.pitch+=(-Math.atan2(DR.vy,Math.max(10,DR.speed))*.7-DR.pitch)*Math.min(1,dt*3);DR.roll+=(Math.max(-.6,Math.min(.6,-dy*.32))-DR.roll)*Math.min(1,dt*3);
  ts=.9+DR.speed/38+Math.max(0,DR.vy)/40;
 }else if(rp){
  const k=Math.min(1,dt*9);DR.x+=(+rp[3]-DR.x)*k;DR.y+=(+rp[4]-DR.y)*k;DR.z+=(+rp[5]-DR.z)*k;DR.yaw+=shortest(DR.yaw,+rp[6])*k;DR.pitch+=(+rp[7]-DR.pitch)*k;DR.roll+=(+rp[8]-DR.roll)*k;DR.speed=+rp[9]||0;ts=.9+DR.speed/38;
 }else{
  const fl=Math.max(computeFloorHeight(DR.x,DR.z,1000),onDeck(DR.x,DR.z)?SY:0)+5;DR.y+=(fl-DR.y)*Math.min(1,dt*.6);DR.pitch*=1-Math.min(1,dt*2);DR.roll*=1-Math.min(1,dt*2);DR.yaw+=Math.sin(t*.25)*dt*.05;
 }
 const B=window.BENCH[DR.idx];B.x=DR.x;B.z=DR.z;
 DR.pivot.position.set(DR.x,DR.y+Math.sin(t*1.5)*(pilot||rp?.2:.6),DR.z);DR.pivot.rotation.set(DR.pitch,DR.yaw,DR.roll,'YXZ');
 DR.mixer.update(dt*ts);DR.pivot.updateMatrixWorld(true);DR.saddle.getWorldPosition(DR.sad);
}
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
const _myr=myRide;myRide=function(){const r=_myr(),q=n=>Math.round(n*100)/100;
 if(r&&r[0]==='bench'&&isDragon(r[1])&&r[2]===0)return [r[0],r[1],0,q(DR.x),q(DR.y),q(DR.z),q(DR.yaw),q(DR.pitch),q(DR.roll),q(DR.speed)];
 return r};
const _url=updateRideButtonLabel;updateRideButtonLabel=function(){_url();if(DR.riding){const b=document.getElementById('btn-hud-drive');if(b)b.textContent='Get off [E]'}};

function build(){root=new THREE.Group();root.userData.dyn=true;worldScene.add(root);island();cloudRing();loadCastle();stairs();loadDragon()}
const _i=initWorldOnce;initWorldOnce=function(){_i();if(!done&&worldInitialized){done=true;try{build()}catch(e){console.error('sky',e)}}};
const _u=updateWorldEntities;updateWorldEntities=function(dt,t){dragonStep(dt,t);_u(dt,t);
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
