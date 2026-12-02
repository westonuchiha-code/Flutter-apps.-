"""Step 4: side-by-side sheets, the reference dancer over the puppet.

  python -I compare.py CYCLES.json RENDER_DIR OUT_DIR

For every step in cycles.json (written by the retarget tool) takes one cycle
of the reference at full frame rate (cropped to the dancer) and the puppet's
<name>_cycle.png strip (tool/juno_clips_test.dart, SET=dances) and stacks them.
"""
import json, os, sys, glob
import numpy as np, cv2
cyc = json.load(open(sys.argv[1])); base = os.path.dirname(os.path.abspath(sys.argv[1]))
rdir, out = sys.argv[2], sys.argv[3]; os.makedirs(out, exist_ok=True)
only = sys.argv[4].split(',') if len(sys.argv) > 4 else None
REVIEW = os.environ.get('REVIEW')
CELL, COLS, STEP = (170, 12, 2) if REVIEW else (230, 10, 1)
caps = {}
for sid, c in cyc.items():
    if only and sid not in only: continue
    strips = glob.glob(os.path.join(rdir, f'd*_{sid}_cycle.png'))
    if not strips: continue
    strip = cv2.imread(strips[0]); n = c['frames']; sz = strip.shape[0]
    cap = caps.setdefault(c['video'], cv2.VideoCapture(os.path.join(base, c['video'])))
    H = int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT)); W = int(cap.get(cv2.CAP_PROP_FRAME_WIDTH))
    f0 = int(round(c['start'] * c['fps']))
    box = c.get('box')
    refs = []
    for i in range(n):
        cap.set(cv2.CAP_PROP_POS_FRAMES, f0 + i); ok, fr = cap.read()
        if not ok: fr = np.zeros((H, W, 3), np.uint8)
        if box: x0, y0, x1, y1 = box
        else:
            x0, x1 = c['crop']; y0, y1 = 0, H
        pad = np.zeros((H * 3, W * 3, 3), np.uint8); pad[H:2 * H, W:2 * W] = fr
        fr = pad[y0 + H:y1 + H, x0 + W:x1 + W]
        s = CELL / max(fr.shape[:2]); fr = cv2.resize(fr, None, fx=s, fy=s, interpolation=cv2.INTER_AREA)
        cell = np.zeros((CELL, CELL, 3), np.uint8)
        oy = (CELL - fr.shape[0]) // 2; ox = (CELL - fr.shape[1]) // 2
        cell[oy:oy + fr.shape[0], ox:ox + fr.shape[1]] = fr
        refs.append(cell)
    juno = [cv2.resize(strip[:, i * sz:(i + 1) * sz], (CELL, CELL), interpolation=cv2.INTER_AREA) for i in range(n)]
    refs, juno = refs[::STEP], juno[::STEP]; n = len(refs)
    rows = []
    for r in range(0, n, COLS):
        for src in (refs, juno):
            row = src[r:r + COLS]; row += [np.zeros((CELL, CELL, 3), np.uint8)] * (COLS - len(row))
            rows.append(np.hstack(row))
    img = np.vstack(rows)
    cv2.putText(img, f"{sid}: {c['start']:.2f}s + {c['period']:.2f}s, {n} frames", (6, 16), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (0, 255, 255), 1)
    cv2.imwrite(os.path.join(out, os.path.basename(strips[0]).replace('_cycle.png', '_review.jpg' if REVIEW else '_compare.jpg')), img)
    print(sid, n)
