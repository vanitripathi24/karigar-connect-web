# Karigar Connect (KalaSetu)

All 10 phases of [`Refdoc/KarigarConnect_ClaudeCode_BuildPlan.md`](Refdoc/KarigarConnect_ClaudeCode_BuildPlan.md)
are built and verified end-to-end. Design references: [`Refdoc/stitch_kalasetu_deck_design_prompts/`](Refdoc/stitch_kalasetu_deck_design_prompts/).
Honest scoping / what's real vs. mocked: [`docs/JUDGE_QA_PREP.md`](docs/JUDGE_QA_PREP.md).

## Quickstart

```bash
cp .env.example .env

# 1. Infra + Node services (Postgres/pgvector, Redis, gateway, publishing,
#    escrow, trust-safety, scheme-match)
cd infra && docker compose up -d

# 2. ML services (native — see services/cataloging/README.md for why)
cd services/cataloging && .venv/bin/uvicorn app.main:app --port 8001 --loop asyncio &
cd services/pricing && ../cataloging/.venv/bin/uvicorn app.main:app --port 8002 --loop asyncio &

# 3. Local LLM for attribute extraction / bilingual copy
ollama serve &

# 4. Web storefront
cd web-storefront && npm run dev &

# 5. Mobile (artisan) app
cd mobile && flutter run -d chrome
```

Then either click through the Flutter app, or run the scripted walkthrough:

```bash
./scripts/reset_demo.sh   # fresh seed data
./scripts/run_demo.sh     # drives capture → pricing → publish → order → escrow
```

Gateway health check: `curl http://localhost:8010/health` (port 8010, not
the build plan's 8000 — see `infra/docker-compose.yml` for why).

## Layout

```
mobile/            Flutter app — artisan side (splash, onboarding, guided
                    camera capture, listing preview, voice order manager,
                    earnings garden)
web-storefront/     Next.js buyer storefront (product, provenance, escrow,
                    mela pages)
services/
  gateway/          Node — read API + orders/reviews for the frontends
  cataloging/        FastAPI — quality-check, segmentation, staging, Whisper
                    transcription, LLM attribute extraction + bilingual
                    listing, TTS, voice order commands (native, not Docker)
  pricing/          FastAPI — CLIP embeddings, pgvector kNN, XGBoost
                    regression, fair-floor formula (native, shares
                    cataloging's venv)
  publishing/       Node — WhatsApp/ONDC/Indiahandmade/storefront fan-out,
                    provenance passport + review seeding
  escrow/           Node — Commission-a-Craft tranche state machine
  trust-safety/     Node — moderation keyword filter, GI-tag lookup
  scheme-match/     Node — govt scheme eligibility matching
infra/              docker-compose.yml, postgres/init.sql (schema + seed)
scripts/            reset_demo.sh, run_demo.sh
docs/               JUDGE_QA_PREP.md
```
