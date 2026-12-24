"""
Layanan pengenalan wajah APTIVA (dipanggil oleh Laravel, bukan oleh Flutter).

Jalankan:  uvicorn main:app --host 127.0.0.1 --port 8001
"""
import io
import json
import os

import numpy as np
from deepface import DeepFace
from fastapi import FastAPI, File, Form, HTTPException, UploadFile
from PIL import Image, ImageOps

MODEL = os.getenv("FACE_MODEL", "Facenet512")
DETECTOR = os.getenv("FACE_DETECTOR", "retinaface")  
MAX_SIDE = int(os.getenv("FACE_MAX_SIDE", "1024"))  
THRESHOLD = float(os.getenv("FACE_THRESHOLD", "0.30"))  
ANTI_SPOOF = os.getenv("FACE_ANTI_SPOOF", "0") == "1"   

app = FastAPI(title="APTIVA Face Service")


@app.on_event("startup")
def warm_up():
    """Muat model & pendeteksi wajah sekali di awal (unduh bila perlu), supaya permintaan pertama tidak lambat."""
    try:
        blank = np.zeros((224, 224, 3), dtype=np.uint8)
        DeepFace.represent(
            img_path=blank,
            model_name=MODEL,
            detector_backend=DETECTOR,
            enforce_detection=False,
        )
        print("[face_service] model siap dipakai", flush=True)
    except Exception as e:
        print(f"[face_service] warm-up gagal: {type(e).__name__}: {e}", flush=True)


def embed_image(data: bytes) -> np.ndarray:
    try:
        img = ImageOps.exif_transpose(Image.open(io.BytesIO(data))).convert("RGB")
    except Exception:
        raise HTTPException(status_code=400, detail="invalid_image")

    img.thumbnail((MAX_SIDE, MAX_SIDE))
    arr = np.array(img)[:, :, ::-1]  # RGB -> BGR (format yang diharapkan DeepFace/OpenCV)
    extra = {"anti_spoofing": True} if ANTI_SPOOF else {}

    try:
        faces = DeepFace.represent(
            img_path=arr,
            model_name=MODEL,
            detector_backend=DETECTOR,
            enforce_detection=True,
            **extra,
        )
    except ValueError as e:
        msg = str(e)
        low = msg.lower()
        print(f"[face_service] DeepFace ValueError: {msg}", flush=True)
        if "spoof" in low:
            raise HTTPException(status_code=422, detail="spoof")
        if "could not be detected" in low or "no face" in low:
            raise HTTPException(status_code=422, detail="no_face")
        raise HTTPException(status_code=500, detail="engine_error")  # bukan soal wajah; lihat log di terminal ini
    except Exception as e:
        print(f"[face_service] error: {type(e).__name__}: {e}", flush=True)
        raise HTTPException(status_code=500, detail="engine_error")

    if len(faces) != 1:
        raise HTTPException(status_code=422, detail="multiple_faces")

    return np.array(faces[0]["embedding"], dtype=float)


def cosine_distance(a: np.ndarray, b: np.ndarray) -> float:
    return float(1 - np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b)))


@app.post("/embed")
async def embed(photo: UploadFile = File(...)):
    vec = embed_image(await photo.read())
    return {"embedding": vec.tolist()}


@app.post("/verify")
async def verify(photo: UploadFile = File(...), embeddings: str = Form(...)):
    probe = embed_image(await photo.read())
    refs = [np.array(r, dtype=float) for r in json.loads(embeddings)]
    best = min(cosine_distance(probe, r) for r in refs)
    return {"match": best <= THRESHOLD, "distance": best, "threshold": THRESHOLD}
