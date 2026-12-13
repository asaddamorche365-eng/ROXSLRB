/* ===== Boom Skate Park (public/skate_park.glb) : outside the walled world, reached by teleport ===== */
(function(){
const T=THREE,S=.25,OX=20,OZ=700;                       /* model -> world */
const W=(mx,my,mz)=>new T.Vector3((mx-300)*S+OX,(my+102)*S,OZ+mz*S);
const SPAWN=W(170,-84,310),ZONE={name:'Boom Skate Park',pos:SPAWN.clone()};
const inPark=p=>p.z>420;
const BX=[W(-180,0,0).x,W(1080,0,0).x],BZ=[W(0,0,-650).z,W(0,0,650).z];
window.parkClamp=(v,axis,bound,z)=>{const r=z>420?(axis==='x'?BX:BZ):[-bound,bound];return Math.max(r[0],Math.min(r[1],v))};
TELEPORT_ZONES.push(ZONE);
let root=null,state=0;                                  /* 0 not loaded, 1 loading, 2 ready */
function load(){
 state=1;
 new T.GLTFLoader().load('skate_park.glb',g=>{
  const sc=g.scene;sc.scale.setScalar(S);sc.position.set(OX-300*S,102*S,OZ);
  sc.traverse(n=>{if(!n.isMesh)return;const m=n.material;
   n.material=new T.MeshLambertMaterial({map:m.map,color:m.color,side:T.DoubleSide,transparent:m.transparent,opacity:m.opacity,alphaTest:m.transparent?.05:0});
   n.receiveShadow=true;n.castShadow=false});
  root=new T.Group();root.userData.dyn=true;root.add(sc);worldScene.add(root);root.updateMatrixWorld(true);
  state=2;
 },undefined,e=>{console.error('skate park',e);state=0});
}
const _u=updateWorldEntities;
updateWorldEntities=function(dt,t){
 _u(dt,t);
 const p=playerState.position;
 if(!worldInitialized||!inPark(p))return;
 if(state===0)load();
};
})();
