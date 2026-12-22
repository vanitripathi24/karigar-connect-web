"""Real, working image-processing stages (Phase 3). Quality-check reuses the
same brightness/centering heuristic as the Flutter capture screen; segment
is a genuine rembg (u2net) background removal; staging is honestly mocked
behind ENABLE_REAL_STAGING (see Phase 3 in the build plan) with a synthetic
composite background, clearly logged.
"""
import io
import logging
import os

import numpy as np
from PIL import Image
from rembg import remove as rembg_remove

logger = logging.getLogger("cataloging.pipeline")

BRIGHTNESS_THRESHOLD = 70
SHARPNESS_THRESHOLD = 8.0  # variance of the gradient magnitude


def quality_check(image_bytes: bytes) -> dict:
    img = Image.open(io.BytesIO(image_bytes)).convert("L")
    arr = np.asarray(img, dtype=np.float32)
    brightness = float(arr.mean())
    gy, gx = np.gradient(arr)
    sharpness = float(np.var(np.hypot(gx, gy)))
    return {
        "brightness": brightness,
        "sharpness": sharpness,
        "well_lit": brightness >= BRIGHTNESS_THRESHOLD,
        "sharp": sharpness >= SHARPNESS_THRESHOLD,
    }


def segment(image_bytes: bytes) -> bytes:
    """Real background removal via the u2net model (rembg)."""
    return rembg_remove(image_bytes)


def stage(segmented_png_bytes: bytes) -> bytes:
    """Generative lifestyle staging — mocked unless ENABLE_REAL_STAGING is set.

    Real implementation would call SDXL/Imagen. For local dev we composite
    the real segmented foreground onto a simple studio-style gradient, which
    is enough to prove the pipeline shape without a GPU.
    """
    if os.environ.get("ENABLE_REAL_STAGING") == "true":
        raise NotImplementedError("Real SDXL staging is not wired up in this dev environment.")

    logger.info("[MOCK: staging] compositing onto synthetic studio background")
    fg = Image.open(io.BytesIO(segmented_png_bytes)).convert("RGBA")
    w, h = fg.size
    top, bottom = np.array([244, 237, 228, 255]), np.array([219, 204, 184, 255])
    t = np.linspace(0, 1, h)[:, None]
    gradient = (top[None, :] * (1 - t) + bottom[None, :] * t).astype(np.uint8)
    bg_arr = np.repeat(gradient[:, None, :], w, axis=1)
    bg = Image.fromarray(bg_arr, mode="RGBA")
    composed = Image.alpha_composite(bg, fg)
    out = io.BytesIO()
    composed.convert("RGB").save(out, format="JPEG", quality=90)
    return out.getvalue()
