// ---- R15-style limbs (baked from the supplied Roblox GLB): shoulder/hip pivots stay exactly where the old box limbs were,
// so every existing pose (walk, sit, hug, kiss, emotes) still works. Elbows and knees bend on their own from the pivot angle.
const limbGeoCache = {};
function limbGeo(id) {
    if (limbGeoCache[id]) return limbGeoCache[id];
    const d = window.LIMB_DATA[id];
    const b64 = (s, T) => { const bin = atob(s), u8 = new Uint8Array(bin.length); for (let i = 0; i < bin.length; i++) u8[i] = bin.charCodeAt(i); return new T(u8.buffer); };
    const p16 = b64(d.p, Int16Array), pos = new Float32Array(p16.length);
    for (let i = 0; i < p16.length; i++) pos[i] = p16[i] / 4000;
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    g.setIndex(new THREE.BufferAttribute(b64(d.i, Uint16Array), 1));
    g.computeVertexNormals();
    return (limbGeoCache[id] = g);
}
function limbMesh(id, mat, sx) {
    const m = new THREE.Mesh(limbGeo(id), mat);
    m.castShadow = true; m.receiveShadow = true;
    if (sx < 0) m.scale.x = -1;            // mirrored copy for the other side (three.js fixes the winding itself)
    return m;
}
// runs right before the joint's matrix is rebuilt, so the bend is never a frame late
function driveJoint(joint, fn) {
    joint.updateMatrixWorld = function (force) { fn(this); THREE.Object3D.prototype.updateMatrixWorld.call(this, force); };
}
function buildR15Arm(sx, mat) {          // mat: { upper, lower, hand }
    const J = window.LIMB_DATA.J, pivot = new THREE.Group();
    pivot.add(limbMesh('aU', mat.upper, sx));
    const elbow = new THREE.Group(); elbow.position.y = J.elbow;
    elbow.add(limbMesh('aL', mat.lower, sx));
    const wrist = new THREE.Group(); wrist.position.y = J.wrist;
    wrist.add(limbMesh('aH', mat.hand, sx));
    elbow.add(wrist); pivot.add(elbow);
    driveJoint(elbow, (j) => { j.rotation.x = -Math.min(0.5, Math.abs(pivot.rotation.x) * 0.2); });
    pivot.userData.elbow = elbow; pivot.userData.wrist = wrist;
    return pivot;
}
function buildR15Leg(sx, mat) {          // mat: { upper, lower, foot }
    const J = window.LIMB_DATA.J, pivot = new THREE.Group();
    pivot.add(limbMesh('lU', mat.upper, sx));
    const knee = new THREE.Group(); knee.position.y = J.knee;
    knee.add(limbMesh('lL', mat.lower, sx));
    const ankle = new THREE.Group(); ankle.position.y = J.ankle;
    ankle.add(limbMesh('lF', mat.foot, sx));
    knee.add(ankle); pivot.add(knee);
    driveJoint(knee, (j) => { const r = pivot.rotation.x; j.rotation.x = r < 0 ? Math.min(1.5, -r * 0.85) : Math.min(1.2, r * 0.6); });
    driveJoint(ankle, (j) => { j.rotation.x = -knee.rotation.x * 0.45; });   // foot stays flatter than the shin
    pivot.userData.knee = knee; pivot.userData.ankle = ankle;
    return pivot;
}
