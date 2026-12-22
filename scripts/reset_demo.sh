#!/usr/bin/env bash
# Re-seeds Postgres to its Phase-1 state (8 artisans, 15 products, no
# orders/listings/escrow/reviews from prior rehearsals) so the demo can be
# run repeatedly without stale state. Run before every rehearsal.
set -euo pipefail
cd "$(dirname "$0")/../infra"

echo "Stopping stack..."
docker compose down

echo "Dropping Postgres volume (re-seeds from infra/postgres/init.sql)..."
docker volume rm infra_pgdata 2>/dev/null || true

echo "Starting Postgres..."
docker compose up -d postgres
until docker compose exec -T postgres pg_isready -U postgres >/dev/null 2>&1; do sleep 1; done

echo "Starting the rest of the stack..."
docker compose up -d

echo "Re-seeding synthetic market comparables (Phase 4)..."
(cd ../services/pricing && ../cataloging/.venv/bin/python seed_comparables.py)

echo "Done. Fresh seed data is live. Cataloging/pricing services (native, not"
echo "in Docker) don't need a restart — they read from Postgres per-request."
