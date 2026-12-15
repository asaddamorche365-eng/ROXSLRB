#!/usr/bin/env python3
"""Step 19.2 - parts.json.gz (export.js) -> godot/assets/snow_base/cell_<cx>_<cz>.bin + index.json

Units: 1 stud = 0.28 m, local = (stud - ORIGIN) * 0.28, ground y = 738 studs -> y 0.  Cells are 80 m squares.
Cell file (little endian):
  u32 x 8 header: magic "SNB1", n_box, n_wedge, n_cyl, n_ball, n_collide, n_tree, 0      (32 bytes)
  then float32 blocks, in this order:
    box, wedge, cyl, ball : n x 16 floats = MultiMesh buffer (3x4 row-major transform, basis = R * diag(size) with the
                            cylinder columns permuted [Rz*sz, Rx*sx, Ry*sy], then r g b a)
    collide               : n x 16 floats = kind(0 box,1 wedge,2 cylinder X-axis,3 ball), 3x4 row-major rotation+origin (NO size), size x y z
    tree                  : n x 4 floats  = x y z height (metres, y = foot of the tree)
usage: python3 convert.py parts.json.gz ../../godot/assets/snow_base
"""
import gzip, json, struct, sys, os
import numpy as np

S = 0.28
X0, Z0, Y0 = -811.0, -225.0, 738.0          # studs: centre of the base, ground level
CELL = 80.0
MIN_COLLIDE = 1.0                            # m, smallest side of the longest edge that gets a collider
MAX_COLLIDERS = 450                          # per cell (largest first)

def main(src, out):
    d = json.load(gzip.open(src, "rt"))
    P = np.array(d["parts"], dtype=np.float64)
    T = np.array(d["trees"], dtype=np.float64)
    os.makedirs(out, exist_ok=True)
    for f in os.listdir(out):
        if f.endswith(".bin") or f == "index.json":
            os.remove(os.path.join(out, f))
    kind = P[:, 0].astype(int)
    pos = np.stack([(P[:, 1] - X0) * S, (P[:, 2] - Y0) * S, (P[:, 3] - Z0) * S], axis=1)
    R = P[:, 4:13].reshape(-1, 3, 3)          # row-major rotation, columns = the part's axes in world space
    size = P[:, 13:16] * S
    col = P[:, 16:19]
    collide = P[:, 19] > 0.5
    keep = pos[:, 1] - size.max(axis=1) * 0.5 > -4.0          # drop things buried deep under the ground
    cx = np.floor(pos[:, 0] / CELL).astype(int)
    cz = np.floor(pos[:, 2] / CELL).astype(int)
    tpos = np.stack([(T[:, 0] - X0) * S, (T[:, 1] - Y0) * S, (T[:, 2] - Z0) * S, T[:, 3] * S], axis=1) if len(T) else np.zeros((0, 4))
    # trees: thin out the forest (about one per 18 m square), height 7..12 m (the real ones are up to 33 m)
    kept, seen = [], set()
    for t in tpos:
        k = (int(t[0] // 18), int(t[2] // 18))
        if k in seen:
            continue
        seen.add(k)
        kept.append([t[0], t[1], t[2], min(max(t[3], 7.0), 12.0)])
    tpos = np.array(kept) if kept else np.zeros((0, 4))
    tcx = np.floor(tpos[:, 0] / CELL).astype(int)
    tcz = np.floor(tpos[:, 2] / CELL).astype(int)

    def matrix(i):
        r, s = R[i], size[i]
        if kind[i] == 2:                                       # cylinder: mesh Y (axis) -> part X
            m = np.stack([r[:, 2] * s[2], r[:, 0] * s[0], r[:, 1] * s[1]], axis=1)
        else:
            m = r * s[None, :]
        return np.concatenate([m[0], [pos[i, 0]], m[1], [pos[i, 1]], m[2], [pos[i, 2]]])

    cells = {}
    for i in np.nonzero(keep)[0]:
        cells.setdefault((cx[i], cz[i]), []).append(i)
    tcells = {}
    for i in range(len(tpos)):
        tcells.setdefault((tcx[i], tcz[i]), []).append(i)
    index = {"cell_m": CELL, "scale": S, "origin_studs": [X0, Z0], "y0_studs": Y0, "cells": {}}
    total = 0
    for key in sorted(set(cells) | set(tcells)):
        ids = cells.get(key, [])
        blocks = {0: [], 1: [], 2: [], 3: []}
        for i in ids:
            row = np.concatenate([matrix(i), col[i], [1.0]])
            blocks[kind[i]].append(row)
        coll = []
        cand = [i for i in ids if collide[i] and size[i].max() >= MIN_COLLIDE]
        cand.sort(key=lambda i: -float(np.prod(np.maximum(size[i], 0.05))))
        for i in cand[:MAX_COLLIDERS]:
            r = R[i]
            coll.append(np.concatenate([[float(kind[i])], r[0], [pos[i, 0]], r[1], [pos[i, 1]], r[2], [pos[i, 2]], size[i]]))
        trees = [tpos[j] for j in tcells.get(key, [])]
        counts = [len(blocks[0]), len(blocks[1]), len(blocks[2]), len(blocks[3]), len(coll), len(trees)]
        head = b"SNB1" + struct.pack("<7I", *counts, 0)
        body = b"".join(np.array(blocks[k], dtype="<f4").tobytes() for k in (0, 1, 2, 3))
        body += np.array(coll, dtype="<f4").tobytes() + np.array(trees, dtype="<f4").tobytes()
        name = "cell_%d_%d.bin" % key
        with open(os.path.join(out, name), "wb") as f:
            f.write(head + body)
        index["cells"]["%d_%d" % key] = counts
        total += sum(counts[:4])
    xs = [k[0] for k in index["cells"] and [tuple(map(int, c.split("_"))) for c in index["cells"]]]
    zs = [tuple(map(int, c.split("_")))[1] for c in index["cells"]]
    index["bounds_cells"] = [min(xs), min(zs), max(xs), max(zs)]
    json.dump(index, open(os.path.join(out, "index.json"), "w"))
    print("cells", len(index["cells"]), "instances", total, "bounds(cells)", index["bounds_cells"])

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
