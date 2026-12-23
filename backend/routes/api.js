const express = require('express');
const crypto = require('crypto');
const { getState, withTransaction } = require('../db');
const { requireAuth, requireAdmin } = require('./auth');

const router = express.Router();

const ACTIVE = ['pending_admin', 'pending_head', 'approved'];
const mins = (t) => {
  const [a, b] = String(t || '').split(':').map(Number);
  return a * 60 + (b || 0);
};
const overlap = (a, b, c, d) => a < d && c < b;
const todayStr = () => {
  const d = new Date();
  const pad = (n) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
};
const addDays = (s, n) => {
  const [y, m, d] = s.split('-').map(Number);
  const dt = new Date(y, m - 1, d);
  dt.setDate(dt.getDate() + n);
  const pad = (v) => String(v).padStart(2, '0');
  return `${dt.getFullYear()}-${pad(dt.getMonth() + 1)}-${pad(dt.getDate())}`;
};
const dowOf = (s) => {
  const [y, m, d] = s.split('-').map(Number);
  return new Date(y, m - 1, d).getDay();
};
const slug = (s) =>
  String(s)
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-|-$/g, '')
    .slice(0, 40) || 'room';

function dayBlock(blocks, date, roomId, s, e) {
  const dow = dowOf(date);
  return (
    blocks.find(
      (b) =>
        (b.room === 'all' || b.room === roomId) &&
        (b.mode === 'weekday' ? Number(b.dow) === dow : b.date === date) &&
        (!b.start || !b.end || (s !== undefined && e !== undefined && overlap(s, e, mins(b.start), mins(b.end))))
    ) || null
  );
}

function findConflict(state, room, date, s, e) {
  const blk = dayBlock(state.blocks, date, room, s, e);
  if (blk) {
    const timeInfo = blk.start && blk.end ? ` (${blk.start}–${blk.end})` : '';
    return `That time is blocked${timeInfo}${blk.reason ? ': ' + blk.reason : ''}.`;
  }

  const activeEntries = state.entries.filter(
    (x) => x.date === date && (x.kind === 'booking' ? ACTIVE.includes(x.status) : true)
  );
  const csvRows = [];
  for (const sc of state.schedules) {
    for (const r of sc.rows || []) {
      if (r.date === date) {
        csvRows.push({
          ...r,
          state: r.kind === 'booking' ? 'approved' : r.kind,
        });
      }
    }
  }
  const all = [
    ...activeEntries.map((x) => ({ ...x, state: x.kind === 'booking' ? x.status : x.kind })),
    ...csvRows,
  ];
  const hit = all.find(
    (i) =>
      (i.room === room || i.room === 'all' || room === 'all') &&
      overlap(s, e, mins(i.start), mins(i.end))
  );
  if (hit) {
    return `That time is already taken (${hit.state}, ${hit.start} to ${hit.end}). Pick another slot.`;
  }
  return null;
}

// Get full app state (filtered to last 90 days for entries)
router.get('/state', requireAuth, async (req, res) => {
  const state = await getState();
  const cutoff = addDays(todayStr(), -90);
  const entries = state.entries.filter((e) => e.date >= cutoff);
  const roster = state.roster.map((r) => ({
    id: r.id,
    name: r.name,
    dept: r.dept,
    role: r.role,
    hasPassword: !!r.passwordHash,
    lastSignInAt: r.lastSignInAt || null,
  }));
  res.json({
    rooms: state.rooms,
    config: state.config,
    entries,
    blocks: state.blocks,
    schedules: state.schedules,
    roster,
  });
});

// Create booking, reservation, or block (transactional clash check)
router.post('/entries', requireAuth, async (req, res) => {
  const isAdmin = req.user.role === 'admin';
  const kind = isAdmin && ['booking', 'reserved', 'blocked'].includes(req.body.kind) ? req.body.kind : 'booking';
  const roomId = String(req.body.room || '').trim();
  const date = String(req.body.date || '').trim();
  const start = String(req.body.start || '').trim();
  const end = String(req.body.end || '').trim();
  const reason = String(req.body.reason || '').trim().slice(0, 300);
  const people = parseInt(req.body.people, 10) || 0;
  const dept = isAdmin ? String(req.body.dept || '').trim() : req.user.dept || String(req.body.dept || '').trim();

  if (!roomId) return res.status(400).json({ error: 'Choose a room.' });
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date) || date < todayStr()) {
    return res.status(400).json({ error: 'Choose today or a later day.' });
  }
  if (!start || !end || mins(end) <= mins(start)) {
    return res.status(400).json({ error: 'Choose a start and an end time.' });
  }
  if (!reason) {
    return res.status(400).json({ error: kind === 'booking' ? 'Give a reason for the meeting.' : 'Give a short label.' });
  }

  try {
    const entry = await withTransaction(async (state, ctx) => {
      const room = state.rooms.find((r) => r.id === roomId && r.active !== false);
      if (!room) throw { status: 404, message: 'Room not found or hidden.' };
      if (kind === 'booking') {
        if (room.onlyDept && !isAdmin && req.user.dept !== room.onlyDept) {
          throw { status: 403, message: `${room.name} can only be booked by ${room.onlyDept}.` };
        }
        if (room.onlyDept && dept !== room.onlyDept) {
          throw { status: 400, message: `${room.name} can only be booked by ${room.onlyDept}.` };
        }
        if (!dept) throw { status: 400, message: 'A department is required.' };
        if (people < 1) throw { status: 400, message: 'Enter the number of people.' };
        if (room.capacity && people > room.capacity) {
          throw { status: 400, message: `${room.name} seats ${room.capacity}. Choose a larger room or fewer people.` };
        }
      }

      const clash = findConflict(state, roomId, date, mins(start), mins(end));
      if (clash) throw { status: 409, message: clash };

      const id = crypto.randomUUID();
      const now = Date.now();
      const doc =
        kind === 'booking'
          ? {
              id,
              kind: 'booking',
              status: isAdmin ? 'approved' : 'pending_admin',
              room: roomId,
              date,
              start,
              end,
              by: req.user.id,
              at: now,
              reason,
              title: '',
              people,
              dept,
              ...(isAdmin
                ? {
                    adminBy: req.user.id,
                    adminAt: now,
                    adminNote: 'Auto-approved (Admin)',
                    headBy: req.user.id,
                    headAt: now,
                    headNote: 'Auto-approved (Admin)',
                  }
                : {}),
            }
          : {
              id,
              kind,
              status: 'approved',
              room: roomId,
              date,
              start,
              end,
              by: req.user.id,
              at: now,
              reason: '',
              title: reason,
              people: 0,
              dept: '',
            };

      if (ctx.isPg) {
        await ctx.client.query(
          `INSERT INTO entries (id, kind, status, room, date, start_time, end_time, by_its, at_ts, reason, title, people, dept, admin_by, admin_at, admin_note, head_by, head_at, head_note)
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19)`,
          [
            doc.id,
            doc.kind,
            doc.status,
            doc.room,
            doc.date,
            doc.start,
            doc.end,
            doc.by,
            doc.at,
            doc.reason,
            doc.title,
            doc.people,
            doc.dept,
            doc.adminBy || null,
            doc.adminAt || null,
            doc.adminNote || null,
            doc.headBy || null,
            doc.headAt || null,
            doc.headNote || null,
          ]
        );
      } else {
        state.entries.push(doc);
        ctx.commitLocal();
      }
      return doc;
    });
    res.status(201).json(entry);
  } catch (e) {
    res.status(e.status || 500).json({ error: e.message || 'Could not save booking.' });
  }
});

// Two-stage approval / rejection
router.patch('/entries/:id/decide', requireAuth, async (req, res) => {
  const approve = Boolean(req.body.approve);
  const note = String(req.body.note || '').trim().slice(0, 300);
  if (!approve && !note) {
    return res.status(400).json({ error: 'Write a short note so the requester knows why.' });
  }

  try {
    const updated = await withTransaction(async (state, ctx) => {
      const e = state.entries.find((x) => x.id === req.params.id);
      if (!e || e.kind !== 'booking') throw { status: 404, message: 'Booking not found.' };

      const isAdmin = req.user.role === 'admin';
      const isMoiz = req.user.name.trim().toLowerCase() === 'moiz ghadiali' || req.user.id === '20270202';
      const moizExists = state.roster.some(
        (r) => r.name.trim().toLowerCase() === 'moiz ghadiali' || r.id === '20270202'
      );
      const isHeadOfDept = req.user.role === 'head' && req.user.dept === e.dept;
      const deptHasHead = state.roster.some((r) => r.role === 'head' && r.dept === e.dept);

      const canAdminAct = e.status === 'pending_admin' && isAdmin;
      const canHeadAct =
        e.status === 'pending_head' &&
        (moizExists ? isMoiz : isHeadOfDept || (isAdmin && !deptHasHead));
      if (!canAdminAct && !canHeadAct) {
        throw { status: 403, message: 'You cannot act on this request at its current stage.' };
      }

      const now = Date.now();
      if (!approve) {
        e.status = 'rejected';
        e.rejBy = req.user.id;
        e.rejAt = now;
        e.rejNote = note;
        e.rejStage = canAdminAct ? 'admin' : 'head';
      } else if (canAdminAct) {
        e.status = 'pending_head';
        e.adminBy = req.user.id;
        e.adminAt = now;
        e.adminNote = note;
      } else {
        e.status = 'approved';
        e.headBy = req.user.id;
        e.headAt = now;
        e.headNote = note;
      }

      if (ctx.isPg) {
        await ctx.client.query(
          `UPDATE entries SET status=$1, admin_by=$2, admin_at=$3, admin_note=$4, head_by=$5, head_at=$6, head_note=$7,
           rej_by=$8, rej_at=$9, rej_note=$10, rej_stage=$11 WHERE id=$12`,
          [
            e.status,
            e.adminBy || null,
            e.adminAt || null,
            e.adminNote || null,
            e.headBy || null,
            e.headAt || null,
            e.headNote || null,
            e.rejBy || null,
            e.rejAt || null,
            e.rejNote || null,
            e.rejStage || null,
            e.id,
          ]
        );
      } else {
        ctx.commitLocal();
      }
      return e;
    });
    res.json(updated);
  } catch (e) {
    res.status(e.status || 500).json({ error: e.message || 'Could not update request.' });
  }
});

// Cancel own or admin booking
router.patch('/entries/:id/cancel', requireAuth, async (req, res) => {
  try {
    const updated = await withTransaction(async (state, ctx) => {
      const e = state.entries.find((x) => x.id === req.params.id);
      if (!e || e.kind !== 'booking' || !ACTIVE.includes(e.status)) {
        throw { status: 404, message: 'Active booking not found.' };
      }
      if (req.user.role !== 'admin' && e.by !== req.user.id) {
        throw { status: 403, message: 'Only the requester or an admin can cancel this booking.' };
      }
      e.status = 'cancelled';
      e.cancelBy = req.user.id;
      e.cancelAt = Date.now();
      if (ctx.isPg) {
        await ctx.client.query('UPDATE entries SET status=$1, cancel_by=$2, cancel_at=$3 WHERE id=$4', [
          e.status,
          e.cancelBy,
          e.cancelAt,
          e.id,
        ]);
      } else {
        ctx.commitLocal();
      }
      return e;
    });
    res.json(updated);
  } catch (e) {
    res.status(e.status || 500).json({ error: e.message || 'Could not cancel booking.' });
  }
});

// Delete reserved/blocked entry (admin)
router.delete('/entries/:id', requireAuth, requireAdmin, async (req, res) => {
  await withTransaction(async (state, ctx) => {
    if (ctx.isPg) {
      await ctx.client.query('DELETE FROM entries WHERE id = $1', [req.params.id]);
    } else {
      state.entries = state.entries.filter((x) => x.id !== req.params.id);
      ctx.commitLocal();
    }
  });
  res.json({ ok: true });
});

// Admin: Rooms
router.post('/rooms', requireAuth, requireAdmin, async (req, res) => {
  const name = String(req.body.name || '').trim().slice(0, 60);
  const capacity = Math.max(0, parseInt(req.body.capacity, 10) || 0);
  if (!name) return res.status(400).json({ error: 'Enter a room name.' });
  const room = await withTransaction(async (state, ctx) => {
    let id = slug(name);
    if (state.rooms.some((r) => r.id === id)) id += '-' + crypto.randomBytes(2).toString('hex');
    const order = state.rooms.reduce((m, r) => Math.max(m, r.order || 0), 0) + 1;
    const doc = { id, name, capacity, order, active: true, onlyDept: '', map: [] };
    if (ctx.isPg) {
      await ctx.client.query(
        'INSERT INTO rooms (id, name, capacity, sort_order, active, only_dept, map_json) VALUES ($1,$2,$3,$4,$5,$6,$7)',
        [doc.id, doc.name, doc.capacity, doc.order, doc.active, doc.onlyDept, '[]']
      );
    } else {
      state.rooms.push(doc);
      ctx.commitLocal();
    }
    return doc;
  });
  res.status(201).json(room);
});

router.patch('/rooms/:id', requireAuth, requireAdmin, async (req, res) => {
  try {
    const room = await withTransaction(async (state, ctx) => {
      const r = state.rooms.find((x) => x.id === req.params.id);
      if (!r) throw { status: 404, message: 'Room not found.' };
      if (typeof req.body.name === 'string' && req.body.name.trim()) r.name = req.body.name.trim().slice(0, 60);
      if (req.body.capacity !== undefined) r.capacity = Math.max(0, parseInt(req.body.capacity, 10) || 0);
      if (req.body.onlyDept !== undefined) r.onlyDept = String(req.body.onlyDept || '').trim();
      if (req.body.active !== undefined) r.active = Boolean(req.body.active);
      if (ctx.isPg) {
        await ctx.client.query(
          'UPDATE rooms SET name=$1, capacity=$2, only_dept=$3, active=$4 WHERE id=$5',
          [r.name, r.capacity, r.onlyDept, r.active, r.id]
        );
      } else {
        ctx.commitLocal();
      }
      return r;
    });
    res.json(room);
  } catch (e) {
    res.status(e.status || 500).json({ error: e.message || 'Could not update room.' });
  }
});

router.delete('/rooms/:id', requireAuth, requireAdmin, async (req, res) => {
  await withTransaction(async (state, ctx) => {
    if (ctx.isPg) {
      await ctx.client.query('DELETE FROM rooms WHERE id = $1', [req.params.id]);
    } else {
      state.rooms = state.rooms.filter((x) => x.id !== req.params.id);
      ctx.commitLocal();
    }
  });
  res.json({ ok: true });
});

// Admin: Config (slots, depts)
router.patch('/config', requireAuth, requireAdmin, async (req, res) => {
  const cfg = await withTransaction(async (state, ctx) => {
    if (Array.isArray(req.body.slots)) state.config.slots = req.body.slots;
    if (Array.isArray(req.body.depts)) state.config.depts = req.body.depts;
    if (ctx.isPg) {
      await ctx.client.query(
        "UPDATE app_config SET slots_json = $1, depts_json = $2 WHERE id = 'main'",
        [JSON.stringify(state.config.slots), JSON.stringify(state.config.depts)]
      );
    } else {
      ctx.commitLocal();
    }
    return state.config;
  });
  res.json(cfg);
});

// Admin: Blocks
router.post('/blocks', requireAuth, requireAdmin, async (req, res) => {
  const mode = req.body.mode === 'weekday' ? 'weekday' : 'date';
  const room = String(req.body.room || 'all');
  const reason = String(req.body.reason || '').trim().slice(0, 120);
  const start = req.body.start ? String(req.body.start).trim().slice(0, 5) : null;
  const end = req.body.end ? String(req.body.end).trim().slice(0, 5) : null;
  if ((start && !end) || (!start && end)) {
    return res.status(400).json({ error: 'Provide both start and end time, or leave both empty for all day.' });
  }
  if (start && end && mins(end) <= mins(start)) {
    return res.status(400).json({ error: 'End time must be after start time.' });
  }
  if (mode === 'date' && !/^\d{4}-\d{2}-\d{2}$/.test(String(req.body.date || ''))) {
    return res.status(400).json({ error: 'Choose the date to block.' });
  }
  const blk = await withTransaction(async (state, ctx) => {
    const doc = {
      id: crypto.randomUUID(),
      mode,
      date: mode === 'date' ? req.body.date : null,
      dow: mode === 'weekday' ? Number(req.body.dow) : null,
      room,
      start,
      end,
      reason,
      by: req.user.id,
      at: Date.now(),
    };
    if (ctx.isPg) {
      await ctx.client.query(
        'INSERT INTO blocks (id, mode, date, dow, room, start_time, end_time, reason, by_its, at_ts) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)',
        [doc.id, doc.mode, doc.date, doc.dow, doc.room, doc.start, doc.end, doc.reason, doc.by, doc.at]
      );
    } else {
      state.blocks.push(doc);
      ctx.commitLocal();
    }
    return doc;
  });
  res.status(201).json(blk);
});

router.delete('/blocks/:id', requireAuth, requireAdmin, async (req, res) => {
  await withTransaction(async (state, ctx) => {
    if (ctx.isPg) {
      await ctx.client.query('DELETE FROM blocks WHERE id = $1', [req.params.id]);
    } else {
      state.blocks = state.blocks.filter((x) => x.id !== req.params.id);
      ctx.commitLocal();
    }
  });
  res.json({ ok: true });
});

// Admin: Roster (Access list)
router.post('/roster/bulk', requireAuth, requireAdmin, async (req, res) => {
  const people = Array.isArray(req.body.people) ? req.body.people : [];
  let count = 0;
  await withTransaction(async (state, ctx) => {
    for (const raw of people) {
      const its = String(raw.its || raw.id || '').trim();
      const name = String(raw.name || '').trim().slice(0, 80);
      const dept = String(raw.dept || '').trim().slice(0, 60);
      const role = ['coordinator', 'head', 'admin'].includes(raw.role) ? raw.role : 'coordinator';
      if (!/^\d{8}$/.test(its) || !name) continue;
      const existing = state.roster.find((r) => r.id === its);
      if (existing) {
        existing.name = name;
        existing.dept = dept;
        existing.role = role;
        if (ctx.isPg) {
          await ctx.client.query('UPDATE roster SET name=$1, dept=$2, role=$3 WHERE its=$4', [name, dept, role, its]);
        }
      } else {
        const doc = { id: its, name, dept, role, passwordHash: null, lastSignInAt: null };
        state.roster.push(doc);
        if (ctx.isPg) {
          await ctx.client.query('INSERT INTO roster (its, name, dept, role) VALUES ($1,$2,$3,$4)', [its, name, dept, role]);
        }
      }
      count++;
    }
    if (!ctx.isPg) ctx.commitLocal();
  });
  res.json({ count });
});

router.delete('/roster/:its', requireAuth, requireAdmin, async (req, res) => {
  const its = req.params.its;
  if (its === req.user.id) return res.status(400).json({ error: 'You cannot remove yourself.' });
  await withTransaction(async (state, ctx) => {
    if (ctx.isPg) {
      await ctx.client.query('DELETE FROM roster WHERE its = $1', [its]);
    } else {
      state.roster = state.roster.filter((r) => r.id !== its);
      state.sessions = state.sessions.filter((s) => s.its !== its);
      ctx.commitLocal();
    }
  });
  res.json({ ok: true });
});

router.delete('/roster/:its/session', requireAuth, requireAdmin, async (req, res) => {
  const its = req.params.its;
  await withTransaction(async (state, ctx) => {
    const member = state.roster.find((r) => r.id === its);
    if (member) {
      member.passwordHash = null;
      member.lastSignInAt = null;
    }
    if (ctx.isPg) {
      await ctx.client.query('DELETE FROM sessions WHERE its = $1', [its]);
      await ctx.client.query('UPDATE roster SET password_hash = NULL, last_sign_in_at = NULL WHERE its = $1', [its]);
    } else {
      state.sessions = state.sessions.filter((s) => s.its !== its);
      ctx.commitLocal();
    }
  });
  res.json({ ok: true });
});

// Admin: Schedules (CSV import)
router.post('/schedules', requireAuth, requireAdmin, async (req, res) => {
  const rows = Array.isArray(req.body.rows) ? req.body.rows : [];
  if (!rows.length) return res.status(400).json({ error: 'No rows provided.' });
  if (rows.length > 1500) return res.status(400).json({ error: 'Max 1,500 rows per schedule.' });
  const dates = rows.map((r) => r.date).filter(Boolean).sort();
  const sched = await withTransaction(async (state, ctx) => {
    const doc = {
      id: crypto.randomUUID(),
      name: String(req.body.name || '').trim() || `Schedule ${todayStr()}`,
      at: Date.now(),
      by: req.user.id,
      from: dates[0] || todayStr(),
      to: dates[dates.length - 1] || todayStr(),
      rows,
    };
    if (ctx.isPg) {
      await ctx.client.query(
        'INSERT INTO schedules (id, name, at_ts, by_its, from_date, to_date, rows_json) VALUES ($1,$2,$3,$4,$5,$6,$7)',
        [doc.id, doc.name, doc.at, doc.by, doc.from, doc.to, JSON.stringify(doc.rows)]
      );
    } else {
      state.schedules.push(doc);
      ctx.commitLocal();
    }
    return doc;
  });
  res.status(201).json(sched);
});

router.delete('/schedules/:id', requireAuth, requireAdmin, async (req, res) => {
  await withTransaction(async (state, ctx) => {
    if (ctx.isPg) {
      await ctx.client.query('DELETE FROM schedules WHERE id = $1', [req.params.id]);
    } else {
      state.schedules = state.schedules.filter((s) => s.id !== req.params.id);
      ctx.commitLocal();
    }
  });
  res.json({ ok: true });
});

router.delete('/schedules/:id/rows/:idx', requireAuth, requireAdmin, async (req, res) => {
  const idx = parseInt(req.params.idx, 10);
  await withTransaction(async (state, ctx) => {
    const sc = state.schedules.find((s) => s.id === req.params.id);
    if (!sc) return;
    sc.rows = (sc.rows || []).filter((_, i) => i !== idx);
    if (ctx.isPg) {
      await ctx.client.query('UPDATE schedules SET rows_json = $1 WHERE id = $2', [JSON.stringify(sc.rows), sc.id]);
    } else {
      ctx.commitLocal();
    }
  });
  res.json({ ok: true });
});

module.exports = router;
