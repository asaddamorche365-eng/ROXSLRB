/* ===== Meadow: old giant tree, octagon wood bench around the trunk, soil + roots, flowers, butterflies, couple sitting ===== */
(function(){
const MX=15,MZ=300,R=42,S=6.4;                 /* centre, meadow radius, tree scale */
const AI=3.9,AO=5.5,AC=4.7,SEATY=1.75;           /* bench: inner / outer / centre apothem, seat top height */
const L=c=>new THREE.Color(c).convertSRGBToLinear(),mat=(c,o)=>new THREE.MeshLambertMaterial(Object.assign({color:L(c)},o));
(window.BENCH=window.BENCH||[]);
for(let i=0;i<8;i++){const ry=i*Math.PI/4;window.BENCH.push({x:MX+Math.sin(ry)*AC,z:MZ+Math.cos(ry)*AC,ry,tree:true})}
const isTree=i=>!!(window.BENCH[i]&&window.BENCH[i].tree);
let flies=null,done=false;

/* ---- tiny prism builder (flat shaded, per-face colour) ---- */
function prism(out,pts,y0,y1,col){
 const n=pts.length,cx=pts.reduce((s,p)=>s+p[0],0)/n,cz=pts.reduce((s,p)=>s+p[1],0)/n,cy=(y0+y1)/2,V=[];
 const tri=(a,b,c,k)=>{const u=[b[0]-a[0],b[1]-a[1],b[2]-a[2]],v=[c[0]-a[0],c[1]-a[1],c[2]-a[2]],nx=u[1]*v[2]-u[2]*v[1],ny=u[2]*v[0]-u[0]*v[2],nz=u[0]*v[1]-u[1]*v[0];
  const mx=(a[0]+b[0]+c[0])/3-cx,my=(a[1]+b[1]+c[1])/3-cy,mz=(a[2]+b[2]+c[2])/3-cz;if(nx*mx+ny*my+nz*mz<0){const t=b;b=c;c=t}
  [a,b,c].forEach(p=>{out.p.push(p[0],p[1],p[2]);out.c.push(col[0]*k,col[1]*k,col[2]*k)})};
 for(let i=1;i<n-1;i++){tri([pts[0][0],y1,pts[0][1]],[pts[i][0],y1,pts[i][1]],[pts[i+1][0],y1,pts[i+1][1]],1);tri([pts[0][0],y0,pts[0][1]],[pts[i][0],y0,pts[i][1]],[pts[i+1][0],y0,pts[i+1][1]],.45)}
 for(let i=0;i<n;i++){const a=pts[i],b=pts[(i+1)%n],k=.62+.12*Math.abs(Math.sin(i*1.7));tri([a[0],y0,a[1]],[b[0],y0,b[1]],[b[0],y1,b[1]],k);tri([a[0],y0,a[1]],[b[0],y1,b[1]],[a[0],y1,a[1]],k)}
}
const geo=o=>{const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(o.p,3));g.setAttribute('color',new THREE.Float32BufferAttribute(o.c,3));g.computeVertexNormals();return g};
const wood=(h,s,l)=>{const c=new THREE.Color().setHSL(h,s,l).convertSRGBToLinear();return[c.r,c.g,c.b]};

function bench(root){
 const o={p:[],c:[]},T=Math.tan(Math.PI/8),W=(x,z,ry,t,n)=>[x+Math.cos(ry)*t+Math.sin(ry)*n,z-Math.sin(ry)*t+Math.cos(ry)*n];
 for(let k=0;k<8;k++){const ry=k*Math.PI/4,GAP=.07,pl=(AO-AI-GAP*4)/3;
  for(let j=0;j<3;j++){const a1=AI+GAP+j*(pl+GAP),a2=a1+pl,h1=a1*T-.035,h2=a2*T-.035;
   prism(o,[W(MX,MZ,ry,-h1,a1),W(MX,MZ,ry,h1,a1),W(MX,MZ,ry,h2,a2),W(MX,MZ,ry,-h2,a2)].map(p=>[p[0],p[1]]),SEATY-.24,SEATY,wood(.075+Math.random()*.012,.55,.42+Math.random()*.07))}
  /* apron under the outer edge + a rail on the inner edge */
  const hA=AO*T-.05,hB=(AO-.16)*T-.05;prism(o,[W(MX,MZ,ry,-hA,AO),W(MX,MZ,ry,hA,AO),W(MX,MZ,ry,hB,AO-.16),W(MX,MZ,ry,-hB,AO-.16)],SEATY-.85,SEATY-.24,wood(.07,.5,.25));
  const hC=AI*T-.05,hD=(AI+.16)*T-.05;prism(o,[W(MX,MZ,ry,-hC,AI),W(MX,MZ,ry,hC,AI),W(MX,MZ,ry,hD,AI+.16),W(MX,MZ,ry,-hD,AI+.16)],SEATY-.7,SEATY-.24,wood(.07,.5,.22));
  /* posts at the octagon corners */
  const va=(ry+Math.PI/8),rv=AO/Math.cos(Math.PI/8)-.12,px=MX+Math.sin(va)*rv,pz=MZ+Math.cos(va)*rv,w=.34;
  prism(o,[[px-w,pz-w],[px+w,pz-w],[px+w,pz+w],[px-w,pz+w]],-.3,SEATY-.24,wood(.065,.45,.2));
  const ri=AI/Math.cos(Math.PI/8)+.1,qx=MX+Math.sin(va)*ri,qz=MZ+Math.cos(va)*ri;
  prism(o,[[qx-w*.8,qz-w*.8],[qx+w*.8,qz-w*.8],[qx+w*.8,qz+w*.8],[qx-w*.8,qz+w*.8]],-.3,SEATY-.24,wood(.065,.45,.2));
 }
 const m=new THREE.Mesh(geo(o),new THREE.MeshLambertMaterial({vertexColors:true}));m.castShadow=m.receiveShadow=true;root.add(m);
}

/* ---- soil circle with lumps, pebbles and surface roots ---- */
function soil(root){
 const RS=10.5,NR=14,NA=56,p=[],c=[],ix=[],rr=a=>RS*(.9+.1*Math.sin(a*3+1)+.06*Math.sin(a*7));
 for(let i=0;i<=NR;i++)for(let j=0;j<NA;j++){const a=j/NA*6.2832,r=i/NR*rr(a),f=1-i/NR,y=.03+.3*Math.pow(f,.7)+.06*Math.sin(a*5+i)*Math.sin(r*.9)+(i===NR?-.12:0);
  p.push(MX+Math.cos(a)*r,y,MZ+Math.sin(a)*r);const k=.85+.3*Math.random()*(1-f*.3),q=new THREE.Color(0x6e3a22).multiplyScalar(k*(i>NR-2?.8:1)).convertSRGBToLinear();c.push(q.r,q.g,q.b)}
 for(let i=0;i<NR;i++)for(let j=0;j<NA;j++){const a=i*NA+j,b=i*NA+(j+1)%NA,d=(i+1)*NA+j,e=(i+1)*NA+(j+1)%NA;ix.push(a,b,d,b,e,d)}
 const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(p,3));g.setAttribute('color',new THREE.Float32BufferAttribute(c,3));g.setIndex(ix);g.computeVertexNormals();
 const m=new THREE.Mesh(g,new THREE.MeshLambertMaterial({vertexColors:true}));m.receiveShadow=true;root.add(m);
 /* pebbles */
 const d=new THREE.Object3D(),N=150,im=new THREE.InstancedMesh(new THREE.IcosahedronGeometry(.2,0),mat(0xb8a58c),N);
 for(let i=0;i<N;i++){const a=Math.random()*6.283,r=3.4+Math.random()*6.8;d.position.set(MX+Math.cos(a)*r,.14,MZ+Math.sin(a)*r);const s=.35+Math.random()*1.1;d.scale.set(s,s*.6,s);d.rotation.set(Math.random()*3,Math.random()*3,0);d.updateMatrix();im.setMatrixAt(i,d.matrix);im.setColorAt(i,L(Math.random()<.5?0xc9b79b:0x8d8272))}
 im.castShadow=im.receiveShadow=true;root.add(im);
 /* big surface roots, thick at the trunk and thinning into the soil */
 const bark=mat(0x5b3f2c);
 for(let i=0;i<9;i++){const a=i*0.698+Math.random()*.35,len=7.5+Math.random()*3.2,C=Math.cos(a),Sn=Math.sin(a),pt=(r,y)=>new THREE.Vector3(MX+C*r+Sn*Math.sin(r)*.5,y,MZ+Sn*r-C*Math.sin(r)*.5);
  const cur=new THREE.CatmullRomCurve3([pt(1.2,3.4),pt(2.6,1.5),pt(4.2,.62),pt(5.8+Math.random(),.32),pt(len,.08),pt(len+1.6,-.35)]),SG=22,RD=7,r0=1.15+Math.random()*.4,r1=.12;
  const tg=new THREE.TubeGeometry(cur,SG,1,RD,false),pos=tg.attributes.position;
  for(let s=0;s<=SG;s++){const t=s/SG,P=cur.getPointAt(t),rad=r0+(r1-r0)*Math.pow(t,.6);for(let q=0;q<=RD;q++){const k=s*(RD+1)+q;pos.setXYZ(k,P.x+(pos.getX(k)-P.x)*rad,P.y+(pos.getY(k)-P.y)*rad*.8,P.z+(pos.getZ(k)-P.z)*rad)}}
  tg.computeVertexNormals();const rm=new THREE.Mesh(tg,bark);rm.castShadow=rm.receiveShadow=true;root.add(rm)}
}

/* ---- the big old tree (public/meadow_tree.glb); a second copy twisted round gives it twice the branches ---- */
function tree(root){
 /* leaves: recolour to a neutral light texture, then tint per-vertex in green / pink / yellow patches with height shading (like the small trees) */
 const TONES=[0x78b83a,0xf59ac0,0xf2cf48].map(h=>new THREE.Color(h).convertSRGBToLinear()),texCache={};
 const lite=t=>{if(!t||!t.image)return t;if(texCache[t.uuid])return texCache[t.uuid];const i=t.image,cv=document.createElement('canvas');cv.width=i.width;cv.height=i.height;const cx=cv.getContext('2d');cx.drawImage(i,0,0);
  const d=cx.getImageData(0,0,cv.width,cv.height),q=d.data;for(let k=0;k<q.length;k+=4){const l=Math.min(1.25,(q[k]*.3+q[k+1]*.6+q[k+2]*.1)/105+.12)*255;q[k]=q[k+1]=q[k+2]=Math.min(255,l)}
  cx.putImageData(d,0,0);const n=new THREE.CanvasTexture(cv);n.flipY=false;n.encoding=THREE.sRGBEncoding;n.wrapS=t.wrapS;n.wrapT=t.wrapT;n.anisotropy=(typeof worldRenderer!=='undefined'&&worldRenderer?worldRenderer.capabilities.getMaxAnisotropy():4);return texCache[t.uuid]=n};
 const tint=g=>{if(g.attributes.color)return;g.computeBoundingBox();const bb=g.boundingBox,P=g.attributes.position,C=new Float32Array(P.count*3),h=Math.max(.001,bb.max.y-bb.min.y);
  for(let i=0;i<P.count;i++){const x=P.getX(i),y=P.getY(i),z=P.getZ(i),nz=Math.sin(x*.9+1.3)+Math.sin(z*.8)+Math.sin(y*.5+2.1)*.8,T=nz<-.9?TONES[1]:nz>1.0?TONES[2]:TONES[0],f=.45+.55*Math.pow(Math.max(0,Math.min(1,(y-bb.min.y)/h)),.7);C[i*3]=T.r*f;C[i*3+1]=T.g*f;C[i*3+2]=T.b*f}
  g.setAttribute('color',new THREE.BufferAttribute(C,3))};
 const mk=sc=>{const grp=new THREE.Group(),mats={};
  sc.traverse(n=>{if(!n.isMesh)return;const leaf=/leaf|treetop/i.test(n.name+n.material.name),k=n.material.uuid;
   if(!mats[k])mats[k]=leaf?new THREE.MeshLambertMaterial({map:lite(n.material.map),vertexColors:true,side:THREE.DoubleSide,alphaTest:.3,color:0xffffff,emissive:0x241c10}):new THREE.MeshLambertMaterial({map:n.material.map,side:THREE.DoubleSide,alphaTest:n.material.alphaTest||0,color:0xd8b898,emissive:0x120a04});
   if(leaf)tint(n.geometry);
   n.material=mats[k];n.castShadow=true;n.receiveShadow=true;n.frustumCulled=false});
  grp.add(sc);return grp};
 const load=new THREE.GLTFLoader();
 load.load(window.MEADOW_GLB||'meadow_tree.glb',g=>{
  const cx=0,cz=-.15,y0=-.95,place=(sc,rot,dx)=>{const grp=mk(g.scene.clone(true));grp.scale.setScalar(sc);grp.rotation.y=rot;
   /* rotate round the trunk base axis */
   grp.position.set(MX-(cx*Math.cos(rot)+cz*Math.sin(rot))*sc,-y0*sc,MZ-(-cx*Math.sin(rot)+cz*Math.cos(rot))*sc);root.add(grp)};
  place(S,0);place(S*.9,2.5);
 },undefined,e=>{console.error('meadow tree',e);fallback(root)});
}
function fallback(root){
 const add=(g,m,y)=>{const o=new THREE.Mesh(g,m);o.position.set(MX,y,MZ);o.castShadow=o.receiveShadow=true;root.add(o)};
 add(new THREE.CylinderGeometry(2.6,3.6,22,10),mat(0x6b4428),11);add(new THREE.SphereGeometry(15,12,10),mat(0x4f8f2e),30);
}

function build(){
 const root=new THREE.Group();root.userData.dyn=true;worldScene.add(root);
 /* clear whatever small thing already stands here */
 const v=new THREE.Vector3();worldScene.traverse(o=>{if(o===root||!o.isMesh||o.isInstancedMesh||!o.geometry)return;o.geometry.computeBoundingSphere();v.copy(o.geometry.boundingSphere.center).applyMatrix4(o.matrixWorld);
  if(o.geometry.boundingSphere.radius<12&&v.y>.3&&Math.hypot(v.x-MX,v.z-MZ)<R*.7)o.visible=false});
 soil(root);bench(root);tree(root);
 /* soft shade under the canopy (the sun shadow lands to one side, this keeps the ground under the tree cool) */
 const cv=document.createElement('canvas');cv.width=cv.height=128;const cg=cv.getContext('2d'),gr=cg.createRadialGradient(64,64,6,64,64,64);gr.addColorStop(0,'rgba(0,12,0,.5)');gr.addColorStop(.6,'rgba(0,12,0,.3)');gr.addColorStop(1,'rgba(0,12,0,0)');cg.fillStyle=gr;cg.fillRect(0,0,128,128);
 const sh=new THREE.Mesh(new THREE.PlaneGeometry(46,46),new THREE.MeshBasicMaterial({map:new THREE.CanvasTexture(cv),transparent:true,depthWrite:false}));sh.rotation.x=-Math.PI/2;sh.position.set(MX,.09,MZ);sh.renderOrder=2;root.add(sh);
 /* flowers + grass */
 const rnd=()=>Math.random(),d=new THREE.Object3D(),spot=(a,b)=>{const t=rnd()*6.283,r=Math.sqrt(a*a+rnd()*(b*b-a*a));d.position.set(MX+Math.cos(t)*r,0,MZ+Math.sin(t)*r);d.rotation.set(0,rnd()*6.283,0)};
 const many=(g,m,n,f)=>{const im=new THREE.InstancedMesh(g,m,n);for(let i=0;i<n;i++){f(i);d.updateMatrix();im.setMatrixAt(i,d.matrix)}im.frustumCulled=false;root.add(im);return im};
 const petals=[];for(let i=0;i<6;i++){const a=i*1.047,p=(t,r)=>[Math.cos(a+t)*r,0,Math.sin(a+t)*r];petals.push(0,0,0,...p(.45,.34),...p(-.45,.34))}
 const head=new THREE.BufferGeometry();head.setAttribute('position',new THREE.Float32BufferAttribute(petals,3));head.computeVertexNormals();
 const at=[],N=1000;many(new THREE.CylinderGeometry(.03,.04,1,3).translate(0,.5,0),mat(0x3f7a22),N,i=>{spot(10.5,R);const h=.55+rnd()*.7;d.scale.set(1,h,1);at.push([d.position.x,h,d.position.z])});
 const tones=[0xff5d8f,0xffd23f,0xffffff,0xb06cff,0xff7a3d,0x5ec8ff].map(L);
 const heads=many(head,mat(0xffffff,{side:THREE.DoubleSide,emissive:0x222222}),N,i=>{d.position.set(at[i][0],at[i][1]+.02,at[i][2]);d.scale.setScalar(.7+rnd()*.6);d.rotation.set((rnd()-.5)*.6,rnd()*6,(rnd()-.5)*.6)});
 for(let i=0;i<N;i++)heads.setColorAt(i,tones[i%6]);
 const b=[];for(let i=0;i<5;i++){const a=i*1.26,x=Math.cos(a)*.18,z=Math.sin(a)*.18,w=.07;b.push(x-w,0,z,x+w,0,z,x*2.6,1.2+i%3*.25,z*2.6)}
 const blade=new THREE.BufferGeometry();blade.setAttribute('position',new THREE.Float32BufferAttribute(b,3));blade.setAttribute('normal',new THREE.Float32BufferAttribute(b.map((q,i)=>i%3===1?1:0),3));
 many(blade,mat(0x6fa032,{side:THREE.DoubleSide}),1500,()=>{spot(9.2,R+4);d.scale.setScalar(.6+rnd()*.7)});
 many(blade,mat(0x6fa032,{side:THREE.DoubleSide}),160,()=>{spot(7,10.2);d.scale.setScalar(.35+rnd()*.4)});   /* a few tufts at the soil edge */
 /* butterflies */
 const wing=new THREE.BufferGeometry();wing.setAttribute('position',new THREE.Float32BufferAttribute([0,0,0,.75,0,.55,.55,0,0,0,0,0,.55,0,0,.45,0,-.45],3));
 flies=[];for(let i=0;i<34;i++){const g=new THREE.Group(),m=new THREE.MeshBasicMaterial({color:tones[i%6],side:THREE.DoubleSide});
  const a=new THREE.Mesh(wing,m),c=new THREE.Mesh(wing,m);c.scale.x=-1;g.add(a,c,new THREE.Mesh(new THREE.BoxGeometry(.08,.08,.5),mat(0x222222)));root.add(g);
  flies.push({g,a,c,r:8+rnd()*(R-12),p:rnd()*6.283,s:(.12+rnd()*.2)*(i%2?1:-1),y:1.2+rnd()*3})}
 colliders.push({minX:MX-3,maxX:MX+3,minZ:MZ-3,maxZ:MZ+3,topY:30});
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
 const hip=new THREE.Vector3(B.x+rx*side*1.15,SEATY+.2,B.z+rz*side*1.15),br=Math.sin(t*1.8+seat)*.02;
 g.scale.set(1,1,1);g.rotation.set(pose===2?0:-.2+br,B.ry,pose===1?side*.2:pose===2?-side*1.42:0,'YXZ');
 g.position.set(0,0,0);g.updateWorldMatrix(true,true);
 const want=new THREE.Vector3(),have=new THREE.Vector3();
 if(pose===2){parts.headGroup.getWorldPosition(have);want.set(B.x-rx*side*1.15+fx*1.35,SEATY+1.4,B.z-rz*side*1.15+fz*1.35)}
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
 if(partner())list.push(['Lean back',set(0)],['Head on shoulder',set(1)],['Head on lap',set(2)]);
 if(!Object.keys(others).some(i=>i!=='bot'))list.push([social.bot?'Remove test partner':'Test partner',toggleBot]);
 renderBar(list)};
window.MEADOW={x:MX,z:MZ,go(){if(worldState.sit||worldState.drivingVehicle||worldState.sailingBoat||worldState.ridingCycle||worldState.ridingSwing)toggleInteraction();playerState.position.set(MX,0,MZ+AO+8);playerState.velocity.set(0,0,0);showToast('Meadow Tree')}};
})();
