import httpx
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse

from . import db, embeddings, pricing_logic
from .adapters import tts

app = FastAPI(title="Karigar Connect — Pricing Service")
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])


@app.get("/health")
def health():
    return {"status": "ok"}


def _load_product_embedding(product_id: str) -> tuple[dict, list[float]]:
    product = db.fetch_product(product_id)
    if not product:
        raise HTTPException(404, "product not found")
    photo_url = product.get("staged_photo_url") or product.get("raw_photo_url")
    if photo_url:
        try:
            resp = httpx.get(photo_url, timeout=10.0)
            resp.raise_for_status()
            vector = embeddings.embed_image(resp.content)
            return product, vector
        except Exception:
            pass  # fall through to text embedding
    text = " ".join(filter(None, [product.get("title_en"), product.get("description_en")])) \
        or (product.get("attributes") or {}).get("craft_type", "handmade craft")
    return product, embeddings.embed_text(text)


@app.post("/pricing/embed")
def pricing_embed(payload: dict):
    product, vector = _load_product_embedding(payload["product_id"])
    return {"embedding_dims": len(vector)}


@app.post("/pricing/comparables")
def pricing_comparables(payload: dict):
    _, vector = _load_product_embedding(payload["product_id"])
    comparables = db.comparables_for_embedding(vector, payload.get("limit", 8))
    return {"comparables": comparables}


@app.post("/pricing/regress")
def pricing_regress(payload: dict):
    _, vector = _load_product_embedding(payload["product_id"])
    comparables = db.comparables_for_embedding(vector, 8)
    return pricing_logic.market_band(vector, comparables)


@app.post("/pricing/fair-floor")
def pricing_fair_floor(payload: dict):
    product = db.fetch_product(payload["product_id"])
    if not product:
        raise HTTPException(404, "product not found")
    attrs = product.get("attributes") or {}
    floor = pricing_logic.fair_floor(attrs.get("craft_type", ""), attrs.get("material", ""))
    return {"fair_floor": floor}


@app.post("/pricing/final")
def pricing_final(payload: dict):
    product_id = payload["product_id"]
    product, vector = _load_product_embedding(product_id)
    comparables = db.comparables_for_embedding(vector, 8)
    band = pricing_logic.market_band(vector, comparables)
    attrs = product.get("attributes") or {}
    floor = pricing_logic.fair_floor(attrs.get("craft_type", ""), attrs.get("material", ""))
    final_price = max(band["market_band_low"], floor)
    rationale = pricing_logic.build_rationale(
        attrs.get("craft_type", ""), band["market_band_low"], band["market_band_high"], final_price
    )

    suggestion_id = db.save_price_suggestion(
        product_id,
        embedding=vector,
        comparable_ids=[c["id"] for c in comparables],
        market_band_low=band["market_band_low"],
        market_band_high=band["market_band_high"],
        fair_floor=floor,
        final_price=final_price,
        confidence=band["confidence"],
        rationale_text=rationale["en"],
    )

    return {
        "price_suggestion_id": suggestion_id,
        "market_band_low": band["market_band_low"],
        "market_band_high": band["market_band_high"],
        "fair_floor": floor,
        "final_price": final_price,
        "confidence": band["confidence"],
        "rationale_en": rationale["en"],
        "rationale_hi": rationale["hi"],
    }


@app.post("/pricing/voice-explain")
def pricing_voice_explain(payload: dict):
    wav_path = tts.speak(payload.get("text", ""), payload.get("lang", "en"))
    return FileResponse(wav_path, media_type="audio/wav")
