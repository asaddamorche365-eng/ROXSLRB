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
    let frameNo = 1;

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


    const VSEATS = [];          // villa seats
    const SLOPES = [];          // walkable curved / inclined surfaces: {x0,x1,z0,z1,h(x,z)}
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


    // =====================================================================
    // 2. SKATE PLAZA  +  SKATEBOARD RIDING
    // =====================================================================
    const PX = -16, PZ = -128;              // plaza centre (world)
    const PLAZA = { x0: PX - 38, x1: PX + 38, z0: PZ - 27, z1: PZ + 27 };
    NOTREE.push([PLAZA.x0 - 6, PLAZA.x1 + 6, PLAZA.z0 - 6, PLAZA.z1 + 6]);
    TELEPORT_ZONES.push({ name: 'Skate Plaza', pos: new T.Vector3(PX, 0, PZ + 38) });
    const inPlaza = (p) => p.x > PLAZA.x0 - 3 && p.x < PLAZA.x1 + 3 && p.z > PLAZA.z0 - 3 && p.z < PLAZA.z1 + 3;

    function buildPlaza() {
        const pg = new T.Group(); pg.position.set(PX, 0, PZ); worldScene.add(pg);
        const B = new Batch();
        const concrete = std(0xc4cad2, { roughness: 0.9 }), deckMat = std(0xaab3bd, { roughness: 0.9 }), rampMat = std(0x8f9aa8, { roughness: 0.92 });
        const copingMat = std(0xe5e9ef, { metalness: 0.7, roughness: 0.25 }), steel = std(0x6b7787, { metalness: 0.6, roughness: 0.4 });
        const teal = std(0x14b8a6), orange = std(0xf97316), pink = std(0xec4899), yellow = std(0xfacc15), dark = std(0x1f2937), white = std(0xf8fafc);
        const col = (x0, x1, z0, z1, top) => colliders.push({ minX: PX + x0, maxX: PX + x1, minZ: PZ + z0, maxZ: PZ + z1, topY: top });

        // ---- painted concrete floor ----
        const floorTex = canvasTex(1024, 720, (g, W, H) => {
            g.fillStyle = '#b9c0c9'; g.fillRect(0, 0, W, H);
            for (let i = 0; i < 2600; i++) { g.fillStyle = 'rgba(' + (120 + Math.random() * 80 | 0) + ',' + (125 + Math.random() * 80 | 0) + ',' + (135 + Math.random() * 80 | 0) + ',0.16)'; g.fillRect(Math.random() * W, Math.random() * H, 3, 3); }
            g.strokeStyle = 'rgba(70,80,95,0.35)'; g.lineWidth = 2;
            for (let x = 0; x <= W; x += W / 9.5) { g.beginPath(); g.moveTo(x, 0); g.lineTo(x, H); g.stroke(); }
            for (let y = 0; y <= H; y += H / 6.75) { g.beginPath(); g.moveTo(0, y); g.lineTo(W, y); g.stroke(); }
            // painted ring + arrows + stripes
            g.lineWidth = 16; g.strokeStyle = '#14b8a6'; g.beginPath(); g.ellipse(W * 0.5, H * 0.58, 120, 90, 0, 0, 7); g.stroke();
            g.strokeStyle = '#f97316'; g.lineWidth = 8; g.beginPath(); g.ellipse(W * 0.5, H * 0.58, 150, 116, 0, 0, 7); g.stroke();
            g.fillStyle = 'rgba(255,255,255,0.8)';
            for (let i = 0; i < 7; i++) g.fillRect(W * 0.1 + i * 36, H * 0.84, 20, 90);
            g.fillStyle = '#ec4899'; g.font = '900 64px system-ui'; g.textAlign = 'center'; g.fillText('ROXSLOB', W * 0.5, H * 0.58 + 22);
            g.fillStyle = 'rgba(250,204,21,0.9)'; g.fillRect(W * 0.7, H * 0.08, 150, 16); g.fillRect(W * 0.7, H * 0.08 + 28, 150, 16);
        }, 1, 1, false);
        const slab = new T.Mesh(new T.BoxGeometry(76, 0.16, 54), [concrete, concrete, new T.MeshStandardMaterial({ map: floorTex, roughness: 0.9 }), concrete, concrete, concrete]);
        slab.position.set(0, 0.07, 0); slab.receiveShadow = true; pg.add(slab);

        // ---- curved transitions you can really walk / skate on ----
        function ramp(o) {
            const n = 16, shape = new T.Shape(); shape.moveTo(0, 0);
            const pw = o.pw || 1.8;
            for (let i = 0; i <= n; i++) { const u = i / n; shape.lineTo(u * o.len, o.h * Math.pow(u, pw)); }
            shape.lineTo(o.len, 0); shape.lineTo(0, 0);
            const geo = new T.ExtrudeGeometry(shape, { depth: o.wid, bevelEnabled: false, steps: 1 });
            geo.translate(0, 0, -o.wid / 2);
            const mesh = new T.Mesh(geo, o.mat || rampMat);
            mesh.position.set(o.sx, 0.02, o.sz); mesh.rotation.y = Math.atan2(-o.dz, o.dx); mesh.castShadow = true; mesh.receiveShadow = true; pg.add(mesh);
            // coping tube along the lip
            B.cyl(copingMat, 0.22, 0.22, o.wid, o.sx + o.dx * o.len, o.h + 0.04, o.sz + o.dz * o.len, 10, 0, o.dx ? Math.PI / 2 : 0, o.dx ? 0 : Math.PI / 2);
            const wx = PX + o.sx, wz = PZ + o.sz, cx = wx + o.dx * o.len / 2, cz = wz + o.dz * o.len / 2;
            const hx = Math.abs(o.dx) * o.len / 2 + Math.abs(o.dz) * o.wid / 2, hz = Math.abs(o.dz) * o.len / 2 + Math.abs(o.dx) * o.wid / 2;
            SLOPES.push({ x0: cx - hx, x1: cx + hx, z0: cz - hz, z1: cz + hz, h: (x, z) => {
                const u = (x - wx) * o.dx + (z - wz) * o.dz, w = -(x - wx) * o.dz + (z - wz) * o.dx;
                if (u < 0 || u > o.len || Math.abs(w) > o.wid / 2) return -1;
                return o.h * Math.pow(u / o.len, pw);
            } });
        }
        function deck(x0, x1, z0, z1, h, mat) {
            B.box(mat || deckMat, x1 - x0, h, z1 - z0, (x0 + x1) / 2, h / 2, (z0 + z1) / 2);
            col(x0, x1, z0, z1, h);
        }
        function stairs(sx, sz, dx, dz, n, rise, run, wid, mat) {
            for (let i = 0; i < n; i++) {
                const a = i * run, b = (i + 1) * run, top = (n - i) * rise;
                const cx = sx + dx * (a + b) / 2, cz = sz + dz * (a + b) / 2;
                const w = dx ? run : wid, d = dx ? wid : run;
                B.box(mat || concrete, w, top, d, cx, top / 2, cz);
                col(cx - w / 2, cx + w / 2, cz - d / 2, cz + d / 2, top);
            }
        }
        function rail(x0, z0, x1, z1, h, solid) {
            const len = Math.hypot(x1 - x0, z1 - z0), ang = Math.atan2(x1 - x0, z1 - z0);
            B.cyl(steel, 0.13, 0.13, len, (x0 + x1) / 2, h, (z0 + z1) / 2, 8, ang, Math.PI / 2, 0);
            const posts = Math.max(2, Math.round(len / 4));
            for (let i = 0; i <= posts; i++) { const u = i / posts; B.cyl(steel, 0.1, 0.1, h, lerp(x0, x1, u), h / 2, lerp(z0, z1, u), 6); }
        }
        function ledge(x0, x1, z0, z1, h, stripe) {
            B.box(concrete, x1 - x0, h, z1 - z0, (x0 + x1) / 2, h / 2, (z0 + z1) / 2);
            B.box(stripe || yellow, x1 - x0 + 0.04, 0.18, z1 - z0 + 0.04, (x0 + x1) / 2, h - 0.05, (z0 + z1) / 2);
            col(x0, x1, z0, z1, h);
        }

        // HALF-PIPE  (west):  deckN | rampN | flat | rampS | deckS
        ramp({ sx: -23, sz: -17, dx: 0, dz: -1, len: 7, wid: 26, h: 4.4, pw: 1.7 });
        ramp({ sx: -23, sz: -9, dx: 0, dz: 1, len: 7, wid: 26, h: 4.4, pw: 1.7 });
        deck(-36, -10, -27, -24, 4.4); deck(-36, -10, -2, 1, 4.4);
        B.box(teal, 26, 0.5, 0.3, -23, 4.7, -27.1); B.box(teal, 26, 0.5, 0.3, -23, 4.7, 1.1);        // back guards
        B.box(orange, 26, 0.12, 8, -23, 0.17, -13);                                                  // bowl floor paint

        // FUN BOX in the middle with a kicker on each side and a grind rail on top
        deck(0, 12, -20, -12, 1.8, deckMat);
        ramp({ sx: -6, sz: -16, dx: 1, dz: 0, len: 6, wid: 8, h: 1.8, pw: 1.4 });
        ramp({ sx: 18, sz: -16, dx: -1, dz: 0, len: 6, wid: 8, h: 1.8, pw: 1.4 });
        rail(1.5, -16, 10.5, -16, 3.0, true);
        B.box(pink, 12, 0.12, 8, 6, 1.86, -16);

        // MINI RAMP (east)
        ramp({ sx: 26, sz: -14, dx: 0, dz: -1, len: 5, wid: 11, h: 2.4, pw: 1.6 });
        ramp({ sx: 26, sz: -6, dx: 0, dz: 1, len: 5, wid: 11, h: 2.4, pw: 1.6 });
        deck(20.5, 31.5, -21, -19, 2.4); deck(20.5, 31.5, -1, 1, 2.4);

        // STAIR SET with a landing and hand rails (east)
        deck(26, 38, 8, 16, 3.0, deckMat);
        stairs(26, 12, -1, 0, 6, 0.5, 1.1, 5);
        rail(19.5, 9.5, 26, 9.5, 3.6, true); rail(19.5, 14.5, 26, 14.5, 3.6, true);
        B.box(yellow, 12, 0.2, 8, 32, 3.05, 12);

        // LOOKOUT TOWER with roof  (south-east) — stand up here and watch the riders
        deck(22, 36, 18, 26, 4.8, deckMat);
        stairs(22, 22.5, -1, 0, 9, 4.8 / 9, 0.9, 5);
        [[22.4, 18.4], [35.6, 18.4], [22.4, 25.6], [35.6, 25.6]].forEach(([x, z]) => B.box(dark, 0.5, 5, 0.5, x, 4.8 + 2.5, z));
        B.box(teal, 15.5, 0.5, 9.5, 29, 4.8 + 5.2, 22);
        rail(22, 18, 36, 18, 5.8, true); rail(22, 26, 36, 26, 5.8, true); rail(36, 18, 36, 26, 5.8, true);
        B.box(pink, 15.5, 0.25, 0.3, 29, 4.8 + 4.9, 17.2); B.box(pink, 15.5, 0.25, 0.3, 29, 4.8 + 4.9, 26.8);

        // STREET SECTION (south-west): ledges, a long grind rail, a bank and a gap
        ledge(-35, -19, 7, 9, 1.0, orange); ledge(-35, -25, 12, 14, 1.6, teal);
        rail(-35, 18, -17, 18, 1.5, true);
        ramp({ sx: -12, sz: 8, dx: 0, dz: 1, len: 7, wid: 10, h: 1.9, pw: 1.3 });
        deck(-17, -7, 15, 20, 1.9, deckMat); B.box(yellow, 10, 0.2, 5, -12, 1.95, 17.5);
        ledge(-5, 11, 9, 10.5, 0.7, pink);

        // boundary kerb + chain-link fencing with an entrance gap
        const fenceMat = new T.MeshBasicMaterial({ color: 0x9ca3af, transparent: true, opacity: 0.22, side: T.DoubleSide, depthWrite: false });
        function fence(x0, z0, x1, z1) {
            const len = Math.hypot(x1 - x0, z1 - z0), ang = Math.atan2(x1 - x0, z1 - z0), n = Math.round(len / 5);
            for (let i = 0; i <= n; i++) { const u = i / n; B.cyl(dark, 0.14, 0.14, 4.4, lerp(x0, x1, u), 2.2, lerp(z0, z1, u), 6); }
            B.cyl(steel, 0.09, 0.09, len, (x0 + x1) / 2, 4.3, (z0 + z1) / 2, 6, ang, Math.PI / 2, 0);
            const m = new T.Mesh(new T.PlaneGeometry(len, 3.6), fenceMat); m.position.set((x0 + x1) / 2, 2.2, (z0 + z1) / 2); m.rotation.y = ang - Math.PI / 2; pg.add(m);
        }
        fence(-38, -27, 38, -27); fence(-38, -27, -38, 27); fence(38, -27, 38, 27); fence(-38, 27, -6, 27); fence(6, 27, 38, 27);
        // entrance arch + sign
        [[-6.2], [6.2]].forEach(([x]) => B.box(dark, 0.8, 7.5, 0.8, x, 3.75, 27));
        B.box(dark, 13.6, 0.8, 0.8, 0, 7.6, 27);
        const sign = new T.Mesh(new T.PlaneGeometry(12, 3), new T.MeshBasicMaterial({ map: labelTex('🛹 ROXSLOB SKATE PLAZA', '#0f172a', '#facc15', 1024, 256, '800 70px system-ui, sans-serif') }));
        sign.position.set(0, 9.4, 27.1); pg.add(sign);
        const sign2 = sign.clone(); sign2.position.z = 26.9; sign2.rotation.y = Math.PI; pg.add(sign2);
        B.box(dark, 0.5, 2.6, 0.5, -5, 8.2, 27); B.box(dark, 0.5, 2.6, 0.5, 5, 8.2, 27);

        // lamp posts
        const lampMat = new T.MeshBasicMaterial({ color: 0xfef9c3 });
        const lamps = [];
        [[-36, -25], [36, -25], [-36, 25], [36, 3], [0, -25], [-14, 25]].forEach(([x, z]) => {
            B.cyl(dark, 0.18, 0.28, 11, x, 5.5, z, 8); B.box(dark, 2.2, 0.35, 0.8, x, 11.1, z);
            const l = new T.Mesh(new T.BoxGeometry(2, 0.25, 0.65), lampMat); l.position.set(x, 10.85, z); pg.add(l); lamps.push(l);
        });
        const plazaLight = new T.PointLight(0xfff1c2, 0, 90, 1.6); plazaLight.position.set(0, 12, 0); pg.add(plazaLight);
        pg.userData.light = plazaLight;

        // benches (use the game's own sit system) along the south wall + bins
        window.BENCH = window.BENCH || [];
        [[-24, 24.2], [-17, 24.2], [14, 24.2], [-2, -24.5]].forEach(([lx, lz], i) => {
            const b = new T.Group(); b.position.set(lx, 0, lz); b.rotation.y = i === 3 ? 0 : Math.PI; b.scale.setScalar(1.7);
            const wood = std(0xb4783c);
            const add = (w, h, d, x, y, z, m) => { const mm = new T.Mesh(new T.BoxGeometry(w, h, d), m || wood); mm.position.set(x, y, z); mm.castShadow = true; b.add(mm); };
            add(2.8, 0.22, 0.9, 0, 0.9, 0); add(2.8, 0.8, 0.18, 0, 1.4, -0.4); [-1.2, 1.2].forEach((px) => add(0.2, 0.9, 0.8, px, 0.45, 0, dark));
            pg.add(b); window.BENCH.push({ x: PX + lx, z: PZ + lz, ry: b.rotation.y });
        });
        [[-30, 21], [33, 0], [8, -23]].forEach(([x, z]) => { B.cyl(std(0x15803d), 0.8, 0.7, 2.2, x, 1.1, z, 10); B.cyl(dark, 0.85, 0.85, 0.2, x, 2.3, z, 10); });
        // board rack by the gate
        B.box(dark, 9, 0.35, 1.4, 0, 0.18, 23.3); B.box(dark, 9, 0.35, 0.25, 0, 1.5, 24.1);
        [-4.2, 4.2].forEach((x) => B.box(dark, 0.3, 1.8, 0.3, x, 0.9, 24.1));
        B.build(pg);
        pg.userData.lamps = lamps;
        worldScene.userData.plaza = pg;
        plazaGroup = pg;
        pg.children.forEach((c) => { if (c.isMesh && c.material && c.material.map === floorTex) c.userData.floor = true; });
    }
    let plazaGroup = null, boardSpawned = false;

    // =====================================================================
    // 3. LUXURY VILLA  (walk in, sit, drink coffee, play the piano)
    //    The .rbxm only held collision hulls, so the rooms (Living, Dining, Kitchen, Piano,
    //    Office, Terrace, Chimney, Pictures ...) are rebuilt here from scratch.
    // =====================================================================
    const VX = -112, VZ = 128, F = 0.5, WH = 13.5;
    const VILLA = { x0: VX - 37, x1: VX + 37, z0: VZ - 23, z1: VZ + 23 };
    const inVilla = (p, pad) => p.x > VILLA.x0 - (pad || 0) && p.x < VILLA.x1 + (pad || 0) && p.z > VILLA.z0 - (pad || 0) && p.z < VILLA.z1 + (pad || 0);
    const inVillaArea = (p) => p.x > VILLA.x0 - 8 && p.x < VILLA.x1 + 8 && p.z > VILLA.z0 - 8 && p.z < VILLA.z1 + 40;
    NOTREE.push([VX - 46, VX + 46, VZ - 32, VZ + 68]);
    TELEPORT_ZONES.push({ name: 'Luxury Villa', pos: new T.Vector3(VX + 1, 0, VZ + 50) });
    let villaGroup = null, villaRoof = null, villaLights = [], villaLamps = [], villaWalls = [], fireFlames = [], fireLight = null;

    function buildVilla() {
        const V = new T.Group(); V.position.set(VX, 0, VZ); worldScene.add(V); villaGroup = V;
        const B = new Batch();
        const vcol = (x0, x1, z0, z1, top) => colliders.push({ minX: VX + x0, maxX: VX + x1, minZ: VZ + z0, maxZ: VZ + z1, topY: top });
        const fcol = (cx, cz, w, d, ry, top) => { if (Math.abs(Math.sin(ry)) > 0.7) { const t = w; w = d; d = t; } vcol(cx - w / 2, cx + w / 2, cz - d / 2, cz + d / 2, top); };
        const rnd = (a, b) => a + Math.random() * (b - a);

        // ---------- materials ----------
        const woodFloor = canvasTex(512, 512, (g, W, H) => {
            for (let y = 0; y < 8; y++) for (let x = 0; x < 3; x++) {
                const o = (y % 2) * 80, l = 40 + rnd(0, 18) | 0; g.fillStyle = 'hsl(28,' + (38 + rnd(0, 10) | 0) + '%,' + l + '%)';
                g.fillRect(x * 171 - o, y * 64, 170, 63); g.fillRect(x * 171 - o + 512, y * 64, 170, 63);
                g.strokeStyle = 'rgba(60,35,15,.25)'; for (let k = 0; k < 4; k++) { g.beginPath(); g.moveTo(x * 171 - o, y * 64 + rnd(6, 58)); g.lineTo(x * 171 - o + 170, y * 64 + rnd(6, 58)); g.stroke(); }
            }
        }, 12, 8, true);
        const tileTex = canvasTex(256, 256, (g, W, H) => {
            for (let y = 0; y < 2; y++) for (let x = 0; x < 2; x++) { g.fillStyle = (x + y) % 2 ? '#e9e4dc' : '#f6f3ee'; g.fillRect(x * 128, y * 128, 128, 128); }
            g.strokeStyle = 'rgba(120,110,100,.45)'; g.lineWidth = 3; g.strokeRect(0, 0, 256, 256); g.beginPath(); g.moveTo(128, 0); g.lineTo(128, 256); g.moveTo(0, 128); g.lineTo(256, 128); g.stroke();
        }, 7, 11, true);
        const hallTex = tileTex.clone(); hallTex.repeat.set(3.5, 11); hallTex.needsUpdate = true;
        const stoneTex = canvasTex(256, 256, (g) => { g.fillStyle = '#8c857a'; g.fillRect(0, 0, 256, 256); for (let i = 0; i < 40; i++) { g.fillStyle = 'hsl(30,8%,' + (40 + rnd(0, 28)) + '%)'; g.fillRect(rnd(0, 230), rnd(0, 230), rnd(24, 60), rnd(14, 28)); } g.strokeStyle = 'rgba(30,25,20,.4)'; for (let y = 0; y < 256; y += 32) { g.beginPath(); g.moveTo(0, y); g.lineTo(256, y); g.stroke(); } }, 3, 2, true);
        const rugTex = (c1, c2) => canvasTex(256, 256, (g) => { g.fillStyle = c1; g.fillRect(0, 0, 256, 256); g.strokeStyle = c2; g.lineWidth = 10; g.strokeRect(14, 14, 228, 228); g.lineWidth = 4; g.strokeRect(34, 34, 188, 188); g.fillStyle = c2; g.beginPath(); g.moveTo(128, 70); g.lineTo(186, 128); g.lineTo(128, 186); g.lineTo(70, 128); g.fill(); }, 1, 1, true);
        const paintTex = (i) => canvasTex(256, 192, (g) => {
            const pal = [['#1e3a8a', '#f59e0b', '#fde68a'], ['#7f1d1d', '#fca5a5', '#fef3c7'], ['#064e3b', '#6ee7b7', '#fef9c3'], ['#312e81', '#f472b6', '#e0e7ff']][i % 4];
            g.fillStyle = pal[0]; g.fillRect(0, 0, 256, 192);
            for (let k = 0; k < 9; k++) { g.fillStyle = pal[1 + k % 2]; g.globalAlpha = 0.55; g.beginPath(); g.arc(rnd(20, 236), rnd(20, 170), rnd(14, 52), 0, 7); g.fill(); }
            g.globalAlpha = 1; g.fillStyle = pal[2]; g.beginPath(); g.arc(190, 52, 22, 0, 7); g.fill();
            g.fillStyle = 'rgba(0,0,0,.35)'; g.beginPath(); g.moveTo(0, 192); g.lineTo(70, 110); g.lineTo(130, 150); g.lineTo(190, 100); g.lineTo(256, 160); g.lineTo(256, 192); g.fill();
        }, 1, 1, true);
        const bookTex = canvasTex(256, 128, (g) => { g.fillStyle = '#3b2412'; g.fillRect(0, 0, 256, 128); for (let x = 0; x < 256;) { const w = rnd(8, 18); g.fillStyle = 'hsl(' + (rnd(0, 360) | 0) + ',' + (40 + rnd(0, 30) | 0) + '%,' + (28 + rnd(0, 26) | 0) + '%)'; g.fillRect(x, rnd(2, 20), w - 1, 120); x += w; } }, 1, 1, true);
        const keysTex = canvasTex(256, 32, (g) => { g.fillStyle = '#fafafa'; g.fillRect(0, 0, 256, 32); g.strokeStyle = '#555'; g.lineWidth = 1; for (let x = 0; x < 256; x += 8) { g.beginPath(); g.moveTo(x, 0); g.lineTo(x, 32); g.stroke(); } g.fillStyle = '#111'; for (let x = 6; x < 250; x += 8) { if ((x / 8 | 0) % 7 === 2 || (x / 8 | 0) % 7 === 6) continue; g.fillRect(x, 0, 5, 19); } }, 1, 1, true);
        const flameTex = canvasTex(64, 128, (g) => { const gr = g.createRadialGradient(32, 90, 4, 32, 80, 56); gr.addColorStop(0, 'rgba(255,240,170,1)'); gr.addColorStop(0.4, 'rgba(255,150,40,.85)'); gr.addColorStop(1, 'rgba(255,60,0,0)'); g.fillStyle = gr; g.fillRect(0, 0, 64, 128); }, 1, 1, true);
        const steamTex = canvasTex(32, 32, (g) => { const gr = g.createRadialGradient(16, 16, 1, 16, 16, 15); gr.addColorStop(0, 'rgba(255,255,255,.9)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, 32, 32); }, 1, 1, true);
        villaSteamTex = steamTex;

        const cream = 0xf0e8da, plasterIn = std(0xf4ede0, { roughness: 0.95 });
        const wood = std(0x9a6a3c), woodDark = std(0x5b3a1f), woodLight = std(0xc99a62), black = std(0x22262c, { metalness: 0.4, roughness: 0.5 });
        const white = std(0xf7f5f0), fabric = std(0x6b7f94), fabric2 = std(0xb86b4b), cushion = std(0xe8d9b5), leather = std(0x5a3b2a, { roughness: 0.5 });
        const green = std(0x3f7d3a), pot = std(0xb3623f), marble = std(0xeeeae2, { roughness: 0.3 }), steel = std(0xb5bcc4, { metalness: 0.8, roughness: 0.28 });
        const stone = new T.MeshStandardMaterial({ map: stoneTex, roughness: 0.95 }), cupMat = std(0xffffff, { roughness: 0.35 }), coffeeMat = std(0x3a2113, { roughness: 0.2 });
        const glassMat = new T.MeshStandardMaterial({ color: 0xaad8f0, transparent: true, opacity: 0.22, roughness: 0.05, metalness: 0.3, depthWrite: false, side: T.DoubleSide });
        const lampOn = new T.MeshBasicMaterial({ color: 0xfff2c4 });
        const bx = (m, w, h, d, x, y, z, ry) => B.box(m, w, h, d, x, y, z, ry || 0);

        // ---------- floors, plinth, terrace ----------
        const slab = new T.Mesh(new T.BoxGeometry(74, F, 46), [black, black, new T.MeshStandardMaterial({ map: woodFloor, roughness: 0.6 }), black, black, black]);
        slab.position.set(0, F / 2, 0); slab.receiveShadow = true; V.add(slab);
        const overlay = (map, w, d, x, z) => { const m = new T.Mesh(new T.PlaneGeometry(w, d), new T.MeshStandardMaterial({ map, roughness: 0.25 })); m.rotation.x = -Math.PI / 2; m.position.set(x, F + 0.02, z); m.receiveShadow = true; V.add(m); };
        overlay(tileTex, 28, 44, 22, 0); overlay(hallTex, 14, 44, 1, 0);
        const deckTex = canvasTex(256, 256, (g) => { for (let i = 0; i < 6; i++) { g.fillStyle = 'hsl(30,25%,' + (45 + rnd(0, 12) | 0) + '%)'; g.fillRect(0, i * 43, 256, 42); } }, 8, 2, true);
        const deck = new T.Mesh(new T.BoxGeometry(46, 0.4, 13), new T.MeshStandardMaterial({ map: deckTex, roughness: 0.8 })); deck.position.set(0, 0.2, 28.5); deck.receiveShadow = true; V.add(deck);
        const step = new T.Mesh(new T.BoxGeometry(12, 0.2, 2.2), new T.MeshStandardMaterial({ color: 0xa8a39a })); step.position.set(1, 0.1, 36.6); V.add(step);
        for (let i = 0; i < 10; i++) bx(stone, 2.4, 0.12, 1.6, 1 + (i % 2 ? 0.7 : -0.7), 0.06, 38.6 + i * 2.4);   // garden path
        // stone skirt round the house
        const skirt = (w, d, x, z) => bx(stone, w, 2.4, d, x, 1.2, z);
        skirt(74.3, 1.5, 0, -21.9); skirt(1.5, 44, -35.9, 0); skirt(1.5, 44, 35.9, 0); skirt(33, 1.5, -19.6, 21.9); skirt(30, 1.5, 21, 21.9);

        // ---------- walls (separate meshes so the ones in the camera's way can fade out) ----------
        function wall(ax, c, a0, a1, ops, thick, col) {
            const TH = thick || 1.2, m = std(col || cream, { roughness: 0.95 }), grp = new T.Group(); V.add(grp);
            const pieces = []; let cur = a0;
            ops.sort((p, q) => p.a - q.a).forEach((o) => {
                if (o.a > cur) pieces.push([cur, o.a, 0, WH]);
                if (o.y0 > 0) pieces.push([o.a, o.b, 0, o.y0]);
                if (o.y1 < WH) pieces.push([o.a, o.b, o.y1, WH]);
                if (o.glass) { const gl = new T.Mesh(new T.BoxGeometry(ax === 'x' ? o.b - o.a : 0.25, o.y1 - o.y0, ax === 'x' ? 0.25 : o.b - o.a), glassMat); const mid = (o.a + o.b) / 2; gl.position.set(ax === 'x' ? mid : c, F + (o.y0 + o.y1) / 2, ax === 'x' ? c : mid); V.add(gl);
                    const mx = ax === 'x' ? mid : c, mz = ax === 'x' ? c : mid;
                    bx(black, ax === 'x' ? 0.25 : 0.45, o.y1 - o.y0, ax === 'x' ? 0.45 : 0.25, mx, F + (o.y0 + o.y1) / 2, mz); }
                cur = o.b;
            });
            if (a1 > cur) pieces.push([cur, a1, 0, WH]);
            pieces.forEach(([s0, s1, y0, y1]) => {
                const L = s1 - s0, h = y1 - y0, mid = (s0 + s1) / 2, mesh = new T.Mesh(new T.BoxGeometry(ax === 'x' ? L : TH, h, ax === 'x' ? TH : L), m);
                mesh.position.set(ax === 'x' ? mid : c, F + y0 + h / 2, ax === 'x' ? c : mid); mesh.castShadow = mesh.receiveShadow = true; grp.add(mesh);
            });
            // collision: solid runs + window spans (windows are solid)
            const P = 0.55, solid = []; cur = a0;
            ops.forEach((o) => { if (o.a > cur) solid.push([cur, o.a]); if (o.y0 > 0) solid.push([o.a, o.b]); cur = o.b; }); if (a1 > cur) solid.push([cur, a1]);
            solid.forEach(([s0, s1]) => { if (ax === 'x') vcol(s0 - (s0 === a0 ? P : 0), s1 + (s1 === a1 ? P : 0), c - TH / 2 - P, c + TH / 2 + P, 99); else vcol(c - TH / 2 - P, c + TH / 2 + P, s0 - (s0 === a0 ? P : 0), s1 + (s1 === a1 ? P : 0), 99); });
            const rect = ax === 'x' ? { x0: VX + a0, x1: VX + a1, z0: VZ + c - TH / 2, z1: VZ + c + TH / 2 } : { x0: VX + c - TH / 2, x1: VX + c + TH / 2, z0: VZ + a0, z1: VZ + a1 };
            villaWalls.push({ mats: [m], rect, op: 1 });
        }
        const win = (a, b, y0) => ({ a, b, y0: y0 || 3.4, y1: 10.6, glass: true }), door = (a, b) => ({ a, b, y0: 0, y1: 10 });
        wall('x', -21.4, -36, 36, [win(-33, -23), win(-19, -9), win(10, 17), win(27, 34)]);                 // back
        wall('x', 21.4, -36, 36, [win(-33, -23), win(-19, -9), door(-3, 5), win(13, 21, 4.8), win(25, 33, 4.8)]);        // front (door in the hall)
        wall('z', -35.4, -22, 22, []);                                                       // west
        wall('z', 35.4, -22, 22, [win(-18, -8)]);                                                                     // east
        wall('z', -6, -22, 22, [door(-13, -1), door(8, 15)], 0.8, 0xf4ede0);                                          // living|office -> hall
        wall('z', 8, -22, 22, [door(-15, -5), door(5, 15)], 0.8, 0xf4ede0);                                           // hall -> dining|kitchen
        wall('x', 2, -36, -6, [door(-29, -15)], 0.8, 0xf4ede0);                                                       // living | office
        wall('x', -2, 8, 36, [door(13, 27)], 0.8, 0xf4ede0);                                                          // dining | kitchen

        // ---------- roof (hidden while you are inside) + porch canopy + chimney ----------
        const R = new T.Group(); V.add(R); villaRoof = R;
        const rm = (w, h, d, x, y, z, m) => { const mm = new T.Mesh(new T.BoxGeometry(w, h, d), m); mm.position.set(x, y, z); mm.castShadow = mm.receiveShadow = true; R.add(mm); };
        const roofMat = std(0x3b3f47, { roughness: 0.7 }), fascia = std(0xe9e1d2), soffit = std(0xb98652);
        rm(80, 0.9, 52, 0, F + WH + 0.45, 0, roofMat); rm(80.4, 1.1, 0.8, 0, F + WH + 1.1, -26, fascia); rm(80.4, 1.1, 0.8, 0, F + WH + 1.1, 26, fascia);
        rm(0.8, 1.1, 52.4, -40, F + WH + 1.1, 0, fascia); rm(0.8, 1.1, 52.4, 40, F + WH + 1.1, 0, fascia); rm(80, 0.2, 52, 0, F + WH - 0.05, 0, soffit);
        rm(46, 0.7, 14, 0, F + 12.1, 29, fascia); rm(46, 0.15, 14, 0, F + 11.7, 29, soffit);
        [-21, -10, 11, 21].forEach((x) => { const c = new T.Mesh(new T.CylinderGeometry(0.45, 0.5, 11.6, 10), white); c.position.set(x, F + 5.8, 34.3); c.castShadow = true; V.add(c); vcol(x - 1, x + 1, 33.3, 35.3, 99); });
        const chim = new T.Mesh(new T.BoxGeometry(4, WH + 8.5 - 8.2, 8), stone); chim.position.set(-33.3, F + 8.2 + (WH + 8.5 - 8.2) / 2, -10); chim.castShadow = true; V.add(chim);
        const chimTop = new T.Mesh(new T.BoxGeometry(5, 0.8, 8.8), std(0x555049)); chimTop.position.set(-33.3, F + WH + 8.6, -10); V.add(chimTop);

        // ---------- helpers for furniture ----------
        function cupAt(x, y, z) { const g = new T.Group(); g.position.set(x, y, z); const c = new T.Mesh(new T.CylinderGeometry(0.3, 0.24, 0.5, 12), cupMat); c.position.y = 0.25; g.add(c);
            const cf = new T.Mesh(new T.CylinderGeometry(0.26, 0.26, 0.04, 12), coffeeMat); cf.position.y = 0.46; g.add(cf);
            const h = new T.Mesh(new T.TorusGeometry(0.16, 0.04, 6, 10), cupMat); h.position.set(0.32, 0.26, 0); g.add(h);
            const sc = new T.Mesh(new T.CylinderGeometry(0.5, 0.5, 0.05, 14), cupMat); sc.position.y = 0.02; g.add(sc); V.add(g); return g; }
        function addSeat(o) {
            const s = Object.assign({ kind: 'chair', hip: F + 2.1, floor: F, cup: null, exo: null }, o);
            s.x = VX + o.lx; s.z = VZ + o.lz;
            if (s.cup) { s.cupMesh = cupAt(s.cup[0], s.cup[1], s.cup[2]); s.cupWorld = [VX + s.cup[0], s.cup[1], VZ + s.cup[2]]; }
            VSEATS.push(s); return s;
        }
        const toward = (fx, fz, tx, tz) => Math.atan2(tx - fx, tz - fz);
        function chair(lx, lz, yaw, tableTop, cupDist) {
            const sx = Math.sin(yaw), cz = Math.cos(yaw);
            bx(woodDark, 2.6, 0.3, 2.6, lx, F + 1.55, lz, yaw);
            [[-1.1, -1.1], [1.1, -1.1], [-1.1, 1.1], [1.1, 1.1]].forEach(([a, b]) => bx(woodDark, 0.25, 1.5, 0.25, lx + a * cz + b * sx, F + 0.75, lz - a * sx + b * cz));
            bx(woodDark, 2.6, 2.6, 0.25, lx - sx * 1.2, F + 3, lz - cz * 1.2, yaw); bx(fabric2, 2.3, 0.18, 2.3, lx, F + 1.78, lz, yaw);
            fcol(lx, lz, 2.8, 2.8, yaw, F + 1.7);
            return addSeat({ lx, lz, yaw, kind: 'chair', cup: tableTop ? [lx + sx * (cupDist || 3.1) + cz * 0.7, F + tableTop, lz + cz * (cupDist || 3.1) - sx * 0.7] : null });
        }
        function sofa(lx, lz, yaw, len, n, cupPts) {
            const sx = Math.sin(yaw), cz = Math.cos(yaw);   // facing; width runs along (cz, -sx)
            const P = (a, b, h) => [lx + a * cz + b * sx, h, lz - a * sx + b * cz];
            const part = (m, w, h, d, a, b, y) => { const p = P(a, b, y); bx(m, w, h, d, p[0], p[1], p[2], yaw); };
            part(fabric, len, 1.4, 4.4, 0, 0, F + 0.9); part(fabric, len, 3.2, 1.1, 0, -1.65, F + 2.6); part(fabric, 1.2, 2.5, 4.4, -len / 2 + 0.6, 0, F + 1.7); part(fabric, 1.2, 2.5, 4.4, len / 2 - 0.6, 0, F + 1.7);
            const cw = (len - 2.4) / n; for (let i = 0; i < n; i++) part(cushion, cw - 0.12, 0.45, 3.1, -len / 2 + 1.2 + cw * (i + 0.5), 0.35, F + 1.8);
            part(black, 0.3, 0.3, 0.3, -len / 2 + 0.5, 1.8, F + 0.15); fcol(lx, lz, len, 4.4, yaw, F + 2.2);
            for (let i = 0; i < n; i++) { const a = -len / 2 + 1.2 + cw * (i + 0.5), p = P(a, 0.2, 0); const cp = cupPts && cupPts[i];
                addSeat({ lx: p[0], lz: p[2], yaw, kind: 'sofa', hip: F + 2.25, cup: cp || null, exo: [0, 3.6] }); }
        }
        function stool(lx, lz, yaw, cup) {
            B.cyl(woodDark, 0.9, 0.9, 0.3, lx, F + 2.4, lz, 12); B.cyl(steel, 0.12, 0.12, 2.3, lx, F + 1.2, lz, 6); B.cyl(steel, 0.9, 0.9, 0.12, lx, F + 0.06, lz, 12);
            vcol(lx - 0.9, lx + 0.9, lz - 0.9, lz + 0.9, F + 2.6);
            return addSeat({ lx, lz, yaw, kind: 'stool', hip: F + 2.95, cup });
        }
        function plant(lx, lz, s) { s = s || 1; B.cyl(pot, 0.9 * s, 0.7 * s, 1.5 * s, lx, F + 0.75 * s, lz, 10); B.sph(green, 1.4 * s, lx, F + 2.6 * s, lz, 1.1); B.sph(green, 1.0 * s, lx + 0.5 * s, F + 3.5 * s, lz - 0.3 * s, 1.1); vcol(lx - 0.8 * s, lx + 0.8 * s, lz - 0.8 * s, lz + 0.8 * s, F + 1.6 * s); }
        function table(lx, lz, w, d, h, m, round) {
            if (round) { B.cyl(m, w / 2, w / 2, 0.3, lx, F + h, lz, 20); B.cyl(woodDark, 0.35, 0.5, h, lx, F + h / 2, lz, 8); B.cyl(woodDark, 1.2, 1.2, 0.12, lx, F + 0.06, lz, 12); vcol(lx - w / 2, lx + w / 2, lz - w / 2, lz + w / 2, F + h + 0.3); return; }
            bx(m, w, 0.3, d, lx, F + h, lz); [[-1, -1], [1, -1], [-1, 1], [1, 1]].forEach(([a, b]) => bx(woodDark, 0.45, h, 0.45, lx + a * (w / 2 - 0.5), F + h / 2, lz + b * (d / 2 - 0.5)));
            vcol(lx - w / 2, lx + w / 2, lz - d / 2, lz + d / 2, F + h + 0.3);
        }
        function frame(img, w, h, x, y, z, ry) { const g = new T.Group(); g.position.set(x, F + y, z); g.rotation.y = ry; const p = new T.Mesh(new T.PlaneGeometry(w, h), new T.MeshStandardMaterial({ map: paintTex(img), roughness: 0.6 })); p.position.z = 0.1; g.add(p);
            const f = new T.Mesh(new T.BoxGeometry(w + 0.5, h + 0.5, 0.15), woodLight); g.add(f); V.add(g); }
        function lampShade(lx, lz, y) { B.cyl(black, 0.12, 0.12, y, lx, F + y / 2, lz, 6); B.cyl(black, 0.5, 0.5, 0.1, lx, F + 0.05, lz, 10); const l = new T.Mesh(new T.CylinderGeometry(0.6, 0.9, 1.2, 10), lampOn.clone()); l.position.set(lx, F + y + 0.4, lz); V.add(l); villaLamps.push(l); }
        function rug(tex, w, d, x, z, ry) { const r = new T.Mesh(new T.PlaneGeometry(w, d), new T.MeshStandardMaterial({ map: tex, roughness: 1 })); r.rotation.set(-Math.PI / 2, 0, ry || 0); r.position.set(x, F + 0.05, z); r.receiveShadow = true; V.add(r); }

        // ========== LIVING ROOM ==========
        rug(rugTex('#c9b8a0', '#8a3b2b'), 18, 15, -22, -10);
        // fireplace: stone surround with an open niche, chimney breast above
        bx(stone, 3.8, 5.2, 2.6, -32.9, F + 2.6, -13.9); bx(stone, 3.8, 5.2, 2.6, -32.9, F + 2.6, -6.1); bx(stone, 3.8, 3.0, 10.4, -32.9, F + 6.7, -10);
        bx(black, 0.2, 5.2, 5.2, -34.6, F + 2.6, -10); bx(black, 3.6, 0.3, 5.2, -32.9, F + 0.15, -10); bx(black, 1.6, 0.25, 11, -30.4, F + 0.12, -10); bx(woodLight, 1.2, 0.35, 11.6, -30.6, F + 8.4, -10);
        vcol(-34.8, -31, -15.2, -4.8, 99);
        for (let i = 0; i < 3; i++) B.cyl(woodDark, 0.45, 0.45, 4.2, -33.3, F + 0.6 + (i === 2 ? 0.8 : 0), -10 + (i - 1) * 0.9 * (i === 2 ? 0 : 1), 8, 0, Math.PI / 2, 0);
        for (let i = 0; i < 4; i++) { const f = new T.Mesh(new T.PlaneGeometry(3.2, 4.2), new T.MeshBasicMaterial({ map: flameTex, transparent: true, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide })); f.position.set(-33.3, F + 2.7, -10 + (i - 1.5) * 1.1); f.rotation.y = Math.PI / 2 + (i % 2 ? 0.5 : -0.5); V.add(f); fireFlames.push(f); }
        fireLight = new T.PointLight(0xff8a2a, 1.4, 34, 1.7); fireLight.position.set(-31.2, F + 3.2, -10); V.add(fireLight);
        const sofaCups = [[-24.3, F + 1.9, -13.6], [-24.3, F + 1.9, -10], [-24.3, F + 1.9, -6.4]];
        sofa(-18.6, -10, -Math.PI / 2, 12, 3, sofaCups);
        sofa(-26, -17.8, 0, 5, 1, [[-26.5, F + 1.9, -13.2]]); sofa(-26, -2.2, Math.PI, 5, 1, [[-24.6, F + 1.9, -6.8]]);
        table(-25.5, -10, 4.5, 8, 1.7, woodLight);
        // grand piano
        const pm = std(0x15171b, { roughness: 0.25, metalness: 0.3 });
        bx(pm, 5.2, 0.4, 7.2, -10, F + 3.4, -16.5); bx(pm, 5, 0.5, 6.8, -10, F + 2.9, -16.5); [[-1.9, -2.9], [1.9, -2.9], [0, 2.9]].forEach(([a, b]) => B.cyl(pm, 0.3, 0.25, 3, -10 + a, F + 1.5, -16.5 + b, 8));
        bx(pm, 5, 0.18, 6.6, -10.2, F + 4.6, -16.5, 0, 0, 0.55);          // open lid
        const keys = new T.Mesh(new T.BoxGeometry(6, 0.25, 1.1), new T.MeshStandardMaterial({ map: keysTex, roughness: 0.4 })); keys.rotation.y = Math.PI / 2; keys.position.set(-12.9, F + 3.35, -16.5); V.add(keys);
        vcol(-13.5, -7.4, -20.1, -12.9, F + 4.2);
        B.cyl(woodDark, 1.2, 1.2, 0.35, -15.2, F + 1.9, -16.5, 14); B.cyl(woodDark, 0.15, 0.15, 1.8, -15.2, F + 0.9, -16.5, 6); B.cyl(woodDark, 1.0, 1.0, 0.1, -15.2, F + 0.05, -16.5, 8);
        addSeat({ lx: -15.2, lz: -16.5, yaw: Math.PI / 2, kind: 'piano', hip: F + 2.55, exo: [0, -3.6] });
        plant(-34, -2.2, 1.3); plant(-34, -19.5, 1.2); lampShade(-16.6, -3.0, 5.5);
        frame(1, 7, 5, -6.55, 8.8, -17.5, -Math.PI / 2); frame(2, 5, 4, -10.5, 8.8, 1.45, Math.PI);

        // ========== OFFICE / LIBRARY ==========
        rug(rugTex('#6b7c93', '#d8c18b'), 12, 9, -17, 10, 0);
        bx(new T.MeshStandardMaterial({ map: bookTex, roughness: 0.8 }), 2.4, 10.5, 15, -34, F + 5.25, 13.5); bx(woodDark, 2.6, 0.3, 15.2, -34, F + 10.7, 13.5); vcol(-35.2, -32.8, 5.8, 21.2, 99);
        for (let i = 1; i < 4; i++) bx(woodLight, 0.2, 0.18, 14.8, -32.8, F + i * 2.6, 13.5);
        bx(new T.MeshStandardMaterial({ map: bookTex, roughness: 0.8 }), 8, 9, 1.6, -10.5, F + 4.5, 3.1); vcol(-14.5, -6.5, 2.4, 3.9, 99);
        table(-21, 17.8, 11, 4.2, 3.2, wood); bx(black, 2.6, 1.7, 0.2, -21, F + 4.9, 18.4); bx(black, 2.2, 0.15, 1.2, -21, F + 3.45, 17.2);
        chair(-21, 13.6, 0, 3.35, 3.1);
        table(-12, 8.2, 5, 5, 2.4, woodLight, true); chair(-15.8, 8.2, Math.PI / 2, 2.55, 2.2); chair(-8.2, 8.2, -Math.PI / 2, 2.55, 2.2);
        plant(-34, 4.2, 1.1); lampShade(-8, 20, 6); frame(3, 5, 4, -32.5, 8.8, 2.55, 0); frame(2, 6, 4.4, 2.0, 8.8, 20.6, Math.PI);

        // ========== HALL ==========
        rug(rugTex('#3b4a63', '#e0c98e'), 7, 30, 1, 0, 0);
        bx(woodDark, 9, 0.3, 2.2, 1, F + 3.2, -20.1); bx(woodDark, 0.4, 3.2, 2, -3, F + 1.6, -20.1); bx(woodDark, 0.4, 3.2, 2, 5, F + 1.6, -20.1); vcol(-3.6, 5.6, -21, -19, F + 3.5);
        cupAt(-1, F + 3.35, -20.1); frame(0, 8, 5.4, 1, 8.5, -20.6, 0); plant(-4.6, -17.5, 1.2); plant(6.6, -17.5, 1.2); plant(-4.6, 18, 1.1); plant(6.6, 18, 1.1);
        // bench with 2 seats
        bx(leather, 7.4, 0.9, 2.6, 1, F + 1.3, -4); bx(woodDark, 7.4, 0.25, 0.25, 1, F + 0.6, -2.8); fcol(1, -4, 7.4, 2.6, 0, F + 1.8);
        [-1.8, 1.8].forEach((a) => addSeat({ lx: 1 + a, lz: -4, yaw: 0, kind: 'bench', hip: F + 2.15, exo: [0, 3.4] }));
        const chand = new T.Mesh(new T.SphereGeometry(1.6, 12, 8), lampOn.clone()); chand.position.set(1, F + 10.8, 0); V.add(chand); villaLamps.push(chand); B.cyl(black, 0.08, 0.08, 2.6, 1, F + 12.2, 0, 6);

        // ========== DINING ROOM ==========
        rug(rugTex('#d9cdb4', '#7a5a3a'), 22, 14, 22, -12, 0);
        table(22, -12, 16, 7, 3.1, woodLight);
        const dcup = [];
        [14.5, 18.5, 22.5, 26.5].forEach((x) => { chair(x, -17.4, 0, 3.25, 3.1); chair(x + 1, -6.6, Math.PI, 3.25, 3.1); });
        chair(11.6, -12, Math.PI / 2, 3.25, 3.1); chair(32.4, -12, -Math.PI / 2, 3.25, 3.1);
        B.cyl(white, 0.4, 0.5, 1.3, 22, F + 3.95, -12, 10); B.sph(std(0xe0527a), 0.9, 22, F + 5.1, -12, 0.9); B.sph(std(0xf5c542), 0.7, 23, F + 4.9, -11.6, 0.9);
        B.cyl(white, 0.2, 0.2, 1.2, 18, F + 3.9, -12, 8); B.cyl(white, 0.2, 0.2, 1.2, 26, F + 3.9, -12, 8);
        frame(1, 8, 5.6, 22, 8.5, -20.6, 0);
        const dl = new T.Mesh(new T.CylinderGeometry(3.5, 3.5, 0.5, 16), lampOn.clone()); dl.position.set(22, F + 11, -12); V.add(dl); villaLamps.push(dl);
        plant(34, -4, 1.2); plant(34, -20, 1.2);
        // sideboard with a coffee set
        bx(woodDark, 5, 3.6, 2.2, 31.8, F + 1.8, -20.2); vcol(29.3, 34.3, -21.3, -19, F + 3.8); bx(steel, 1.0, 1.4, 1.0, 30.6, F + 4.3, -20.2); cupAt(32.4, F + 3.7, -20.2); cupAt(33.4, F + 3.7, -20.2);

        // ========== KITCHEN ==========
        // island with stools + coffee cups
        bx(marble, 15, 0.35, 5, 24, F + 4.1, 11); bx(woodDark, 14.4, 3.9, 4.4, 24, F + 1.95, 11); vcol(16.5, 31.5, 8.5, 13.5, F + 4.3);
        [19, 22.3, 25.6, 28.9].forEach((x, i) => stool(x, 6.6, 0, [x, F + 4.28, 9.4]));
        // counters, fridge, coffee station along the east wall + front wall
        bx(woodDark, 3.4, 3.8, 22, 33.3, F + 1.9, 10); bx(marble, 3.6, 0.3, 22.2, 33.3, F + 3.95, 10); vcol(31.5, 35.2, -1, 21.2, F + 4.2);
        bx(steel, 3.2, 10, 3.6, 33.4, F + 5, 0.2); vcol(31.6, 35.2, -1.6, 2.2, 99);
        bx(black, 2.2, 1.3, 2.8, 33.2, F + 4.8, 8); bx(steel, 1.4, 0.8, 0.8, 33.4, F + 5.9, 8); B.cyl(steel, 0.35, 0.35, 0.9, 33.0, F + 4.7, 9.2, 8);
        bx(black, 3, 0.2, 4, 33.2, F + 4.2, 15); bx(steel, 3.2, 1.6, 4.4, 33.3, F + 11.5, 15);
        bx(woodDark, 12, 3.8, 3.4, 15, F + 1.9, 19.6); bx(marble, 12.2, 0.3, 3.6, 15, F + 3.95, 19.6); vcol(8.9, 21.1, 17.8, 21.2, F + 4.2);
        cupAt(31.4, F + 4.1, 11.5); cupAt(31.4, F + 4.1, 12.6); cupAt(14, F + 4.1, 19); cupAt(10.5, F + 4.1, 18.8);
        [11].forEach((x) => bx(new T.MeshStandardMaterial({ color: 0xf0ede6 }), 4.5, 3.2, 0.4, x, F + 7.5, 20.7));
        const kl = new T.Mesh(new T.CylinderGeometry(2.5, 2.5, 0.4, 14), lampOn.clone()); kl.position.set(24, F + 11, 8); V.add(kl); villaLamps.push(kl); plant(10, 1, 1.1);

        // ========== TERRACE ==========
        [[-12, 28], [13, 28]].forEach(([x, z], k) => {
            if (k === 0) { table(x, z, 6.5, 6.5, 2.9, woodLight, true); [[-1, 0], [1, 0], [0, -1], [0, 1]].forEach(([a, b]) => { const yaw = toward(x + a * 4.2, z + b * 4.2, x, z); const sx = Math.sin(yaw), cz = Math.cos(yaw);
                B.cyl(woodDark, 1.1, 1.1, 0.3, x + a * 4.2, 0.4 + 1.6, z + b * 4.2, 10); B.cyl(woodDark, 0.15, 0.15, 1.6, x + a * 4.2, 0.4 + 0.8, z + b * 4.2, 6); vcol(x + a * 4.2 - 1.1, x + a * 4.2 + 1.1, z + b * 4.2 - 1.1, z + b * 4.2 + 1.1, 2.2);
                const s = addSeat({ lx: x + a * 4.2, lz: z + b * 4.2, yaw, kind: 'stool', hip: 0.4 + 2.55, floor: 0.4, cup: [x + a * 1.3 - b * 0.4, 3.55, z + b * 1.3 + a * 0.4] }); void s; void sx; void cz; });
                B.cyl(white, 0.12, 0.12, 8, x, 4.4, z, 6); B.cyl(std(0xe0527a), 0.1, 6, 1.4, x, 8.4, z, 12); }
            else { [-3.4, 3.4].forEach((o) => { bx(white, 3, 0.7, 7, x + o, 1.2, z); bx(white, 3, 1.7, 1, x + o, 2.1, z - 3.2); vcol(x + o - 1.5, x + o + 1.5, z - 3.5, z + 3.5, 1.7);
                addSeat({ lx: x + o, lz: z - 1.2, yaw: 0, kind: 'sofa', hip: 0.4 + 2.05, floor: 0.4 }); }); }
        });
        [-22, 22].forEach((x) => plant(x, 28, 1.4));
        for (let x = -22; x <= 22; x += 2.75) { if (Math.abs(x - 1) < 6.5) continue; B.cyl(black, 0.08, 0.08, 2.4, x, 1.6, 34.7, 5); } bx(black, 15.5, 0.1, 0.1, -14.8, 2.9, 34.7); bx(black, 15, 0.1, 0.1, 16.3, 2.9, 34.7);
        vcol(-22.6, -7.4, 34.2, 35.2, 4); vcol(8.4, 23.2, 34.2, 35.2, 4);

        vcol(-36.6, 36.6, -22.6, 22.6, F); vcol(-23, 23, 22.4, 35, 0.4);
        B.build(V);
        // lights
        [[-21, -8], [22, 2], [-8, 14]].forEach(([x, z]) => { const l = new T.PointLight(0xffd9a0, 0, 62, 1.5); l.position.set(x, F + 9, z); V.add(l); villaLights.push(l); });
        // furniture blocks on the way to a 'door-less' threshold: keep the entrance free
    }

    // =====================================================================
    // 4. SEATS, COFFEE, PIANO, TICKS, HOOKS
    // =====================================================================
    let villaSteamTex = null, audioCtx = null, pianoNext = 0;
    const coffee = { active: false, mode: 0, start: 0 };
    const seatTaken = (i) => Object.keys(others).some((id) => { const r = others[id].st && others[id].st.rd; return id !== 'bot' && r && r[0] === 'vseat' && r[1] === i; });

    function handCup(parts) {
        if (parts._handCup) return parts._handCup;
        const g = new T.Group(); g.position.set(0, -1.75, 0.45);
        const c = new T.Mesh(new T.CylinderGeometry(0.3, 0.24, 0.55, 12), std(0xffffff, { roughness: 0.35 })); g.add(c);
        const cf = new T.Mesh(new T.CylinderGeometry(0.26, 0.26, 0.04, 12), std(0x3a2113)); cf.position.y = 0.26; g.add(cf);
        g.userData.steam = [0, 1, 2].map(() => { const s = new T.Sprite(new T.SpriteMaterial({ map: villaSteamTex, transparent: true, depthWrite: false, opacity: 0 })); g.add(s); return s; });
        g.visible = false; parts.rightArm.add(g); parts._handCup = g; return g;
    }
    function vSeatPose(parts, index, t) {
        const s = VSEATS[index]; if (!s) return;
        const g = parts.group, now = nowMs();
        let mode = 0;
        if (parts === playerState.parts) mode = coffee.active ? coffee.mode : 0;
        else { const o = findOwner(parts); mode = (o && o.st && o.st.rd && o.st.rd[3]) || 0; }
        if (parts._mode !== mode) { parts._mode = mode; parts._ms = now; }
        const u = now - (parts._ms || now);
        g.scale.set(1, 1, 1); g.rotation.set(0, s.yaw, 0, 'YXZ'); g.position.set(s.x, s.hip - 1.9, s.z);
        const stool = s.kind === 'stool';
        parts.leftLeg.rotation.set(stool ? -1.15 : -1.5, 0, 0); parts.rightLeg.rotation.set(stool ? -1.15 : -1.5, 0, 0);
        const atTable = !!s.cup;
        let aL = atTable ? -1.05 : -0.5, aR = aL, zR = atTable ? -0.12 : 0, zL = atTable ? 0.12 : 0, head = atTable ? 0.1 : 0, hand = false, steam = 0;
        if (mode === 1) {
            const up = seg(u, 0, 900) * (1 - seg(u, 3300, 4200)), sip = seg(u, 900, 1700) * (1 - seg(u, 3000, 3500));
            const k = Math.max(up, sip);
            aR = lerp(aL, -2.1, sip) + (up > 0 && sip === 0 ? -0.35 * up : 0); zR = lerp(zR, -0.95, sip);
            aR += Math.sin(u / 380) * 0.03 * sip; head = lerp(head, -0.3, sip); hand = u > 350 && u < 4300; steam = sip;
            void k;
        } else if (mode === 2) {
            aL = -1.4 + Math.sin(u / 170) * 0.12; aR = -1.4 + Math.sin(u / 140 + 1) * 0.12; zL = 0.1; zR = -0.1; head = 0.15 + Math.sin(u / 520) * 0.08;
        }
        parts.leftArm.rotation.set(aL, 0, zL); parts.rightArm.rotation.set(aR, 0, zR); parts.headGroup.rotation.set(parts.wkOn ? 0 : head, parts.wkOn ? parts.wkYaw || 0 : 0, 0);
        const mate = sofaMate(index);
        const self = parts === playerState.parts;
        if (self && social.lap) {
            // end when the partner gets up (a short grace covers network delay)
            const L = social.lap;
            if (mate && mate.id === L.id && modeOf(L.id) === (L.top ? 4 : 3)) L.ok = performance.now();
            if (!mate || performance.now() - L.ok > 3000) endLap();
        }
        const lap = self ? (social.lap ? (social.lap.top ? 3 : 4) : 0) : mode;
        if ((lap === 3 || lap === 4) && mate) lapPose(parts, lap === 3, s, mate.s); else parts._lap = 0;
        if (mode === 1 || parts._handCup) {
            const hc = handCup(parts); hc.visible = hand;
            if (hand) { hc.quaternion.copy(parts.rightArm.quaternion).invert(); hc.userData.steam.forEach((sp, i) => { const w = ((now / 1300) + i / 3) % 1; sp.position.set(0.05 * i - 0.05, 0.45 + w * 1.5, 0); sp.scale.setScalar(0.5 + w * 0.7); sp.material.opacity = 0.4 * (1 - w) * Math.max(0.15, steam); }); }
        }
        s._hand = hand ? now : (s._hand || 0);
        markMods(parts);
    }
    // carrier sits normally, the other sits sideways on their thighs with faces meeting
    function lapPose(parts, top, mine, other) {
        const g = parts.group, k = parts.wkOn ? 1 : 0;
        parts._lap = top ? 1 : 2;
        parts.torso.rotation.z = 0; parts.headGroup.position.x = 0;
        if (top) {
            const b = other, fx = Math.sin(b.yaw), fz = Math.cos(b.yaw);
            g.rotation.set(0, b.yaw + Math.PI / 2, 0, 'YXZ'); g.position.set(b.x + fx * 1.36, b.hip - 1.35, b.z + fz * 1.36);
            parts.leftLeg.rotation.set(-1.3, 0, 0); parts.rightLeg.rotation.set(-1.15 + Math.sin(nowMs() / 500) * 0.12, 0, 0);
            parts.leftArm.rotation.set(-0.7, 0, 0); parts.rightArm.rotation.set(-0.5, 0, 1.9);
            parts.headGroup.rotation.set(k * 0.12, k ? 1.55 : 1.15, 0);
        } else {
            parts.leftLeg.rotation.set(-1.5, 0, 0); parts.rightLeg.rotation.set(-1.5, 0, 0);
            parts.leftArm.rotation.set(-1.15, 0, -0.1); parts.rightArm.rotation.set(-1.15, 0, 0.1);
            parts.headGroup.rotation.set(-0.12 - k * 0.1, 0.35, 0); // looks up at the partner, face turned a little to the camera
        }
        markMods(parts);
    }
    // the stock kiss animation turns heads for side-by-side seats; while on a lap keep the faces toward each other
    function lapHead(parts, t) {
        const lean = kissSeg(t, 700, 1500) * (1 - kissSeg(t, 3500, 4300)), hg = parts.headGroup;
        parts.torso.rotation.z = 0; hg.position.set(0, 4.46, 0);
        if (parts._lap === 1) hg.rotation.set(0.1 * lean, 1.15 + 0.4 * lean, 0);
        else hg.rotation.set(-0.12 - 0.1 * lean, 0.35 + 0.15 * lean, 0);
    }
    function startCoffee() { if (coffee.active) return; coffee.active = true; coffee.mode = 1; coffee.start = nowMs(); }
    function togglePiano() {
        if (coffee.active && coffee.mode === 2) { coffee.active = false; return; }
        coffee.active = true; coffee.mode = 2; coffee.start = nowMs();
        try { audioCtx = audioCtx || new (window.AudioContext || window.webkitAudioContext)(); audioCtx.resume && audioCtx.resume(); } catch (e) { /* no audio */ }
    }
    function pianoNote(f) {
        if (!audioCtx) return;
        const t0 = audioCtx.currentTime, o = audioCtx.createOscillator(), o2 = audioCtx.createOscillator(), gn = audioCtx.createGain();
        o.type = 'triangle'; o2.type = 'sine'; o.frequency.value = f; o2.frequency.value = f * 2;
        gn.gain.setValueAtTime(0, t0); gn.gain.linearRampToValueAtTime(0.12, t0 + 0.012); gn.gain.exponentialRampToValueAtTime(0.0008, t0 + 1.6);
        o.connect(gn); o2.connect(gn); gn.connect(audioCtx.destination); o.start(t0); o2.start(t0); o.stop(t0 + 1.7); o2.stop(t0 + 1.7);
    }
    const SCALE = [261.6, 293.7, 329.6, 392, 440, 523.3, 587.3, 659.3, 784];

    // exit point: first free spot around the seat
    function seatExit(s) {
        const fx = Math.sin(s.yaw), fz = Math.cos(s.yaw), rx = Math.cos(s.yaw), rz = -Math.sin(s.yaw);
        const c = []; if (s.exo) c.push(s.exo);
        c.push([0, -3.6], [0, -2.3], [3.6, 0], [-3.6, 0], [0, 3.4], [0, -5.6], [5.6, 0], [-5.6, 0]);
        for (let i = 0; i < c.length; i++) {
            const x = s.x + rx * c[i][0] + fx * c[i][1], z = s.z + rz * c[i][0] + fz * c[i][1];
            if (!collidesWithWorld(x, z, s.floor)) return [x, z];
        }
        return [s.x + 4, s.z];
    }

    // ----- sofa kiss: reuses the Ferris wheel seated kiss -----
    const near = (a, b) => a !== b && a.kind === 'sofa' && b.kind === 'sofa' && Math.abs(a.yaw - b.yaw) < 0.01 && Math.hypot(a.x - b.x, a.z - b.z) < 5.5;
    // who sits next to this seat: {s: seat, id: player id or 'me'}
    function sofaMate(index) {
        const s = VSEATS[index]; if (!s) return null;
        const me = worldState.sit;
        if (me && me.kind === 'vseat' && near(s, VSEATS[me.index])) return { s: VSEATS[me.index], id: 'me' };
        for (const id of Object.keys(others)) { const r = others[id].st && others[id].st.rd; if (id !== 'bot' && r && r[0] === 'vseat' && VSEATS[r[1]] && near(s, VSEATS[r[1]])) return { s: VSEATS[r[1]], id }; }
        return null;
    }
    const sideOf = (s, o) => ((o.x - s.x) * Math.cos(s.yaw) - (o.z - s.z) * Math.sin(s.yaw)) > 0 ? 1 : -1;
    let holding = false; // set while I am the one accepting
    const _ak = answerKiss;
    answerKiss = function (from, type) { holding = true; try { return _ak(from, type); } finally { holding = false; } };
    const modeOf = (id) => { const r = others[id] && others[id].st && others[id].st.rd; return (r && r[3]) || 0; };
    function endLap() {
        if (!social.lap) return;
        social.lap = null;
        const p = playerState.parts; if (p) { p.torso.rotation.z = 0; p.headGroup.position.x = 0; }
        if (social.wk) { social.wk = null; if (p) wheelKiss(p, social.seat, -1); }
    }
    const _swk = startWheelKiss;
    startWheelKiss = function (id) {
        const r = myRide();
        if (!r || r[0] !== 'vseat') return _swk(id);
        const m = sofaMate(r[1]); if (!m || social.wk || social.kiss || social.act) return;
        const s = VSEATS[r[1]], yaw = s.yaw + Math.PI + 1.6 - worldState.camYaw; // side view, so both faces show
        coffee.active = false;
        if (!social.lap) social.lap = { top: !holding, id: m.id, ok: performance.now() };
        social.seat = 0;
        social.wk = { start: performance.now(), cy0: worldState.camYaw, cyd: Math.atan2(Math.sin(yaw), Math.cos(yaw)), index: -1 };
    };

    const _wk = wheelKiss;
    wheelKiss = function (parts, seat, t) { _wk(parts, seat, t); if (t >= 0 && parts._lap) lapHead(parts, t); parts.wkYaw = t < 0 ? 0 : parts.headGroup.rotation.y; };

    // ----- wrappers -----
    const _fni = findNearestInteractable;
    findNearestInteractable = function () {
        const orig = _fni(), p = playerState.position;
        if (!villaGroup || !inVillaArea(p)) return orig;
        let best = -1, bd = 4.8;
        VSEATS.forEach((s, i) => { const d = Math.hypot(p.x - s.x, p.z - s.z); if (d < bd && Math.abs(p.y - s.floor) < 3.2 && !seatTaken(i)) { bd = d; best = i; } });
        return best >= 0 ? { kind: 'vseat', index: best } : orig;
    };
    const _urbl = updateRideButtonLabel;
    updateRideButtonLabel = function () {
        _urbl();
        if (worldState.drivingVehicle || worldState.sailingBoat || worldState.ridingCycle || worldState.ridingSwing || worldState.sit) return;
        const n = findNearestInteractable(); if (!n || n.kind !== 'vseat') return;
        const btn = document.getElementById('btn-hud-drive'), ti = document.getElementById('touch-drive-icon'), tl = document.getElementById('touch-drive-label');
        if (btn) { btn.textContent = 'Sit [E]'; }
        if (ti) ti.textContent = '🪑'; if (tl) tl.textContent = 'SIT';
    };
    const _ti = toggleInteraction;
    toggleInteraction = function () {
        const sit = worldState.sit;
        if (sit && sit.kind === 'vseat') {
            const s = VSEATS[sit.index]; endLap(); worldState.sit = null; coffee.active = false;
            if (s) { const e = seatExit(s); playerState.position.set(e[0], s.floor, e[1]); playerState.velocity.set(0, 0, 0); }
            const pp = playerState.parts; if (pp) { pp.group.scale.set(1, 1, 1); pp.group.rotation.set(0, pp.group.rotation.y, 0); resetMods(pp); }
            updateRideButtonLabel(); return;
        }
        if (!(worldState.drivingVehicle || worldState.sailingBoat || worldState.ridingCycle || worldState.ridingSwing || sit)) {
            if (worldState.isFlying) toggleFlyMode();
            const n = findNearestInteractable();
            if (n && n.kind === 'vseat') {
                const s = VSEATS[n.index]; social.seat = 0; worldState.sit = { kind: 'vseat', index: n.index }; coffee.active = false;
                updateRideButtonLabel(); return;
            }
        }
        return _ti();
    };
    const _sa = seatAvatar;
    seatAvatar = function (parts, kind, index, seat, t, rowing) {
        if (kind === 'vseat') return vSeatPose(parts, index, t);
        if (kind === 'cycle') { const c = parkCycles[index]; if (c && c.board && c.slopeP) { c.mesh.rotation.x = -((c.pitch || 0) + c.slopeP); c.mesh.updateWorldMatrix(true, false); } }
        return _sa(parts, kind, index, seat, t, rowing);
    };
    const _sp = skatePoseValues;
    skatePoseValues = function (c, t) { const K = _sp(c, t); K.pitch += c.slopeP || 0; return K; };
    const _mr = myRide;
    myRide = function () { const r = _mr(); return r && r[0] === 'vseat' ? [r[0], r[1], r[2], social.lap ? (social.lap.top ? 3 : 4) : coffee.active ? coffee.mode : 0] : r; };
    const _os = onState;
    onState = function (id, st) { if (id === 'bot' && st && st.rd && st.rd[0] === 'vseat') st.rd = 0; return _os(id, st); };
    const _rb = renderBar;
    renderBar = function (list) {
        const sit = worldState.sit;
        if (sit && sit.kind === 'vseat' && !social.act && !social.kiss && !social.wk) {
            const s = VSEATS[sit.index], nl = [];
            if (s && s.cup) nl.push([coffee.active && coffee.mode === 1 ? 'Drinking…' : 'Coffee', startCoffee]);
            if (s && s.kind === 'piano') nl.push([coffee.active && coffee.mode === 2 ? 'Stop' : 'Play', togglePiano]);
            if (social.lap) { nl.length = 0; nl.push([social.lap.top ? 'Get down' : 'Let down', endLap]); }
            const m = sofaMate(sit.index);
            if (m && m.id !== 'me') {
                const pid = m.id;
                if (social.ask && performance.now() < social.ask.until && social.ask.from === pid) nl.push(['Accept kiss', () => answerKiss(pid, 'yes')], ['Not now', () => answerKiss(pid, 'no')], ['I\u2019m shy', () => answerKiss(pid, 'shy')]);
                else nl.push([social.lap ? 'Kiss again' : 'Lap kiss', () => { social.asked = performance.now(); social.askedId = pid; send(pid, 'ask'); showToast('Kiss request sent'); }]);
            }
            list = nl.concat(list);
        }
        return _rb(list);
    };
    const _uzb = updateZoneBadge;
    updateZoneBadge = function () {
        _uzb(); const el = document.getElementById('hud-zone-badge'); if (!el) return;
        const p = playerState.position;
        if (inPlaza(p)) el.textContent = 'Skate Plaza'; else if (inVillaArea(p) && p.z < VZ + 62) el.textContent = 'Luxury Villa';
    };

    // ----- per-frame -----
    const segHits = (ax, az, bx2, bz2, r) => {
        let t0 = 0, t1 = 1; const dx = bx2 - ax, dz = bz2 - az;
        const p = [-dx, dx, -dz, dz], q = [ax - r.x0, r.x1 - ax, az - r.z0, r.z1 - az];
        for (let i = 0; i < 4; i++) { if (p[i] === 0) { if (q[i] < 0) return false; } else { const u = q[i] / p[i]; if (p[i] < 0) { if (u > t1) return false; if (u > t0) t0 = u; } else { if (u < t0) return false; if (u < t1) t1 = u; } } }
        return true;
    };
    let boardsSpawned = false;
    function spawnPlazaBoards() {
        if (boardsSpawned || !plazaGroup) return;
        const src = parkCycles.find((c) => c.board && !c.playerRiding && !c.air && c.mesh.children[0]);
        if (!src) return;
        boardsSpawned = true;
        [[-4.6, 22.2, 0.15], [-1.6, 22.4, -0.1], [1.6, 22.2, 0.2], [4.6, 22.4, -0.25], [-2, 3, 1.2], [13, 4, -0.6]].forEach(([lx, lz, ry]) => {
            const m = src.mesh.clone(true); m.position.set(PX + lx, computeFloorHeight(PX + lx, PZ + lz, 0), PZ + lz); m.rotation.set(0, ry, 0); if (src.qBase && m.children[0]) m.children[0].quaternion.copy(src.qBase); worldScene.add(m);
            parkCycles.push({ mesh: m, wheels: [], playerRiding: false, board: true });
        });
    }
    const slopeH = (x, z) => { let b = 0; for (let i = 0; i < SLOPES.length; i++) { const s = SLOPES[i]; if (x < s.x0 || x > s.x1 || z < s.z0 || z > s.z1) continue; const h = s.h(x, z); if (h > b) b = h; } return b; };
    let lastT = 0;
    function tick(dt, t) {
        const p = playerState.position, night = !!worldState.lightsOn;
        spawnPlazaBoards();
        // boards follow the ramp slope
        parkCycles.forEach((c) => {
            if (!c.board) return;
            const q = c.mesh.position;
            if (q.x < PLAZA.x0 - 2 || q.x > PLAZA.x1 + 2 || q.z < PLAZA.z0 - 2 || q.z > PLAZA.z1 + 2) { if (c.slopeP) { c.slopeP = 0; c.mesh.rotation.x = -(c.pitch || 0); } return; }
            const sx = Math.sin(c.mesh.rotation.y), cz = Math.cos(c.mesh.rotation.y);
            const tgt = Math.atan2(slopeH(q.x + sx * 1.3, q.z + cz * 1.3) - slopeH(q.x - sx * 1.3, q.z - cz * 1.3), 2.6);
            c.slopeP = (c.slopeP || 0) + (tgt - (c.slopeP || 0)) * Math.min(1, dt * 14);
            if (c.jy !== undefined) c.mesh.rotation.x = -((c.pitch || 0) + c.slopeP);
        });
        if (plazaGroup) {
            const L = plazaGroup.userData.light; if (L) L.intensity += ((night ? 2.2 : 0) - L.intensity) * Math.min(1, dt * 3);
            (plazaGroup.userData.lamps || []).forEach((m) => m.material.color.setHex(night ? 0xfff3b0 : 0x9aa3ad));
        }
        if (villaGroup) {
            const near = inVillaArea(p), inside = p.x > VX - 37.5 && p.x < VX + 37.5 && p.z > VZ - 23 && p.z < VZ + 36 && p.y < 9;
            villaRoof.visible = !inside;
            const cam = worldCamera.position;
            villaWalls.forEach((w) => {
                let tg = 1;
                if (near) { const r = w.rect, pad = 0.3; if (segHits(cam.x, cam.z, p.x, p.z, { x0: r.x0 - pad, x1: r.x1 + pad, z0: r.z0 - pad, z1: r.z1 + pad })) tg = 0.1; }
                w.op += (tg - w.op) * Math.min(1, dt * 7);
                w.mats.forEach((m) => { const tr = w.op < 0.985; if (m.transparent !== tr) { m.transparent = tr; m.depthWrite = !tr; m.needsUpdate = true; } m.opacity = w.op; });
            });
            villaLights.forEach((l) => { l.intensity += ((night ? 1.7 : 0) - l.intensity) * Math.min(1, dt * 3); });
            villaLamps.forEach((l) => l.material.color.setHex(night ? 0xfff2c4 : 0xcfc7b4));
            if (fireLight) fireLight.intensity = 1.2 + Math.sin(t * 13) * 0.25 + Math.sin(t * 7.3) * 0.2;
            fireFlames.forEach((f, i) => { const k = 0.8 + 0.25 * Math.sin(t * 11 + i * 2.1) + 0.1 * Math.sin(t * 23 + i); f.scale.set(1, k, 1); f.position.y = F + 2.5 + k * 0.35; });
            VSEATS.forEach((s) => { if (s.cupMesh) s.cupMesh.visible = !(s._hand && nowMs() - s._hand < 200); });
            if (coffee.active && coffee.mode === 1 && nowMs() - coffee.start > 4800) coffee.active = false;
            if (!(worldState.sit && worldState.sit.kind === 'vseat') && coffee.active) coffee.active = false;
            // piano: play for me, and for others sitting close
            if (nowMs() > pianoNext) {
                const me = coffee.active && coffee.mode === 2;
                if (me) { pianoNext = nowMs() + 260 + Math.random() * 260; pianoNote(SCALE[(Math.random() * SCALE.length) | 0]); if (Math.random() < 0.4) pianoNote(SCALE[(Math.random() * 5) | 0] / 2); }
                else pianoNext = nowMs() + 300;
            }
        }
        sweepMods();
        frameNo++; // poses set during this frame carry this number, so only stale ones are reset
    }
    const _uwe = updateWorldEntities;
    updateWorldEntities = function (dt, t) { _uwe(dt, t); if (worldInitialized) { try { tick(dt, t); } catch (e) { if (!tick.err) { tick.err = 1; console.error('plaza/villa tick', e); } } } };
    const _iw = initWorldOnce;
    initWorldOnce = function () {
        const was = worldInitialized; _iw();
        if (was || !worldInitialized) return;
        try { buildPlaza(); } catch (e) { console.error('plaza', e); }
        try { buildVilla(); } catch (e) { console.error('villa', e); }
    };
    window.ROX_ADDON = { VSEATS, SLOPES, VX, VZ, PX, PZ, floorAt };
})();
