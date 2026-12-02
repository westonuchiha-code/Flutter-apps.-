"""Step 1: pose landmarks for every frame of a video.

  python -I track.py VIDEO OUT.npz [--model pose_landmarker_heavy.task] [--poses 2]

Writes, per frame, up to N poses: image landmarks (x, y in pixels, z relative),
world landmarks (metres, hip-centred), visibility.  Raw: no identity yet.
"""
import argparse, sys, time
import numpy as np, cv2, mediapipe as mp

ap = argparse.ArgumentParser()
ap.add_argument('video'); ap.add_argument('out')
ap.add_argument('--model', default='pose_landmarker_heavy.task')
ap.add_argument('--poses', type=int, default=2)
ap.add_argument('--crop', default='', help='x0,x1: only this strip of the picture (one dancer)')
ap.add_argument('--start', type=float, default=0)
ap.add_argument('--end', type=float, default=1e9)
ap.add_argument('--scale', type=float, default=1, help='enlarge small pictures first')
ap.add_argument('--mode', default='video', choices=['video', 'image'])
a = ap.parse_args()

V = mp.tasks.vision
opts = V.PoseLandmarkerOptions(
    base_options=mp.tasks.BaseOptions(model_asset_path=a.model),
    running_mode=V.RunningMode.VIDEO if a.mode == 'video' else V.RunningMode.IMAGE,
    num_poses=a.poses, min_pose_detection_confidence=0.4,
    min_pose_presence_confidence=0.4, min_tracking_confidence=0.4)
lm = V.PoseLandmarker.create_from_options(opts)
cap = cv2.VideoCapture(a.video)
fps = cap.get(cv2.CAP_PROP_FPS)
W = int(cap.get(cv2.CAP_PROP_FRAME_WIDTH)); H = int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT))
img, world, vis, count = [], [], [], []
i = 0; t0 = time.time()
while True:
    ok, f = cap.read()
    if not ok: break
    if i < int(a.start * fps) or i > int(a.end * fps):
        # Outside the range asked for: a frame without poses.
        img.append(np.full((a.poses, 33, 3), np.nan)); world.append(np.full((a.poses, 33, 3), np.nan))
        vis.append(np.zeros((a.poses, 33))); count.append(0); i += 1
        continue
    if a.crop:
        x0, x1 = [int(v) for v in a.crop.split(',')]
        f = np.ascontiguousarray(f[:, x0:x1]); W = x1 - x0
    else:
        x0 = 0
    if a.scale != 1:
        f = cv2.resize(f, None, fx=a.scale, fy=a.scale, interpolation=cv2.INTER_CUBIC)
    m = mp.Image(image_format=mp.ImageFormat.SRGB, data=cv2.cvtColor(f, cv2.COLOR_BGR2RGB))
    r = lm.detect_for_video(m, int(round(i * 1000 / fps))) if a.mode == 'video' else lm.detect(m)
    I = np.full((a.poses, 33, 3), np.nan); Wd = np.full((a.poses, 33, 3), np.nan); Vv = np.zeros((a.poses, 33))
    for p in range(len(r.pose_landmarks)):
        I[p] = [[l.x * W + x0, l.y * H, l.z * W] for l in r.pose_landmarks[p]]
        Wd[p] = [[l.x, l.y, l.z] for l in r.pose_world_landmarks[p]]
        Vv[p] = [l.visibility for l in r.pose_landmarks[p]]
    img.append(I); world.append(Wd); vis.append(Vv); count.append(len(r.pose_landmarks))
    i += 1
    if i % 100 == 0: print(i, f'{time.time()-t0:.0f}s', file=sys.stderr, flush=True)
np.savez_compressed(a.out, img=np.array(img), world=np.array(world), vis=np.array(vis),
                    count=np.array(count), fps=fps, size=np.array([W, H]))
print('frames', i, 'fps', fps)
