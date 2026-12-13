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
R_IN, THICK, GAP = 0.096, 5.5, 1.04        # model scalp radius, strand length scale, gap above the skull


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


def bake():
    P, I = load(__file__.rsplit('/', 1)[0] + '/hair_male.glb')
    Q = np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1).astype(np.float64)   # node matrix: Y-up
    V = Q - CENTER; r = np.linalg.norm(V, axis=1); D = V / r[:, None]
    # keep each vertex's direction, put the scalp layer just above the skull and stretch
    # strand length so the hair still hangs naturally
    H = D * (head_radius(D) * GAP + np.maximum(r - R_IN, 0) * THICK)[:, None]
    top = H[:, 1].max()
    # side-swept messy fringe: strands stop above the eyes, a few wisps fall between them and the
    # side locks frame the temples/cheeks (nothing ever covers the eyes themselves)
    rr = np.hypot(H[:, 0], H[:, 2]); cz = H[:, 2] / np.maximum(rr, 1e-6)
    f = np.clip((cz - 0.30) / 0.35, 0, 1); f = f * f * (3 - 2 * f)
    floor = np.interp(np.abs(H[:, 0]), [0, 0.05, 0.09, 0.30, 0.42, 0.52], [0.08, 0.08, 0.25, 0.25, 0.02, -1.0])
    y2 = np.where(H[:, 1] < floor, floor - (floor - H[:, 1]) * 0.18, H[:, 1])
    H[:, 1] = H[:, 1] * (1 - f) + y2 * f
    # stand the fringe off the forehead a little for volume
    push = 1 + 0.05 * f * (H[:, 1] > -0.1)
    H[:, 0] *= push; H[:, 2] *= push
    # root (dark) to tip (light) shade with a little per-vertex variation for glints
    t = np.clip((top - H[:, 1]) / 1.25, 0, 1) ** 0.8
    shade = np.clip(0.66 + 0.34 * t + np.random.default_rng(7).normal(0, 0.035, len(t)), 0.35, 1.0)
    col = np.repeat((shade * 255).astype(np.uint8)[:, None], 3, 1)
    return H, I, col


if __name__ == '__main__':
    H, I, col = bake()
    entry = {
        'p': base64.b64encode(np.round(H * 8000).astype('<i2').tobytes()).decode(),
        'i': base64.b64encode(I.astype('<u2').tobytes()).decode(),
        'c': base64.b64encode(col.tobytes()).decode(),
        'name': 'Sleek Cut', 'col': 0x1f1e26, 'rough': 0.4, 'met': 0.12,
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
