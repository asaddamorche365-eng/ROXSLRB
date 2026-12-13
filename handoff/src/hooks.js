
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
        parts.leftArm.rotation.set(aL, 0, zL); parts.rightArm.rotation.set(aR, 0, zR); parts.headGroup.rotation.set(head, 0, 0);
        if (mode === 1 || parts._handCup) {
            const hc = handCup(parts); hc.visible = hand;
            if (hand) { hc.quaternion.copy(parts.rightArm.quaternion).invert(); hc.userData.steam.forEach((sp, i) => { const w = ((now / 1300) + i / 3) % 1; sp.position.set(0.05 * i - 0.05, 0.45 + w * 1.5, 0); sp.scale.setScalar(0.5 + w * 0.7); sp.material.opacity = 0.4 * (1 - w) * Math.max(0.15, steam); }); }
        }
        s._hand = hand ? now : (s._hand || 0);
        markMods(parts);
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
        c.push([0, -3.6], [3.6, 0], [-3.6, 0], [0, 3.4], [0, -5.6], [5.6, 0], [-5.6, 0]);
        for (let i = 0; i < c.length; i++) {
            const x = s.x + rx * c[i][0] + fx * c[i][1], z = s.z + rz * c[i][0] + fz * c[i][1];
            if (!collidesWithWorld(x, z, s.floor)) return [x, z];
        }
        return [s.x + 4, s.z];
    }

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
        if (btn) { btn.textContent = '🪑 Sit [E]'; }
        if (ti) ti.textContent = '🪑'; if (tl) tl.textContent = 'SIT';
    };
    const _ti = toggleInteraction;
    toggleInteraction = function () {
        const sit = worldState.sit;
        if (sit && sit.kind === 'vseat') {
            const s = VSEATS[sit.index]; worldState.sit = null; coffee.active = false;
            if (s) { const e = seatExit(s); playerState.position.set(e[0], s.floor, e[1]); playerState.velocity.set(0, 0, 0); }
            const pp = playerState.parts; if (pp) { pp.group.scale.set(1, 1, 1); pp.group.rotation.set(0, pp.group.rotation.y, 0); resetMods(pp); }
            updateRideButtonLabel(); return;
        }
        if (!(worldState.drivingVehicle || worldState.sailingBoat || worldState.ridingCycle || worldState.ridingSwing || sit)) {
            if (worldState.isFlying) toggleFlyMode();
            const n = findNearestInteractable();
            if (n && n.kind === 'vseat') {
                const s = VSEATS[n.index]; social.seat = 0; worldState.sit = { kind: 'vseat', index: n.index }; coffee.active = false;
                showToast(s.kind === 'piano' ? '🎹 Piano te boslo — Play chapo' : s.cup ? '🪑 Bosha holo — ☕ Coffee chapo, namte Exit' : '🪑 Bosha holo — namte Exit chapo');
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
    myRide = function () { const r = _mr(); return r && r[0] === 'vseat' ? [r[0], r[1], r[2], coffee.active ? coffee.mode : 0] : r; };
    const _os = onState;
    onState = function (id, st) { if (id === 'bot' && st && st.rd && st.rd[0] === 'vseat') st.rd = 0; return _os(id, st); };
    const _rb = renderBar;
    renderBar = function (list) {
        const sit = worldState.sit;
        if (sit && sit.kind === 'vseat' && !social.act && !social.kiss && !social.wk) {
            const s = VSEATS[sit.index], nl = [];
            if (s && s.cup) nl.push([coffee.active && coffee.mode === 1 ? '☕ Pichhe…' : '☕ Coffee', startCoffee]);
            if (s && s.kind === 'piano') nl.push([coffee.active && coffee.mode === 2 ? '⏹ Stop' : '🎹 Play', togglePiano]);
            list = nl.concat(list);
        }
        return _rb(list);
    };
    const _uzb = updateZoneBadge;
    updateZoneBadge = function () {
        _uzb(); const el = document.getElementById('hud-zone-badge'); if (!el) return;
        const p = playerState.position;
        if (inPlaza(p)) el.textContent = '🛹 Skate Plaza'; else if (inVillaArea(p) && p.z < VZ + 62) el.textContent = '🏡 Luxury Villa';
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
        const src = parkCycles.find((c) => c.board && !c.playerRiding && c.jy === undefined && c.mesh.children[0]);
        if (!src) return;
        boardsSpawned = true;
        [[-4.6, 22.2, 0.15], [-1.6, 22.4, -0.1], [1.6, 22.2, 0.2], [4.6, 22.4, -0.25], [-2, 3, 1.2], [13, 4, -0.6]].forEach(([lx, lz, ry]) => {
            const m = src.mesh.clone(true); m.position.set(PX + lx, computeFloorHeight(PX + lx, PZ + lz, 0), PZ + lz); m.rotation.set(0, ry, 0); worldScene.add(m);
            parkCycles.push({ mesh: m, wheels: [], playerRiding: false, board: true });
        });
    }
    const slopeH = (x, z) => { let b = 0; for (let i = 0; i < SLOPES.length; i++) { const s = SLOPES[i]; if (x < s.x0 || x > s.x1 || z < s.z0 || z > s.z1) continue; const h = s.h(x, z); if (h > b) b = h; } return b; };
    let lastT = 0;
    function tick(dt, t) {
        frameNo++;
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
