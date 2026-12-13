/* ===== Meadow: big tree, earth bench, flowers, butterflies, couple sitting ===== */
(function(){
const MX=15,MZ=300,R=38,SEAT=3.9;
const L=c=>new THREE.Color(c).convertSRGBToLinear(),mat=(c,o)=>new THREE.MeshLambertMaterial(Object.assign({color:L(c)},o));
const base=(window.BENCH=window.BENCH||[]).length;
for(let i=0;i<4;i++){const ry=i*Math.PI/2;window.BENCH.push({x:MX+Math.sin(ry)*SEAT,z:MZ+Math.cos(ry)*SEAT,ry,tree:true})}
const isTree=i=>!!(window.BENCH[i]&&window.BENCH[i].tree);
let flies=null,done=false;
function build(){
 const root=new THREE.Group();root.userData.dyn=true;worldScene.add(root);
 /* clear whatever small thing already stands here */
 const v=new THREE.Vector3();worldScene.traverse(o=>{if(o===root||!o.isMesh||o.isInstancedMesh||!o.geometry)return;o.geometry.computeBoundingSphere();v.copy(o.geometry.boundingSphere.center).applyMatrix4(o.matrixWorld);
  if(o.geometry.boundingSphere.radius<12&&v.y>.3&&Math.hypot(v.x-MX,v.z-MZ)<R*.7)o.visible=false});
 const add=(g,m,y,p)=>{const o=new THREE.Mesh(g,m);o.position.set(MX,y,MZ);o.receiveShadow=true;(p||root).add(o);return o};
 add(new THREE.CylinderGeometry(4.5,4.9,1.7,12),mat(0x8a5a34),.85);
 add(new THREE.CylinderGeometry(4.62,4.62,.14,12),mat(0x9c6b40),1.68);
 add(new THREE.CylinderGeometry(2.1,3.1,15,10),mat(0x6b4428),7.5).castShadow=true;
 /* canopy from the game's own tree model */
 new THREE.GLTFLoader().parse(Uint8Array.from(atob(document.getElementById('glb-trees').textContent.trim()),c=>c.charCodeAt(0)).buffer,'',g=>{
  const t=g.scene.getObjectByName('tree4');g.scene.updateMatrixWorld(true);const parts=[],box=new THREE.Box3();
  t.traverse(n=>{if(!n.isMesh)return;const q=n.geometry.clone().applyMatrix4(n.matrixWorld);q.computeBoundingBox();box.union(q.boundingBox);const leaf=/leaves/.test(n.name+n.material.name);
   parts.push({q,m:new THREE.MeshLambertMaterial({map:n.material.map,side:THREE.DoubleSide,alphaTest:leaf?.45:0,color:leaf?0xc8e090:0xd9a888,emissive:leaf?0x0a1402:0})})});
  const c=box.getCenter(new THREE.Vector3()),k=36/(box.max.y-box.min.y);parts.forEach(p=>{p.q.translate(-c.x,-box.min.y,-c.z);p.q.scale(k*1.25,k,k*1.25);add(p.q,p.m,2)})});
 /* flowers */
 const rnd=()=>Math.random(),d=new THREE.Object3D(),spot=(a,b)=>{const t=rnd()*6.283,r=Math.sqrt(a*a+rnd()*(b*b-a*a));d.position.set(MX+Math.cos(t)*r,0,MZ+Math.sin(t)*r);d.rotation.set(0,rnd()*6.283,0)};
 const many=(geo,m,n,f)=>{const im=new THREE.InstancedMesh(geo,m,n);for(let i=0;i<n;i++){f(i);d.updateMatrix();im.setMatrixAt(i,d.matrix)}im.frustumCulled=false;root.add(im);return im};
 const petals=[];for(let i=0;i<6;i++){const a=i*1.047,p=(t,r)=>[Math.cos(a+t)*r,0,Math.sin(a+t)*r];petals.push(0,0,0,...p(.45,.34),...p(-.45,.34))}
 const head=new THREE.BufferGeometry();head.setAttribute('position',new THREE.Float32BufferAttribute(petals,3));head.computeVertexNormals();
 const at=[],N=900;many(new THREE.CylinderGeometry(.03,.04,1,3).translate(0,.5,0),mat(0x3f7a22),N,i=>{spot(6,R);const h=.55+rnd()*.7;d.scale.set(1,h,1);at.push([d.position.x,h,d.position.z])});
 const tones=[0xff5d8f,0xffd23f,0xffffff,0xb06cff,0xff7a3d,0x5ec8ff].map(L);
 const heads=many(head,mat(0xffffff,{side:THREE.DoubleSide,emissive:0x222222}),N,i=>{d.position.set(at[i][0],at[i][1]+.02,at[i][2]);d.scale.setScalar(.7+rnd()*.6);d.rotation.set((rnd()-.5)*.6,rnd()*6,(rnd()-.5)*.6)});
 for(let i=0;i<N;i++)heads.setColorAt(i,tones[i%6]);
 /* taller soft grass */
 const b=[];for(let i=0;i<5;i++){const a=i*1.26,x=Math.cos(a)*.18,z=Math.sin(a)*.18,w=.07;b.push(x-w,0,z,x+w,0,z,x*2.6,1.2+i%3*.25,z*2.6)}
 const blade=new THREE.BufferGeometry();blade.setAttribute('position',new THREE.Float32BufferAttribute(b,3));blade.setAttribute('normal',new THREE.Float32BufferAttribute(b.map((q,i)=>i%3===1?1:0),3));
 many(blade,mat(0x6fa032,{side:THREE.DoubleSide}),1300,()=>{spot(5.6,R+4);d.scale.setScalar(.6+rnd()*.7)});
 /* butterflies */
 const wing=new THREE.BufferGeometry();wing.setAttribute('position',new THREE.Float32BufferAttribute([0,0,0,.75,0,.55,.55,0,0,0,0,0,.55,0,0,.45,0,-.45],3));
 flies=[];for(let i=0;i<34;i++){const g=new THREE.Group(),m=new THREE.MeshBasicMaterial({color:tones[i%6],side:THREE.DoubleSide});
  const a=new THREE.Mesh(wing,m),c=new THREE.Mesh(wing,m);c.scale.x=-1;g.add(a,c,new THREE.Mesh(new THREE.BoxGeometry(.08,.08,.5),mat(0x222222)));root.add(g);
  flies.push({g,a,c,r:6+rnd()*(R-10),p:rnd()*6.283,s:(.12+rnd()*.2)*(i%2?1:-1),y:1.2+rnd()*3})}
 colliders.push({minX:MX-2.6,maxX:MX+2.6,minZ:MZ-2.6,maxZ:MZ+2.6,topY:30});
}
function fly(t){if(!flies)return;for(const f of flies){const a=f.p+t*f.s,r=f.r+Math.sin(t*.7+f.p)*3,x=MX+Math.cos(a)*r,z=MZ+Math.sin(a)*r;
 f.g.rotation.y=Math.atan2(x-f.g.position.x,z-f.g.position.z);f.g.position.set(x,f.y+Math.sin(t*2.3+f.p)*.7,z);const w=Math.sin(t*16+f.p)*1.1;f.a.rotation.z=w;f.c.rotation.z=-w}}
const _i=initWorldOnce;initWorldOnce=function(){_i();if(!done&&worldInitialized){done=true;try{build()}catch(e){console.error('meadow',e)}}};
const _u=updateWorldEntities;updateWorldEntities=function(dt,t){_u(dt,t);fly(t);if(!worldState.sit)social.lean=0};

/* ---------- sitting poses: 0 lean on the trunk, 1 head on shoulder, 2 head in lap ---------- */
const partner=()=>{const k=worldState.sit;return k&&Object.keys(others).find(id=>{const r=others[id].st&&others[id].st.rd;return r&&r[0]==='bench'&&r[1]===k.index&&r[2]!==social.seat})};
const _r=myRide;myRide=function(){const r=_r();if(r&&r[0]==='bench'&&isTree(r[1]))r[3]=social.lean||0;return r};
const _s=seatAvatar;seatAvatar=function(parts,kind,index,seat,t){
 if(!(kind==='bench'&&isTree(index)))return _s.apply(this,arguments);
 const B=window.BENCH[index],mine=parts===playerState.parts,o=mine?null:Object.values(others).find(p=>p.parts===parts);
 const pose=mine?social.lean||0:(o&&o.st.rd&&o.st.rd[3])||0,side=seat?1:-1,g=parts.group,rx=Math.cos(B.ry),rz=-Math.sin(B.ry),fx=Math.sin(B.ry),fz=Math.cos(B.ry);
 const hip=new THREE.Vector3(B.x+rx*side*1.15,1.95,B.z+rz*side*1.15),br=Math.sin(t*1.8+seat)*.02;
 g.scale.set(1,1,1);g.rotation.set(pose===2?0:-.2+br,B.ry,pose===1?side*.2:pose===2?-side*1.42:0,'YXZ');
 g.position.set(0,0,0);g.updateWorldMatrix(true,true);
 const want=new THREE.Vector3(),have=new THREE.Vector3();
 if(pose===2){parts.headGroup.getWorldPosition(have);want.set(B.x-rx*side*1.15+fx*1.35,3.15,B.z-rz*side*1.15+fz*1.35)}
 else{parts.leftLeg.getWorldPosition(have);parts.rightLeg.getWorldPosition(want);have.add(want).multiplyScalar(.5);want.copy(hip);
  if(pose===1){want.x-=rx*side*.45;want.z-=rz*side*.45}}
 g.position.copy(want).sub(have);
 const swing=Math.sin(t*2.1+seat*2)*.28;
 if(pose===2){parts.leftLeg.rotation.set(-1.1,0,0);parts.rightLeg.rotation.set(-1.35+swing*.4,0,0);parts.leftArm.rotation.set(-.5,0,0);parts.rightArm.rotation.set(-.5,0,0)}
 else{const up=seat?parts.leftLeg:parts.rightLeg,down=seat?parts.rightLeg:parts.leftLeg;
  up.rotation.set(-1.9,0,0);down.rotation.set(-.75+swing,0,0);parts.leftArm.rotation.set(-.35,0,-.12);parts.rightArm.rotation.set(-.35,0,.12);
  const lap=mine?partner()&&(others[partner()].st.rd[3]===2):o&&(social.lean===2);if(lap)(side<0?parts.rightArm:parts.leftArm).rotation.set(-1,0,0)}
 g.updateWorldMatrix(true,true);
};
const _b=updateSocialBar;updateSocialBar=function(now){const k=worldState.sit;
 if(!(k&&k.kind==='bench'&&isTree(k.index))||social.act||social.kiss)return _b(now);
 const list=[],set=n=>()=>{social.lean=n};
 if(partner())list.push(['🧘 Hilan diye bosho',set(0)],['🥰 Kadhe matha',set(1)],['😴 Kole matha',set(2)]);
 if(!Object.keys(others).some(i=>i!=='bot'))list.push([social.bot?'Remove test partner':'Test partner',toggleBot]);
 renderBar(list)};
window.MEADOW={x:MX,z:MZ,go(){if(worldState.sit||worldState.drivingVehicle||worldState.sailingBoat||worldState.ridingCycle||worldState.ridingSwing)toggleInteraction();playerState.position.set(MX,0,MZ+10);playerState.velocity.set(0,0,0);showToast('🌳 Meadow Tree')}};
})();
