# Cataloging service (Phase 3)

FastAPI service implementing the AI cataloging pipeline: quality-check,
background segmentation (rembg, real), lifestyle staging (mocked composite
unless `ENABLE_REAL_STAGING=true`), voice transcription (Whisper, real,
local), attribute extraction + bilingual listing generation (local Ollama
LLM, real), voice readback (macOS `say`, real).

Runs natively on the host rather than in Docker — its dependencies
(torch, whisper, rembg/onnxruntime) are large and this avoids redownloading
them into a container on every rebuild. It talks to the same Postgres that
`docker compose up` exposes on `localhost:5433` (not 5432 — see
infra/docker-compose.yml for why).

## Setup

```bash
python3.12 -m venv .venv
.venv/bin/pip install --no-build-isolation -r requirements.txt

# Local LLM for attribute extraction + bilingual copy (no API key needed):
brew install ollama
ollama serve &
ollama pull llama3.2:3b
```

## Run

```bash
# --loop asyncio: uvloop segfaulted under torch's native threads on this
# machine when running the pricing service (see services/pricing/README.md)
# — applying the same safer flag here as a precaution.
.venv/bin/uvicorn app.main:app --port 8001 --loop asyncio
```

## Checkpoint

```bash
curl -X POST http://localhost:8001/pipeline/run \
  -F "photo=@sample.jpg" -F "voice=@sample.wav"
```
