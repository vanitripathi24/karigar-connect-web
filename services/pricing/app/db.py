import json
import os

import psycopg
from pgvector.psycopg import Vector, register_vector

DATABASE_URL = os.environ.get(
    "DATABASE_URL", "postgresql://postgres:postgres@localhost:5433/karigar"
)


def get_connection():
    conn = psycopg.connect(DATABASE_URL)
    register_vector(conn)
    return conn


def fetch_product(product_id: str) -> dict | None:
    with get_connection() as conn, conn.cursor(row_factory=psycopg.rows.dict_row) as cur:
        cur.execute("select * from products where id = %s", (product_id,))
        return cur.fetchone()


def comparables_for_embedding(embedding: list[float], limit: int = 8) -> list[dict]:
    vector = Vector(embedding)
    with get_connection() as conn, conn.cursor(row_factory=psycopg.rows.dict_row) as cur:
        cur.execute(
            """
            select id, title, craft_type, price,
                   embedding <-> %s as distance
            from market_comparables
            order by embedding <-> %s
            limit %s
            """,
            (vector, vector, limit),
        )
        return cur.fetchall()


def all_market_comparables() -> list[dict]:
    with get_connection() as conn, conn.cursor(row_factory=psycopg.rows.dict_row) as cur:
        cur.execute("select id, price, embedding from market_comparables")
        return cur.fetchall()


def save_price_suggestion(product_id: str, *, embedding, comparable_ids, market_band_low,
                           market_band_high, fair_floor, final_price, confidence,
                           rationale_text) -> str:
    with get_connection() as conn, conn.cursor() as cur:
        cur.execute(
            """
            insert into price_suggestions
              (product_id, embedding, comparable_ids, market_band_low, market_band_high,
               fair_floor, final_price, confidence, rationale_text)
            values (%s, %s, %s, %s, %s, %s, %s, %s, %s)
            returning id
            """,
            (product_id, Vector(embedding), comparable_ids, market_band_low, market_band_high,
             fair_floor, final_price, confidence, rationale_text),
        )
        suggestion_id = cur.fetchone()[0]
        cur.execute("update products set status = 'priced' where id = %s and status = 'draft'",
                    (product_id,))
        conn.commit()
        return str(suggestion_id)
