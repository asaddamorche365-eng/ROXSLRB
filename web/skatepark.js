/* ===== Boom Skate Park (public/skate_park.glb) : outside the walled world, reached by teleport ===== */
(function(){
const T=THREE,S=.25,OX=20,OZ=700;                       /* model -> world */
const W=(mx,my,mz)=>new T.Vector3((mx-300)*S+OX,(my+102)*S,OZ+mz*S);
const SPAWN=W(170,-84,310),ZONE={name:'Boom Skate Park',pos:SPAWN.clone()};
const inPark=p=>p.z>420;
const BX=[W(-180,0,0).x,W(1080,0,0).x],BZ=[W(0,0,-650).z,W(0,0,650).z];
window.parkClamp=(v,axis,bound,z)=>{const r=z>420?(axis==='x'?BX:BZ):[-bound,bound];return Math.max(r[0],Math.min(r[1],v))};
TELEPORT_ZONES.push(ZONE);
/* ---- collision: the model's own triangles in an XZ grid ---- */
const C=4,floors=new Map(),walls=new Map(),key=(i,j)=>i*100003+j;
function addTri(map,tri,pad){const xs=[tri[0],tri[3],tri[6]],zs=[tri[2],tri[5],tri[8]];
 for(let i=Math.floor((Math.min(...xs)-pad)/C);i<=Math.floor((Math.max(...xs)+pad)/C);i++)for(let j=Math.floor((Math.min(...zs)-pad)/C);j<=Math.floor((Math.max(...zs)+pad)/C);j++){let a=map.get(key(i,j));if(!a)map.set(key(i,j),a=[]);a.push(tri)}}
function index(mesh){const g=mesh.geometry,P=g.attributes.position,I=g.index.array,v=[new T.Vector3(),new T.Vector3(),new T.Vector3()],u=new T.Vector3(),w=new T.Vector3();
 for(let k=0;k<I.length;k+=3){v.forEach((q,n)=>q.fromBufferAttribute(P,I[k+n]).applyMatrix4(mesh.matrixWorld));
  u.subVectors(v[1],v[0]);w.subVectors(v[2],v[0]);u.cross(w);const len=u.length();if(len<1e-6)continue;
  const tri=[v[0].x,v[0].y,v[0].z,v[1].x,v[1].y,v[1].z,v[2].x,v[2].y,v[2].z];
  if(Math.abs(u.y/len)>=.3)addTri(floors,tri,0);else if(!mesh.material.transparent&&!mesh.material.userData.decal)addTri(walls,tri,1)}}
/* highest walkable surface that is at most a step above y */
function floorY(x,z,y){const L=floors.get(key(Math.floor(x/C),Math.floor(z/C)));let best=0;if(!L)return best;
 for(const t of L){const d=(t[5]-t[8])*(t[0]-t[6])+(t[6]-t[3])*(t[2]-t[8]);if(Math.abs(d)<1e-9)continue;
  const a=((t[5]-t[8])*(x-t[6])+(t[6]-t[3])*(z-t[8]))/d,b=((t[8]-t[2])*(x-t[6])+(t[0]-t[6])*(z-t[8]))/d,c=1-a-b;if(a<-.001||b<-.001||c<-.001)continue;
  const h=a*t[1]+b*t[4]+c*t[7];if(h>best&&h<=y+1.6)best=h}return best}
const segD=(x,z,ax,az,bx,bz)=>{const dx=bx-ax,dz=bz-az,l=dx*dx+dz*dz,k=l?Math.max(0,Math.min(1,((x-ax)*dx+(z-az)*dz)/l)):0;return Math.hypot(x-ax-dx*k,z-az-dz*k)};
function wallAt(x,z,y){const L=walls.get(key(Math.floor(x/C),Math.floor(z/C)));if(!L)return false;
 for(const t of L){if(Math.max(t[1],t[4],t[7])<y+1.6||Math.min(t[1],t[4],t[7])>y+4.8)continue;
  if(segD(x,z,t[0],t[2],t[3],t[5])<.7||segD(x,z,t[3],t[5],t[6],t[8])<.7||segD(x,z,t[6],t[8],t[0],t[2])<.7)return true}return false}
/* the board code asks with y = 0, so use the ridden board's height */
const boardY=y=>{const c=worldState.ridingCycle;return y===0&&c&&c.board?c.mesh.position.y+.9:y};
const _cfh=computeFloorHeight;
computeFloorHeight=function(x,z,y){return z>420?floorY(x,z,boardY(y)):_cfh(x,z,y)};
const _cww=collidesWithWorld;
collidesWithWorld=function(x,z,y){return z>420?wallAt(x,z,boardY(y)):_cww(x,z,y)};

/* graffiti / arrow / poster / grass-card textures come as JPEG with a black background: turn black into see-through */
const DECALS=new Set(['27','28','20','22','37','18','16','40','38','50','33','63','32','62','19'].map(k=>'GraffitiSkatepark31_'+k));
function cutBlack(mat){const im=mat.map&&mat.map.image;if(!im||!im.width)return;
 const c=document.createElement('canvas');c.width=im.width;c.height=im.height;const g=c.getContext('2d');g.drawImage(im,0,0);
 const d=g.getImageData(0,0,c.width,c.height),a=d.data;
 for(let i=0;i<a.length;i+=4){const l=Math.max(a[i],a[i+1],a[i+2]);a[i+3]=l<16?0:l<40?(l-16)*10.6:255}
 g.putImageData(d,0,0);const t=new T.CanvasTexture(c),o=mat.map;t.flipY=o.flipY;t.encoding=o.encoding;t.wrapS=o.wrapS;t.wrapT=o.wrapT;t.anisotropy=o.anisotropy;
 mat.map=t;mat.alphaTest=.5;mat.userData.decal=true;mat.needsUpdate=true}
let root=null,state=0;                                  /* 0 not loaded, 1 loading, 2 ready */
function load(){
 state=1;
 new T.GLTFLoader().load('skate_park.glb',g=>{
  const sc=g.scene;sc.scale.setScalar(S);sc.position.set(OX-300*S,102*S,OZ);
  sc.traverse(n=>{if(!n.isMesh)return;const m=n.material;
   n.material=new T.MeshLambertMaterial({map:m.map,color:m.color,side:T.DoubleSide,transparent:m.transparent,opacity:m.opacity,alphaTest:m.transparent?.05:.5});
   if(DECALS.has(m.name))cutBlack(n.material);n.receiveShadow=true;n.castShadow=false});
  root=new T.Group();root.userData.dyn=true;root.add(sc);worldScene.add(root);root.updateMatrixWorld(true);
  root.traverse(n=>{if(n.isMesh)index(n)});
  state=2;
  const p=playerState.position;if(inPark(p))p.y=floorY(p.x,p.z,SPAWN.y+3);
 },undefined,e=>{console.error('skate park',e);state=0});
}
/* skateboards: copies of the game's board, ridden with the normal Ride button */
let boards=false;
function spawnBoards(){
 if(boards)return;const src=parkCycles.find(c=>c.board&&!c.playerRiding&&!c.air&&c.mesh.children[0]);if(!src)return;boards=true;
 [[-4,3],[0,4],[4,3],[-6,-1],[6,-1],[2,-3]].forEach(([dx,dz],k)=>{const x=SPAWN.x+dx,z=SPAWN.z+dz,m=src.mesh.clone(true);
  m.position.set(x,floorY(x,z,SPAWN.y+3),z);m.rotation.set(0,k*.5,0);if(src.qBase&&m.children[0])m.children[0].quaternion.copy(src.qBase);
  worldScene.add(m);parkCycles.push({mesh:m,wheels:[],playerRiding:false,board:true})})}
/* nose follows the slope (own variable: the plaza code resets slopeP outside its own area) */
function tilt(dt){for(const c of parkCycles){if(!c.board)continue;const q=c.mesh.position;
 if(!inPark(q)){c.parkP=0;continue}
 const sx=Math.sin(c.mesh.rotation.y)*1.3,cz=Math.cos(c.mesh.rotation.y)*1.3,y=q.y+1,a=floorY(q.x+sx,q.z+cz,y),b=floorY(q.x-sx,q.z-cz,y);
 const to=Math.abs(a-b)<2.6?Math.atan2(a-b,2.6):0;c.parkP=(c.parkP||0)+(to-(c.parkP||0))*Math.min(1,dt*14);c.slopeP=c.parkP;
 c.mesh.rotation.x=-((c.pitch||0)+c.parkP)}}
const _z=updateZoneBadge;
updateZoneBadge=function(){_z();const el=document.getElementById('hud-zone-badge');if(el&&inPark(playerState.position))el.textContent=ZONE.name};
const _u=updateWorldEntities;
updateWorldEntities=function(dt,t){
 _u(dt,t);
 const p=playerState.position;
 if(!worldInitialized||!inPark(p))return;
 if(state===0)load();
 if(state===2){spawnBoards();tilt(dt)}
 if(state!==2){p.y=SPAWN.y;playerState.velocity.set(0,0,0)}   /* hold while the model downloads */
};
/* the sky dome (radius 520), sun and moon are centred on the old world: carry them along while the player is in the park */
const _dn=updateDayNightCycle;
updateDayNightCycle=function(dt){_dn(dt);const p=playerState.position,on=inPark(p);
 if(skyDome)skyDome.position.set(on?p.x:0,0,on?p.z:0);
 if(on)[sunDisc,moonDisc].forEach(d=>{if(d){d.position.x+=p.x;d.position.z+=p.z}})};
})();
