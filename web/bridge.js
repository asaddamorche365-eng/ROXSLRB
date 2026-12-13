        /* =====================================================================
           ROXSLOB bridge (inserted by build.py inside the game closure).
           Lets the lobby UI (lobby.js) drive the game: avatar, entering a map,
           and plugging the Cloudflare WebSocket into the existing net layer.
           ===================================================================== */
        window.RXG = (function () {
            const zoneNames = TELEPORT_ZONES.map((z) => z.name);

            function syncCustomizerUI() {
                const cfg = avatarConfig;
                const nameInput = document.getElementById('input-char-name');
                if (nameInput) nameInput.value = cfg.name;
                document.querySelectorAll('.gender-btn[data-gender]').forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.gender === cfg.gender)));
                document.querySelectorAll('#hair-styles button').forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.hair === cfg.hair)));
                [['height', 'height'], ['waist', 'waist'], ['hips', 'hips']].forEach(([id, key]) => {
                    const el = document.getElementById('sl-' + id), out = document.getElementById('sl-' + id + '-v');
                    if (el) el.value = Math.round(cfg.body[key] * 100);
                    if (out) out.textContent = Math.round(cfg.body[key] * 100) + '%';
                });
                const blush = document.getElementById('sl-blush'), blushOut = document.getElementById('sl-blush-v');
                if (blush) blush.value = Math.round(cfg.makeup.blush * 100);
                if (blushOut) blushOut.textContent = Math.round(cfg.makeup.blush * 100) + '%';
                const mark = (boxId, palette, hex) => {
                    const box = document.getElementById(boxId);
                    if (!box) return;
                    box.querySelectorAll('.swatch-btn').forEach((b, i) => b.classList.toggle('active', palette[i] === hex));
                };
                mark('swatches-skin', PALETTES.skin, cfg.skinColor);
                mark('swatches-outfit', PALETTES.outfit, cfg.outfitColor);
                mark('swatches-hair', PALETTES.hair, cfg.hairColor);
                mark('swatches-lip', PALETTES.lip, cfg.makeup.lip);
                mark('swatches-shadow', PALETTES.shadow, cfg.makeup.shadow);
            }

            const fin = Number.isFinite;
            return {
                zoneNames,

                getAvatar() { return JSON.parse(JSON.stringify(avatarConfig)); },

                setAvatar(a) {
                    if (!a || typeof a !== 'object') return;
                    if (typeof a.name === 'string' && a.name.trim()) avatarConfig.name = a.name.trim().slice(0, 16);
                    if (a.gender === 'male' || a.gender === 'female') avatarConfig.gender = a.gender;
                    if (typeof a.hair === 'string' && (a.hair === '' || (window.HAIR_DATA && window.HAIR_DATA[a.hair]))) avatarConfig.hair = a.hair;
                    if (fin(a.hairColor)) avatarConfig.hairColor = a.hairColor;
                    if (a.body) ['height', 'waist', 'hips'].forEach((k) => { if (fin(a.body[k])) avatarConfig.body[k] = a.body[k]; });
                    if (a.makeup) ['lip', 'shadow', 'blush'].forEach((k) => { if (fin(a.makeup[k])) avatarConfig.makeup[k] = a.makeup[k]; });
                    if (fin(a.skinColor)) avatarConfig.skinColor = a.skinColor;
                    if (fin(a.outfitColor)) avatarConfig.outfitColor = a.outfitColor;
                    syncCustomizerUI();
                    rebuildPreviewAvatar();
                },

                // make the 3D preview (re-parented into the lobby) look like it stands on a rooftop stage
                lobbyLook(on) {
                    if (!previewScene) return;
                    previewScene.traverse((o) => {
                        const p = o.isMesh && o.geometry && o.geometry.parameters;
                        if (p && p.radiusTop === 2.1 && o.material && o.material.color) {
                            o.material.color.setHex(on ? 0xf4f7ff : 0x334155);
                            o.material.metalness = on ? 0 : 0.3;
                            o.material.roughness = on ? 0.55 : 0.4;
                        }
                    });
                },

                inWorld() { return !isHomeVisible; },

                // Walk into the 3D world at a map's start area. `factory` builds the network
                // transport for this map (null = solo / same-browser test mode).
                enter(zoneIdx, factory) {
                    window.RXNET_FACTORY = factory || null;
                    const idx = TELEPORT_ZONES[zoneIdx] ? zoneIdx : 0;
                    const z = TELEPORT_ZONES[idx];
                    const sx = z.pos.x + (Math.random() - 0.5) * 6, sz = z.pos.z + (Math.random() - 0.5) * 6;
                    currentZoneIdx = idx;
                    window.RXG_ZONE = idx;
                    playerState.position.set(sx, z.pos.y, sz);
                    playerState.velocity.set(0, 0, 0);
                    try { SoundManager.ensureCtx(); SoundManager.playClick(); } catch (e) {}
                    enterWorldScreen();
                    if (isHomeVisible) return false;
                    playerState.position.set(sx, z.pos.y, sz);
                    playerState.velocity.set(0, 0, 0);
                    connectNet();
                    return true;
                },

                // drop the network and every remote player (used when going back to the lobby / switching maps)
                leave() {
                    const n = net;
                    net = null;
                    if (n && n.leave) { try { n.leave(); } catch (e) {} }
                    Object.keys(others).forEach((id) => { if (id !== 'bot') dropPlayer(id); });
                    window.RXNET_FACTORY = null;
                },

                toHome() { returnToHomeScreen(); }
            };
        })();

