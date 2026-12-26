"""Legge la posa di una persona da un video e ne salva i punti 3D, come riferimento per un'animazione del PG.

pip install mediapipe opencv-python-headless
python tools/pose_from_video.py <video> <uscita.json> <pose_landmarker_heavy.task> [foglio.jpg]

Il modello .task si scarica da https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_heavy/float16/latest/pose_landmarker_heavy.task
Uscita: per ogni fotogramma letto (uno su due) t in secondi e 33 punti [x, y, z, visibilita'] in metri dal centro del bacino,
x = destra dell'immagine, y = in giu', z = lontano dalla camera; w nullo se la persona non si vede. Il foglio mostra lo scheletro sul video.

Cosa ne esce davvero (prova del 2026-12-26): braccia e tempi buoni; gambe da correggere a mano, sbagliate del tutto quando puntano
verso la camera; piedi che non stanno fermi. Video col telefono fermo e corpo intero, meglio se ripreso anche di lato.
I video di persone non vanno nel repo.
"""
import json
import sys

import cv2
import mediapipe as mp
import numpy as np
from mediapipe.tasks import python as tasks
from mediapipe.tasks.python import vision

video, out, model = sys.argv[1:4]
sheet = sys.argv[4] if len(sys.argv) > 4 else ""
LIMBS = [(11, 12), (11, 23), (12, 24), (23, 24), (11, 13), (13, 15), (12, 14), (14, 16), (23, 25), (25, 27), (24, 26), (26, 28), (27, 31), (28, 32)]
finder = vision.PoseLandmarker.create_from_options(vision.PoseLandmarkerOptions(
    base_options=tasks.BaseOptions(model_asset_path=model), running_mode=vision.RunningMode.VIDEO,
    min_pose_detection_confidence=.3, min_tracking_confidence=.3))
cap = cv2.VideoCapture(video)
rows, tiles, count, last = [], [], 0, -1
while True:
    ms = cap.get(cv2.CAP_PROP_POS_MSEC)
    ok, frame = cap.read()
    if not ok:
        break
    count += 1
    if count % 2:
        continue
    frame = cv2.resize(frame, None, fx=.5, fy=.5)
    last = max(int(ms), last + 1)
    found = finder.detect_for_video(mp.Image(image_format=mp.ImageFormat.SRGB, data=cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)), last)
    row = dict(t=ms / 1000, w=None)
    if found.pose_landmarks:
        row["w"] = [[p.x, p.y, p.z, p.visibility] for p in found.pose_world_landmarks[0]]
        h, w = frame.shape[:2]
        px = [(int(p.x * w), int(p.y * h)) for p in found.pose_landmarks[0]]
        for a, b in LIMBS:
            cv2.line(frame, px[a], px[b], (0, 255, 255) if a % 2 else (255, 128, 0), 3)
    rows.append(row)
    if sheet and count % 12 == 0:
        cv2.putText(frame, "%.2f" % row["t"], (5, 40), 0, 1.2, (0, 255, 0), 2)
        tiles.append(cv2.resize(frame, (int(400 * frame.shape[1] / frame.shape[0]), 400)))
finder.close()
json.dump(rows, open(out, "w"))
if tiles:
    while len(tiles) % 10:
        tiles.append(np.zeros_like(tiles[0]))
    cv2.imwrite(sheet, np.vstack([np.hstack(tiles[k:k + 10]) for k in range(0, len(tiles), 10)]))
print(len(rows), "fotogrammi,", sum(r["w"] is None for r in rows), "senza persona")
