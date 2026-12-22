import logging
import os
import tempfile
import uuid
from pathlib import Path

from fastapi import FastAPI, File, Form, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse
from fastapi.staticfiles import StaticFiles

from . import db, pipeline
from .adapters.asr import get_asr_adapter
from .adapters.llm import extract_attributes, extract_profile, generate_listing
from .adapters.tts import get_tts_adapter

logging.basicConfig(level=logging.INFO)

STORAGE_DIR = Path(__file__).resolve().parent.parent / "storage"
STORAGE_DIR.mkdir(exist_ok=True)
PORT = int(os.environ.get("PORT", 8001))
PUBLIC_BASE_URL = os.environ.get("PUBLIC_BASE_URL", f"http://localhost:{PORT}")

app = FastAPI(title="Karigar Connect — Cataloging Service")
app.add_middleware(
    CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"]
)
app.mount("/files", StaticFiles(directory=str(STORAGE_DIR)), name="files")


def _save(content: bytes, suffix: str) -> str:
    name = f"{uuid.uuid4().hex}{suffix}"
    (STORAGE_DIR / name).write_bytes(content)
    return f"{PUBLIC_BASE_URL}/files/{name}"


@app.get("/health")
def health():
    return {"status": "ok"}


@app.post("/capture/quality-check")
async def capture_quality_check(photo: UploadFile = File(...)):
    return pipeline.quality_check(await photo.read())


@app.post("/capture/segment")
async def capture_segment(photo: UploadFile = File(...)):
    segmented = pipeline.segment(await photo.read())
    url = _save(segmented, ".png")
    return {"segmented_url": url}


@app.post("/capture/stage")
async def capture_stage(photo: UploadFile = File(...)):
    segmented = pipeline.segment(await photo.read())
    staged = pipeline.stage(segmented)
    url = _save(staged, ".jpg")
    return {"staged_url": url}


@app.post("/onboarding/parse-profile")
async def onboarding_parse_profile(voice: UploadFile = File(...)):
    suffix = Path(voice.filename or "audio.wav").suffix or ".wav"
    with tempfile.NamedTemporaryFile(suffix=suffix, delete=False) as tmp:
        tmp.write(await voice.read())
        tmp_path = tmp.name
    try:
        transcript = get_asr_adapter().transcribe(tmp_path)["text"]
    finally:
        os.remove(tmp_path)
    profile = extract_profile(transcript)
    return {"transcript": transcript, **profile}


@app.post("/voice/transcribe")
async def voice_transcribe(voice: UploadFile = File(...)):
    suffix = Path(voice.filename or "audio.wav").suffix or ".wav"
    with tempfile.NamedTemporaryFile(suffix=suffix, delete=False) as tmp:
        tmp.write(await voice.read())
        tmp_path = tmp.name
    try:
        return get_asr_adapter().transcribe(tmp_path)
    finally:
        os.remove(tmp_path)


@app.post("/attributes/extract")
async def attributes_extract(payload: dict):
    return extract_attributes(payload.get("transcript", ""))


@app.post("/listing/generate")
async def listing_generate(payload: dict):
    return generate_listing(payload.get("attributes", {}), payload.get("transcript", ""))


@app.post("/listing/voice-readback")
async def listing_voice_readback(payload: dict):
    wav_path = get_tts_adapter().speak(payload.get("text", ""), payload.get("lang", "en"))
    return FileResponse(wav_path, media_type="audio/wav")


@app.post("/pipeline/run")
async def pipeline_run(
    photo: UploadFile = File(...),
    voice: UploadFile | None = File(None),
    product_id: str | None = Form(None),
    artisan_id: str | None = Form(None),
):
    stages = []

    def record(name, fn):
        try:
            result = fn()
            stages.append({"name": name, "status": "done"})
            return result
        except Exception as e:  # noqa: BLE001 — surfaced to the caller per-stage
            stages.append({"name": name, "status": "failed", "error": str(e)})
            raise

    photo_bytes = await photo.read()

    quality = record("Quality Check", lambda: pipeline.quality_check(photo_bytes))
    raw_url = record("Store Raw Photo", lambda: _save(photo_bytes, ".jpg"))
    segmented_bytes = record("Background Segmentation", lambda: pipeline.segment(photo_bytes))
    staged_bytes = record("Lifestyle Staging", lambda: pipeline.stage(segmented_bytes))
    staged_url = record("Store Staged Photo", lambda: _save(staged_bytes, ".jpg"))

    transcript = ""
    if voice is not None:
        voice_bytes = await voice.read()
        with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
            tmp.write(voice_bytes)
            tmp_path = tmp.name
        try:
            asr_result = record("Voice Transcription", lambda: get_asr_adapter().transcribe(tmp_path))
            transcript = asr_result["text"]
        finally:
            os.remove(tmp_path)
    else:
        stages.append({"name": "Voice Transcription", "status": "skipped"})

    attributes = record("Attribute Extraction", lambda: extract_attributes(transcript))
    listing = record("Bilingual Listing Generation", lambda: generate_listing(attributes, transcript))

    if not product_id:
        resolved_artisan_id = artisan_id or db.any_artisan_id()
        product_id = record("Create Product Row", lambda: db.insert_product(resolved_artisan_id))
    record(
        "Save Listing To Database",
        lambda: db.update_product_listing(
            product_id,
            raw_photo_url=raw_url,
            staged_photo_url=staged_url,
            title_en=listing["title_en"],
            title_hi=listing["title_hi"],
            description_en=listing["description_en"],
            description_hi=listing["description_hi"],
            attributes=attributes,
        ),
    )

    return JSONResponse({
        "product_id": product_id,
        "quality": quality,
        "transcript": transcript,
        "attributes": attributes,
        "listing": listing,
        "raw_photo_url": raw_url,
        "staged_photo_url": staged_url,
        "stages": stages,
    })


# --- Phase 6: Voice Order Manager -----------------------------------------

INTENT_KEYWORDS = {
    "accepted": ["accept", "confirm", "yes", "haan", "स्वीकार", "हां", "ठीक"],
    "rejected": ["reject", "cancel", "no", "nahi", "अस्वीकार", "नहीं", "रद्द"],
    "shipped": ["ship", "dispatch", "sent", "bhej", "भेज", "रवाना"],
}


def _match_intent(transcript: str) -> str | None:
    lowered = transcript.lower()
    for status, keywords in INTENT_KEYWORDS.items():
        if any(k in lowered for k in keywords):
            return status
    return None


@app.post("/orders/notify")
async def orders_notify(payload: dict):
    order = db.fetch_order_context(payload["order_id"])
    if not order:
        return JSONResponse({"error": "order not found"}, status_code=404)

    city = (order["artisan_location"] or "").split(",")[0].strip() or "Aapke area"
    item = order["title_hi"] or order["title_en"] or "ek order"
    text = f"{city} se {order['quantity']} {item} ka order aaya hai"

    db.set_order_status(order["order_id"], order["status"], notification_log=text)

    return {"order_id": order["order_id"], "notification_text": text}


@app.get("/orders/{order_id}/notification-audio")
async def orders_notification_audio(order_id: str):
    order = db.fetch_order_context(order_id)
    if not order:
        return JSONResponse({"error": "order not found"}, status_code=404)
    city = (order["artisan_location"] or "").split(",")[0].strip() or "Aapke area"
    item = order["title_hi"] or order["title_en"] or "ek order"
    text = f"{city} se {order['quantity']} {item} ka order aaya hai"
    wav_path = get_tts_adapter().speak(text, "hi")
    return FileResponse(wav_path, media_type="audio/wav")


@app.post("/orders/voice-command")
async def orders_voice_command(order_id: str = Form(...), voice: UploadFile = File(...)):
    order = db.fetch_order_context(order_id)
    if not order:
        return JSONResponse({"error": "order not found"}, status_code=404)

    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        tmp.write(await voice.read())
        tmp_path = tmp.name
    try:
        transcript = get_asr_adapter().transcribe(tmp_path)["text"]
    finally:
        os.remove(tmp_path)

    intent = _match_intent(transcript)
    if intent is None:
        return {"order_id": order_id, "transcript": transcript, "matched_intent": None,
                "status": order["status"]}

    db.set_order_status(order_id, intent)
    if intent == "accepted" and order["final_price"]:
        db.record_earning(
            order["artisan_id"], order_id,
            round(float(order["final_price"]) * order["quantity"] * db.ARTISAN_EARNINGS_SHARE, 2),
        )

    return {"order_id": order_id, "transcript": transcript, "matched_intent": intent, "status": intent}
