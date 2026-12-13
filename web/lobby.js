/* ROXSLOB lobby, accounts, friends, maps. Talks to the Cloudflare Worker (/api/*, /ws/*). */
(function () {
  'use strict';
  var RXG = window.RXG;
  if (!RXG) { console.error('ROXSLOB: game bridge missing'); return; }

  // ------------------------------------------------------------ tiny helpers
  var $ = function (s, r) { return (r || document).querySelector(s); };
  var $$ = function (s, r) { return Array.prototype.slice.call((r || document).querySelectorAll(s)); };
  var esc = function (s) { return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]; }); };
  var store = {
    get: function (k) { try { return localStorage.getItem(k); } catch (e) { return null; } },
    set: function (k, v) { try { localStorage.setItem(k, v); } catch (e) {} },
    del: function (k) { try { localStorage.removeItem(k); } catch (e) {} }
  };
  var sleep = function (ms) { return new Promise(function (r) { setTimeout(r, ms); }); };

  var apiBase = (store.get('rx_api') || window.RX_API || '').replace(/\/+$/, '');
  // the login token is kept in localStorage AND a long-lived cookie, so a browser that clears one still stays logged in
  var tokenStore = {
    get: function () {
      var t = store.get('rx_token');
      if (t) return t;
      var m = document.cookie.match(/(?:^|; )rx_token=([\w-]+)/);
      return m ? m[1] : '';
    },
    set: function (t) { store.set('rx_token', t); try { document.cookie = 'rx_token=' + t + '; max-age=31536000; path=/; SameSite=Lax' + (location.protocol === 'https:' ? '; Secure' : ''); } catch (e) {} },
    del: function () { store.del('rx_token'); try { document.cookie = 'rx_token=; max-age=0; path=/'; } catch (e) {} }
  };
  var token = tokenStore.get();
  var me = null;                       // {username, avatar}
  var S = { friends: [], incoming: [], outgoing: [], invites: [], liveRooms: 0 };
  var curRoom = null;                  // map we are standing in (null = lobby or solo)
  var ctxRoom = null;                  // map friends can be invited to (current or just created)
  var roster = new Map();              // other players in the current map: id -> name
  var inWorld = false, solo = false;
  var seenInvites = new Set(), firstPoll = true, pollTimer = null, polling = false;

  var ZONES = (RXG.zoneNames && RXG.zoneNames.length) ? RXG.zoneNames : ['Sakura Park', 'Downtown', 'Carnival', 'Stadium', 'Skate Park', 'Couple Park', 'Pine Camp', 'Beach', 'Suburbs'];
  var VIS = {
    invite: { icon: '', label: 'Invite only', hint: 'Only people you invite can join.' },
    friends: { icon: '', label: 'Friends', hint: 'All your friends can see and join.' },
    pub: { icon: '', label: 'Public', hint: 'Anyone can see and join this map.' }
  };
  var visKey = function (v) { return v === 'public' ? 'pub' : v; };

  // ------------------------------------------------------------ network
  var apiUrl = function (p) { return apiBase + p; };
  var wsUrl = function (id, ticket) {
    var base = apiBase || location.origin;
    return base.replace(/^http/, 'ws') + '/ws/' + id + '?ticket=' + encodeURIComponent(ticket);
  };

  function api(method, path, body) {
    var headers = { 'Content-Type': 'application/json' };
    if (token) headers.Authorization = 'Bearer ' + token;
    return fetch(apiUrl(path), { method: method, headers: headers, body: body ? JSON.stringify(body) : undefined }).then(function (res) {
      return res.json().catch(function () { return null; }).then(function (j) {
        if (res.status === 401 && token && path !== '/api/login') {
          forceLogout('Session expired. Please log in again.');
          throw new Error('Session expired');
        }
        if (!res.ok) throw new Error((j && j.error) || ('Server error (' + res.status + ')'));
        return j;
      });
    }, function () { throw new Error('Cannot reach the server'); });
  }

  // ------------------------------------------------------------ toasts
  function toast(text, opt) {
    opt = opt || {};
    var box = $('#rx-toasts');
    var el = document.createElement('div');
    el.className = 'rx-toast ' + (opt.kind || '');
    el.innerHTML = '<span class="t">' + esc(text) + '</span>';
    (opt.actions || []).forEach(function (a) {
      var b = document.createElement('button');
      b.textContent = a.label; if (a.go) b.className = 'go';
      b.onclick = function () { el.remove(); a.fn && a.fn(); };
      el.appendChild(b);
    });
    box.appendChild(el);
    while (box.children.length > 4) box.firstChild.remove();
    setTimeout(function () { el.remove(); }, opt.ms || (opt.actions ? 9000 : 3200));
    return el;
  }

  function copyText(text) {
    return (navigator.clipboard && navigator.clipboard.writeText ? navigator.clipboard.writeText(text) : Promise.reject()).catch(function () {
      var t = document.createElement('textarea');
      t.value = text; t.style.cssText = 'position:fixed;opacity:0'; document.body.appendChild(t); t.select();
      try { document.execCommand('copy'); } catch (e) {}
      t.remove();
    });
  }

  // ------------------------------------------------------------ backdrop
  function buildSkyline() {
    var seed = 7, rnd = function () { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
    var W = 1200, H = 300, svg = '<svg viewBox="0 0 ' + W + ' ' + H + '" preserveAspectRatio="xMidYMax slice" xmlns="http://www.w3.org/2000/svg">';
    function layer(fill, minH, maxH, minW, maxW, op) {
      var x = -20, s = '<g fill="' + fill + '" opacity="' + op + '">';
      while (x < W + 20) {
        var w = minW + rnd() * (maxW - minW), h = minH + rnd() * (maxH - minH);
        s += '<rect x="' + x.toFixed(0) + '" y="' + (H - h).toFixed(0) + '" width="' + w.toFixed(0) + '" height="' + h.toFixed(0) + '"/>';
        if (rnd() > .6) s += '<rect x="' + (x + w * .25).toFixed(0) + '" y="' + (H - h - 14).toFixed(0) + '" width="' + (w * .5).toFixed(0) + '" height="16"/>';
        x += w + 2 + rnd() * 6;
      }
      return s + '</g>';
    }
    svg += layer('#a9d2f4', 70, 190, 26, 60, .8);
    // slim lattice tower (original drawing)
    svg += '<g><polygon points="318,300 337,120 343,120 362,300 352,300 340,170 328,300" fill="#ff8a80"/>' +
      '<rect x="322" y="214" width="36" height="5" fill="#fff"/><rect x="327" y="170" width="26" height="5" fill="#fff"/>' +
      '<rect x="331" y="132" width="18" height="5" fill="#fff"/><rect x="333" y="150" width="14" height="14" fill="#ff8a80"/>' +
      '<rect x="339" y="64" width="2" height="60" fill="#ff8a80"/></g>';
    svg += layer('#7fb3e3', 40, 130, 30, 70, .95);
    svg += layer('#5d93cc', 10, 60, 24, 54, 1);
    $('#rx-skyline').innerHTML = svg + '</svg>';
  }

  // ------------------------------------------------------------ screen switching
  function bg(on) { $('#rx-bg').classList.toggle('is-hidden', !on); }

  function showAuth(msg) {
    inWorld = false; stopPoll(); unmountStage();
    $('#rx-lobby').hidden = true; $('#rx-pill').hidden = true; closeSheet();
    $('#rx-auth').hidden = false; bg(true);
    $('#rx-auth-err').textContent = msg || '';
    refreshServerName();
  }

  var stageHome = null, stageNext = null, stageMounted = false;
  function mountStage() {
    var st = document.getElementById('avatar-preview-stage');
    if (!st || stageMounted) return;
    if (!stageHome) { stageHome = st.parentNode; stageNext = st.nextSibling; }
    $('#rx-stage').appendChild(st);
    stageMounted = true;
    RXG.lobbyLook(true);
    setTimeout(function () { window.dispatchEvent(new Event('resize')); }, 30);
  }
  function unmountStage() {
    var st = document.getElementById('avatar-preview-stage');
    if (!st || !stageMounted || !stageHome) return;
    stageHome.insertBefore(st, stageNext && stageNext.parentNode === stageHome ? stageNext : null);
    stageMounted = false;
    RXG.lobbyLook(false);
    setTimeout(function () { window.dispatchEvent(new Event('resize')); }, 30);
  }

  function showLobby() {
    inWorld = false;
    $('#rx-auth').hidden = true; $('#rx-pill').hidden = true;
    $('#rx-lobby').hidden = false; bg(true);
    mountStage();
    startPoll();
  }

  function enterWorldUI() {
    inWorld = true;
    $('#rx-auth').hidden = true; $('#rx-lobby').hidden = true; bg(false);
    closeSheet(); unmountStage(); updatePill();
    startPoll();
  }

  // ------------------------------------------------------------ account
  var mode = 'login';
  function setMode(m) {
    mode = m;
    $$('#rx-auth-form .rx-tabs button').forEach(function (b) { b.classList.toggle('on', b.dataset.mode === m); });
    $$('#rx-auth .rx-reg-only').forEach(function (e) { e.hidden = m !== 'register'; });
    $('#rx-auth-go').textContent = m === 'login' ? 'LOG IN' : 'CREATE ACCOUNT';
    $('#rx-pass').setAttribute('autocomplete', m === 'login' ? 'current-password' : 'new-password');
    $('#rx-auth-err').textContent = '';
  }

  function refreshServerName() {
    var base = apiBase || location.origin;
    $('#rx-server-name').textContent = /^https?:/.test(base) ? base.replace(/^https?:\/\//, '') : 'not set';
  }

  function submitAuth(e) {
    e.preventDefault();
    var u = $('#rx-user').value.trim(), p = $('#rx-pass').value, err = $('#rx-auth-err'), btn = $('#rx-auth-go');
    err.textContent = '';
    if (!/^[A-Za-z0-9_]{3,16}$/.test(u)) { err.textContent = 'Username: 3-16 letters, numbers or _'; return; }
    if (p.length < 6) { err.textContent = 'Password must be at least 6 characters'; return; }
    if (mode === 'register' && p !== $('#rx-pass2').value) { err.textContent = 'The two passwords do not match'; return; }
    btn.disabled = true;
    api('POST', mode === 'login' ? '/api/login' : '/api/register', { username: u, password: p }).then(function (j) {
      token = j.token; tokenStore.set(token);
      $('#rx-pass').value = ''; $('#rx-pass2').value = '';
      afterLogin(j.user, mode === 'register');
    }).catch(function (ex) { err.textContent = ex.message; }).then(function () { btn.disabled = false; });
  }

  function afterLogin(user, isNew) {
    me = user;
    $('#rx-me-name').textContent = user.username;
    $('#rx-plate-name').textContent = user.username;
    $('#rx-me-ava').textContent = user.username.charAt(0);
    RXG.setAvatar(user.avatar || { name: user.username });
    showLobby();
    if (isNew) toast('Welcome to ROXSLOB, ' + user.username + '! Make your character, then add friends.', { kind: 'good', ms: 5000 });
    if (/join=/.test(location.hash || '')) handleHashJoin(); else if (!isNew) resumeLast();
  }

  // refresh-safe: the page remembers which map you were in and walks you back in
  function resumeLast() {
    var d = null;
    try { d = JSON.parse(store.get('rx_resume') || 'null'); } catch (e) {}
    if (!d) return;
    if (d.solo) { startSolo(); return; }
    if (d.r) joinById(d.r).then(function (ok) { if (!ok) store.del('rx_resume'); });
  }

  function forceLogout(msg) {
    token = ''; tokenStore.del(); store.del('rx_resume'); me = null; curRoom = null; ctxRoom = null;
    if (inWorld) { RXG.leave(); RXG.toHome(); }
    showAuth(msg);
  }

  function logout() {
    api('POST', '/api/logout').catch(function () {}).then(function () { forceLogout(''); });
  }

  // ------------------------------------------------------------ avatar saving
  var saveT = null;
  function saveAvatarNow() {
    clearTimeout(saveT);
    if (!token) return;
    api('PUT', '/api/me/avatar', { avatar: RXG.getAvatar() }).catch(function () {});
  }
  function saveAvatarSoon() { clearTimeout(saveT); saveT = setTimeout(saveAvatarNow, 400); }

  // ------------------------------------------------------------ lobby polling
  function startPoll() { stopPoll(); refresh(); pollTimer = setInterval(refresh, inWorld ? 12000 : 6000); }
  function stopPoll() { clearInterval(pollTimer); pollTimer = null; }

  function refresh() {
    if (!token || polling || document.hidden) return Promise.resolve();
    polling = true;
    return api('GET', '/api/lobby').then(function (d) {
      S = d; paintBadges(); notifyInvites(d.invites);
      if (sheet && sheet.fill) sheet.fill();
    }).catch(function () {}).then(function () { polling = false; });
  }

  function badge(el, n) { if (!el) return; el.hidden = !n; el.textContent = n > 99 ? '99+' : n; }
  function paintBadges() {
    badge($('.t-friends .rx-badge'), S.incoming.length);
    badge($('.t-invites .rx-badge'), S.invites.length);
    badge($('#rx-top-invites .rx-badge'), S.invites.length);
    var on = S.friends.filter(function (f) { return f.online; }).length;
    $('#rx-stat-friends').textContent = on + '/' + S.friends.length;
    $('#rx-stat-rooms').textContent = S.liveRooms || 0;
  }

  function notifyInvites(list) {
    var fresh = list.filter(function (i) { return !seenInvites.has(i.room + ':' + i.at); });
    list.forEach(function (i) { seenInvites.add(i.room + ':' + i.at); });
    if (firstPoll) {
      firstPoll = false;
      if (list.length) toast('You have ' + list.length + ' map invite' + (list.length > 1 ? 's' : '') + '!', { actions: [{ label: 'View', go: true, fn: function () { openInvites(); } }] });
      return;
    }
    fresh.slice(0, 2).forEach(function (i) {
      toast(i.from + ' invited you to "' + i.name + '"', { kind: 'good', actions: [{ label: 'Join', go: true, fn: function () { joinById(i.room); } }, { label: 'Later' }] });
    });
  }

  // ------------------------------------------------------------ sheets
  var sheet = null, sheetTimer = null;
  function openSheet(title, build, fill, every) {
    closeSheet();
    $('#rx-sheet-title').textContent = title;
    var body = $('#rx-sheet-body'); body.innerHTML = '';
    sheet = { fill: null };
    build(body);
    sheet.fill = fill || null;
    if (fill) { fill(); if (every) sheetTimer = setInterval(fill, every); }
    $('#rx-sheet-layer').hidden = false;
  }
  function closeSheet() {
    clearInterval(sheetTimer); sheetTimer = null; sheet = null;
    $('#rx-sheet-layer').hidden = true; $('#rx-sheet-body').innerHTML = '';
  }
  function avatarOf(name, on) { return '<div class="ava' + (on ? ' on' : '') + '">' + esc(name.charAt(0)) + '</div>'; }
  function roomLine(r) { return esc(ZONES[r.zone] || 'Map') + ' · ' + esc(r.owner || r.from || ''); }
  function ago(ms) {
    var m = Math.max(1, Math.round((Date.now() - ms) / 60000));
    if (!ms) return 'offline';
    return m < 60 ? 'seen ' + m + 'm ago' : m < 1440 ? 'seen ' + Math.round(m / 60) + 'h ago' : 'seen ' + Math.round(m / 1440) + 'd ago';
  }

  // ---- friends
  var friendTab = 'friends', confirmRemove = null;
  function openFriends() {
    openSheet('Friends', function (body) {
      body.innerHTML =
        '<div class="rx-inline"><input id="rx-add-name" type="text" maxlength="16" placeholder="Friend\'s username" autocapitalize="none" autocorrect="off" spellcheck="false"><button class="rx-btn pink" id="rx-add-go">Add</button></div>' +
        '<div class="rx-me-box">Your username: <b>' + esc(me.username) + '</b> · <button class="rx-link" id="rx-copy-me">copy</button></div>' +
        '<div class="rx-tabs2"><button data-t="friends">Friends</button><button data-t="requests">Requests<i class="rx-badge" hidden></i></button></div>' +
        '<div id="rx-friend-list" style="display:flex;flex-direction:column;gap:.55em"></div>';
      $('#rx-add-go').onclick = addFriend;
      $('#rx-add-name').onkeydown = function (e) { if (e.key === 'Enter') addFriend(); };
      $('#rx-copy-me').onclick = function () { copyText(me.username).then(function () { toast('Username copied'); }); };
      $$('.rx-tabs2 button', body).forEach(function (b) { b.onclick = function () { friendTab = b.dataset.t; sheet.fill(); }; });
      $('#rx-friend-list').onclick = friendClick;
    }, fillFriends);
  }

  function fillFriends() {
    var list = $('#rx-friend-list'); if (!list) return;
    $$('.rx-tabs2 button').forEach(function (b) { b.classList.toggle('on', b.dataset.t === friendTab); });
    badge($('.rx-tabs2 .rx-badge'), S.incoming.length);
    var h = '';
    if (friendTab === 'friends') {
      if (!S.friends.length) h = '<div class="rx-empty">No friends yet.<br>Type a username above and press Add.</div>';
      S.friends.forEach(function (f) {
        var status = f.room ? ('In map: ' + esc(f.room.name)) : f.online ? 'Online' : esc(ago(f.lastSeen));
        var acts = '';
        if (f.room) acts += '<button class="rx-btn go" data-do="join" data-id="' + esc(f.room.id) + '">Join</button>';
        if (ctxRoom && (!f.room || f.room.id !== ctxRoom.id)) acts += '<button class="rx-btn pink" data-do="invite" data-u="' + esc(f.username) + '">Invite</button>';
        acts += confirmRemove === f.username
          ? '<button class="rx-btn warn" data-do="remove" data-u="' + esc(f.username) + '">Sure?</button>'
          : '<button class="rx-btn" data-do="ask-remove" data-u="' + esc(f.username) + '" title="Remove friend">✕</button>';
        h += '<div class="rx-row' + (f.online ? '' : ' off') + '">' + avatarOf(f.username, f.online) + '<div class="mid"><b>' + esc(f.username) + '</b><small>' + status + '</small></div><div class="acts">' + acts + '</div></div>';
      });
    } else {
      if (!S.incoming.length && !S.outgoing.length) h = '<div class="rx-empty">No pending requests.</div>';
      S.incoming.forEach(function (r) {
        h += '<div class="rx-row">' + avatarOf(r.username) + '<div class="mid"><b>' + esc(r.username) + '</b><small>wants to be friends</small></div><div class="acts"><button class="rx-btn go" data-do="accept" data-u="' + esc(r.username) + '">Accept</button><button class="rx-btn" data-do="decline" data-u="' + esc(r.username) + '">✕</button></div></div>';
      });
      S.outgoing.forEach(function (r) {
        h += '<div class="rx-row off">' + avatarOf(r.username) + '<div class="mid"><b>' + esc(r.username) + '</b><small>request sent</small></div><div class="acts"><button class="rx-btn" data-do="decline" data-u="' + esc(r.username) + '">Cancel</button></div></div>';
      });
    }
    list.innerHTML = h;
  }

  function addFriend() {
    var inp = $('#rx-add-name'), name = inp.value.trim();
    if (!name) return;
    api('POST', '/api/friends/request', { username: name }).then(function (j) {
      inp.value = '';
      toast(j.accepted ? 'You and ' + j.username + ' are now friends!' : 'Request sent to ' + j.username, { kind: 'good' });
      return refresh();
    }).catch(function (e) { toast(e.message, { kind: 'bad' }); });
  }

  function friendClick(e) {
    var b = e.target.closest('[data-do]'); if (!b) return;
    var act = b.dataset.do, u = b.dataset.u;
    if (act === 'join') return joinById(b.dataset.id);
    if (act === 'invite') return inviteUser(u, b);
    if (act === 'ask-remove') { confirmRemove = u; fillFriends(); clearTimeout(friendClick.t); friendClick.t = setTimeout(function () { confirmRemove = null; fillFriends(); }, 3000); return; }
    var call = act === 'remove' ? api('POST', '/api/friends/remove', { username: u })
      : api('POST', '/api/friends/respond', { username: u, accept: act === 'accept' });
    call.then(function () { confirmRemove = null; if (act === 'accept') toast('You and ' + u + ' are friends now!', { kind: 'good' }); return refresh(); })
      .catch(function (er) { toast(er.message, { kind: 'bad' }); });
  }

  function inviteUser(u, btn) {
    if (!ctxRoom) return toast('Create or join a map first', { kind: 'bad' });
    if (btn) btn.disabled = true;
    api('POST', '/api/rooms/' + ctxRoom.id + '/invite', { username: u }).then(function () {
      toast('Invite sent to ' + u + '', { kind: 'good' });
      if (btn) { btn.textContent = 'Invited ✓'; btn.className = 'rx-btn'; btn.disabled = true; }
    }).catch(function (e) { if (btn) btn.disabled = false; toast(e.message, { kind: 'bad' }); });
  }

  // ---- invites inbox
  function openInvites() {
    openSheet('Map invites', function (body) {
      body.innerHTML = '<div id="rx-inv-list" style="display:flex;flex-direction:column;gap:.55em"></div>';
      $('#rx-inv-list').onclick = function (e) {
        var b = e.target.closest('[data-do]'); if (!b) return;
        if (b.dataset.do === 'join') return joinById(b.dataset.id);
        api('POST', '/api/invites/dismiss', { room: b.dataset.id }).then(refresh);
      };
    }, function () {
      var list = $('#rx-inv-list'); if (!list) return;
      if (!S.invites.length) { list.innerHTML = '<div class="rx-empty">No invites right now.<br>When a friend invites you to their map it shows up here.</div>'; return; }
      list.innerHTML = S.invites.map(function (i) {
        return '<div class="rx-row"><div class="ava">' + esc(String(i.name || '?').charAt(0).toUpperCase()) + '</div><div class="mid"><b>' + esc(i.name) + '</b><small>' + esc(i.from) + ' invited you · ' + esc(ZONES[i.zone] || '') + ' · ' + i.players + '/' + i.max + '</small></div>' +
          '<div class="acts"><button class="rx-btn go" data-do="join" data-id="' + esc(i.room) + '">Join</button><button class="rx-btn" data-do="no" data-id="' + esc(i.room) + '">✕</button></div></div>';
      }).join('');
    });
  }

  // ---- browse / join maps
  var roomsMine = false;
  function openRooms(onlyMine) {
    roomsMine = onlyMine === true;
    openSheet(roomsMine ? 'My maps' : 'Join a map', function (body) {
      body.innerHTML =
        (roomsMine ? '' : '<div class="rx-inline"><input id="rx-code" type="text" maxlength="6" placeholder="Map code, e.g. K7M2QX" autocapitalize="characters" autocorrect="off" spellcheck="false" style="text-transform:uppercase;letter-spacing:.15em"><button class="rx-btn go" id="rx-code-go">Join</button></div>') +
        '<div id="rx-room-list" style="display:flex;flex-direction:column;gap:.55em"></div>';
      if (!roomsMine) {
        $('#rx-code-go').onclick = function () { joinById($('#rx-code').value); };
        $('#rx-code').onkeydown = function (e) { if (e.key === 'Enter') joinById(this.value); };
      }
      $('#rx-room-list').onclick = function (e) {
        var b = e.target.closest('[data-do]'); if (!b) return;
        if (b.dataset.do === 'join') return joinById(b.dataset.id);
        if (b.dataset.do === 'invite') { var r = lastRooms.find(function (x) { return x.id === b.dataset.id; }); if (r) openInvitePanel(r); return; }
        if (b.dataset.do === 'del') {
          if (!confirm('Delete this map? Everyone inside will be sent back to the lobby.')) return;
          api('DELETE', '/api/rooms/' + b.dataset.id).then(function () { if (ctxRoom && ctxRoom.id === b.dataset.id) ctxRoom = null; return fillRooms(); }).catch(function (er) { toast(er.message, { kind: 'bad' }); });
        }
      };
    }, fillRooms, 8000);
  }

  var lastRooms = [];
  function fillRooms() {
    return api('GET', '/api/rooms').then(function (d) {
      lastRooms = d.rooms;
      var list = $('#rx-room-list'); if (!list) return;
      var mine = d.rooms.filter(function (r) { return r.mine; });
      var fr = d.rooms.filter(function (r) { return !r.mine && (r.friend || r.visibility !== 'public'); });
      var pub = d.rooms.filter(function (r) { return !r.mine && !r.friend && r.visibility === 'public'; });
      if (roomsMine) { fr = []; pub = []; }
      var row = function (r) {
        var v = VIS[visKey(r.visibility)];
        var full = r.players >= r.max;
        return '<div class="rx-row"><div class="ava">' + v.icon + '</div><div class="mid"><b>' + esc(r.name) + '</b><small>' + roomLine(r) + ' · ' + r.players + '/' + r.max + ' · ' + esc(r.id) + '</small></div><div class="acts">' +
          (r.mine ? '<button class="rx-btn pink" data-do="invite" data-id="' + esc(r.id) + '" title="Invite friends">Invite</button><button class="rx-btn warn" data-do="del" data-id="' + esc(r.id) + '" title="Delete">Delete</button>' : '') +
          '<button class="rx-btn go" data-do="join" data-id="' + esc(r.id) + '"' + (full ? ' disabled' : '') + '>' + (full ? 'Full' : 'Join') + '</button></div></div>';
      };
      var h = '';
      if (mine.length) h += '<div class="rx-sec">MY MAPS</div>' + mine.map(row).join('');
      if (fr.length) h += '<div class="rx-sec">FRIENDS\' MAPS</div>' + fr.map(row).join('');
      if (pub.length) h += '<div class="rx-sec">PUBLIC MAPS</div>' + pub.map(row).join('');
      if (!h) h = '<div class="rx-empty">' + (roomsMine ? 'You have not created any map yet.<br>Tap CREATE MAP in the menu.' : 'No maps open right now.<br>Create one and invite your friends!') + '</div>';
      list.innerHTML = h;
    }).catch(function (e) { var l = $('#rx-room-list'); if (l) l.innerHTML = '<div class="rx-empty">' + esc(e.message) + '</div>'; });
  }

  // ---- create map (+ invite step)
  function openCreate() {
    var f = { name: me.username + "'s map", zone: 0, max: 4, vis: 'friends' };
    openSheet('Create a map', function (body) {
      body.innerHTML =
        '<div class="rx-label">MAP NAME</div><div class="rx-inline"><input id="rx-c-name" maxlength="24" value="' + esc(f.name) + '"></div>' +
        '<div class="rx-label">WHERE DO YOU START?</div><div class="rx-zones" id="rx-c-zones"></div>' +
        '<div class="rx-label">MAX PLAYERS</div><div class="rx-step"><button id="rx-c-minus">−</button><b id="rx-c-max">4</b><button id="rx-c-plus">+</button><span class="rx-hint" style="margin:0">2 to 10</span></div>' +
        '<div class="rx-label">WHO CAN JOIN?</div><div class="rx-seg" id="rx-c-vis"></div><div class="rx-hint" id="rx-c-hint"></div>' +
        '<button class="rx-primary" id="rx-c-go">CREATE MAP</button>';
      $('#rx-c-zones').innerHTML = ZONES.map(function (z, i) { return '<button type="button" data-z="' + i + '"' + (i === f.zone ? ' class="on"' : '') + '>' + esc(z) + '</button>'; }).join('');
      $('#rx-c-zones').onclick = function (e) { var b = e.target.closest('[data-z]'); if (!b) return; f.zone = +b.dataset.z; $$('#rx-c-zones button').forEach(function (x) { x.classList.toggle('on', x === b); }); };
      var paintMax = function () { $('#rx-c-max').textContent = f.max; };
      $('#rx-c-minus').onclick = function () { f.max = Math.max(2, f.max - 1); paintMax(); };
      $('#rx-c-plus').onclick = function () { f.max = Math.min(10, f.max + 1); paintMax(); };
      var paintVis = function () {
        $('#rx-c-vis').innerHTML = ['invite', 'friends', 'pub'].map(function (k) { return '<button type="button" data-v="' + k + '"' + (f.vis === k ? ' class="on"' : '') + '>' + VIS[k].label + '</button>'; }).join('');
        $('#rx-c-hint').textContent = VIS[f.vis].hint;
      };
      paintVis();
      $('#rx-c-vis').onclick = function (e) { var b = e.target.closest('[data-v]'); if (!b) return; f.vis = b.dataset.v; paintVis(); };
      $('#rx-c-go').onclick = function () {
        var btn = this; btn.disabled = true;
        api('POST', '/api/rooms', { name: $('#rx-c-name').value, zone: f.zone, max: f.max, visibility: f.vis === 'pub' ? 'public' : f.vis }).then(function (j) {
          ctxRoom = j.room; openInvitePanel(j.room, true);
        }).catch(function (e) { btn.disabled = false; toast(e.message, { kind: 'bad' }); });
      };
    });
  }

  function mapLink(id) { return location.origin + location.pathname + '#join=' + id; }

  // invite friends to a map (shown after creating, from "My maps", and from inside the world)
  function openInvitePanel(room, justCreated) {
    ctxRoom = room;
    var invited = {};
    openSheet(justCreated ? 'Map ready!' : 'Invite friends', function (body) {
      body.innerHTML =
        '<div class="rx-code"><small>' + esc(room.name) + ' · ' + esc(ZONES[room.zone] || '') + '</small><big>' + esc(room.id) + '</big><small>Anyone allowed in can join with this code</small></div>' +
        '<div class="rx-sheet-foot"><button class="rx-btn" id="rx-i-copy">Copy link</button><button class="rx-btn" id="rx-i-share">Share</button></div>' +
        '<div class="rx-sec">INVITE FRIENDS</div><div id="rx-i-list" style="display:flex;flex-direction:column;gap:.55em"></div>' +
        (inWorld && curRoom && curRoom.id === room.id ? '' : '<button class="rx-primary green" id="rx-i-enter">ENTER MAP ▶</button>');
      $('#rx-i-copy').onclick = function () { copyText(mapLink(room.id)).then(function () { toast('Link copied. Send it to a friend!', { kind: 'good' }); }); };
      $('#rx-i-share').onclick = function () {
        var url = mapLink(room.id), text = 'Join me in "' + room.name + '" on ROXSLOB! Code: ' + room.id;
        if (navigator.share) navigator.share({ title: 'ROXSLOB', text: text, url: url }).catch(function () {});
        else copyText(text + ' ' + url).then(function () { toast('Invite text copied', { kind: 'good' }); });
      };
      var en = $('#rx-i-enter'); if (en) en.onclick = function () { joinById(room.id); };
      $('#rx-i-list').onclick = function (e) {
        var b = e.target.closest('[data-u]'); if (!b) return;
        invited[b.dataset.u] = true; inviteUser(b.dataset.u, b);
      };
    }, function () {
      var l = $('#rx-i-list'); if (!l) return;
      if (!S.friends.length) { l.innerHTML = '<div class="rx-empty">You have no friends yet.<br>Add some from the Friends menu, or just share the link above.</div>'; return; }
      l.innerHTML = S.friends.map(function (f) {
        return '<div class="rx-row' + (f.online ? '' : ' off') + '">' + avatarOf(f.username, f.online) + '<div class="mid"><b>' + esc(f.username) + '</b><small>' + (f.online ? 'Online' : esc(ago(f.lastSeen))) + '</small></div><div class="acts">' +
          (invited[f.username] ? '<button class="rx-btn" disabled>Invited ✓</button>' : '<button class="rx-btn pink" data-u="' + esc(f.username) + '">Invite</button>') + '</div></div>';
      }).join('');
    });
  }

  // ---- settings
  function openSettings() {
    openSheet('Settings', function (body) {
      body.innerHTML =
        '<div class="rx-row"><div class="ava">' + esc(me.username.charAt(0)) + '</div><div class="mid"><b>' + esc(me.username) + '</b><small>Logged in</small></div></div>' +
        '<button class="rx-btn" id="rx-s-copy">Copy my username (friends add you with it)</button>' +
        '<button class="rx-btn" id="rx-s-full">⛶ Toggle fullscreen</button>' +
        '<button class="rx-btn" id="rx-s-server">Server: ' + esc($('#rx-server-name').textContent) + ' (change)</button>' +
        '<button class="rx-btn warn" id="rx-s-out">⏻ Log out</button>';
      $('#rx-s-copy').onclick = function () { copyText(me.username).then(function () { toast('Username copied'); }); };
      $('#rx-s-full').onclick = toggleFullscreen;
      $('#rx-s-server').onclick = changeServer;
      $('#rx-s-out').onclick = logout;
    });
  }
  // full screen = landscape: the game is played with the phone turned sideways, so the Screen button also locks the orientation
  function lockLandscape() { try { var o = screen.orientation; if (o && o.lock) o.lock('landscape').catch(function () {}); } catch (e) {} }
  function goLandscape() {
    try {
      if (!matchMedia('(pointer:coarse)').matches || document.fullscreenElement || document.webkitFullscreenElement) return;
      var el = document.documentElement, rq = el.requestFullscreen || el.webkitRequestFullscreen;
      if (rq) Promise.resolve(rq.call(el)).then(lockLandscape).catch(function () {});
    } catch (e) {}
  }
  function toggleFullscreen() {
    try {
      var el = document.documentElement;
      if (!(document.fullscreenElement || document.webkitFullscreenElement)) {
        var rq = el.requestFullscreen || el.webkitRequestFullscreen;
        if (rq) Promise.resolve(rq.call(el)).then(lockLandscape).catch(function () {});
        else lockLandscape();
      } else {
        try { screen.orientation.unlock(); } catch (e) {}
        var ex = document.exitFullscreen || document.webkitExitFullscreen;
        if (ex) Promise.resolve(ex.call(document)).catch(function () {});
      }
    } catch (e) {}
  }
  function changeServer() {
    var v = window.prompt('Server URL (leave empty to use this site).\nExample: https://roxslob.yourname.workers.dev', apiBase);
    if (v === null) return;
    v = v.trim().replace(/\/+$/, '');
    if (v && !/^https?:\/\//.test(v)) return toast('Start with https://', { kind: 'bad' });
    apiBase = v; if (v) store.set('rx_api', v); else store.del('rx_api');
    refreshServerName(); forceLogout('Server changed. Please log in.');
  }

  // ------------------------------------------------------------ entering maps
  function joinById(id) {
    id = String(id || '').trim().toUpperCase();
    if (!/^[A-Z0-9]{6}$/.test(id)) { toast('A map code has 6 letters/numbers', { kind: 'bad' }); return Promise.resolve(false); }
    return api('POST', '/api/rooms/' + id + '/join').then(function (j) {
      if (inWorld) { RXG.leave(); RXG.toHome(); roster.clear(); }
      startWorld(j.room, j.ticket);
      return true;
    }).catch(function (e) { toast(e.message, { kind: 'bad' }); return false; });
  }

  function startWorld(room, ticket) {
    saveAvatarNow();
    curRoom = room; ctxRoom = room; solo = false; roster.clear();
    unmountStage();
    goLandscape();
    var ok = RXG.enter(room.zone, function (cbs) { return makeTransport(room.id, ticket, cbs); });
    if (!ok) { curRoom = null; showLobby(); toast('Could not start the 3D world on this device', { kind: 'bad' }); return; }
    enterWorldUI();
    store.set('rx_resume', JSON.stringify({ r: room.id }));
  }

  function startSolo() {
    saveAvatarNow();
    curRoom = null; solo = true; roster.clear();
    unmountStage();
    goLandscape();
    if (!RXG.enter(0, null)) { showLobby(); toast('Could not start the 3D world on this device', { kind: 'bad' }); return; }
    enterWorldUI();
    store.set('rx_resume', JSON.stringify({ solo: 1 }));
  }

  function toLobby() {
    store.del('rx_resume');
    RXG.leave(); RXG.toHome();
    curRoom = null; solo = false; roster.clear();
    showLobby();
  }

  function updatePill() {
    var pill = $('#rx-pill');
    pill.hidden = !inWorld;
    chatShow(inWorld && !!curRoom);
    if (!inWorld) return;
    $('#rx-pill-invite').hidden = !curRoom;
    if (curRoom) {
      $('#rx-pill-name').textContent = curRoom.name;
      $('#rx-pill-code').textContent = curRoom.id;
      $('#rx-pill-count').textContent = (roster.size + 1) + '/' + curRoom.max;
    } else {
      $('#rx-pill-name').textContent = 'Solo';
      $('#rx-pill-code').textContent = '—';
      $('#rx-pill-count').textContent = '1';
    }
  }

  // ------------------------------------------------------------ in-map chat (online maps only)
  var chatEl = null, chatSend = null;
  function chatBuild() {
    if (chatEl) return;
    chatEl = document.createElement('div'); chatEl.id = 'rx-chat'; chatEl.hidden = true;
    chatEl.innerHTML = '<button id="rx-chat-btn" type="button" aria-label="Chat">Chat</button><div id="rx-chat-feed"></div>' +
      '<div id="rx-chat-bar" hidden><input id="rx-chat-in" maxlength="200" autocomplete="off" placeholder="Say something\u2026"><button id="rx-chat-go" type="button">Send</button></div>';
    document.body.appendChild(chatEl);
    var bar = chatEl.querySelector('#rx-chat-bar'), inp = chatEl.querySelector('#rx-chat-in');
    function closeBar() { bar.hidden = true; inp.blur(); }
    function sendNow() {
      var t = inp.value.trim();
      if (t && chatSend) { chatSend(t); chatAdd('You', t, true); }
      inp.value = ''; closeBar();
    }
    chatEl.querySelector('#rx-chat-btn').onclick = function () { bar.hidden = !bar.hidden; if (!bar.hidden) inp.focus(); else inp.blur(); };
    chatEl.querySelector('#rx-chat-go').onclick = sendNow;
    // keep typing away from the game's WASD / hotkeys
    ['keydown', 'keyup', 'keypress'].forEach(function (ev) { inp.addEventListener(ev, function (e) { e.stopPropagation(); if (ev === 'keydown') { if (e.key === 'Enter') sendNow(); else if (e.key === 'Escape') closeBar(); } }); });
  }
  function chatShow(on) {
    chatBuild();
    chatEl.hidden = !on;
    if (!on) { chatEl.querySelector('#rx-chat-bar').hidden = true; chatEl.querySelector('#rx-chat-feed').innerHTML = ''; }
  }
  function chatAdd(name, text, mine) {
    chatBuild();
    var feed = chatEl.querySelector('#rx-chat-feed'), row = document.createElement('div'), b = document.createElement('b'), s = document.createElement('span');
    row.className = 'rx-chat-m' + (mine ? ' me' : '');
    b.textContent = name + ': '; s.textContent = text;
    row.appendChild(b); row.appendChild(s); feed.appendChild(row);
    while (feed.children.length > 6) feed.removeChild(feed.firstChild);
    setTimeout(function () { row.classList.add('fade'); }, 8000);
    setTimeout(function () { if (row.parentNode) row.parentNode.removeChild(row); }, 9000);
  }
  function chatRecv(id, name, text) {
    if (typeof text !== 'string') return;
    chatAdd(String(name || roster.get(id) || 'Player').slice(0, 16), text.slice(0, 200), false);
  }

  // Cloudflare WebSocket transport plugged into the game's existing network layer
  function makeTransport(roomId, firstTicket, cbs) {
    var ws = null, closed = false, tries = 0, ticket = firstTicket, toasted = false;
    function kicked(msg) { closed = true; toast(msg, { kind: 'bad', ms: 4500 }); setTimeout(toLobby, 60); }
    function open() {
      ws = new WebSocket(wsUrl(roomId, ticket)); ticket = null;
      ws.onopen = function () { tries = 0; toasted = false; };
      ws.onmessage = function (ev) { var m; try { m = JSON.parse(ev.data); } catch (e) { return; } handle(m); };
      ws.onclose = function (ev) {
        if (closed) return;
        if (ev.code === 4001) return kicked('You joined this map from another place.');
        if (ev.code === 4004) return kicked('The host closed this map.');
        retry();
      };
    }
    function retry() {
      if (closed) return;
      if (++tries > 6) return kicked('Lost connection to the map.');
      if (!toasted) { toasted = true; toast('Reconnecting…'); }
      setTimeout(function () {
        if (closed) return;
        api('POST', '/api/rooms/' + roomId + '/join').then(function (j) { ticket = j.ticket; open(); })
          .catch(function (e) { if (/full|not found|invite-only/i.test(e.message)) kicked(e.message); else retry(); });
      }, Math.min(900 * tries, 5000));
    }
    function handle(m) {
      switch (m.t) {
        case 'welcome': roster.clear(); (m.players || []).forEach(function (p) { roster.set(p.id, p.name); }); updatePill(); break;
        case 'join': roster.set(m.id, m.name); updatePill(); toast(m.name + ' joined', { ms: 2200 }); break;
        case 'left': var n = roster.get(m.id); roster.delete(m.id); cbs.drop(m.id); updatePill(); if (n) toast(n + ' left', { ms: 2000 }); break;
        case 's': cbs.onState(m.id, m.st); break;
        case 'e': cbs.onEvent(m.ev); break;
        case 'c': chatRecv(m.id, m.name, m.text); break;
      }
    }
    open();
    var tr = {
      send: function (st) { if (ws && ws.readyState === 1) ws.send(JSON.stringify({ t: 's', st: st })); },
      event: function (to, ev) { if (ws && ws.readyState === 1) ws.send(JSON.stringify({ t: 'e', to: to, ev: ev })); },
      chat: function (text) { if (ws && ws.readyState === 1) ws.send(JSON.stringify({ t: 'c', text: text })); },
      leave: function () { closed = true; if (chatSend === tr.chat) chatSend = null; try { ws && ws.close(1000); } catch (e) {} }
    };
    chatSend = tr.chat;
    return tr;
  }

  // ------------------------------------------------------------ share links  (#join=CODE)
  function handleHashJoin() {
    var m = (location.hash || '').match(/join=([A-Za-z0-9]{6})/);
    if (!m) return;
    var id = m[1].toUpperCase();
    try { history.replaceState(null, '', location.pathname + location.search); } catch (e) {}
    api('GET', '/api/rooms/' + id).then(function (j) {
      toast('Join "' + j.room.name + '" by ' + j.room.owner + '?', { kind: 'good', actions: [{ label: 'Join', go: true, fn: function () { joinById(id); } }, { label: 'No' }] });
    }).catch(function (e) { toast(e.message, { kind: 'bad' }); });
  }

  // ------------------------------------------------------------ customizer round-trip
  function openCustomizer() {
    unmountStage();
    $('#rx-lobby').hidden = true; bg(false); stopPoll();
  }
  function closeCustomizer() {
    saveAvatarSoon();
    if (me) showLobby();
  }

  // ------------------------------------------------------------ wire up
  function actions(act) {
    switch (act) {
      case 'friends': return openFriends();
      case 'rooms': return openRooms();
      case 'invites': return openInvites();
      case 'create': return openCreate();
      case 'character': return openCustomizer();
      case 'solo': return startSolo();
      case 'mymaps': return openRooms(true);
      case 'settings': return openSettings();
      case 'fullscreen': return toggleFullscreen();
      case 'logout': return logout();
      case 'share': return copyText(me.username).then(function () { toast('Username copied. Friends add you with "' + me.username + '"', { kind: 'good' }); });
    }
  }

  function init() {
    buildSkyline();
    setMode('login');
    refreshServerName();
    $$('#rx-auth-form .rx-tabs button').forEach(function (b) { b.onclick = function () { setMode(b.dataset.mode); }; });
    $('#rx-auth-form').addEventListener('submit', submitAuth);
    $('#rx-eye').onclick = function () { var p = $('#rx-pass'); p.type = p.type === 'password' ? 'text' : 'password'; };
    $('#rx-server-link').onclick = changeServer;
    $('#rx-lobby').addEventListener('click', function (e) { var b = e.target.closest('[data-act]'); if (b) actions(b.dataset.act); });
    $('#rx-top-invites').onclick = openInvites;
    $('#rx-top-settings').onclick = openSettings;
    $('#rx-me-chip').onclick = openSettings;
    $('#rx-sheet-x').onclick = closeSheet;
    $('.rx-scrim').onclick = closeSheet;
    document.addEventListener('keydown', function (e) { if (e.key === 'Escape' && sheet) closeSheet(); });
    $('#rx-pill-lobby').onclick = toLobby;
    $('#rx-pill-invite').onclick = function () { if (curRoom) openInvitePanel(curRoom); };
    var sb = document.getElementById('rx-save-back'); if (sb) sb.onclick = closeCustomizer;
    var bl = document.getElementById('rx-back-lobby'); if (bl) bl.onclick = closeCustomizer;
    document.addEventListener('visibilitychange', function () { if (!document.hidden && token && me) refresh(); });

    window.RXUI = { toLobby: toLobby, invitePanel: function () { if (curRoom) openInvitePanel(curRoom); else toast('Join or create a map first', { kind: 'bad' }); } };

    if (token) {
      var tryMe = function (n) {
        api('GET', '/api/me').then(function (j) { tokenStore.set(token); afterLogin(j.user, false); })
          .catch(function (e) {
            if (!token) return; // session really expired: forceLogout already showed the login page
            if (n < 3) return setTimeout(function () { tryMe(n + 1); }, 1500 * (n + 1)); // flaky network: do NOT log out, retry
            showAuth('Cannot reach the server right now. Your login is saved, try again in a moment.');
          });
      };
      tryMe(0);
    } else showAuth('');
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init); else init();
})();
