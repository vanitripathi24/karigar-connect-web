# Pricing service (Phase 4)

FastAPI service implementing the fair dynamic pricing engine: CLIP image/text
embeddings (open_clip, real), pgvector k-NN comparables search against a
synthetic seeded market table, an XGBoost regressor trained on that same
synthetic data for a market band, a deterministic fair-floor formula, and a
combined final price with bilingual rationale.

Shares `services/cataloging/.venv` (same host-native reasoning — see that
service's README) rather than its own venv, so open_clip's torch dependency
isn't downloaded twice.

## Setup

```bash
../cataloging/.venv/bin/pip install --no-build-isolation -r requirements.txt
../cataloging/.venv/bin/python seed_comparables.py   # one-time: seeds market_comparables
```

## Run

```bash
# --loop asyncio, not uvicorn's default uvloop: uvloop + torch/open_clip's
# native threads segfaulted under concurrent load on this machine (macOS,
# Apple Silicon) — asyncio's loop doesn't have the same conflict.
../cataloging/.venv/bin/uvicorn app.main:app --port 8002 --loop asyncio
```

## Checkpoint

```bash
curl -X POST http://localhost:8002/pricing/final -d '{"product_id": "<seeded-id>"}'
```
