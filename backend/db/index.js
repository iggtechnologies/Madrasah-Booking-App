const fs = require('fs');
const path = require('path');
const { Pool } = require('pg');
const { DEFAULT_ROOMS, DEFAULT_SLOTS, DEFAULT_DEPTS, DEFAULT_ROSTER } = require('./seed');

const DATA_DIR = path.join(__dirname, '..', 'data');
const DATA_FILE = path.join(DATA_DIR, 'db.json');

let pool = null;
let usePg = false;
let writeQueue = Promise.resolve();

function loadLocal() {
  if (!fs.existsSync(DATA_DIR)) fs.mkdirSync(DATA_DIR, { recursive: true });
  if (!fs.existsSync(DATA_FILE)) {
    const init = {
      rooms: DEFAULT_ROOMS,
      config: { slots: DEFAULT_SLOTS, depts: DEFAULT_DEPTS },
      roster: DEFAULT_ROSTER,
      sessions: [],
      entries: [],
      blocks: [],
      schedules: [],
    };
    fs.writeFileSync(DATA_FILE, JSON.stringify(init, null, 2));
    return init;
  }
  return JSON.parse(fs.readFileSync(DATA_FILE, 'utf8'));
}

function saveLocal(data) {
  if (!fs.existsSync(DATA_DIR)) fs.mkdirSync(DATA_DIR, { recursive: true });
  const tmp = DATA_FILE + '.tmp';
  fs.writeFileSync(tmp, JSON.stringify(data, null, 2));
  fs.renameSync(tmp, DATA_FILE);
}

async function initDb() {
  const conn = process.env.DATABASE_URL;
  if (conn) {
    try {
      const needsSsl =
        conn.includes('render.com') ||
        conn.includes('supabase.co') ||
        conn.includes('supabase.com') ||
        conn.includes('sslmode=require') ||
        process.env.PGSSL === 'true';
      pool = new Pool({
        connectionString: conn,
        ...(needsSsl ? { ssl: { rejectUnauthorized: false } } : {}),
      });
      const schemaSql = fs.readFileSync(path.join(__dirname, 'schema.sql'), 'utf8');
      await pool.query(schemaSql);
      await pool.query('ALTER TABLE blocks ADD COLUMN IF NOT EXISTS start_time CHAR(5)');
      await pool.query('ALTER TABLE blocks ADD COLUMN IF NOT EXISTS end_time CHAR(5)');
      usePg = true;
      await seedPg();
      console.log('Connected to PostgreSQL database.');
      return;
    } catch (err) {
      console.warn('PostgreSQL unavailable, falling back to local persistent store:', err.message);
      pool = null;
      usePg = false;
    }
  }
  loadLocal();
  console.log('Using local persistent database at backend/data/db.json');
}

async function seedPg() {
  const { rows: roomRows } = await pool.query('SELECT COUNT(*)::int AS c FROM rooms');
  if (roomRows[0].c === 0) {
    for (const r of DEFAULT_ROOMS) {
      await pool.query(
        'INSERT INTO rooms (id, name, capacity, sort_order, active, only_dept, map_json) VALUES ($1,$2,$3,$4,$5,$6,$7)',
        [r.id, r.name, r.capacity, r.order, r.active, r.onlyDept, JSON.stringify(r.map)]
      );
    }
  }
  const { rows: cfgRows } = await pool.query("SELECT id FROM app_config WHERE id = 'main'");
  if (cfgRows.length === 0) {
    await pool.query(
      "INSERT INTO app_config (id, slots_json, depts_json) VALUES ('main', $1, $2)",
      [JSON.stringify(DEFAULT_SLOTS), JSON.stringify(DEFAULT_DEPTS)]
    );
  }
  const { rows: rosterRows } = await pool.query('SELECT COUNT(*)::int AS c FROM roster');
  if (rosterRows[0].c === 0) {
    for (const p of DEFAULT_ROSTER) {
      await pool.query(
        'INSERT INTO roster (its, name, dept, role, password_hash, last_sign_in_at) VALUES ($1,$2,$3,$4,$5,$6)',
        [p.id, p.name, p.dept, p.role, p.passwordHash, p.lastSignInAt]
      );
    }
  }
}

function withTransaction(fn) {
  const run = writeQueue.then(async () => {
    if (usePg) {
      const client = await pool.connect();
      try {
        await client.query('BEGIN');
        const state = await readStatePg(client);
        const result = await fn(state, {
          isPg: true,
          client,
          commitLocal: () => {},
        });
        await client.query('COMMIT');
        return result;
      } catch (e) {
        await client.query('ROLLBACK');
        throw e;
      } finally {
        client.release();
      }
    } else {
      const state = loadLocal();
      const result = await fn(state, {
        isPg: false,
        commitLocal: () => saveLocal(state),
      });
      return result;
    }
  });
  writeQueue = run.catch(() => {});
  return run;
}

async function readStatePg(clientOrPool = pool) {
  const [rooms, cfg, roster, sessions, entries, blocks, schedules] = await Promise.all([
    clientOrPool.query('SELECT * FROM rooms ORDER BY sort_order ASC, name ASC'),
    clientOrPool.query("SELECT * FROM app_config WHERE id = 'main'"),
    clientOrPool.query('SELECT * FROM roster'),
    clientOrPool.query('SELECT * FROM sessions'),
    clientOrPool.query('SELECT * FROM entries'),
    clientOrPool.query('SELECT * FROM blocks'),
    clientOrPool.query('SELECT * FROM schedules'),
  ]);
  return {
    rooms: rooms.rows.map((r) => ({
      id: r.id,
      name: r.name,
      capacity: r.capacity,
      order: r.sort_order,
      active: r.active,
      onlyDept: r.only_dept,
      map: r.map_json || [],
    })),
    config: cfg.rows[0]
      ? { slots: cfg.rows[0].slots_json || [], depts: cfg.rows[0].depts_json || [] }
      : { slots: [], depts: [] },
    roster: roster.rows.map((p) => ({
      id: p.its,
      name: p.name,
      dept: p.dept,
      role: p.role,
      passwordHash: p.password_hash,
      lastSignInAt: p.last_sign_in_at ? Number(p.last_sign_in_at) : null,
    })),
    sessions: sessions.rows.map((s) => ({
      token: s.token,
      its: s.its,
      createdAt: Number(s.created_at),
    })),
    entries: entries.rows.map((e) => ({
      id: e.id,
      kind: e.kind,
      status: e.status,
      room: e.room,
      date: e.date,
      start: e.start_time,
      end: e.end_time,
      by: e.by_its,
      at: Number(e.at_ts),
      reason: e.reason,
      title: e.title,
      people: e.people,
      dept: e.dept,
      adminBy: e.admin_by,
      adminAt: e.admin_at ? Number(e.admin_at) : null,
      adminNote: e.admin_note,
      headBy: e.head_by,
      headAt: e.head_at ? Number(e.head_at) : null,
      headNote: e.head_note,
      rejBy: e.rej_by,
      rejAt: e.rej_at ? Number(e.rej_at) : null,
      rejNote: e.rej_note,
      rejStage: e.rej_stage,
      cancelBy: e.cancel_by,
      cancelAt: e.cancel_at ? Number(e.cancel_at) : null,
    })),
    blocks: blocks.rows.map((b) => ({
      id: b.id,
      mode: b.mode,
      date: b.date,
      dow: b.dow,
      room: b.room,
      start: b.start_time || null,
      end: b.end_time || null,
      reason: b.reason,
      by: b.by_its,
      at: Number(b.at_ts),
    })),
    schedules: schedules.rows.map((s) => ({
      id: s.id,
      name: s.name,
      at: Number(s.at_ts),
      by: s.by_its,
      from: s.from_date,
      to: s.to_date,
      rows: s.rows_json || [],
    })),
  };
}

async function getState() {
  if (usePg) return readStatePg();
  return loadLocal();
}

module.exports = {
  initDb,
  getState,
  withTransaction,
  isPg: () => usePg,
};
