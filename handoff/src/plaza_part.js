    // =====================================================================
    // 2. SKATE PLAZA  +  SKATEBOARD RIDING
    // =====================================================================
    const PX = -16, PZ = -128;              // plaza centre (world)
    const PLAZA = { x0: PX - 38, x1: PX + 38, z0: PZ - 27, z1: PZ + 27 };
    NOTREE.push([PLAZA.x0 - 6, PLAZA.x1 + 6, PLAZA.z0 - 6, PLAZA.z1 + 6]);
    TELEPORT_ZONES.push({ name: '🛹 Skate Plaza', pos: new T.Vector3(PX, 0, PZ + 38) });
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
                const a = i * run, b = (i + 1) * run, top = (i + 1) * rise;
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
        stairs(-37.2, -4.5, 1, 0, 0, 0, 0, 0);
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
        stairs(26, 12, -1, 0, 5, 0.6, 1.3, 5);
        rail(19.5, 9.5, 26, 9.5, 3.6, true); rail(19.5, 14.5, 26, 14.5, 3.6, true);
        B.box(yellow, 12, 0.2, 8, 32, 3.05, 12);

        // LOOKOUT TOWER with roof  (south-east) — stand up here and watch the riders
        deck(22, 36, 18, 26, 4.8, deckMat);
        stairs(22, 22.5, -1, 0, 8, 0.6, 1.0, 5);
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
