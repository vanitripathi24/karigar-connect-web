const http = require('http');
const { Pool } = require('pg');

const PORT = process.env.PORT || 8005;
const pool = new Pool({ connectionString: process.env.DATABASE_URL });

// Eligibility gate from Phase 7: GI-tag on file OR a track record of
// completed orders. N is a documented, configurable assumption.
const TRACK_RECORD_THRESHOLD = 5;
const TRANCHE_PCT = [0.3, 0.4, 0.3]; // materials / midpoint / dispatch

async function ensureSchema() {
  try {
    // Commission-a-Craft pre-funds a production run before any listing/order
    // exists yet, so escrow_orders needs its own artisan_id and order_id
    // has to become optional (Phase 1's schema assumed order-first).
    await pool.query('alter table escrow_orders add column if not exists artisan_id uuid references artisans(id)');
    await pool.query('alter table escrow_orders alter column order_id drop not null');
  } catch (err) {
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

function trancheAmounts(totalAmount) {
  return TRANCHE_PCT.map((pct) => Math.round(totalAmount * pct * 100) / 100);
}

function releasedAmount(escrow) {
  const [t1, t2, t3] = trancheAmounts(Number(escrow.total_amount));
  let sum = 0;
  if (escrow.tranche_1_status === 'released') sum += t1;
  if (escrow.tranche_2_status === 'released') sum += t2;
  if (escrow.tranche_3_status === 'released') sum += t3;
  return Math.round(sum * 100) / 100;
}

http.createServer(async (req, res) => {
  if (req.method === 'OPTIONS') return send(res, 204, {});
  const url = new URL(req.url, `http://${req.headers.host}`);

  try {
    if (url.pathname === '/health') return send(res, 200, { status: 'ok' });

    if (url.pathname === '/escrow/create' && req.method === 'POST') {
      const body = await readJsonBody(req);
      const { rows: artisanRows } = await pool.query(
        'select gi_tag, track_record_completed_orders from artisans where id = $1',
        [body.artisan_id]
      );
      if (!artisanRows.length) return send(res, 404, { error: 'artisan not found' });
      const artisan = artisanRows[0];
      const eligible = artisan.gi_tag !== null || artisan.track_record_completed_orders >= TRACK_RECORD_THRESHOLD;
      if (!eligible) {
        return send(res, 403, {
          error: 'not eligible for Commission-a-Craft escrow',
          reason: `requires a GI tag on file or ${TRACK_RECORD_THRESHOLD}+ completed orders ` +
            `(has ${artisan.track_record_completed_orders}, gi_tag: ${artisan.gi_tag ?? 'none'})`,
        });
      }

      const deadlineDays = body.deadline_days ?? 14;
      const { rows } = await pool.query(
        `insert into escrow_orders (artisan_id, total_amount, deadline)
         values ($1, $2, now() + ($3 || ' days')::interval)
         returning *`,
        [body.artisan_id, body.total_amount, deadlineDays]
      );
      const escrow = rows[0];
      const [t1, t2, t3] = trancheAmounts(Number(escrow.total_amount));
      return send(res, 201, { ...escrow, tranche_amounts: { 1: t1, 2: t2, 3: t3 } });
    }

    const trancheMatch = url.pathname.match(/^\/escrow\/tranche\/([123])\/release$/);
    if (trancheMatch && req.method === 'POST') {
      const n = Number(trancheMatch[1]);
      const body = await readJsonBody(req);
      const { rows } = await pool.query('select * from escrow_orders where id = $1', [body.escrow_id]);
      if (!rows.length) return send(res, 404, { error: 'escrow order not found' });
      const escrow = rows[0];

      if (escrow.refund_triggered) {
        return send(res, 409, { error: 'escrow already refunded — past deadline' });
      }
      for (let i = 1; i < n; i++) {
        if (escrow[`tranche_${i}_status`] !== 'released') {
          return send(res, 409, { error: `tranche ${i} must be released before tranche ${n}` });
        }
      }
      if (escrow[`tranche_${n}_status`] === 'released') {
        return send(res, 409, { error: `tranche ${n} already released` });
      }

      await pool.query(`update escrow_orders set tranche_${n}_status = 'released' where id = $1`, [escrow.id]);
      const { rows: updatedRows } = await pool.query('select * from escrow_orders where id = $1', [escrow.id]);
      const updated = updatedRows[0];
      const amounts = trancheAmounts(Number(updated.total_amount));
      return send(res, 200, {
        escrow_id: updated.id,
        tranche: n,
        amount_released: amounts[n - 1],
        total_released: releasedAmount(updated),
        escrow: updated,
      });
    }

    if (url.pathname === '/escrow/check-deadlines' && req.method === 'POST') {
      const { rows } = await pool.query(
        `select * from escrow_orders
         where refund_triggered = false and deadline < now()
           and not (tranche_1_status = 'released' and tranche_2_status = 'released' and tranche_3_status = 'released')`
      );
      const flagged = [];
      for (const escrow of rows) {
        const refundAmount = Math.round((Number(escrow.total_amount) - releasedAmount(escrow)) * 100) / 100;
        await pool.query('update escrow_orders set refund_triggered = true where id = $1', [escrow.id]);
        flagged.push({ escrow_id: escrow.id, refund_amount: refundAmount });
      }
      return send(res, 200, { flagged });
    }

    const getMatch = url.pathname.match(/^\/escrow\/([0-9a-f-]+)$/);
    if (getMatch && req.method === 'GET') {
      const { rows } = await pool.query('select * from escrow_orders where id = $1', [getMatch[1]]);
      if (!rows.length) return send(res, 404, { error: 'not found' });
      const escrow = rows[0];
      const amounts = trancheAmounts(Number(escrow.total_amount));
      return send(res, 200, { ...escrow, tranche_amounts: { 1: amounts[0], 2: amounts[1], 3: amounts[2] } });
    }

    send(res, 404, { error: 'not found' });
  } catch (err) {
    console.error(err);
    send(res, 500, { error: 'internal error' });
  }
}).listen(PORT, async () => {
  await ensureSchema();
  console.log(`escrow listening on ${PORT}`);
});
