# Judge Q&A Prep

Honest scoping for whoever's answering questions. Full build plan and design
references: [`../Refdoc/`](../Refdoc/).

## What's genuinely real vs. honestly mocked, in *this* build

| Feature | Status |
|---|---|
| Photo quality-check (brightness/centering heuristic) | **Real** — Flutter capture screen and the cataloging service both run it on live camera frames |
| Background segmentation | **Real** — rembg (u2net), actually removes the background |
| Lifestyle staging | **Mocked**, clearly logged `[MOCK: staging]` — composites the real segmented photo onto a synthetic studio gradient; real SDXL/Imagen needs a GPU we don't have locally |
| Speech-to-text | **Real** — local Whisper, no API key, genuinely transcribes |
| Attribute extraction & bilingual listing copy | **Real** — local Llama 3.2 3B via Ollama (no API key available in this environment). Hindi generation from a model this small is occasionally weak/garbled; a production LLM (Claude/GPT) would fix this — the seam (`services/cataloging/app/adapters/llm.py`) is one file |
| Text-to-speech | **Real** — macOS `say`, genuinely produces audio |
| Pricing: embeddings, kNN retrieval, regression | **Real logic** (CLIP + pgvector + XGBoost), run against **64 synthetic market comparables** — no live ONDC/Indiahandmade market feed exists to query locally |
| Fair-floor formula | **Real**, deterministic — `materials_cost + estimated_hours × ₹200/hr`. Rate and per-craft hour estimates are documented assumptions in `services/pricing/app/pricing_logic.py`, not sourced from a live wage index |
| WhatsApp catalog publish | **Mocked**, logged to a `whatsapp_mock_catalog` table — no WhatsApp Cloud API sandbox token in this environment |
| ONDC / Indiahandmade publish | **Mocked**, correct Beckn-protocol-shaped payload logged — no live seller certification exists |
| Storefront (Next.js) | **Real**, fully working |
| Voice order accept/reject/ship | **Real** — Whisper transcribes, keyword-matched against EN/HI intents |
| Earnings Garden | **Real** — driven by actual `earnings` rows, credited at 82% of final price when an order is voice-accepted (matches the "Dignity Pricing" figure on the buyer page) |
| Provenance Passport (QR + story) | **Real QR** (genuinely scannable, encodes the live URL). Voice story is spoken via the **browser's native TTS**, not a pre-recorded artisan clip — no audio recording exists for these seeded artisans |
| Commission-a-Craft escrow | **Real** state machine — eligibility gate, 30/40/40→30/40/30 tranche split, deadline/refund logic are all enforced server-side. **No payment rail** underneath; amounts are ledger entries in Postgres |
| Trust & Safety moderation | **Real** basic keyword filter; production would use a real moderation API |
| GI-tag lookup | **Real data** — 10 actual Indian GI-tagged crafts, small static dataset instead of a live registry |
| Scheme-Match | **Real matching logic** against 3 real schemes (PM Vishwakarma, Mudra, NSFDC). NSFDC is always `insufficient_data` — caste category isn't in our profile schema, and we didn't want to fabricate it |
| Mela Mode | **Real** page, listing genuinely published products per cluster |

## Infrastructure notes (if asked)

- Postgres runs on host port **5433**, not 5432 — this dev machine already had
  a native Postgres install. Gateway runs on **8010**, not 8000, for the same
  reason (another local process). Internal container-to-container traffic is
  unaffected either way.
- `cataloging` and `pricing` run natively on the host rather than in Docker —
  their ML dependencies (torch, whisper, rembg, open_clip) are multi-GB and
  far cheaper to install once than to redownload into a container image on
  every rebuild.
- Both those services run uvicorn with `--loop asyncio` rather than the
  default `uvloop` — we hit a reproducible segfault under uvloop when
  torch/open_clip's native threads ran concurrently with it on this machine
  (Apple Silicon). asyncio's loop doesn't have the same conflict.

## Rehearsing the demo

```bash
./scripts/reset_demo.sh   # wipes to fresh Phase-1 seed data
./scripts/run_demo.sh     # drives capture→pricing→publish→order→escrow end to end
```

`run_demo.sh` prints the storefront/provenance/escrow URLs to open in a
browser and tells you when to switch to the Flutter app (camera capture,
Voice Order Manager, Earnings Garden) — those three screens are the only
parts of the 3-minute script that genuinely need a human clicking/speaking.
