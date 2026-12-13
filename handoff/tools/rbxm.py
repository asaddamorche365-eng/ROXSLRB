import struct, sys, lz4.block, collections

def rd_chunks(data):
    assert data[:8] == b'<roblox!'
    ncls, ninst = struct.unpack_from('<ii', data, 16)
    pos = 32
    chunks = []
    while pos < len(data):
        name = data[pos:pos+4]; clen, ulen = struct.unpack_from('<II', data, pos+4); pos += 16
        if clen == 0:
            body = data[pos:pos+ulen]; pos += ulen
        else:
            body = lz4.block.decompress(data[pos:pos+clen], uncompressed_size=ulen); pos += clen
        chunks.append((name, body))
        if name == b'END\x00': break
    return ncls, ninst, chunks

def unint(vals):  # roblox zigzag
    return [(v >> 1) ^ -(v & 1) for v in vals]

def read_interleaved(body, pos, count, size):
    out = []
    for i in range(count):
        v = 0
        for b in range(size):
            v = (v << 8) | body[pos + b*count + i]
        out.append(v)
    return out, pos + count*size

def f32_roblox(u):
    u = ((u << 31) | (u >> 1)) & 0xffffffff
    return struct.unpack('<f', struct.pack('<I', u))[0]

def parse(path):
    data = open(path,'rb').read()
    ncls, ninst, chunks = rd_chunks(data)
    classes = {}  # id -> (name, [instance ids])
    props = collections.defaultdict(dict)  # inst id -> {prop: val}
    parents = {}
    for name, b in chunks:
        if name == b'INST':
            cid, = struct.unpack_from('<i', b, 0)
            ln, = struct.unpack_from('<I', b, 4)
            cname = b[8:8+ln].decode()
            p = 8+ln
            hasserv = b[p]; p += 1
            cnt, = struct.unpack_from('<I', b, p); p += 4
            vals, p = read_interleaved(b, p, cnt, 4)
            ids = []; acc = 0
            for v in unint(vals): acc += v; ids.append(acc)
            classes[cid] = (cname, ids)
        elif name == b'PRNT':
            p = 1
            cnt, = struct.unpack_from('<I', b, p); p += 4
            c, p = read_interleaved(b, p, cnt, 4)
            pr, p = read_interleaved(b, p, cnt, 4)
            acc = 0; cids = []
            for v in unint(c): acc += v; cids.append(acc)
            acc = 0; pids = []
            for v in unint(pr): acc += v; pids.append(acc)
            for a, bb in zip(cids, pids): parents[a] = bb
        elif name == b'PROP':
            cid, = struct.unpack_from('<i', b, 0)
            ln, = struct.unpack_from('<I', b, 4)
            pname = b[8:8+ln].decode(); p = 8+ln
            t = b[p]; p += 1
            cname, ids = classes[cid]; n = len(ids)
            vals = None
            try:
                if t == 1:  # string
                    vals = []
                    for i in range(n):
                        l, = struct.unpack_from('<I', b, p); p += 4
                        vals.append(b[p:p+l]); p += l
                elif t == 2:
                    vals = [bool(x) for x in b[p:p+n]]
                elif t == 3:
                    v, p = read_interleaved(b, p, n, 4); vals = unint(v)
                elif t == 4:
                    v, p = read_interleaved(b, p, n, 4); vals = [f32_roblox(x) for x in v]
                elif t == 5:
                    vals = list(struct.unpack_from('<%dd' % n, b, p)); p += 8*n
                elif t == 7:  # UDim2
                    pass
                elif t == 12:  # Color3
                    pass
                elif t == 14:  # Vector3
                    xs, p = read_interleaved(b, p, n, 4); ys, p = read_interleaved(b, p, n, 4); zs, p = read_interleaved(b, p, n, 4)
                    vals = [(f32_roblox(x), f32_roblox(y), f32_roblox(z)) for x, y, z in zip(xs, ys, zs)]
                elif t == 15:  # CFrame
                    vals = []
                    rots = []
                    for i in range(n):
                        rid = b[p]; p += 1
                        if rid == 0:
                            m = struct.unpack_from('<9f', b, p); p += 36
                        else:
                            m = ('id', rid)
                        rots.append(m)
                    xs, p = read_interleaved(b, p, n, 4); ys, p = read_interleaved(b, p, n, 4); zs, p = read_interleaved(b, p, n, 4)
                    vals = [(rots[i], (f32_roblox(xs[i]), f32_roblox(ys[i]), f32_roblox(zs[i]))) for i in range(n)]
                elif t == 18:  # Color3uint8? (BrickColor is 0x0B =11)
                    pass
                elif t == 11:  # BrickColor
                    v, p = read_interleaved(b, p, n, 4); vals = v
                elif t == 16 or t == 19 or t == 21:
                    pass
                elif t == 25: # Color3uint8 pre
                    pass
                elif t == 26:
                    pass
                elif t == 0x1a:
                    pass
                elif t == 0x1c:
                    pass
                elif t == 0x1e:
                    pass
                if t == 0x1b or t == 27:
                    pass
            except Exception as e:
                vals = None
            if t == 0x1a or t == 26:
                pass
            if t == 0x1b: pass
            if t == 0x1c: pass
            if t == 0x1a: pass
            if t == 0x0c or t == 12:
                pass
            if vals is None and t in (0x1a,):
                pass
            # Color3uint8 = 0x1a? handle via generic fallback below
            if vals is None and t == 0x1a:
                pass
            if vals is None and t == 0x1b:
                pass
            if vals is None and t == 0x19:
                pass
            if vals is None and t == 0x1c:
                pass
            if vals is None and t == 0x1d:
                pass
            if vals is None and t == 0x1e:
                pass
            if vals is None and t == 0x1f:
                pass
            if vals is None and t == 0x20:
                pass
            if vals is None and t == 0x21:
                pass
            if vals is not None:
                for i, iid in enumerate(ids):
                    props[iid][pname] = vals[i]
            else:
                for iid in ids:
                    props[iid].setdefault('_t_'+pname, t)
    return classes, props, parents

if __name__ == '__main__':
    classes, props, parents = parse(sys.argv[1])
    cnt = collections.Counter()
    for cid, (n, ids) in classes.items(): cnt[n] += len(ids)
    print(cnt.most_common())
    allp = collections.Counter()
    for iid, d in props.items():
        for k in d: allp[k] += 1
    print(allp.most_common(60))
