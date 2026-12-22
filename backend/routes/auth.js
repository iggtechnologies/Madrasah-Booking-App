const express = require('express');
const crypto = require('crypto');
const { getState, withTransaction } = require('../db');

const router = express.Router();

function hashPassword(password) {
  const salt = crypto.randomBytes(16).toString('hex');
  const derived = crypto.scryptSync(password, salt, 64).toString('hex');
  return `${salt}:${derived}`;
}

function verifyPassword(password, stored) {
  if (!stored || !stored.includes(':')) return false;
  const [salt, keyHex] = stored.split(':');
  const derived = crypto.scryptSync(password, salt, 64);
  const keyBuf = Buffer.from(keyHex, 'hex');
  if (derived.length !== keyBuf.length) return false;
  return crypto.timingSafeEqual(derived, keyBuf);
}

async function requireAuth(req, res, next) {
  const authHeader = req.headers.authorization || '';
  const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : '';
  if (!token) return res.status(401).json({ error: 'Not signed in.' });
  const state = await getState();
  const session = state.sessions.find((s) => s.token === token);
  if (!session) return res.status(401).json({ error: 'Session expired. Please sign in again.' });
  const member = state.roster.find((r) => r.id === session.its);
  if (!member) return res.status(401).json({ error: 'Your ITS is no longer on the access list.' });
  req.user = member;
  req.token = token;
  next();
}

function requireAdmin(req, res, next) {
  if (!req.user || req.user.role !== 'admin') {
    return res.status(403).json({ error: 'Admin access required.' });
  }
  next();
}

// Check if an ITS is on the access list and whether it needs first-time password setup
router.get('/check/:its', async (req, res) => {
  const its = String(req.params.its || '').trim();
  if (!/^\d{8}$/.test(its)) {
    return res.status(400).json({ error: 'Enter your 8-digit ITS number.' });
  }
  const state = await getState();
  const member = state.roster.find((r) => r.id === its);
  if (!member) {
    return res.status(404).json({ error: 'That ITS number is not on the access list.' });
  }
  res.json({
    its: member.id,
    name: member.name,
    needsPasswordSetup: !member.passwordHash,
  });
});

// First-time password setup for invited ITS members
router.post('/setup-password', async (req, res) => {
  const its = String(req.body.its || '').trim();
  const password = String(req.body.password || '');
  if (!/^\d{8}$/.test(its)) return res.status(400).json({ error: 'Enter your 8-digit ITS number.' });
  if (password.length < 6) return res.status(400).json({ error: 'Password must be at least 6 characters.' });

  try {
    const result = await withTransaction(async (state, ctx) => {
      const member = state.roster.find((r) => r.id === its);
      if (!member) throw { status: 404, message: 'That ITS number is not on the access list.' };
      if (member.passwordHash) throw { status: 409, message: 'Password is already set. Please sign in.' };

      const pwHash = hashPassword(password);
      const token = crypto.randomBytes(32).toString('hex');
      const now = Date.now();

      if (ctx.isPg) {
        await ctx.client.query('UPDATE roster SET password_hash = $1, last_sign_in_at = $2 WHERE its = $3', [
          pwHash,
          now,
          its,
        ]);
        await ctx.client.query('INSERT INTO sessions (token, its, created_at) VALUES ($1, $2, $3)', [token, its, now]);
      } else {
        member.passwordHash = pwHash;
        member.lastSignInAt = now;
        state.sessions = state.sessions.filter((s) => s.its !== its);
        state.sessions.push({ token, its, createdAt: now });
        ctx.commitLocal();
      }
      return {
        token,
        user: { its: member.id, name: member.name, dept: member.dept, role: member.role },
      };
    });
    res.json(result);
  } catch (e) {
    res.status(e.status || 500).json({ error: e.message || 'Could not set password.' });
  }
});

// Sign in with ITS + password
router.post('/login', async (req, res) => {
  const its = String(req.body.its || '').trim();
  const password = String(req.body.password || '');
  if (!/^\d{8}$/.test(its)) return res.status(400).json({ error: 'Enter your 8-digit ITS number.' });
  if (!password) return res.status(400).json({ error: 'Enter your password.' });

  try {
    const result = await withTransaction(async (state, ctx) => {
      const member = state.roster.find((r) => r.id === its);
      if (!member) throw { status: 401, message: 'That ITS number is not on the access list.' };
      if (!member.passwordHash) {
        throw { status: 403, code: 'NEEDS_SETUP', message: 'First-time login: please set your password.' };
      }
      if (!verifyPassword(password, member.passwordHash)) {
        throw { status: 401, message: 'Incorrect ITS number or password.' };
      }

      const token = crypto.randomBytes(32).toString('hex');
      const now = Date.now();
      if (ctx.isPg) {
        await ctx.client.query('UPDATE roster SET last_sign_in_at = $1 WHERE its = $2', [now, its]);
        await ctx.client.query('INSERT INTO sessions (token, its, created_at) VALUES ($1, $2, $3)', [token, its, now]);
      } else {
        member.lastSignInAt = now;
        state.sessions.push({ token, its, createdAt: now });
        ctx.commitLocal();
      }
      return {
        token,
        user: { its: member.id, name: member.name, dept: member.dept, role: member.role },
      };
    });
    res.json(result);
  } catch (e) {
    res.status(e.status || 500).json({ error: e.message || 'Sign in failed.', code: e.code });
  }
});

router.post('/logout', requireAuth, async (req, res) => {
  await withTransaction(async (state, ctx) => {
    if (ctx.isPg) {
      await ctx.client.query('DELETE FROM sessions WHERE token = $1', [req.token]);
    } else {
      state.sessions = state.sessions.filter((s) => s.token !== req.token);
      ctx.commitLocal();
    }
  });
  res.json({ ok: true });
});

router.get('/me', requireAuth, (req, res) => {
  res.json({
    its: req.user.id,
    name: req.user.name,
    dept: req.user.dept,
    role: req.user.role,
  });
});

module.exports = { router, requireAuth, requireAdmin };
