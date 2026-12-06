"""Step 2: clean the raw tracks and cut them into steps.

  python -I prep.py STEPS.json OUTDIR [--sheets]

Reads the tracks named in STEPS.json (track.py --crop, one per dancer: that
is the dancers' identity), drops frames where the track left its dancer, fills gaps, smooths
(One-Euro run both ways: no lag, snaps kept) and writes OUTDIR/<file>.json per
step and dancer: 3D world landmarks in the puppet's axes (x: her left, y: up,
z: the way she faces; metres, middle of the hips at 0), picture landmarks
(pixels) and visibility.  --sheets draws the skeleton over frames to look at.
"""
import argparse, json, os, sys
import numpy as np, cv2

ap = argparse.ArgumentParser()
ap.add_argument('steps'); ap.add_argument('out')
ap.add_argument('--sheets', action='store_true')
ap.add_argument('--margin', type=float, default=0.0)
a = ap.parse_args()
cfg = json.load(open(a.steps)); base = os.path.dirname(os.path.abspath(a.steps))
os.makedirs(a.out, exist_ok=True)


def one_euro(x, fps, mincut, beta, dcut=1.5):
    def alpha(c): r = 2 * np.pi * c / fps; return r / (r + 1)
    def run(x):
        y = np.empty_like(x); y[0] = x[0]; dx = np.zeros_like(x[0])
        for i in range(1, len(x)):
            d = (x[i] - y[i - 1]) * fps
            dx = dx + alpha(dcut) * (d - dx)
            al = alpha(mincut + beta * np.abs(dx))
            y[i] = y[i - 1] + al * (x[i] - y[i - 1])
        return y
    return 0.5 * (run(x) + run(x[::-1])[::-1])


def fill(x, bad):
    """Linear interpolation over the bad frames."""
    idx = np.arange(len(x)); good = ~bad
    if good.sum() < 2: return x
    flat = x.reshape(len(x), -1).copy()
    for k in range(flat.shape[1]):
        flat[bad, k] = np.interp(idx[bad], idx[good], flat[good, k])
    return flat.reshape(x.shape)


PAIRS = [(1, 4), (2, 5), (3, 6), (7, 8), (9, 10), (11, 12), (13, 14), (15, 16), (17, 18),
         (19, 20), (21, 22), (23, 24), (25, 26), (27, 28), (29, 30), (31, 32)]


def side_bias(w):
    """How far each landmark's mean sits from a left-right even body."""
    m = np.nanmean(w, axis=0); b = np.zeros_like(m); M = np.array([-1.0, 1.0, 1.0])
    b[0] = m[0] * np.array([1.0, 0.0, 0.0])
    for l, r in PAIRS:
        sym = (m[l] + m[r] * M) / 2; b[l] = m[l] - sym; b[r] = m[r] - sym * M
    return b


# The tracker's 3D landmarks lean to one side (the left shoulder and knee a
# few cm lower than the right, in every video and dancer).  "bias":
# "estimate" measures that over a long stretch of varied dancing ("biasRange",
# seconds) and saves it as bias.json; a path uses one measured before.
bias = np.zeros((33, 3))
if cfg.get('bias') == 'estimate':
    t0, t1 = cfg.get('biasRange', [0, 1e9]); parts = []
    for name in cfg.get('biasTracks', list(cfg['tracks'])):
        d = np.load(os.path.join(base, cfg['tracks'][name]['file'])); f = float(d['fps'])
        parts.append(side_bias(d['world'][int(t0 * f):int(min(t1 * f, len(d['world']))), 0]))
    bias = np.mean(parts, axis=0)
    json.dump(np.round(bias, 4).tolist(), open(os.path.join(base, 'bias.json'), 'w'))
elif cfg.get('bias'):
    bias = np.array(json.load(open(os.path.join(base, cfg['bias']))))

tracks = {}
vid = cv2.VideoCapture(os.path.join(base, cfg['video']))
# Without the video (only the kept tracks): its size from steps.json.
size = [int(vid.get(cv2.CAP_PROP_FRAME_WIDTH)), int(vid.get(cv2.CAP_PROP_FRAME_HEIGHT))]
if not size[0]: size = cfg['size']
mincut, beta = cfg.get('smooth', [2.2, 5.0])
for name, tr in cfg['tracks'].items():
    d = np.load(os.path.join(base, tr['file']))
    fps = float(d['fps'])
    img = d['img'][:, 0]; world = d['world'][:, 0] - bias; vis = d['vis'][:, 0]
    hip = img[:, [23, 24], 0].mean(axis=1)
    bad = np.isnan(hip)
    # The track belongs to this dancer while its hips stay in its strip.
    if 'x' in tr: bad |= (hip < tr['x'][0]) | (hip > tr['x'][1])
    # A jump of the whole body between frames is a cut or a lost track.
    step = np.abs(np.diff(np.nan_to_num(img[:, :, :2], nan=-999), axis=0)).mean(axis=(1, 2))
    # ("jump": that step as a part of the picture's width; "jumpPad": how
    # many frames either side go with it.  Very fast dancing needs a
    # higher step and no padding, or half its frames are thrown away.)
    jump = np.zeros(len(hip), bool); jump[1:] = step > cfg.get('jump', 0.035) * size[0]
    pad = int(cfg.get('jumpPad', 2))
    for k in range(-pad, pad + 1):
        if k: bad |= np.roll(jump, k)
    # A frame after a gap is fine itself: only its step from the gap was big.
    bad |= jump & ~np.roll(np.isnan(hip), 1) if pad == 0 else jump
    print(name, 'frames', len(hip), 'bad', int(bad.sum()), file=sys.stderr)
    img = fill(np.nan_to_num(img), bad); world = fill(np.nan_to_num(world), bad)
    # World: x right, y down, z away -> puppet: x left of her, y up, z facing.
    world = world * np.array([1.0, -1.0, -1.0])
    world_s = one_euro(world, fps, mincut, beta)
    img_s = one_euro(img, fps, mincut, beta * 0.004 * 1080 / size[0])
    tracks[name] = dict(img=img_s, world=world_s, vis=vis, bad=bad, raw=world)

EDGES = [(11, 12), (11, 13), (13, 15), (12, 14), (14, 16), (11, 23), (12, 24), (23, 24),
         (23, 25), (25, 27), (24, 26), (26, 28), (27, 29), (29, 31), (27, 31), (28, 30),
         (30, 32), (28, 32), (0, 7), (0, 8), (15, 19), (16, 20)]


def draw(frame, pts, bad):
    for i, j in EDGES:
        left = i % 2 == 1 and j % 2 == 1
        right = i % 2 == 0 and j % 2 == 0 and i > 0
        col = (0, 0, 255) if bad else (0, 255, 0) if left else (255, 128, 0) if right else (255, 255, 255)
        cv2.line(frame, tuple(int(v) for v in pts[i, :2]), tuple(int(v) for v in pts[j, :2]), col, max(1, frame.shape[0] // 360))
    for p in pts[[0, 11, 12, 13, 14, 15, 16, 23, 24, 25, 26, 27, 28, 31, 32]]:
        cv2.circle(frame, (int(p[0]), int(p[1])), max(1, frame.shape[0] // 216), (0, 255, 255), -1)


cap = vid
for st in cfg['steps']:
    f0 = max(0, int(round((st['start'] - a.margin) * fps))); f1 = int(round((st['end'] + a.margin) * fps))
    for name, t in tracks.items():
        if 'dancers' in st and name not in st['dancers']: continue
        f1c = min(f1, len(t['img']))
        # The landmarks are in the camera's axes: a camera looking down on
        # the dancers tips everything forward.  On average a dancer stands
        # upright, so the middle lean of ankles -> shoulders is the camera's.
        w = t['world'][f0:f1c]; ok = ~t['bad'][f0:f1c]
        up = (w[ok, 11] + w[ok, 12]) / 2 - (w[ok, 27] + w[ok, 28]) / 2
        tilt = float(np.median(np.arctan2(up[:, 2], up[:, 1]))) if len(up) else 0.0
        tilt = st.get('cameraPitch', cfg.get('cameraPitch', np.degrees(tilt))) * np.pi / 180
        c, s_ = np.cos(tilt), np.sin(tilt)
        w = np.stack([w[..., 0], w[..., 1] * c + w[..., 2] * s_, -w[..., 1] * s_ + w[..., 2] * c], axis=-1)
        print(f"{st['id']} {name}: camera pitch {np.degrees(tilt):.1f} deg", file=sys.stderr)
        out = dict(id=st['id'], label=st['label'], dancer=name, fps=fps, firstFrame=f0,
                   start=f0 / fps, size=size,
                   lost=[bool(b) for b in t['bad'][f0:f1c]],
                   world=np.round(w, 4).tolist(), cameraPitch=round(float(np.degrees(tilt)), 1),
                   image=np.round(t['img'][f0:f1c, :, :2], 1).tolist(),
                   visibility=np.round(t['vis'][f0:f1c], 2).tolist())
        json.dump(out, open(os.path.join(a.out, f"{st['file']}_{name}.json"), 'w'), separators=(',', ':'))
    if a.sheets:
        n = 24; cells = []
        for k in range(n):
            f = f0 + (f1 - f0) * k // n
            cap.set(cv2.CAP_PROP_POS_FRAMES, f); ok, fr = cap.read()
            if not ok: fr = np.zeros((int(size[1]), int(size[0]), 3), np.uint8)
            for name, t in tracks.items():
                if 'dancers' in st and name not in st['dancers']: continue
                if f < len(t['img']): draw(fr, t['img'][f], t['bad'][f])
            y0, y1 = cfg.get('sheetRows', [0, size[1]])
            cv2.putText(fr, f'{f / fps:.2f}', (10, int(y0 + 0.08 * size[1])), cv2.FONT_HERSHEY_SIMPLEX, size[1] / 500, (255, 255, 255), max(1, size[1] // 250))
            cells.append(cv2.resize(fr[y0:y1], (360, 360 * (y1 - y0) // size[0])))
        rows = [np.hstack(cells[r * 6:(r + 1) * 6]) for r in range(4)]
        cv2.imwrite(os.path.join(a.out, f"{st['file']}_track.jpg"), np.vstack(rows))
