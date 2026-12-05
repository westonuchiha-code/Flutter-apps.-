"""Packs a raw track (track.py's .npz) small enough to keep, and back.

  python -I pack.py pack RAW.npz PACKED.npz
  python -I pack.py unpack PACKED.npz RAW.npz

Packed: world landmarks in mm, picture landmarks in 1/5 pixel, visibility
in 1/100, all as whole numbers and as differences from the frame before
(they compress well); frames without a pose are marked in `have`. The
loss (under 1 mm, 0.2 px) is far below the tracker's own noise.
"""
import sys
import numpy as np

mode, src, dst = sys.argv[1:4]
d = np.load(src)
if mode == 'pack':
    img, world, vis = d['img'], d['world'], d['vis']
    have = ~np.isnan(world).any(axis=(2, 3))

    def q(x, k):
        v = np.rint(np.nan_to_num(x) * k).astype(np.int64)
        # Frames without a pose repeat the last one, so they cost nothing.
        for p in range(v.shape[1]):
            last = np.zeros_like(v[0, p])
            for f in range(len(v)):
                if have[f, p]: last = v[f, p]
                else: v[f, p] = last
        return np.diff(v, axis=0, prepend=0).astype(np.int32)

    np.savez_compressed(dst, world=q(world, 1000), img=q(img, 5),
                        vis=np.rint(vis * 100).astype(np.uint8), have=np.packbits(have),
                        shape=np.array(have.shape), count=d['count'].astype(np.uint8),
                        fps=d['fps'], size=d['size'])
else:
    n, p = d['shape']
    have = np.unpackbits(d['have'])[:n * p].reshape(n, p).astype(bool)

    def u(x, k):
        v = np.cumsum(x.astype(np.int64), axis=0) / k
        v[~have] = np.nan
        return v

    np.savez_compressed(dst, world=u(d['world'], 1000), img=u(d['img'], 5),
                        vis=d['vis'] / 100.0, count=d['count'].astype(np.int64),
                        fps=d['fps'], size=d['size'])
