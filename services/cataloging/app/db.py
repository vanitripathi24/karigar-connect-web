import json
import os

import psycopg

DATABASE_URL = os.environ.get(
    "DATABASE_URL", "postgresql://postgres:postgres@localhost:5433/karigar"
)


def get_connection():
    return psycopg.connect(DATABASE_URL)


def fetch_product(product_id: str) -> dict | None:
    with get_connection() as conn, conn.cursor(row_factory=psycopg.rows.dict_row) as cur:
        cur.execute("select * from products where id = %s", (product_id,))
        return cur.fetchone()


def update_product_listing(product_id: str, *, raw_photo_url=None, ai_photo_url=None,
                            staged_photo_url=None, title_en=None, title_hi=None,
                            description_en=None, description_hi=None, attributes=None) -> None:
    with get_connection() as conn, conn.cursor() as cur:
        cur.execute(
            """
            update products set
              raw_photo_url = coalesce(%s, raw_photo_url),
              ai_photo_url = coalesce(%s, ai_photo_url),
              staged_photo_url = coalesce(%s, staged_photo_url),
              title_en = coalesce(%s, title_en),
              title_hi = coalesce(%s, title_hi),
              description_en = coalesce(%s, description_en),
              description_hi = coalesce(%s, description_hi),
              attributes = coalesce(%s, attributes)
            where id = %s
            """,
            (raw_photo_url, ai_photo_url, staged_photo_url, title_en, title_hi,
             description_en, description_hi, json.dumps(attributes) if attributes else None,
             product_id),
        )
        conn.commit()


def insert_product(artisan_id: str) -> str:
    with get_connection() as conn, conn.cursor() as cur:
        cur.execute(
            "insert into products (artisan_id, status) values (%s, 'draft') returning id",
            (artisan_id,),
        )
        product_id = cur.fetchone()[0]
        conn.commit()
        return str(product_id)


def any_artisan_id() -> str:
    with get_connection() as conn, conn.cursor() as cur:
        cur.execute("select id from artisans limit 1")
        return str(cur.fetchone()[0])


def fetch_order_context(order_id: str) -> dict | None:
    with get_connection() as conn, conn.cursor(row_factory=psycopg.rows.dict_row) as cur:
        cur.execute(
            """
            select o.id as order_id, o.quantity, o.status,
                   p.id as product_id, p.title_en, p.title_hi,
                   a.id as artisan_id, a.name as artisan_name, a.language as artisan_language,
                   a.location as artisan_location,
                   ps.final_price
            from orders o
            join listings l on l.id = o.listing_id
            join products p on p.id = l.product_id
            join artisans a on a.id = p.artisan_id
            left join lateral (
              select final_price from price_suggestions
              where product_id = p.id order by created_at desc limit 1
            ) ps on true
            where o.id = %s
            """,
            (order_id,),
        )
        return cur.fetchone()


# "Dignity Pricing" cut — matches the 82%-to-artisan figure shown on the
# buyer product page (see Refdoc Stitch reference: karigarconnect_buyer_product_detail_page).
ARTISAN_EARNINGS_SHARE = 0.82


def set_order_status(order_id: str, status: str, *, notification_log: str | None = None) -> None:
    with get_connection() as conn, conn.cursor() as cur:
        cur.execute(
            "update orders set status = %s, voice_notification_log = coalesce(%s, voice_notification_log) "
            "where id = %s",
            (status, notification_log, order_id),
        )
        conn.commit()


def record_earning(artisan_id: str, order_id: str, amount: float) -> None:
    with get_connection() as conn, conn.cursor() as cur:
        cur.execute(
            "select 1 from earnings where order_id = %s",
            (order_id,),
        )
        if cur.fetchone():
            return  # already recorded for this order
        cur.execute(
            "insert into earnings (artisan_id, order_id, amount) values (%s, %s, %s)",
            (artisan_id, order_id, amount),
        )
        conn.commit()
