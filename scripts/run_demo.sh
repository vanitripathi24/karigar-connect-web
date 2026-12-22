#!/usr/bin/env bash
# Integration test for the 3-minute demo script (build plan Section 6 /
# Phase 9). Drives the real backend chain end-to-end — capture through
# escrow — with no manual DB edits, then prints the URLs to click through
# live in the Flutter app and browser for the parts a script can't drive
# (camera/mic capture, tapping Publish, scanning the QR).
set -euo pipefail
cd "$(dirname "$0")"

GATEWAY=http://localhost:8010
CATALOGING=http://localhost:8001
PRICING=http://localhost:8002
PUBLISHING=http://localhost:8003
ESCROW=http://localhost:8005
STOREFRONT=http://localhost:3000
ARTISAN_ID=22222222-2222-2222-2222-222222222221  # Asha Devi, Jaipur block printing

step() { echo; echo "── $1 ──"; }

step "0:00 — fresh artisan captures a photo + voice description"
echo "(In the live demo this is the Flutter app's Guided Camera Capture screen."
echo " Here we use a synthetic photo + a real recorded voice description to"
echo " exercise the same backend path.)"
TMP=$(mktemp -d)
PYTHON="../services/cataloging/.venv/bin/python"
"$PYTHON" - "$TMP/sample.jpg" <<'PY'
import sys
from PIL import Image, ImageDraw
img = Image.new("RGB", (600, 600), (245, 240, 230))
d = ImageDraw.Draw(img)
d.ellipse((150, 150, 450, 450), fill=(139, 58, 15))
d.ellipse((220, 220, 380, 380), fill=(201, 146, 46))
img.save(sys.argv[1], quality=90)
PY
say -o "$TMP/voice.aiff" "This is a hand block printed cotton dupatta, indigo geometric motif, two and a half meters, hand wash cold."
afconvert -f WAVE -d LEI16 "$TMP/voice.aiff" "$TMP/voice.wav"

step "0:30 — AI cataloging pipeline runs (quality check, segmentation, staging, transcription, bilingual listing)"
RESULT=$(curl -sf -X POST "$CATALOGING/pipeline/run" \
  -F "photo=@$TMP/sample.jpg" -F "voice=@$TMP/voice.wav" -F "artisan_id=$ARTISAN_ID")
PRODUCT_ID=$(echo "$RESULT" | python3 -c "import json,sys; print(json.load(sys.stdin)['product_id'])")
TITLE=$(echo "$RESULT" | python3 -c "import json,sys; print(json.load(sys.stdin)['listing']['title_en'])")
echo "Product $PRODUCT_ID created: \"$TITLE\""

step "1:15 — fair dynamic pricing runs"
PRICE_RESULT=$(curl -sf -X POST "$PRICING/pricing/final" -H "Content-Type: application/json" \
  -d "{\"product_id\": \"$PRODUCT_ID\"}")
echo "$PRICE_RESULT" | python3 -m json.tool

step "2:00 — one tap publishes to all channels"
curl -sf -X POST "$PUBLISHING/publish/all" -H "Content-Type: application/json" \
  -d "{\"product_id\": \"$PRODUCT_ID\"}" | python3 -m json.tool
echo
echo "Live at: $STOREFRONT/product/$PRODUCT_ID"

step "2:00 — buyer orders it"
LISTING_ID=$(curl -sf "$GATEWAY/products/$PRODUCT_ID" | python3 -c "import json,sys; print(json.load(sys.stdin)['storefront_listing_id'])")
ORDER=$(curl -sf -X POST "$GATEWAY/orders" -H "Content-Type: application/json" \
  -d "{\"listing_id\": \"$LISTING_ID\", \"quantity\": 2, \"buyer_name\": \"Demo Buyer\"}")
ORDER_ID=$(echo "$ORDER" | python3 -c "import json,sys; print(json.load(sys.stdin)['id'])")
curl -sf -X POST "$CATALOGING/orders/notify" -H "Content-Type: application/json" -d "{\"order_id\": \"$ORDER_ID\"}"
echo
echo "Order $ORDER_ID placed and notification generated — open the Flutter"
echo "app's Voice Order Manager to hear/accept it by voice."

step "2:30 — Provenance Passport"
echo "Open: $STOREFRONT/provenance/$PRODUCT_ID  (QR + maker story + GI status)"

step "2:45 — Earnings Garden + Commission-a-Craft"
echo "Open the Flutter app's Earnings Garden (grows with each accepted order)."
curl -sf -X POST "$ESCROW/escrow/create" -H "Content-Type: application/json" \
  -d "{\"artisan_id\": \"$ARTISAN_ID\", \"total_amount\": 6000, \"deadline_days\": 14}" \
  | python3 -c "import json,sys; d=json.load(sys.stdin); print(f\"Commission-a-Craft prototype: $STOREFRONT/escrow/{d['id']}\")"

step "Done"
echo "Backend chain verified end-to-end for product $PRODUCT_ID. No manual DB edits used."
rm -rf "$TMP"
