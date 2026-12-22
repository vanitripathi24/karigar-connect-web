const http = require('http');
const { Pool } = require('pg');
const { WhatsAppCatalogAdapter, StorefrontAdapter, OndcAdapter, IndiahandmadeAdapter } = require('./channels');

const PORT = process.env.PORT || 8003;
const pool = new Pool({ connectionString: process.env.DATABASE_URL });
const CHANNELS = [WhatsAppCatalogAdapter, StorefrontAdapter, OndcAdapter, IndiahandmadeAdapter];

async function ensureTables() {
  try {
    await pool.query(`
      create table if not exists whatsapp_mock_catalog (
        id uuid primary key default gen_random_uuid(),
        product_id uuid not null references products(id),
        payload jsonb not null,
        created_at timestamptz not null default now()
      )
    `);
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
    // Another service instance's concurrent "create table if not exists"
    // can race this one on the pg_type catalog — the table exists either
    // way, so it's safe to ignore.
    if (err.code !== '23505') throw err;
  }
}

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

const PRODUCT_QUERY = `
  select p.*, a.name as artisan_name, a.id as artisan_id, a.gi_tag, a.craft_type,
         ps.final_price
  from products p
  join artisans a on a.id = p.artisan_id
  left join lateral (
    select * from price_suggestions where product_id = p.id order by created_at desc limit 1
  ) ps on true
  where p.id = $1
`;

http.createServer(async (req, res) => {
  if (req.method === 'OPTIONS') return send(res, 204, {});
  const url = new URL(req.url, `http://${req.headers.host}`);

  try {
    if (url.pathname === '/health') return send(res, 200, { status: 'ok' });

    if (url.pathname === '/publish/all' && req.method === 'POST') {
      const body = await readJsonBody(req);
      const { rows } = await pool.query(PRODUCT_QUERY, [body.product_id]);
      if (!rows.length) return send(res, 404, { error: 'product not found' });
      const product = rows[0];

      const results = {};
      for (const adapter of CHANNELS) {
        try {
          const result = await adapter.publish(product, pool);
          await pool.query(
            `insert into listings (product_id, channel, external_id, published_at, status)
             values ($1, $2, $3, now(), $4)`,
            [product.id, adapter.channel, result.external_id, result.status]
          );
          results[adapter.channel] = { ok: true, ...result };
        } catch (err) {
          results[adapter.channel] = { ok: false, error: err.message };
        }
      }
      await pool.query(`update products set status = 'published' where id = $1`, [product.id]);
      return send(res, 200, { product_id: product.id, channels: results });
    }

    send(res, 404, { error: 'not found' });
  } catch (err) {
    console.error(err);
    send(res, 500, { error: 'internal error' });
  }
}).listen(PORT, async () => {
  await ensureTables();
  console.log(`publishing listening on ${PORT}`);
});
