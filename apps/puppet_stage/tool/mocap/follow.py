"""One person's track out of a track with several poses per frame.

  python -I follow.py RAW.npz OUT.npz --at SECONDS --x PIXELS [--gate 0.35]

track.py's poses come in no fixed order, and in a crowded picture pose 0
hops from one person to another.  This starts from the pose whose hips are
nearest --x at --at and follows it frame by frame, forwards and backwards:
each frame takes the pose whose torso is nearest the last one, if it is
within --gate body heights (else the frame has no pose; after a gap the
person is picked up again near where they were last seen, the gate growing
with the gap up to 3 times).  Every frame of RAW stays in OUT.
"""
import argparse
import numpy as np

ap = argparse.ArgumentParser()
ap.add_argument('raw'); ap.add_argument('out')
ap.add_argument('--at', type=float, required=True)
ap.add_argument('--x', type=float, required=True)
ap.add_argument('--gate', type=float, default=0.35)
ap.add_argument('--start', type=float, default=0)
ap.add_argument('--end', type=float, default=1e9)
a = ap.parse_args()
d = np.load(a.raw); img, world, vis = d['img'], d['world'], d['vis']; fps = float(d['fps'])
N, P = img.shape[:2]
torso = np.nanmean(img[:, :, [11, 12, 23, 24], :2], axis=2)           # [N, P, 2]
size = np.nanmax(img[:, :, :, 1], axis=2) - np.nanmin(img[:, :, :, 1], axis=2)
pick = np.full(N, -1)
f0 = int(round(a.at * fps))
hip = np.nanmean(img[f0, :, [23, 24], 0], axis=0)
pick[f0] = int(np.nanargmin(np.abs(hip - a.x)))
lo, hi = max(0, int(a.start * fps)), min(N - 1, int(a.end * fps))
for step, stop in ((1, hi + 1), (-1, lo - 1)):
    last = torso[f0, pick[f0]].copy(); h = size[f0, pick[f0]]; gap = 0
    for f in range(f0 + step, stop, step):
        dist = np.hypot(*(torso[f] - last).T)
        if np.all(np.isnan(dist)): gap += 1; continue
        p = int(np.nanargmin(dist))
        if dist[p] > a.gate * h * min(3.0, 1 + gap / 5): gap += 1; continue
        pick[f] = p; last = torso[f, p].copy(); gap = 0
        if not np.isnan(size[f, p]): h = 0.9 * h + 0.1 * size[f, p]
I = np.full((N, 1, 33, 3), np.nan); W = np.full((N, 1, 33, 3), np.nan); V = np.zeros((N, 1, 33))
ok = pick >= 0; idx = np.arange(N)[ok]
I[ok, 0] = img[idx, pick[ok]]; W[ok, 0] = world[idx, pick[ok]]; V[ok, 0] = vis[idx, pick[ok]]
np.savez_compressed(a.out, img=I, world=W, vis=V, count=ok.astype(int), fps=d['fps'], size=d['size'])
print('frames', N, 'followed', int(ok.sum()), 'of', hi - lo + 1, 'in range')
