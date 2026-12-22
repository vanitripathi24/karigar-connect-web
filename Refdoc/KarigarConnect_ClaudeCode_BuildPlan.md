# Karigar Connect (KalaSetu) — Phase-Wise Build Plan for Claude Code

**Source context this plan is built from:** `SIH_PS90_Detailed_Workflow.docx` (5 diagrams: Artisan Journey, AI Cataloging Pipeline, Pricing Engine, System Architecture, Commission-a-Craft Escrow) + the Stitch UI reference screens already designed (Splash → Onboarding → Guided Camera Capture → Buyer Product Page).

**Ground rule for every phase below:** nothing is "done" until it runs on `localhost` and you can click through it. Each phase ends with a **Local Checkpoint** — exact commands, exact URL/port, exact thing you should see. If a phase's checkpoint doesn't work, the next phase doesn't start. This is written so you can hand each phase, one at a time, directly to Claude Code as its own task.

**Hackathon-scoping principle:** external services that need real credentials, approvals, or money (ONDC seller certification, real Bhashini production keys, real payment gateway, real WhatsApp Business verification) are **stubbed/mocked with the exact same interface** so the demo works end-to-end offline, with a clearly marked "swap for production" seam. This matches the honest-scoping line already in your demo script: *"Cluster Co-Fulfilment, Voice Khata, and Commission-a-Craft shown as clickable prototype + architecture explanation."*

---

## Phase 0 — Environment & Repo Scaffolding

**Goal:** one command spins up the whole stack locally, even with empty features.

**Tasks for Claude Code:**
- Initialize monorepo structure:
  ```
  karigar-connect/
    mobile/            (Flutter app — artisan side)
    web-storefront/    (buyer-facing web app — Next.js or plain React+Vite)
    services/
      gateway/         (API Gateway — Node/Express or FastAPI)
      cataloging/      (photo + voice → listing pipeline)
      pricing/         (fair pricing engine)
      publishing/      (ONDC/GeM/WhatsApp/Indiahandmade adapters — stubbed)
      trust-safety/    (moderation, GI-tag lookup — stubbed)
      scheme-match/    (govt scheme eligibility — stubbed)
      escrow/          (Commission-a-Craft ledger)
    infra/
      docker-compose.yml
      postgres/init.sql
    docs/
      (this file, Stitch reference screenshots, architecture diagrams)
  ```
- `docker-compose.yml` should bring up: Postgres (with pgvector extension), Redis, and a placeholder container per microservice (even if they just return `{"status":"ok"}` initially).
- Add a root `README.md` with one command: `docker compose up` + `flutter run -d chrome` (or emulator) for mobile, `npm run dev` for the web storefront.
- Seed `.env.example` files per service (DB URL, Redis URL, placeholder keys for BHASHINI_API_KEY, LLM_API_KEY, etc.) — never commit real secrets.

**Local Checkpoint:**
```
docker compose up
curl http://localhost:8000/health   # API Gateway → {"status":"ok"}
```
You should see all containers healthy in `docker compose ps`, and the gateway health check responding. Nothing functional yet — this phase is purely "the skeleton boots."

---

## Phase 1 — Database Schema & Seed Data

**Goal:** the real data model exists and is queryable, matching every entity implied by the 5 diagrams.

**Tasks for Claude Code:**
- Design Postgres schema (as `infra/postgres/init.sql` + an ORM layer, e.g. Prisma/SQLAlchemy) covering:
  - `artisans` (id, name, dialect/language, craft_type, location, onboarding via voice flag, cluster_id, PM Vishwakarma ID nullable, GI-tag nullable, track_record_completed_orders)
  - `clusters` (id, name, region, coordinator info — for Sahayak Mode + Cluster Co-Fulfilment)
  - `products` (id, artisan_id, raw_photo_url, ai_photo_url, staged_photo_url, title_en, title_hi, description_en, description_hi, attributes JSONB [material, size, craft_type, motif, care], status [draft/priced/published])
  - `price_suggestions` (id, product_id, embedding vector, comparable_ids[], market_band_low, market_band_high, fair_floor, final_price, confidence, rationale_text)
  - `listings` (id, product_id, channel [ondc/gem/whatsapp/indiahandmade/storefront], external_id, published_at, status)
  - `orders` (id, listing_id, buyer_info, quantity, status [pending/accepted/shipped/delivered], voice_notification_log)
  - `earnings` (id, artisan_id, order_id, amount, timestamp) — feeds the Earnings Garden view
  - `provenance_passports` (id, product_id, qr_code_id, voice_story_audio_url, gi_tag_verified boolean)
  - `scheme_matches` (id, artisan_id, scheme_name, eligibility_status, prefilled_application_json)
  - `escrow_orders` (id, order_id, total_amount, tranche_1_status, tranche_2_status, tranche_3_status, deadline, refund_triggered boolean) — Commission-a-Craft
- Write a seed script (`infra/postgres/seed.ts` or `.py`) that inserts: 3 sample clusters, 8 sample artisans across different crafts/dialects, 15 sample products at various pipeline stages (some just photographed, some fully published), so every later phase has real data to render against instead of empty screens.

**Local Checkpoint:**
```
docker compose exec postgres psql -U postgres -d karigar -c "select count(*) from artisans;"
```
Should return 8. Open a DB GUI (TablePlus/pgAdmin/Postgres extension in VS Code) pointed at `localhost:5432` and confirm every table above exists with seeded rows.

---

## Phase 2 — Artisan App Shell: Splash → Onboarding → Camera (Static → Wired)

**Goal:** the 4 screens you already have Stitch references for are built as real Flutter screens, navigable in sequence, running in a browser/emulator at `localhost`.

**Tasks for Claude Code:**
- Set up Flutter project in `mobile/` with the design tokens from the Stitch design system as a shared `theme.dart`: terracotta `#8B3A0F`, sand `#F4EDE4`, charcoal `#1F2430`, ochre `#C9922E`, sage `#6B8E6B`, brick-red `#A6432C`, serif heading font (e.g. `Lora`), sans body font (e.g. `Inter`).
- Build screens **matching the Stitch prompts already written**, in order:
  1. **Splash screen** — logo animation (fade+scale in, ripple rings), auto-navigates to Onboarding after ~2.5s.
  2. **Onboarding screen** — greeting with editable/speakable name field, 3 question cards (language pill selector, craft-type icon grid, location input), Continue button. Wire local state only for now (no backend calls yet) — just capture the answers into a local `ArtisanProfile` object and print/log it.
  3. **Guided Camera Capture screen** — use the device camera plugin; implement the **actual guidance logic**, not just the UI: run a lightweight on-device check (even a simple heuristic first — e.g. "is the subject roughly centered and well-lit" using basic frame analysis — real ML model comes in Phase 3) that drives the target-frame color state (amber → sage) and the directional arrow text/icon. Auto-trigger capture when the heuristic passes threshold for ~1 second.
  4. **Buyer Product Listing page** — build this as its own screen too, but for now driven entirely by **seeded data from Phase 1** (pull one sample product's title/photo/price/reviews from the local API Gateway) rather than a live pipeline — this proves the render path end-to-end before the AI pipeline exists.
- Wire simple in-app navigation: Splash → Onboarding → Camera Capture → (temporary) "Listing Preview" screen showing what will eventually be AI-generated, using placeholder/mock text.

**Local Checkpoint:**
```
cd mobile && flutter run -d chrome
```
Open the app in browser at the Flutter web dev server (usually `localhost:xxxxx` printed in terminal). You should be able to click through: splash animation plays → onboarding captures name+3 answers → camera screen shows live guidance color-state changes as you move the camera → tapping through lands on a product page rendered from **real seeded database data** (via the gateway API), not hardcoded strings.

---

## Phase 3 — AI Cataloging Pipeline (Diagram 2: the 11-stage pipeline)

**Goal:** a raw photo + voice note in → a bilingual structured listing out, exactly matching the pipeline stages in the workflow doc.

**Tasks for Claude Code:**
- Build `services/cataloging/` as a FastAPI (Python, for ML-library convenience) service with these endpoints, mirroring the pipeline stages:
  - `POST /capture/quality-check` — on-device-equivalent quality gate (sharpness/exposure heuristic; can literally reuse Phase 2's logic server-side for now)
  - `POST /capture/segment` — background removal using `rembg` (u2net) or MediaPipe selfie/object segmentation — **use a real open-source model here, this should actually work**, not a mock
  - `POST /capture/stage` — generative lifestyle staging: **stub this behind a feature flag**. Real implementation calls SDXL/Imagen; for local dev, either (a) wire a real Stable Diffusion inference via a free/local model (if GPU available) or (b) return the segmented photo with a simple synthetic background composite as a placeholder, clearly logged as `[MOCK: staging]`.
  - `POST /voice/transcribe` — speech-to-text. **Use a real working model**: OpenAI Whisper (small/base, runs locally, no API key needed) as the dev-mode ASR — this gives genuinely working multilingual transcription without waiting on Bhashini credentials. Add a `BhashiniAdapter` interface so swapping to real Bhashini API later is a one-file change.
  - `POST /attributes/extract` — send transcript + basic image tags to an LLM (use whatever API key is available — Claude/OpenAI/local Llama via Ollama) with a structured-output prompt to extract `{material, size, craft_type, motif, care_instructions}` as JSON.
  - `POST /listing/generate` — LLM generates bilingual (EN+HI) SEO title + description from the attributes.
  - `POST /listing/voice-readback` — TTS reads the generated listing back (use a local TTS engine like Coqui/pyttsx3 for dev; same adapter-swap pattern for Bhashini TTS later).
  - `POST /pipeline/run` — orchestrates all of the above in sequence for one product, writes results into the `products` table from Phase 1, returns the final structured listing.
- Wire the Flutter Camera Capture screen (Phase 2) to actually call `POST /pipeline/run` with the captured photo + recorded voice note, and show a real-time progress indicator through the 11 stages (this maps directly onto Diagram 2 — literally render the stage names as a progress checklist while waiting).

**Local Checkpoint:**
```
docker compose up cataloging
curl -X POST http://localhost:8001/pipeline/run -F "photo=@sample.jpg" -F "voice=@sample.wav"
```
Should return real JSON: segmented image URL, bilingual title/description, extracted attributes — not placeholder text. In the Flutter app, capturing a real photo + recording a real voice note should produce a genuinely generated (not hardcoded) listing on screen.

---

## Phase 4 — Fair Dynamic Pricing Engine (Diagram 3)

**Goal:** every product gets a real, explainable price band computed the way the doc describes — embed → retrieve → regress → floor → explain.

**Tasks for Claude Code:**
- Build `services/pricing/`:
  - `POST /pricing/embed` — generate a CLIP-style embedding from product photo + attributes (use `open_clip` or similar open-source model locally — this is a real, working step, not a mock).
  - Store embeddings in the `price_suggestions.embedding` pgvector column from Phase 1.
  - `POST /pricing/comparables` — pgvector k-NN search against other seeded products' embeddings (since real ONDC/Indiahandmade market data isn't accessible locally, **seed a synthetic "market comparables" table** of 50-100 fake but realistic craft products with prices, clearly documented as `[MOCK MARKET DATA — swap for live ONDC/Indiahandmade feed in production]`).
  - `POST /pricing/regress` — a simple trained regressor (XGBoost, train on the synthetic comparables) outputs a market price band from the retrieved comparables.
  - `POST /pricing/fair-floor` — deterministic formula: `materials_cost + (estimated_hours * fair_wage_rate)`, where `fair_wage_rate` is a configurable constant (document the assumption clearly, e.g. sourced from a minimum-wage reference).
  - `POST /pricing/final` — returns `max(market_band_low, fair_floor)` plus a `confidence` score and a template-generated `rationale_text` in both English and Hindi (e.g. "similar dupatte sell for ₹1800–2200, your fair price is ₹2000").
  - `POST /pricing/voice-explain` — reuse the TTS adapter from Phase 3 to speak the rationale aloud.
- Wire this into the pipeline orchestration from Phase 3 — after `listing/generate`, automatically call the full pricing chain and attach the result to the product record.

**Local Checkpoint:**
```
curl -X POST http://localhost:8002/pricing/final -d '{"product_id": "<seeded-id>"}'
```
Returns a real price band + fair floor + rationale computed from actual retrieval + regression, not a hardcoded number. In the Flutter app, after the pipeline runs on a captured product, the price shown should visibly change based on what attributes/photo were actually captured (test with two different objects and confirm two different prices).

---

## Phase 5 — Publish Fan-Out + Buyer Storefront (Diagram 1, steps 6–7)

**Goal:** one tap publishes a real listing that a buyer can actually see and "order" on a real web page at localhost.

**Tasks for Claude Code:**
- Build `services/publishing/` with one adapter interface `PublishChannel` and four implementations:
  - `WhatsAppCatalogAdapter` — **real integration** if you have WhatsApp Cloud API sandbox access; otherwise a clearly logged mock that writes to a `whatsapp_mock_catalog` table you can view.
  - `StorefrontAdapter` — **build this fully real**, no mocking needed: generates a shareable static page for the product, served by `web-storefront/`.
  - `OndcAdapter` and `IndiahandmadeAdapter` — stub adapters implementing the same interface, logging `[MOCK PUBLISH]` with the Beckn-protocol-shaped payload they *would* send, so the architecture is provably real even though the live network call is stubbed (no real ONDC seller certification exists yet — be honest about this in the demo).
- `POST /publish/all` — takes a product_id, calls all 4 adapters, records each in the `listings` table, returns success/failure per channel.
- Build `web-storefront/` (Next.js/React) with the **Buyer Product Listing page from your Stitch reference** as a real, working page: hero image gallery, price, "Meet the Maker" card (plays the voice story — Phase 6 wires the real audio), reviews section (seed 2-3 fake reviews per product for demo realism), sticky Add to Cart / Buy Now buttons. "Buy Now" creates a real row in the `orders` table (no real payment processing needed — mark it `status: pending` and stop there for now).

**Local Checkpoint:**
```
docker compose up publishing web-storefront
```
1. In the Flutter app, complete a product capture → tap "Publish."
2. Open `http://localhost:3000/product/<id>` in a browser — the real storefront page renders with the actual AI-generated photo, title, description, and price from Phases 3-4.
3. Click "Buy Now" — confirm a new row appears in the `orders` table.

---

## Phase 6 — Voice Order Manager, Earnings Garden, Provenance Passport (Diagram 1, steps 7–10)

**Goal:** the loop closes — an order comes in, the artisan hears about it and responds by voice, sees earnings grow, and a scanned QR plays their own story.

**Tasks for Claude Code:**
- Extend `services/cataloging/` (or a new `services/orders/`) with:
  - `POST /orders/notify` — when an order is created (Phase 5), generate a spoken notification text ("Jaipur se 2 dupatte ka order aaya hai") via the TTS adapter, and push it to the Flutter app (simple polling endpoint is fine for localhost; skip real push notifications for now).
  - `POST /orders/voice-command` — accepts a short voice clip, transcribes it (reuse Whisper adapter), matches against a small set of expected intents (accept/reject/ship), updates `orders.status`.
- Build the **Earnings Garden** screen in Flutter: query `earnings` table for the logged-in artisan, render a simple animated tree/plant that visually grows with cumulative earnings (a straightforward Flutter custom-paint or Lottie-driven visual tied to a numeric threshold is enough — doesn't need to be literally photorealistic).
- Build the **Provenance Passport** flow:
  - When a product is published (Phase 5), auto-generate a `provenance_passports` row with a unique QR code (use a QR-generation package) pointing to a real localhost URL, e.g. `localhost:3000/provenance/<id>`.
  - That page plays a short voice-story audio clip (for the demo, record/use a sample clip per seeded artisan) and shows GI-tag verification status.
  - Add a "Scan Provenance QR" flow to the storefront page from Phase 5 — even a simple "click here to simulate scan" button is fine for localhost demo purposes (real camera QR scanning is a nice-to-have, not required for the local checkpoint).

**Local Checkpoint:**
1. Trigger an order via the storefront (Phase 5's Buy Now).
2. In the Flutter app, confirm a spoken notification appears/plays for that artisan.
3. Record a short "accept" voice command in-app → confirm `orders.status` updates to `accepted` in the DB.
4. Open the Earnings Garden screen → confirm the tree visual reflects the `earnings` table total.
5. Open `localhost:3000/provenance/<id>` → confirm the voice story plays and GI-tag status displays.

---

## Phase 7 — Commission-a-Craft Escrow Flow (Diagram 5)

**Goal:** the finance/fundraising feature works as a real, inspectable state machine — this is the "what stops the artisan from vanishing with the money" answer for judges.

**Tasks for Claude Code:**
- Build `services/escrow/`:
  - `POST /escrow/create` — buyer "pre-funds" a production run; creates an `escrow_orders` row with `total_amount`, a `deadline`, and all 3 tranches set to `pending`. Gate this behind eligibility: only artisans with `gi_tag_verified = true` OR `track_record_completed_orders >= N` (from Phase 1 schema) can have escrow orders created against them — enforce and return a clear rejection reason if not eligible.
  - `POST /escrow/tranche/{n}/release` — releases tranche 1 (30%) on a "materials purchased" proof upload, tranche 2 (40%) on a midpoint checkpoint (photo/video proof OR cluster-coordinator sign-off — add a `coordinator_signoff` boolean field), tranche 3 (30%) on a confirmed dispatch scan (reuse the QR-scan pattern from Phase 6 — scanning a "dispatch QR" triggers this).
  - A scheduled/manual-trigger `POST /escrow/check-deadlines` — any `escrow_orders` past deadline with incomplete tranches auto-sets `refund_triggered = true` and computes refund amount as `total_amount - amount_already_released`.
  - No real payment gateway integration needed for localhost — track amounts purely as ledger entries in Postgres; this is honest to present as "the state machine and rules are real and fully implemented; the payment rail underneath (Razorpay/UPI escrow) is a swap-in for production."
- Build a minimal Flutter (or even a simple web) screen showing an escrow order's tranche progress as a 3-step visual tracker, since this is likely something you'd show judges as a "clickable prototype" per your demo script's honest scoping.

**Local Checkpoint:**
```
curl -X POST http://localhost:8005/escrow/create -d '{"artisan_id": "...", "total_amount": 5000, "deadline_days": 14}'
curl -X POST http://localhost:8005/escrow/tranche/1/release -d '{"escrow_id": "..."}'
```
Confirm tranche amounts calculate correctly (30/40/30 split), confirm the eligibility gate genuinely rejects an unverified artisan, and confirm manually triggering `check-deadlines` on a past-deadline record correctly flags a refund.

---

## Phase 8 — Trust & Safety + Scheme-Match + Mela Mode (lightweight, stubbed honestly)

**Goal:** the remaining features referenced in the architecture exist as working-but-simple implementations, not just slideware.

**Tasks for Claude Code:**
- `services/trust-safety/`: a `POST /moderate` endpoint doing basic content checks (simple keyword/profanity filter is enough locally — document that production would use a real moderation API), plus a `GET /gi-tag-lookup?craft=X` returning results from a small seeded static list of real Indian GI-tagged crafts (Pashmina, Madhubani, Chikankari, etc.) — this can be genuinely real data, just a small static dataset instead of a live registry API.
- `services/scheme-match/`: seed a small static JSON of real scheme eligibility rules (PM Vishwakarma, NSFDC, Mudra — basic criteria like income bracket, craft category) and a `POST /match` endpoint that checks an artisan's seeded profile against them and returns matched schemes with a pre-filled (mock) application JSON.
- **Mela Mode**: build one simple static page (`web-storefront/mela/<cluster_id>`) representing the "QR standee" destination — scanning it (or clicking it locally) shows a grid of that cluster's live storefront links, proving the concept without needing a physical standee.

**Local Checkpoint:**
```
curl http://localhost:8006/gi-tag-lookup?craft=Phulkari
curl -X POST http://localhost:8007/match -d '{"artisan_id": "..."}'
```
Both return real (if small-dataset) results. Open `localhost:3000/mela/<cluster_id>` and confirm it lists that cluster's actual published products.

---

## Phase 9 — End-to-End Integration Pass + Demo Hardening

**Goal:** the exact 3-minute demo script from the workflow doc runs live, start to finish, without manual DB edits or restarts.

**Tasks for Claude Code:**
- Write an integration test / demo script (`scripts/run_demo.sh` or a documented manual checklist) that walks the **exact** timeline from Section 6 of the workflow doc:
  - 0:00 — fresh artisan captures a photo of any object
  - 0:30 — AI Studio staging visibly runs (Phase 3)
  - 1:15 — voice description → bilingual listing + price band appears (Phase 3 + 4)
  - 2:00 — one tap → live on storefront (+ WhatsApp mock) (Phase 5)
  - 2:30 — Provenance QR scanned → voice story plays (Phase 6)
  - 2:45 — Earnings Garden grows; Commission-a-Craft mentioned/shown as prototype (Phase 6 + 7)
- Fix any rough edges: loading states, error handling for a mistimed voice recording, a "reset demo data" script that re-seeds so you can rehearse the demo repeatedly without stale state.
- Add a `docs/JUDGE_QA_PREP.md` capturing the honest-scoping lines already written (what's live vs. mocked, and why) so whoever's answering Q&A has it in front of them.

**Local Checkpoint:**
```
docker compose up
cd mobile && flutter run -d chrome
```
Run through the entire 3-minute script live, on localhost, with no manual database intervention. This is the final checkpoint — if this works, you're demo-ready.

---

## Quick Reference: What's Genuinely Real vs. Honestly Mocked

| Feature | Local Dev Status |
|---|---|
| Photo segmentation/background removal | **Real** (open-source model) |
| Speech-to-text (Whisper, dev mode) | **Real**, swappable to Bhashini for production |
| LLM attribute extraction & bilingual copy | **Real** (calls a real LLM API) |
| Text-to-speech readback | **Real** (local TTS), swappable to Bhashini |
| Generative lifestyle staging | **Mocked/flagged** unless local GPU + SDXL available |
| Pricing embedding + kNN + regression | **Real logic**, run against **synthetic seeded market data** |
| Fair-Floor formula | **Real**, fully deterministic |
| WhatsApp Catalog publish | **Real if sandbox access**, else logged mock |
| ONDC / Indiahandmade / GeM publish | **Mocked**, correct Beckn-shaped payload logged |
| Storefront web page | **Real**, fully working |
| Voice order accept/ship | **Real** (Whisper intent matching) |
| Earnings Garden | **Real**, driven by real DB totals |
| Provenance Passport QR + voice story | **Real** (QR generation + audio playback), sample audio clips |
| Commission-a-Craft escrow state machine | **Real** state machine, **mocked** payment rail underneath |
| Trust & Safety moderation | **Basic real logic**, small dataset |
| Scheme-Match | **Real matching logic**, small static ruleset |
| Mela Mode | **Real** page, proof-of-concept scope |

Being explicit about this table with judges is a strength, not a weakness — it's the same honest-scoping instinct already in your demo script's closing line.
