/* =====================================================================
   ROXSLOB add-on: SKATE PLAZA + LUXURY VILLA  (inserted by build.py inside the game closure, before the bridge)
   - Skate plaza: walkable quarter-pipes / half-pipe / fun box / stairs / lookout, boards ride up the ramps
   - Luxury villa: walk in, sit on chairs / sofas / stools, drink coffee at the table, play the piano
   ===================================================================== */
(function () {
    const T = THREE;
    const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
    const lerp = (a, b, t) => a + (b - a) * t;
    const wrapA = (a) => Math.atan2(Math.sin(a), Math.cos(a));
    const lerpAng = (a, b, t) => a + wrapA(b - a) * t;
    const ease = (t) => { t = clamp(t, 0, 1); return t * t * (3 - 2 * t); };
    const seg = (t, a, b) => ease((t - a) / (b - a));
    const nowMs = () => performance.now();
    let frameNo = 0;

    // ---------------------------------------------------------------
    // Merge many static boxes/cylinders into one mesh per material
    // ---------------------------------------------------------------
    function Batch() { this.m = new Map(); }
    Batch.prototype.add = function (mat, geo, x, y, z, ry, rx, rz) {
        const q = new T.Quaternion().setFromEuler(new T.Euler(rx || 0, ry || 0, rz || 0, 'YXZ'));
        geo.applyMatrix4(new T.Matrix4().compose(new T.Vector3(x, y, z), q, new T.Vector3(1, 1, 1)));
        let e = this.m.get(mat); if (!e) { e = []; this.m.set(mat, e); }
        e.push(geo);
    };
    Batch.prototype.box = function (mat, w, h, d, x, y, z, ry, rx, rz) { this.add(mat, new T.BoxGeometry(w, h, d), x, y, z, ry, rx, rz); };
    Batch.prototype.cyl = function (mat, rt, rb, h, x, y, z, n, ry, rx, rz) { this.add(mat, new T.CylinderGeometry(rt, rb, h, n || 10), x, y, z, ry, rx, rz); };
    Batch.prototype.sph = function (mat, r, x, y, z, sy) { const g = new T.SphereGeometry(r, 10, 8); if (sy) g.scale(1, sy, 1); this.add(mat, g, x, y, z, 0); };
    Batch.prototype.build = function (parent, shadows) {
        this.m.forEach((geos, mat) => {
            let nv = 0, ni = 0;
            geos.forEach((g) => { nv += g.attributes.position.count; ni += g.index.count; });
            const P = new Float32Array(nv * 3), N = new Float32Array(nv * 3), U = new Float32Array(nv * 2), I = new Uint32Array(ni);
            let vo = 0, io = 0;
            geos.forEach((g) => {
                P.set(g.attributes.position.array, vo * 3); N.set(g.attributes.normal.array, vo * 3); U.set(g.attributes.uv.array, vo * 2);
                for (let i = 0; i < g.index.count; i++) I[io + i] = g.index.array[i] + vo;
                vo += g.attributes.position.count; io += g.index.count; g.dispose();
            });
            const mg = new T.BufferGeometry();
            mg.setAttribute('position', new T.BufferAttribute(P, 3)); mg.setAttribute('normal', new T.BufferAttribute(N, 3)); mg.setAttribute('uv', new T.BufferAttribute(U, 2));
            mg.setIndex(new T.BufferAttribute(I, 1));
            const mesh = new T.Mesh(mg, mat);
            mesh.castShadow = shadows !== false; mesh.receiveShadow = true;
            parent.add(mesh);
        });
        this.m.clear();
    };

    const std = (c, o) => new T.MeshStandardMaterial(Object.assign({ color: c, roughness: 0.75, metalness: 0.02 }, o || {}));
    function canvasTex(w, h, draw, rx, ry, srgb) {
        const c = document.createElement('canvas'); c.width = w; c.height = h;
        draw(c.getContext('2d'), w, h);
        const t = new T.CanvasTexture(c);
        t.wrapS = t.wrapT = T.RepeatWrapping; if (rx) t.repeat.set(rx, ry || rx);
        t.anisotropy = 4; if (srgb) t.encoding = T.sRGBEncoding;
        return t;
    }
    function labelTex(text, bg, fg, w, h, font) {
        return canvasTex(w || 512, h || 128, (g, W, H) => {
            g.fillStyle = bg; g.fillRect(0, 0, W, H);
            g.strokeStyle = fg; g.lineWidth = 6; g.strokeRect(8, 8, W - 16, H - 16);
            g.fillStyle = fg; g.font = font || '800 54px system-ui, sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle';
            g.fillText(text, W / 2, H / 2 + 3, W - 40);
        });
    }


    let frameNo = 0;
    const VSEATS = [];          // villa seats
    const SLOPES = [];          // walkable curved / inclined surfaces: {x0,x1,z0,z1,h(x,z)}
    const coffee = { active: false, start: 0 };
    const NOTREE = [];

    const floorAt = (x, z, y) => {
        let best = 0;
        for (let i = 0; i < SLOPES.length; i++) {
            const s = SLOPES[i];
            if (x < s.x0 || x > s.x1 || z < s.z0 || z > s.z1) continue;
            const h = s.h(x, z);
            if (h >= 0 && y >= h - 0.85 && h > best) best = h;
        }
        return best;
    };
    const slopeBlocks = (x, z, y) => {
        for (let i = 0; i < SLOPES.length; i++) {
            const s = SLOPES[i];
            if (x < s.x0 || x > s.x1 || z < s.z0 || z > s.z1) continue;
            const h = s.h(x, z);
            if (h >= 0 && y < h - 0.85) return true;
        }
        return false;
    };
    // the game's board code asks for the floor / walls with y = 0, so while I ride a board use the board's own height
    const ridingBoard = () => { const c = worldState.ridingCycle; return c && c.board ? c : null; };
    const _cfh = computeFloorHeight;
    computeFloorHeight = function (x, z, y) {
        if (y === 0) { const c = ridingBoard(); if (c) y = c.mesh.position.y + 0.9; }
        return Math.max(_cfh(x, z, y), floorAt(x, z, y));
    };
    const _cww = collidesWithWorld;
    collidesWithWorld = function (x, z, y) {
        if (y === 0) { const c = ridingBoard(); if (c) y = c.mesh.position.y + 0.9; }
        return _cww(x, z, y) || slopeBlocks(x, z, y);
    };
    // no trees / grass tufts inside my plots
    const _onRoad = window.onNewRoad;
    window.onNewRoad = (x, z) => (_onRoad && _onRoad(x, z)) || NOTREE.some((r) => x > r[0] && x < r[1] && z > r[2] && z < r[3]);

    // limbs / body tilt that my poses change are put back when an avatar stops using them
    function resetMods(parts) {
        parts._mods = 0;
        [parts.leftArm, parts.rightArm, parts.leftLeg, parts.rightLeg].forEach((p) => { p.rotation.y = 0; p.rotation.z = 0; });
        parts.headGroup.rotation.set(0, 0, 0);
        if (parts._handCup) parts._handCup.visible = false;
    }
    const markMods = (parts) => { parts._mods = frameNo; };
    function sweepMods() {
        const all = [playerState.parts].concat(Object.keys(others).map((id) => others[id].parts));
        all.forEach((p) => { if (p && p._mods && p._mods !== frameNo) resetMods(p); });
    }
    const findOwner = (parts) => { const ids = Object.keys(others); for (let i = 0; i < ids.length; i++) if (others[ids[i]].parts === parts) return others[ids[i]]; return null; };

