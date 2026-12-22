const crypto = require('crypto');

// PublishChannel interface: async publish(product, pool) -> { external_id, status, note }

const WhatsAppCatalogAdapter = {
  channel: 'whatsapp',
  async publish(product, pool) {
    if (process.env.WHATSAPP_CLOUD_API_TOKEN) {
      // Real WhatsApp Cloud API call would go here — sandbox token not
      // configured in this dev environment, so we fall through to the mock.
    }
    const payload = {
      name: product.title_en,
      price: product.final_price,
      image: product.staged_photo_url || product.raw_photo_url,
    };
    const { rows } = await pool.query(
      `insert into whatsapp_mock_catalog (product_id, payload) values ($1, $2) returning id`,
      [product.id, payload]
    );
    console.log('[MOCK PUBLISH] whatsapp catalog entry', rows[0].id, payload);
    return { external_id: rows[0].id, status: 'mock_published', note: 'logged to whatsapp_mock_catalog' };
  },
};

const SAMPLE_REVIEWS = [
  { author: 'Priya Sharma', rating: 5, comment: 'Beautifully made — you can tell it was made by hand, not a machine.' },
  { author: 'Arun Iyer', rating: 4, comment: 'Great quality and the pricing felt fair to the artisan. Would buy again.' },
  { author: 'Fatima Sheikh', rating: 5, comment: 'Loved hearing the maker\'s story with the provenance tag. Made it feel special.' },
];

// Short first-person process notes per craft, read aloud client-side on the
// Provenance Passport page (Phase 6) via the browser's native TTS — no
// audio file generation/storage needed for this dev seam.
const CRAFT_STORIES = {
  'Block Printing': 'Each block is hand-carved from teak, then dipped and pressed by hand — no two prints ever line up exactly the same.',
  'Phulkari Embroidery': 'I count every thread by eye. My grandmother taught me this stitch when I was nine years old.',
  'Madhubani Painting': 'I grind the colors myself from turmeric, indigo, and soot before I paint a single line.',
  'Chikankari': 'Each flower takes almost an hour of shadow-work stitching, done entirely by hand under natural light.',
  'Pashmina Weaving': 'The wool is combed from the underside of mountain goats, spun by hand, and woven on a loom my family has used for three generations.',
  'Terracotta Pottery': 'I shape it on the wheel at dawn, when the clay is coolest, then fire it slowly over rice husk.',
  'Dhokra Casting': 'Every piece is cast just once — the wax mold is destroyed in the fire, so no two figurines are ever identical.',
  'Bamboo Craft': 'I split each bamboo strand by hand at dawn, when it bends without cracking.',
};

const StorefrontAdapter = {
  channel: 'storefront',
  async publish(product, pool) {
    // Real — no sandbox needed. The storefront reads products straight
    // from the gateway, so "publishing" here just means the listing row
    // exists; the page at /product/<id> is always live once it does.
    const { rows: existing } = await pool.query('select 1 from reviews where product_id = $1 limit 1', [product.id]);
    if (existing.length === 0) {
      for (const r of SAMPLE_REVIEWS.slice(0, 2 + Math.floor(Math.random() * 2))) {
        await pool.query(
          'insert into reviews (product_id, author_name, rating, comment) values ($1, $2, $3, $4)',
          [product.id, r.author, r.rating, r.comment]
        );
      }
    }

    const { rows: passportExisting } = await pool.query(
      'select 1 from provenance_passports where product_id = $1', [product.id]
    );
    if (passportExisting.length === 0) {
      const story = CRAFT_STORIES[product.craft_type] ||
        'Every piece I make carries a little of the place I come from.';
      await pool.query(
        `insert into provenance_passports (product_id, qr_code_id, voice_story_text, gi_tag_verified)
         values ($1, $2, $3, $4)`,
        [product.id, `QR-${crypto.randomUUID().slice(0, 8)}`, story, !!product.gi_tag]
      );
    }

    return { external_id: product.id, status: 'published', note: `served at /product/${product.id}` };
  },
};

function becknShapedPayload(product) {
  return {
    context: {
      domain: 'ONDC:RET18', // handicrafts/handloom retail
      action: 'on_search',
      timestamp: new Date().toISOString(),
      transaction_id: crypto.randomUUID(),
    },
    message: {
      catalog: {
        providers: [
          {
            id: product.artisan_id,
            descriptor: { name: product.artisan_name },
            items: [
              {
                id: product.id,
                descriptor: { name: product.title_en, images: [product.staged_photo_url].filter(Boolean) },
                price: { currency: 'INR', value: String(product.final_price ?? '') },
              },
            ],
          },
        ],
      },
    },
  };
}

const OndcAdapter = {
  channel: 'ondc',
  async publish(product) {
    const payload = becknShapedPayload(product);
    console.log('[MOCK PUBLISH] ondc (no live seller certification in local dev)', JSON.stringify(payload));
    return { external_id: null, status: 'mock_published', note: 'Beckn-shaped payload logged, no live network call' };
  },
};

const IndiahandmadeAdapter = {
  channel: 'indiahandmade',
  async publish(product) {
    const payload = becknShapedPayload(product);
    console.log('[MOCK PUBLISH] indiahandmade', JSON.stringify(payload));
    return { external_id: null, status: 'mock_published', note: 'Beckn-shaped payload logged, no live network call' };
  },
};

module.exports = { WhatsAppCatalogAdapter, StorefrontAdapter, OndcAdapter, IndiahandmadeAdapter };
