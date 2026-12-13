/* ---- extra characters: worker/public/skin_<id>.glb, driven by the game's own arm/leg pivots ---- */
const SKINS={};
const loadSkin=id=>SKINS[id]||(SKINS[id]=new Promise((res,rej)=>new THREE.GLTFLoader().load('skin_'+id+'.glb',g=>res(g.scene),undefined,e=>{delete SKINS[id];rej(e)})));
function cloneSkin(src){const c=src.clone(true),by={};c.traverse(o=>{by[o.name]=o});
 c.traverse(o=>{if(!o.isSkinnedMesh)return;const s=o.skeleton;o.bind(new THREE.Skeleton(s.bones.map(b=>by[b.name]),s.boneInverses),o.bindMatrix);o.frustumCulled=false;o.castShadow=true});return{model:c,bone:by}}
function attachSkin(parts,id){const g=parts.group;g.updateMatrixWorld(true);
 const H=new THREE.Box3().setFromObject(g).max.y-g.position.y,old=[];g.traverse(o=>{if(o.isMesh&&o.visible){o.visible=false;old.push(o)}});
 const holder=new THREE.Group();g.add(holder);
 loadSkin(id).then(src=>{const{model,bone}=cloneSkin(src);model.scale.setScalar(H/1.75);holder.add(model);
  const Z=new THREE.Vector3(0,0,1),Y=new THREE.Vector3(0,1,0),down=new THREE.Quaternion(),T=id==='furry'?1.45:0;
  /* the model's "L" bones are on +x, which is the game's rightArm / rightLeg */
  const map=[['armL','rightArm',-T],['armR','leftArm',T],['legL','rightLeg',0],['legR','leftLeg',0]];
  holder.updateMatrixWorld=function(force){
   map.forEach(([b,p,a])=>{if(bone[b]&&parts[p])bone[b].quaternion.copy(parts[p].quaternion).multiply(down.setFromAxisAngle(Z,a))});
   if(bone.tail)bone.tail.quaternion.setFromAxisAngle(Y,.22*Math.sin(performance.now()/380));
   THREE.Object3D.prototype.updateMatrixWorld.call(this,force)};
 }).catch(e=>{console.error('skin '+id,e);old.forEach(o=>{o.visible=true})});
}
