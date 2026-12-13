/* ===== Sky: floating island with the Loarre castle, clouds, (later) angel staircase + rideable dragon ===== */
(function(){
const SX=-185,SZ=-150,SY=85,ISL_R=74,CASTLE_W=104;     /* island centre, deck height, island radius, castle width */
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

function build(){root=new THREE.Group();root.userData.dyn=true;worldScene.add(root);island();cloudRing();loadCastle()}
const _i=initWorldOnce;initWorldOnce=function(){_i();if(!done&&worldInitialized){done=true;try{build()}catch(e){console.error('sky',e)}}};
const _u=updateWorldEntities;updateWorldEntities=function(dt,t){_u(dt,t);
 for(const c of clouds){const u=c.userData;u.a+=u.sp*dt;c.position.x=SX+Math.cos(u.a)*u.r;c.position.z=SZ+Math.sin(u.a)*u.r}
 for(const r of rocks){r.position.y=r.userData.y+Math.sin(t*.6+r.userData.p)*1.4;r.rotation.y+=dt*.1}};

window.SKY={x:SX,y:SY,z:SZ,R:ISL_R,
 go(){if(worldState.sit||worldState.drivingVehicle||worldState.sailingBoat||worldState.ridingCycle||worldState.ridingSwing)toggleInteraction();
  if(worldState.isFlying)toggleFlyMode();playerState.position.set(SX,SY+1,SZ+ISL_R-10);playerState.velocity.set(0,0,0);showToast('Sky Castle')}};
})();
