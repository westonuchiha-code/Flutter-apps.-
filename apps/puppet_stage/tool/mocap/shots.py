"""Lists the shots of a tracked video (cuts from jumps in the tracks) with
who is in them full-body: python -I shots.py raw.npz"""
import numpy as np, sys
d = np.load(sys.argv[1]); img = d['img']; vis = d['vis']; fps = float(d['fps']); W, H = d['size']
N = len(img)
hip = np.nanmean(img[:, :, [23, 24], 0], axis=2)          # [N, P]
order = np.argsort(np.where(np.isnan(hip), 1e9, hip), axis=1)
img = np.take_along_axis(img, order[:, :, None, None], axis=1); vis = np.take_along_axis(vis, order[:, :, None], axis=1)
hip = np.take_along_axis(hip, order, axis=1)
top = np.nanmin(img[:, :, :, 1], axis=2); bot = np.nanmax(img[:, :, :, 1], axis=2); height = bot - top
cuts = [0]
for f in range(1, N):
    a, b = img[f - 1, 0, :, :2], img[f, 0, :, :2]
    if np.isnan(a).any() != np.isnan(b).any() or (not np.isnan(a).any() and np.abs(a - b).mean() > 0.04 * W):
        cuts.append(f)
cuts.append(N)
for a, b in zip(cuts[:-1], cuts[1:]):
    if b - a < fps * 1.5: continue
    row = f'{a / fps:7.2f}-{b / fps:7.2f}'
    for p in range(img.shape[1]):
        ok = ~np.isnan(hip[a:b, p])
        if ok.mean() < 0.8: row += '   -'; continue
        hgt = np.nanmedian(height[a:b, p]); feet = np.nanmean(vis[a:b, p, 27:33]); full = bot[a:b, p][ok].max() < H * 0.99 and feet > 0.6
        v = np.nanmean(np.abs(np.diff(img[a:b, p, :, :2], axis=0))) / max(hgt, 1) * 100
        row += f'   x{np.nanmedian(hip[a:b, p]):4.0f} h{hgt:4.0f} feet{feet:.2f} move{v:4.1f} {"FULL" if full else "part"}'
    print(row)
