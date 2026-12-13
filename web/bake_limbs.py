#!/usr/bin/env python3
"""Bakes R15-style limbs (upper arm, forearm, hand, thigh, shin, shoe) from a reference GLB
into web/limbs_data.js  (window.LIMB_DATA), already scaled to the blocky avatar's size.

    python3 web/bake_limbs.py roblox_-_roblox.glb web/limbs_data.js

Every segment is straightened (the reference stands in an A-pose), centred on its limb axis and
stored relative to its own joint, so the game can bend elbows/knees by rotating a joint group.
"""
import sys, json, base64, struct
import numpy as np
sys.path.insert(0, __import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from glbparts import parts

SRC, OUT = sys.argv[1], sys.argv[2]
R = parts(SRC)
def rz(a): c, s = np.cos(a), np.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
def rx(a): c, s = np.cos(a), np.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def ry(a): c, s = np.cos(a), np.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def rot(rzd=0, rxd=0, ryd=0): return ry(np.radians(ryd)) @ rx(np.radians(rxd)) @ rz(np.radians(rzd))

# scale per limb: xz = thickness, y = length (game units per reference unit)
SA_XZ, SA_Y = 3.3, 2.9      # arms
SL_XZ, SL_Y = 3.6, 3.06     # legs
Y_SH, Y_EL, Y_WR = 1.137, 0.90, 0.71        # reference heights of shoulder / elbow / wrist joints
Y_HIP, Y_KN, Y_AN = 0.62, 0.31, 0.14        # hip / knee / ankle
HAND_Z = float(sys.argv[3]) if len(sys.argv) > 3 else 0.35  # how much of the hand's forward offset to keep

def seg(name, rotation, sxz, sy, joint_y, z0, keep_z=0.0):
    W = R[name]['W']; idx = R[name]['idx']
    lo, hi = W.min(0), W.max(0); c = (lo + hi) / 2
    P = (W - c) @ rotation.T
    zc = c[2] - z0
    P[:, 0] = P[:, 0] * sxz
    P[:, 2] = (P[:, 2] + zc * keep_z) * sxz
    P[:, 1] = (P[:, 1] + c[1] - joint_y) * sy
    return P, idx

def enc(P, idx):
    q = np.round(P * 4000).astype(np.int16)
    assert np.abs(P).max() * 4000 < 32000
    return {'p': base64.b64encode(q.tobytes()).decode(),
            'i': base64.b64encode(idx.astype(np.uint16).tobytes()).decode(), 'n': int(len(P))}

up = R['Arm_Left_Upper_Player1Mtl_0']['W']; zA = (up[:, 2].min() + up[:, 2].max()) / 2
ul = R['Leg_Left._Upper_Player1Mtl_0']['W']; zL = (ul[:, 2].min() + ul[:, 2].max()) / 2
data = {}
data['aU'] = enc(*seg('Arm_Left_Upper_Player1Mtl_0', rot(-24, -8), SA_XZ, SA_Y, Y_SH, zA, 1.0))
data['aL'] = enc(*seg('Arm_Left_Lower_Player1Mtl_0', rot(-16, 24), SA_XZ, SA_Y, Y_EL, zA, 0.0))
data['aH'] = enc(*seg('Arm_Left_Hand_Player1Mtl_0', rot(16, 20, -75), SA_XZ, SA_Y, Y_WR, zA, HAND_Z))
data['lU'] = enc(*seg('Leg_Left._Upper_Player1Mtl_0', rot(), SL_XZ, SL_Y, Y_HIP, zL, 1.0))
data['lL'] = enc(*seg('Leg_Left_Lower_Player1Mtl_0', rot(), SL_XZ, SL_Y, Y_KN, zL, 1.0))
data['lF'] = enc(*seg('Leg_Left_Foot_Player1Mtl_0', rot(), SL_XZ, SL_Y, Y_AN, zL, 1.0))
# joint heights relative to the parent segment's origin (game units)
data['J'] = {'elbow': round((Y_EL - Y_SH) * SA_Y, 4), 'wrist': round((Y_WR - Y_EL) * SA_Y, 4),
             'knee': round((Y_KN - Y_HIP) * SL_Y, 4), 'ankle': round((Y_AN - Y_KN) * SL_Y, 4)}
open(OUT, 'w').write('window.LIMB_DATA=' + json.dumps(data, separators=(',', ':')) + ';\n')
print('baked', OUT, round(len(json.dumps(data)) / 1024), 'KB', data['J'])
