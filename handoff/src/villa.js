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
    TELEPORT_ZONES.push({ name: '🏡 Luxury Villa', pos: new T.Vector3(VX + 1, 0, VZ + 50) });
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
        bx(woodDark, 9, 3.6, 2.2, 22, F + 1.8, -20.2); vcol(17.4, 26.6, -21.3, -19, F + 3.8); bx(steel, 1.0, 1.4, 1.0, 20, F + 4.3, -20.2); cupAt(23, F + 3.7, -20.2); cupAt(24.2, F + 3.7, -20.2);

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
