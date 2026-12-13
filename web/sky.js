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
 const D=58,g=new THREE.ConeGeometry(ISL_R-1.5,D,40,9,true),p=g.attributes.position,col=[];
 for(let i=0;i<p.count;i++){const x=p.getX(i),y=p.getY(i),z=p.getZ(i),t=(y+D/2)/D,a=Math.atan2(z,x),
   j=1+.14*Math.sin(a*5+y*.3)+.09*Math.sin(a*11-y*.5)+.05*Math.sin(a*23+y);
  p.setXYZ(i,x*j,y+(t<.98?Math.sin(a*3+y)*1.2:0),z*j);
  const k=.55+.35*Math.sin(a*7+y*.4)*Math.sin(y*.2)+.2*t,c=new THREE.Color().setHSL(.07,.18,Math.max(.22,Math.min(.55,k*.55))).convertSRGBToLinear();col.push(c.r,c.g,c.b)}
 g.setAttribute('color',new THREE.Float32BufferAttribute(col,3));g.computeVertexNormals();
 const rock=new THREE.Mesh(g,new THREE.MeshLambertMaterial({vertexColors:true,flatShading:true}));rock.rotation.x=Math.PI;rock.position.set(SX,SY-2.4-D/2,SZ);root.add(rock);
 /* hanging stalactites + small floating rocks */
 for(let i=0;i<9;i++){const a=i*.7+.3,r=ISL_R*(.2+.5*((i*37)%10)/10),s=2+((i*53)%7);const m=new THREE.Mesh(new THREE.IcosahedronGeometry(s,0),lam(0x6b5c4e,{flatShading:true}));
  m.position.set(SX+Math.cos(a)*r,SY-D+6-((i*29)%9),SZ+Math.sin(a)*r);m.scale.y=1.8;root.add(m)}
 for(let i=0;i<7;i++){const a=i*.9+2,r=ISL_R+10+((i*31)%14),s=2.5+((i*17)%5),m=new THREE.Mesh(new THREE.IcosahedronGeometry(s,0),lam(0x7a6a58,{flatShading:true}));
  m.position.set(SX+Math.cos(a)*r,SY-6+((i*41)%16)-8,SZ+Math.sin(a)*r);m.userData={y:m.position.y,p:i};root.add(m);rocks.push(m)}
 /* a few trees + grass tufts on the rim so the deck feels alive */
 const trunk=lam(0x6b4428),leaf=lam(0x4f8f2e,{flatShading:true});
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
const _cf=computeFloorHeight;computeFloorHeight=function(x,z,y){let f=_cf(x,z,y);const t=stairTop(x,z,y);if(t>f)f=t;return f};
const _cw=collidesWithWorld;collidesWithWorld=function(x,z,y){return _cw(x,z,y)||railHit(x,z,y)};

function build(){root=new THREE.Group();root.userData.dyn=true;worldScene.add(root);island();cloudRing();loadCastle();stairs()}
const _i=initWorldOnce;initWorldOnce=function(){_i();if(!done&&worldInitialized){done=true;try{build()}catch(e){console.error('sky',e)}}};
const _u=updateWorldEntities;updateWorldEntities=function(dt,t){_u(dt,t);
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
