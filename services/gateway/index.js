const http = require('http');
const { Pool } = require('pg');

const PORT = process.env.PORT || 8000;
const pool = new Pool({ connectionString: process.env.DATABASE_URL });

function send(res, status, body) {
  res.writeHead(status, {
    'Content-Type': 'application/json',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  });
  res.end(JSON.stringify(body));
}

function readJsonBody(req) {
  return new Promise((resolve, reject) => {
    let data = '';
    req.on('data', (chunk) => (data += chunk));
    req.on('end', () => {
      try {
        resolve(data ? JSON.parse(data) : {});
      } catch (e) {
        reject(e);
      }
    });
  });
}

async function ensureTables() {
  try {
    await pool.query(`
      create table if not exists reviews (
        id uuid primary key default gen_random_uuid(),
        product_id uuid not null references products(id),
        author_name text not null,
        rating int not null check (rating between 1 and 5),
        comment text not null,
        verified boolean not null default true,
        created_at timestamptz not null default now()
      )
    `);
    await pool.query(`alter table provenance_passports add column if not exists voice_story_text text`);
  } catch (err) {
    // 23505 here means another service instance's "create table if not
    // exists" raced this one on the pg_type catalog — the table exists
    // either way, so it's safe to ignore.
    if (err.code !== '23505') throw err;
  }
}

// One product's storefront-ready view: seeded fields joined with its
// artisan, its latest price suggestion (Phase 4), and its storefront
// listing id if published (Phase 5), plus its provenance QR (Phase 6).
const PRODUCT_QUERY = `
  select p.id, p.title_en, p.title_hi, p.description_en, p.description_hi,
         p.raw_photo_url, p.ai_photo_url, p.staged_photo_url, p.attributes, p.status,
         a.id as artisan_id, a.name as artisan_name, a.location as artisan_location, a.craft_type,
         a.gi_tag,
         ps.market_band_low, ps.market_band_high, ps.fair_floor, ps.final_price, ps.rationale_text,
         sl.id as storefront_listing_id,
         pp.qr_code_id, pp.voice_story_audio_url, pp.voice_story_text, pp.gi_tag_verified
  from products p
  join artisans a on a.id = p.artisan_id
  left join lateral (
    select * from price_suggestions where product_id = p.id order by created_at desc limit 1
  ) ps on true
  left join lateral (
    select * from listings where product_id = p.id and channel = 'storefront' limit 1
  ) sl on true
  left join lateral (
    select * from provenance_passports where product_id = p.id limit 1
  ) pp on true
`;

http.createServer(async (req, res) => {
  if (req.method === 'OPTIONS') return send(res, 204, {});

  const url = new URL(req.url, `http://${req.headers.host}`);

  try {
    if (url.pathname === '/health') return send(res, 200, { status: 'ok' });

    if (url.pathname === '/products' && req.method === 'GET') {
      const { rows } = await pool.query(`${PRODUCT_QUERY} order by p.created_at`);
      return send(res, 200, rows);
    }

    const productMatch = url.pathname.match(/^\/products\/([0-9a-f-]+)$/);
    if (productMatch && req.method === 'GET') {
      const { rows } = await pool.query(`${PRODUCT_QUERY} where p.id = $1`, [productMatch[1]]);
      if (!rows.length) return send(res, 404, { error: 'not found' });
      return send(res, 200, rows[0]);
    }

    const reviewsMatch = url.pathname.match(/^\/products\/([0-9a-f-]+)\/reviews$/);
    if (reviewsMatch && req.method === 'GET') {
      const { rows } = await pool.query(
        'select * from reviews where product_id = $1 order by created_at desc',
        [reviewsMatch[1]]
      );
      return send(res, 200, rows);
    }

    if (url.pathname === '/orders' && req.method === 'POST') {
      const body = await readJsonBody(req);
      const { rows } = await pool.query(
        `insert into orders (listing_id, buyer_name, buyer_contact, quantity, status)
         values ($1, $2, $3, $4, 'pending') returning *`,
        [body.listing_id, body.buyer_name || 'Guest Buyer', body.buyer_contact || null, body.quantity || 1]
      );
      return send(res, 201, rows[0]);
    }

    // Orders for one artisan's products, across all their listings —
    // the Flutter app polls this for the Voice Order Manager (Phase 6).
    const artisanOrdersMatch = url.pathname.match(/^\/artisans\/([0-9a-f-]+)\/orders$/);
    if (artisanOrdersMatch && req.method === 'GET') {
      const { rows } = await pool.query(
        `select o.*, p.title_en, p.title_hi, l.channel
         from orders o
         join listings l on l.id = o.listing_id
         join products p on p.id = l.product_id
         where p.artisan_id = $1
         order by o.created_at desc`,
        [artisanOrdersMatch[1]]
      );
      return send(res, 200, rows);
    }

    // Cumulative earnings for one artisan — the Earnings Garden screen.
    const artisanEarningsMatch = url.pathname.match(/^\/artisans\/([0-9a-f-]+)\/earnings$/);
    if (artisanEarningsMatch && req.method === 'GET') {
      const { rows } = await pool.query(
        `select id, order_id, amount, created_at from earnings where artisan_id = $1 order by created_at`,
        [artisanEarningsMatch[1]]
      );
      const total = rows.reduce((sum, r) => sum + Number(r.amount), 0);
      return send(res, 200, { total, entries: rows });
    }

    // All of one artisan's products — the Flutter app's Catalog tab.
    const artisanProductsMatch = url.pathname.match(/^\/artisans\/([0-9a-f-]+)\/products$/);
    if (artisanProductsMatch && req.method === 'GET') {
      const { rows } = await pool.query(
        `${PRODUCT_QUERY} where a.id = $1 order by p.created_at desc`,
        [artisanProductsMatch[1]]
      );
      return send(res, 200, rows);
    }

    const clusterProductsMatch = url.pathname.match(/^\/clusters\/([0-9a-f-]+)\/products$/);
    if (clusterProductsMatch && req.method === 'GET') {
      const { rows } = await pool.query(
        `${PRODUCT_QUERY} where a.cluster_id = $1 and p.status = 'published' order by p.created_at`,
        [clusterProductsMatch[1]]
      );
      return send(res, 200, rows);
    }

    send(res, 404, { error: 'not found' });
  } catch (err) {
    console.error(err);
    send(res, 500, { error: 'internal error' });
  }
}).listen(PORT, async () => {
  await ensureTables();
  console.log(`gateway listening on ${PORT}`);
});
