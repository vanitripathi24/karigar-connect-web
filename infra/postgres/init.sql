-- Karigar Connect schema (Phase 1). Runs automatically on first container
-- boot via docker-entrypoint-initdb.d. Re-seed by dropping the pgdata volume.

CREATE EXTENSION IF NOT EXISTS vector;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE clusters (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name          text NOT NULL,
  region        text NOT NULL,
  coordinator_name    text,
  coordinator_contact text
);

CREATE TABLE artisans (
  id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name           text NOT NULL,
  language       text NOT NULL,           -- dialect/language for voice onboarding & TTS
  craft_type     text NOT NULL,
  location       text NOT NULL,
  onboarded_via_voice boolean NOT NULL DEFAULT false,
  cluster_id     uuid REFERENCES clusters(id),
  pm_vishwakarma_id text,
  gi_tag         text,
  track_record_completed_orders int NOT NULL DEFAULT 0,
  created_at     timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE products (
  id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  artisan_id       uuid NOT NULL REFERENCES artisans(id),
  raw_photo_url    text,
  ai_photo_url     text,
  staged_photo_url text,
  title_en         text,
  title_hi         text,
  description_en   text,
  description_hi   text,
  attributes       jsonb NOT NULL DEFAULT '{}'::jsonb, -- material, size, craft_type, motif, care
  status           text NOT NULL DEFAULT 'draft'
                     CHECK (status IN ('draft','priced','published')),
  created_at       timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE price_suggestions (
  id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id       uuid NOT NULL REFERENCES products(id),
  embedding        vector(512),
  comparable_ids   uuid[] NOT NULL DEFAULT '{}',
  market_band_low  numeric,
  market_band_high numeric,
  fair_floor       numeric,
  final_price      numeric,
  confidence       numeric,
  rationale_text   text,
  created_at       timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE listings (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id    uuid NOT NULL REFERENCES products(id),
  channel       text NOT NULL CHECK (channel IN ('ondc','gem','whatsapp','indiahandmade','storefront')),
  external_id   text,
  published_at  timestamptz,
  status        text NOT NULL DEFAULT 'pending'
);

CREATE TABLE orders (
  id                    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  listing_id            uuid NOT NULL REFERENCES listings(id),
  buyer_name            text,
  buyer_contact         text,
  quantity              int NOT NULL DEFAULT 1,
  status                text NOT NULL DEFAULT 'pending'
                          CHECK (status IN ('pending','accepted','shipped','delivered')),
  voice_notification_log text,
  created_at            timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE earnings (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  artisan_id   uuid NOT NULL REFERENCES artisans(id),
  order_id     uuid REFERENCES orders(id),
  amount       numeric NOT NULL,
  created_at   timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE provenance_passports (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id      uuid NOT NULL REFERENCES products(id),
  qr_code_id      text NOT NULL UNIQUE,
  voice_story_audio_url text,
  gi_tag_verified boolean NOT NULL DEFAULT false
);

CREATE TABLE scheme_matches (
  id                        uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  artisan_id                uuid NOT NULL REFERENCES artisans(id),
  scheme_name               text NOT NULL,
  eligibility_status        text NOT NULL,
  prefilled_application_json jsonb
);

-- market_comparables (synthetic pricing market data, Phase 4) is created
-- and seeded by services/pricing/seed_comparables.py, not here, since its
-- rows need real CLIP embeddings computed in Python.

CREATE TABLE escrow_orders (
  id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id         uuid NOT NULL REFERENCES orders(id),
  total_amount     numeric NOT NULL,
  tranche_1_status text NOT NULL DEFAULT 'pending',
  tranche_2_status text NOT NULL DEFAULT 'pending',
  tranche_3_status text NOT NULL DEFAULT 'pending',
  deadline         timestamptz NOT NULL,
  refund_triggered boolean NOT NULL DEFAULT false
);

-- ---------------------------------------------------------------------
-- Seed data: 3 clusters, 8 artisans, 15 products at various pipeline
-- stages, so every later phase renders against real rows.
-- ---------------------------------------------------------------------

INSERT INTO clusters (id, name, region, coordinator_name, coordinator_contact) VALUES
  ('11111111-1111-1111-1111-111111111111', 'Jaipur Block Print Cluster', 'Rajasthan', 'Meena Sharma', '+91-9800000001'),
  ('11111111-1111-1111-1111-111111111112', 'Punjab Phulkari Cluster', 'Punjab', 'Gurpreet Kaur', '+91-9800000002'),
  ('11111111-1111-1111-1111-111111111113', 'Bastar Dhokra Cluster', 'Chhattisgarh', 'Ramesh Netam', '+91-9800000003');

INSERT INTO artisans (id, name, language, craft_type, location, onboarded_via_voice, cluster_id, pm_vishwakarma_id, gi_tag, track_record_completed_orders) VALUES
  ('22222222-2222-2222-2222-222222222221', 'Asha Devi',       'Hindi',     'Block Printing',  'Jaipur, Rajasthan',   true,  '11111111-1111-1111-1111-111111111111', 'PMV-RJ-1001', 'Sanganeri Print', 14),
  ('22222222-2222-2222-2222-222222222222', 'Harpreet Singh',  'Punjabi',   'Phulkari Embroidery', 'Amritsar, Punjab', true,  '11111111-1111-1111-1111-111111111112', 'PMV-PB-2002', 'Phulkari', 22),
  ('22222222-2222-2222-2222-222222222223', 'Sunita Kumari',   'Maithili',  'Madhubani Painting', 'Madhubani, Bihar',  true,  NULL, 'PMV-BR-3003', 'Madhubani Painting', 6),
  ('22222222-2222-2222-2222-222222222224', 'Iqbal Ahmed',     'Urdu',      'Chikankari',      'Lucknow, Uttar Pradesh', false, NULL, NULL, 'Lucknow Chikan', 3),
  ('22222222-2222-2222-2222-222222222225', 'Yasmeen Bano',    'Kashmiri',  'Pashmina Weaving', 'Srinagar, Jammu & Kashmir', true, NULL, 'PMV-JK-4004', 'Kashmir Pashmina', 9),
  ('22222222-2222-2222-2222-222222222226', 'Ramesh Prajapati','Hindi',     'Terracotta Pottery', 'Khurja, Uttar Pradesh', false, NULL, NULL, NULL, 1),
  ('22222222-2222-2222-2222-222222222227', 'Sona Netam',      'Gondi',     'Dhokra Metal Casting', 'Bastar, Chhattisgarh', true, '11111111-1111-1111-1111-111111111113', 'PMV-CG-5005', 'Bastar Dhokra', 17),
  ('22222222-2222-2222-2222-222222222228', 'Pranjal Bora',    'Assamese',  'Bamboo Craft',    'Majuli, Assam',       true, NULL, NULL, NULL, 0);

INSERT INTO products (id, artisan_id, raw_photo_url, ai_photo_url, staged_photo_url, title_en, title_hi, description_en, description_hi, attributes, status) VALUES
  ('33333333-3333-3333-3333-333333333301', '22222222-2222-2222-2222-222222222221', '/seed/raw/p01.jpg', NULL, NULL, NULL, NULL, NULL, NULL, '{}', 'draft'),
  ('33333333-3333-3333-3333-333333333302', '22222222-2222-2222-2222-222222222221', '/seed/raw/p02.jpg', '/seed/ai/p02.jpg', '/seed/staged/p02.jpg', 'Hand Block-Printed Cotton Dupatta', 'हाथ से छपी सूती दुपट्टा', 'A lightweight cotton dupatta hand block-printed with traditional Sanganeri motifs.', 'पारंपरिक सांगानेरी बूटों से हाथ से छपी हल्की सूती दुपट्टा।', '{"material":"cotton","size":"2.5m x 1m","craft_type":"block printing","motif":"floral sanganeri","care":"hand wash cold"}', 'priced'),
  ('33333333-3333-3333-3333-333333333303', '22222222-2222-2222-2222-222222222221', '/seed/raw/p03.jpg', '/seed/ai/p03.jpg', '/seed/staged/p03.jpg', 'Block-Printed Table Runner', 'ब्लॉक प्रिंट टेबल रनर', 'Cotton table runner featuring indigo block-print work.', 'नील ब्लॉक प्रिंट वाला सूती टेबल रनर।', '{"material":"cotton","size":"180cm x 35cm","craft_type":"block printing","motif":"indigo geometric","care":"machine wash gentle"}', 'published'),
  ('33333333-3333-3333-3333-333333333304', '22222222-2222-2222-2222-222222222222', '/seed/raw/p04.jpg', NULL, NULL, NULL, NULL, NULL, NULL, '{}', 'draft'),
  ('33333333-3333-3333-3333-333333333305', '22222222-2222-2222-2222-222222222222', '/seed/raw/p05.jpg', '/seed/ai/p05.jpg', '/seed/staged/p05.jpg', 'Phulkari Embroidered Dupatta', 'फुलकारी दुपट्टा', 'Vibrant Phulkari hand-embroidered dupatta in traditional geometric patterns.', 'पारंपरिक ज्यामितीय पैटर्न में जीवंत फुलकारी हाथ की कढ़ाई वाली दुपट्टा।', '{"material":"silk","size":"2.3m x 1.1m","craft_type":"phulkari embroidery","motif":"geometric floral","care":"dry clean only"}', 'priced'),
  ('33333333-3333-3333-3333-333333333306', '22222222-2222-2222-2222-222222222222', '/seed/raw/p06.jpg', '/seed/ai/p06.jpg', '/seed/staged/p06.jpg', 'Phulkari Embroidered Cushion Cover', 'फुलकारी कुशन कवर', 'A pair of cushion covers with hand-embroidered Phulkari work.', 'हाथ से कढ़ाई की गई फुलकारी वाले कुशन कवर की जोड़ी।', '{"material":"cotton-silk blend","size":"40cm x 40cm","craft_type":"phulkari embroidery","motif":"sun motif","care":"dry clean only"}', 'published'),
  ('33333333-3333-3333-3333-333333333307', '22222222-2222-2222-2222-222222222223', '/seed/raw/p07.jpg', NULL, NULL, NULL, NULL, NULL, NULL, '{}', 'draft'),
  ('33333333-3333-3333-3333-333333333308', '22222222-2222-2222-2222-222222222223', '/seed/raw/p08.jpg', '/seed/ai/p08.jpg', NULL, 'Madhubani Painted Canvas — Village Life', 'मधुबनी पेंटिंग — गांव जीवन', 'Hand-painted Madhubani artwork on canvas depicting rural village life.', 'ग्रामीण जीवन को दर्शाती कैनवास पर हाथ से बनी मधुबनी पेंटिंग।', '{"material":"canvas, natural dyes","size":"45cm x 30cm","craft_type":"madhubani painting","motif":"village life","care":"keep away from direct sunlight"}', 'priced'),
  ('33333333-3333-3333-3333-333333333309', '22222222-2222-2222-2222-222222222224', '/seed/raw/p09.jpg', NULL, NULL, NULL, NULL, NULL, NULL, '{}', 'draft'),
  ('33333333-3333-3333-3333-333333333310', '22222222-2222-2222-2222-222222222224', '/seed/raw/p10.jpg', '/seed/ai/p10.jpg', '/seed/staged/p10.jpg', 'Chikankari Hand-Embroidered Kurta', 'चिकनकारी कुर्ता', 'White cotton kurta with fine Lucknawi Chikankari hand embroidery.', 'बारीक लखनवी चिकनकारी हाथ की कढ़ाई वाला सफेद सूती कुर्ता।', '{"material":"cotton","size":"M","craft_type":"chikankari","motif":"jaali floral","care":"hand wash cold"}', 'published'),
  ('33333333-3333-3333-3333-333333333311', '22222222-2222-2222-2222-222222222225', '/seed/raw/p11.jpg', '/seed/ai/p11.jpg', '/seed/staged/p11.jpg', 'Handwoven Pashmina Shawl', 'हाथ से बुना पश्मीना शॉल', 'Authentic hand-woven Kashmiri Pashmina shawl, soft and warm.', 'असली हाथ से बुना कश्मीरी पश्मीना शॉल, मुलायम और गर्म।', '{"material":"pashmina wool","size":"2m x 1m","craft_type":"pashmina weaving","motif":"plain weave","care":"dry clean only"}', 'priced'),
  ('33333333-3333-3333-3333-333333333312', '22222222-2222-2222-2222-222222222226', '/seed/raw/p12.jpg', NULL, NULL, NULL, NULL, NULL, NULL, '{}', 'draft'),
  ('33333333-3333-3333-3333-333333333313', '22222222-2222-2222-2222-222222222226', '/seed/raw/p13.jpg', '/seed/ai/p13.jpg', NULL, 'Terracotta Painted Flower Vase', 'टेराकोटा फूलदान', 'Hand-thrown terracotta vase with traditional painted motifs.', 'पारंपरिक चित्रित रूपांकनों वाला हाथ से बना टेराकोटा फूलदान।', '{"material":"terracotta clay","size":"25cm height","craft_type":"pottery","motif":"painted floral","care":"wipe with dry cloth"}', 'priced'),
  ('33333333-3333-3333-3333-333333333314', '22222222-2222-2222-2222-222222222227', '/seed/raw/p14.jpg', '/seed/ai/p14.jpg', '/seed/staged/p14.jpg', 'Dhokra Brass Tribal Figurine', 'ढोकरा पीतल मूर्ति', 'Lost-wax cast brass figurine in traditional Bastar Dhokra style.', 'पारंपरिक बस्तर ढोकरा शैली में ढली पीतल की मूर्ति।', '{"material":"brass","size":"15cm height","craft_type":"dhokra casting","motif":"tribal figure","care":"wipe with dry cloth"}', 'published'),
  ('33333333-3333-3333-3333-333333333315', '22222222-2222-2222-2222-222222222228', '/seed/raw/p15.jpg', '/seed/ai/p15.jpg', NULL, 'Handwoven Bamboo Basket', 'बांस की टोकरी', 'Durable handwoven bamboo storage basket from Majuli artisans.', 'माजुली के कारीगरों द्वारा हाथ से बुनी टिकाऊ बांस की टोकरी।', '{"material":"bamboo","size":"30cm dia","craft_type":"bamboo craft","motif":"herringbone weave","care":"keep dry"}', 'priced');
