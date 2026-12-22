"""LLM calls for attribute extraction + bilingual listing copy.

Uses a local Ollama model (no API key, fully offline) via its REST API.
Swapping to Claude/OpenAI later just means pointing OLLAMA_BASE_URL-style
config at a different client here — this module is the one seam.
"""
import json
import os

import httpx

OLLAMA_BASE_URL = os.environ.get("OLLAMA_BASE_URL", "http://localhost:11434")
OLLAMA_MODEL = os.environ.get("OLLAMA_MODEL", "llama3.2:3b")

_client = httpx.Client(base_url=OLLAMA_BASE_URL, timeout=120.0)


def _generate_json(prompt: str) -> dict:
    # Deliberately not using Ollama's format="json" constrained decoding —
    # on this small local model it reliably mangles Devanagari output.
    # Plain generation + extracting the {...} substring works better.
    resp = _client.post(
        "/api/generate",
        json={"model": OLLAMA_MODEL, "prompt": prompt, "stream": False},
    )
    resp.raise_for_status()
    raw = resp.json()["response"]
    start, end = raw.find("{"), raw.rfind("}")
    return json.loads(raw[start:end + 1])


def extract_attributes(transcript: str) -> dict:
    prompt = f"""You catalog handmade Indian crafts for an e-commerce listing.
From the artisan's spoken description below, extract attributes as JSON with
exactly these keys: material, size, craft_type, motif, care. Use "unknown"
for anything not mentioned. Respond with JSON only.

Artisan's description: "{transcript}"
"""
    try:
        data = _generate_json(prompt)
    except Exception:
        data = {}
    return {
        "material": data.get("material", "unknown"),
        "size": data.get("size", "unknown"),
        "craft_type": data.get("craft_type", "unknown"),
        "motif": data.get("motif", "unknown"),
        "care": data.get("care", "unknown"),
    }


def extract_profile(transcript: str) -> dict:
    prompt = f"""An artisan just introduced themselves out loud for an onboarding
app. From the transcript below, extract their profile as JSON with exactly
these keys: name, language (the language/dialect they spoke, in English,
e.g. "Hindi", "Punjabi"), craft_type (their craft/trade), location (city
and/or state). Use "unknown" for anything not mentioned. Respond with JSON only.

Transcript: "{transcript}"
"""
    try:
        data = _generate_json(prompt)
    except Exception:
        data = {}
    return {
        "name": data.get("name") or "unknown",
        "language": data.get("language") or "unknown",
        "craft_type": data.get("craft_type") or "unknown",
        "location": data.get("location") or "unknown",
    }


def generate_listing(attributes: dict, transcript: str) -> dict:
    prompt = f"""You write SEO-friendly e-commerce listings for handmade Indian
crafts, in both English and Hindi. Given these attributes and the artisan's
own description, respond with JSON with exactly these keys: title_en,
title_hi, description_en, description_hi. Keep titles under 12 words and
descriptions under 50 words. Respond with JSON only.

Attributes: {json.dumps(attributes, ensure_ascii=False)}
Artisan's description: "{transcript}"
"""
    try:
        data = _generate_json(prompt)
    except Exception:
        data = {}
    return {
        "title_en": data.get("title_en") or "Handcrafted Piece",
        "title_hi": data.get("title_hi") or "हस्तनिर्मित वस्तु",
        "description_en": data.get("description_en") or transcript,
        "description_hi": data.get("description_hi") or "",
    }
