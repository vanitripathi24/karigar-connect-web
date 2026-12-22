"""One-time seed for `market_comparables` — synthetic but realistic craft
listings with CLIP text embeddings, standing in for a live ONDC/Indiahandmade
market feed (see the Quick Reference table in the build plan: pricing runs
real retrieval+regression logic against this synthetic data).

Run with the shared ML venv: ../cataloging/.venv/bin/python seed_comparables.py
"""
import random

import psycopg
from pgvector.psycopg import register_vector

from app.embeddings import embed_text
from app.db import DATABASE_URL

random.seed(42)

# (craft, item types, price range)
CRAFTS = [
    ("Block Printing", ["dupatta", "bedsheet", "table runner", "saree", "cushion cover"], (400, 2500)),
    ("Phulkari Embroidery", ["dupatta", "cushion cover", "stole", "wall hanging"], (800, 4000)),
    ("Madhubani Painting", ["canvas art", "wall panel", "greeting card set", "tote bag"], (300, 5000)),
    ("Chikankari", ["kurta", "saree", "dupatta", "blouse"], (900, 4500)),
    ("Pashmina Weaving", ["shawl", "stole", "scarf"], (3000, 15000)),
    ("Terracotta Pottery", ["vase", "planter", "diya set", "wall plate"], (200, 2000)),
    ("Dhokra Casting", ["figurine", "candle stand", "wall art", "jewellery box"], (500, 6000)),
    ("Bamboo Craft", ["basket", "lamp shade", "tray", "storage box"], (150, 1500)),
]

MOTIFS = ["floral", "geometric", "tribal", "paisley", "peacock", "traditional", "contemporary", "minimal"]


def generate_rows(n_per_craft=8):
    rows = []
    for craft, items, (lo, hi) in CRAFTS:
        for _ in range(n_per_craft):
            item = random.choice(items)
            motif = random.choice(MOTIFS)
            price = round(random.uniform(lo, hi), -1)
            title = f"{motif.title()} {craft} {item.title()}"
            rows.append((title, craft, price))
    return rows


def main():
    with psycopg.connect(DATABASE_URL) as conn:
        register_vector(conn)
        with conn.cursor() as cur:
            cur.execute("""
                create table if not exists market_comparables (
                  id uuid primary key default gen_random_uuid(),
                  title text not null,
                  craft_type text not null,
                  price numeric not null,
                  embedding vector(512)
                )
            """)
            cur.execute("select count(*) from market_comparables")
            if cur.fetchone()[0] > 0:
                print("market_comparables already seeded, skipping.")
                return
        conn.commit()

        rows = generate_rows()
        print(f"Embedding {len(rows)} synthetic comparables...")
        with conn.cursor() as cur:
            for title, craft, price in rows:
                vector = embed_text(f"{title}, handmade {craft} craft")
                cur.execute(
                    "insert into market_comparables (title, craft_type, price, embedding) "
                    "values (%s, %s, %s, %s)",
                    (title, craft, price, vector),
                )
        conn.commit()
        print(f"Seeded {len(rows)} market comparables.")


if __name__ == "__main__":
    main()
