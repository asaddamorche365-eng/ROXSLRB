#!/usr/bin/env python3
"""
Bakes web/hair_male.glb into the game's HAIR_DATA as the default male hair ("m1").

    python3 web/bake_hair.py worker/public/index.html

The hair is conformed to the blocky head (head-local units, int16 / 8000), the front strands are
lifted above the eyes, and a root-to-tip shade is stored per vertex so the hair has depth.
Safe to re-run: it replaces the existing "m1" entry.
"""
import base64, json, struct, sys
import numpy as np

PROFILE = np.array([(0, -.62), (.32, -.61), (.54, -.52), (.62, -.32), (.63, 0), (.62, .34), (.54, .52), (.32, .61), (0, .62)])  # game head (lathe)
CENTER = np.array([0.0, 1.66, 0.01])       # scalp centre of the source hair model
R_IN, THICK, GAP = 0.096, 6.0, 1.07        # model scalp radius, strand length scale, gap above the skull


def load(path):
    d = open(path, 'rb').read()
    n = struct.unpack('<I', d[12:16])[0]
    j = json.loads(d[20:20 + n]); b = d[20 + n + 8:]
    prim = j['meshes'][0]['primitives'][0]

    def acc(i):
        a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]
        k = {'VEC3': 3, 'VEC2': 2, 'SCALAR': 1}[a['type']]
        dt = {5126: '<f4', 5125: '<u4', 5123: '<u2'}[a['componentType']]
        return np.frombuffer(b, dtype=dt, count=a['count'] * k, offset=bv.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)
    return acc(prim['attributes']['POSITION']), acc(prim['indices']).reshape(-1, 3)


def head_radius(d):
    """distance from the head centre to the head surface along unit directions d (N,3)"""
    rho = np.hypot(d[:, 0], d[:, 2]); dy = d[:, 1]; best = np.zeros(len(d))
    for p0, p1 in zip(PROFILE[:-1], PROFILE[1:]):
        e = p1 - p0
        den = rho * e[1] - dy * e[0]
        with np.errstate(divide='ignore', invalid='ignore'):
            u = (dy * p0[0] - rho * p0[1]) / den
            t = np.where(rho > 1e-9, (p0[0] + u * e[0]) / np.where(rho > 1e-9, rho, 1), np.abs(p0[1] + u * e[1]))
        ok = np.isfinite(u) & (u >= 0) & (u <= 1) & (t > 0)
        best = np.where(ok, np.maximum(best, t), best)
    return best


def ribbon(path, w0, flat):
    """tapered ribbon along a polyline; flat = reference direction the ribbon faces away from"""
    n = len(path); tan = np.gradient(path, axis=0); tan /= np.maximum(np.linalg.norm(tan, axis=1, keepdims=True), 1e-9)
    side = np.cross(tan, flat); side /= np.maximum(np.linalg.norm(side, axis=1, keepdims=True), 1e-9)
    s = np.linspace(0, 1, n)[:, None]; w = w0 * (1 - s) ** 0.85 + 0.002
    return np.concatenate([path + side * w / 2, path - side * w / 2])


def add_locks(H, I):
    rng = np.random.default_rng(11)
    verts, tris, shades = [H], [I], []
    base = len(H)

    def surf(e, a, lift):
        d = np.array([np.cos(e) * np.sin(a), np.sin(e), np.cos(e) * np.cos(a)])
        return d * (head_radius(d[None])[0] * (1.06 + lift)), d

    def push(path, w0, shade, flat):
        nonlocal base
        n = len(path); V = ribbon(path, w0, flat)
        T = []
        for k in range(n - 1):
            a, b, c, d = k, k + 1, n + k, n + k + 1
            T += [[a, b, c], [b, d, c]]
        verts.append(V); tris.append(np.array(T) + base); shades.append(np.full(len(V), shade)); base += len(V)

    S = np.linspace(0, 1, 7)
    # spiky quiff: tapered spikes rising from the crown, front ones lean forward and up, sides flick out
    for k in range(70):
        e0 = rng.uniform(0.55, 1.5); a0 = rng.uniform(-np.pi, np.pi)
        if rng.random() < 0.45: a0 = rng.uniform(-0.9, 0.9); e0 = rng.uniform(0.9, 1.35)      # more density at the front
        p0, d0 = surf(e0, a0, 0.0)
        out = np.array([np.sin(a0), 0, np.cos(a0)]); tg = np.cross(d0, [0, 1, 0]); tg /= max(np.linalg.norm(tg), 1e-6)
        lean = 0.25 if abs(a0) < 1.2 else 0.45                                                  # front spikes lean forward a little
        dirv = np.array([0, 1.0, 0]) + out * lean + tg * rng.uniform(-0.25, 0.25)
        dirv /= np.linalg.norm(dirv); L = rng.uniform(0.22, 0.5) * (1.15 if abs(a0) < 0.9 else 1.0)
        path = [p0 + dirv * L * s + tg * 0.1 * s * s * rng.choice([-1, 1]) + out * 0.08 * s * s for s in S]
        push(np.array(path), rng.uniform(0.10, 0.18), rng.uniform(0.5, 1.0), np.tile(d0, (len(S), 1)))
    # a few short strands still fall over the forehead for the careless look
    for k in range(8):
        a0 = rng.uniform(-0.6, 0.6); e0 = 1.15; yend = rng.uniform(0.2, 0.32); eend = np.arcsin(yend / 0.7)
        path = []; flat = []
        for s in S:
            p, d = surf(e0 + (eend - e0) * s, a0 + 0.15 * s * np.sign(a0 or 1), 0.05 * np.sin(np.pi * s))
            path.append(p); flat.append(d)
        push(np.array(path), rng.uniform(0.06, 0.1), rng.uniform(0.55, 1.0), np.array(flat))
    # flyaway wisps on top (the little loose hairs standing up and curling over)
    for k in range(16):
        e0 = rng.uniform(0.85, 1.5); a0 = rng.uniform(-np.pi, np.pi)
        p0, d0 = surf(e0, a0, 0.0); tg = np.cross(d0, [0, 1, 0]); tg /= max(np.linalg.norm(tg), 1e-6)
        if rng.random() < 0.5: tg = -tg
        L = rng.uniform(0.28, 0.6); path = []
        for s in S:
            path.append(p0 + d0 * 0.18 * L * s * 5 * (1 - 0.5 * s) + tg * L * s * 0.9 - np.array([0, 1, 0]) * 0.4 * L * s * s)
        push(np.array(path), rng.uniform(0.035, 0.06), rng.uniform(0.6, 1.0), np.tile(d0, (len(S), 1)))
    # wispy side and nape locks that flare out past the jaw
    for k in range(24):
        a0 = rng.choice([-1, 1]) * rng.uniform(1.0, 2.6); e0 = rng.uniform(0.2, 0.8); eend = rng.uniform(-0.75, -0.3)
        path = []; flat = []
        for s in S:
            p, d = surf(e0 + (eend - e0) * s, a0 + 0.2 * s * np.sign(a0), 0.02 + 0.12 * s * s)
            path.append(p); flat.append(d)
        push(np.array(path), rng.uniform(0.06, 0.11), rng.uniform(0.5, 0.95), np.array(flat))
    return np.concatenate(verts), np.concatenate(tris).astype(np.uint32), np.concatenate(shades)


def bake():
    P, I = load(__file__.rsplit('/', 1)[0] + '/hair_male.glb')
    Q = np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1).astype(np.float64)   # node matrix: Y-up
    V = Q - CENTER; r = np.linalg.norm(V, axis=1); D = V / r[:, None]
    # keep each vertex's direction, put the scalp layer just above the skull and stretch
    # strand length so the hair still hangs naturally
    clump = 0.045 * np.sin(np.arctan2(D[:, 0], D[:, 2]) * 7 + D[:, 1] * 5) * (D[:, 1] > -0.2)   # chunky clumps
    up = np.array([0.0, 1.0, 0.0])
    w = 0.9 * np.clip((D[:, 1] - 0.15) / 0.55, 0, 1) ** 1.2                     # crown strands stand up
    Df = D * (1 - w[:, None]) + up * w[:, None]; Df /= np.linalg.norm(Df, axis=1, keepdims=True)
    H = D * (head_radius(D) * GAP + clump)[:, None] + Df * (np.maximum(r - R_IN, 0) * THICK * 0.95)[:, None]
    top = H[:, 1].max()
    # side-swept messy fringe: strands stop above the eyes, a few wisps fall between them and the
    # side locks frame the temples/cheeks (nothing ever covers the eyes themselves)
    rr = np.hypot(H[:, 0], H[:, 2]); cz = H[:, 2] / np.maximum(rr, 1e-6)
    f = np.clip((cz - 0.30) / 0.35, 0, 1); f = f * f * (3 - 2 * f)
    floor = np.interp(np.abs(H[:, 0]), [0, 0.05, 0.09, 0.30, 0.42, 0.52], [0.07, 0.07, 0.19, 0.19, 0.0, -1.0])
    y2 = np.where(H[:, 1] < floor, floor - (floor - H[:, 1]) * 0.18, H[:, 1])
    H[:, 1] = H[:, 1] * (1 - f) + y2 * f
    # stand the fringe off the forehead a little for volume
    push = 1 + 0.05 * f * (H[:, 1] > -0.1)
    H[:, 0] *= push; H[:, 2] *= push
    # extra thin tapered locks: layered fringe, flyaways on top, wispy side locks
    H, I, extra_shade = add_locks(H, I)
    # comb the strands that hang in front of the eyes over to one side (they bunch up beside the eye,
    # the forehead and both eyes stay clear); sides, back and the standing spikes are left alone
    rr = np.hypot(H[:, 0], H[:, 2]); az0 = np.arctan2(H[:, 0], H[:, 2])
    fz = np.clip((np.cos(az0) - 0.35) / 0.3, 0, 1); fz = fz * fz * (3 - 2 * fz)
    sm = np.clip((H[:, 1] - 0.26) / 0.26, 0, 1); sm = sm * sm * (3 - 2 * sm)
    keep = np.clip((-az0 - 0.5) / 0.4, 0, 1); keep = keep * keep * (3 - 2 * keep)   # far-left side locks stay put
    wgt = fz * (1 - sm) * (1 - keep)
    az1 = az0 + wgt * ((0.9 + 0.14 * np.clip(az0, -0.9, 0.9)) - az0)
    H[:, 0] = rr * np.sin(az1); H[:, 2] = rr * np.cos(az1)
    # root (dark) to tip (light) shade with streaky highlights that follow the strands
    top = H[:, 1].max()
    az = np.arctan2(H[:, 0], H[:, 2])
    t = np.clip((top - H[:, 1]) / 1.25, 0, 1) ** 0.8
    streak = 0.2 * np.maximum(0, np.sin(az * 11 + H[:, 1] * 3.0))
    shade = 0.4 + 0.42 * t + streak + np.random.default_rng(7).normal(0, 0.04, len(t))
    shade[len(P):] = extra_shade
    shade = np.clip(shade, 0.3, 1.0)
    col = np.repeat((shade * 255).astype(np.uint8)[:, None], 3, 1)
    # never let a strand cross the eyes: drop any triangle that overlaps an eye on the front of the face
    tri = H[I]
    xlo, xhi = tri[:, :, 0].min(1), tri[:, :, 0].max(1)
    hit = (tri[:, :, 2].max(1) > 0.5) & (tri[:, :, 1].min(1) < 0.19) & (tri[:, :, 1].max(1) > -0.10) & (
        ((xhi > 0.05) & (xlo < 0.31)) | ((xlo < -0.05) & (xhi > -0.31)))
    I = I[~hit]
    return H, I, col


if __name__ == '__main__':
    H, I, col = bake()
    entry = {
        'p': base64.b64encode(np.round(H * 8000).astype('<i2').tobytes()).decode(),
        'i': base64.b64encode(I.astype('<u2').tobytes()).decode(),
        'c': base64.b64encode(col.tobytes()).decode(),
        'name': 'Sleek Cut', 'col': 0x3a3a46, 'rough': 0.32, 'met': 0.12,
    }
    path = sys.argv[1]
    s = open(path, encoding='utf-8').read()
    a = s.index('window.HAIR_DATA=') + len('window.HAIR_DATA=')
    b = s.index('</script>', a)
    body = s[a:b].rstrip(); tail = ''
    if body.endswith(';'): body, tail = body[:-1], ';'
    data = json.loads(body); data['m1'] = entry
    s = s[:a] + json.dumps(data, separators=(',', ':')) + tail + s[b:]
    open(path, 'w', encoding='utf-8').write(s)
    print('m1 baked:', len(H), 'verts', len(I), 'tris; extents', H.min(0).round(2), H.max(0).round(2))
