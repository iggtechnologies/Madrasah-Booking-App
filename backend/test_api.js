const http = require('http');

function req(method, path, body, token) {
  return new Promise((resolve, reject) => {
    const data = body ? JSON.stringify(body) : null;
    const opts = {
      hostname: '127.0.0.1',
      port: 4000,
      path,
      method,
      headers: {
        'Content-Type': 'application/json',
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
        ...(data ? { 'Content-Length': Buffer.byteLength(data) } : {}),
      },
    };
    const r = http.request(opts, (res) => {
      let buf = '';
      res.on('data', (c) => (buf += c));
      res.on('end', () => {
        try {
          resolve({ status: res.statusCode, body: buf ? JSON.parse(buf) : {} });
        } catch {
          resolve({ status: res.statusCode, body: buf });
        }
      });
    });
    r.on('error', reject);
    if (data) r.write(data);
    r.end();
  });
}

function assert(cond, msg) {
  if (!cond) throw new Error('ASSERTION FAILED: ' + msg);
}

async function run() {
  const health = await req('GET', '/health');
  assert(health.status === 200 && health.body.ok === true, 'health check failed');

  const check = await req('GET', '/api/auth/check/12345678');
  assert(check.status === 200 && check.body.its === '12345678', 'check ITS failed');

  let token;
  if (check.body.needsPasswordSetup) {
    const setup = await req('POST', '/api/auth/setup-password', {
      its: '12345678',
      password: 'testpassword123',
    });
    assert(setup.status === 200 && setup.body.token, 'setup-password failed');
    token = setup.body.token;
  } else {
    const login = await req('POST', '/api/auth/login', {
      its: '12345678',
      password: 'testpassword123',
    });
    assert(login.status === 200 && login.body.token, 'login failed');
    token = login.body.token;
  }

  const state = await req('GET', '/api/state', null, token);
  assert(state.status === 200 && state.body.rooms.length === 5, 'expected 5 seeded rooms');
  assert(state.body.config.slots.length === 12, 'expected 12 seeded slots');

  const tomorrow = new Date(Date.now() + 86400000).toISOString().slice(0, 10);

  // Capacity check: Maskan Zuyuf seats 2
  const overCap = await req(
    'POST',
    '/api/entries',
    {
      kind: 'booking',
      room: 'maskan-zuyuf',
      date: tomorrow,
      start: '10:00',
      end: '11:00',
      reason: 'Too many people',
      dept: 'Umoor Taalimiyah',
      people: 10,
    },
    token
  );
  assert(overCap.status === 400, 'expected capacity check 400');

  // Valid booking
  const created = await req(
    'POST',
    '/api/entries',
    {
      kind: 'booking',
      room: 'saulat-room',
      date: tomorrow,
      start: '10:00',
      end: '11:00',
      reason: 'Smoke test meeting',
      dept: 'General',
      people: 10,
    },
    token
  );
  assert(created.status === 201 && created.body.status === 'pending_admin', 'expected pending_admin');

  // Clash check
  const clash = await req(
    'POST',
    '/api/entries',
    {
      kind: 'booking',
      room: 'saulat-room',
      date: tomorrow,
      start: '10:00',
      end: '11:00',
      reason: 'Clashing meeting',
      dept: 'General',
      people: 5,
    },
    token
  );
  assert(clash.status === 409, 'expected 409 clash');

  // Reject without note -> 400
  const rejNoNote = await req(
    'PATCH',
    `/api/entries/${created.body.id}/decide`,
    { approve: false, note: '' },
    token
  );
  assert(rejNoNote.status === 400, 'expected 400 when rejecting without note');

  // Approve stage 1 (admin) -> pending_head
  const app1 = await req(
    'PATCH',
    `/api/entries/${created.body.id}/decide`,
    { approve: true, note: 'OK' },
    token
  );
  assert(app1.status === 200 && app1.body.status === 'pending_head', 'expected pending_head');

  // Approve stage 2 (admin acts as head since General has no head) -> approved
  const app2 = await req(
    'PATCH',
    `/api/entries/${created.body.id}/decide`,
    { approve: true, note: 'Final OK' },
    token
  );
  assert(app2.status === 200 && app2.body.status === 'approved', 'expected approved');

  // Cancel booking
  const cancel = await req('PATCH', `/api/entries/${created.body.id}/cancel`, {}, token);
  assert(cancel.status === 200 && cancel.body.status === 'cancelled', 'expected cancelled');

  console.log('ALL BACKEND E2E TESTS PASSED!');
}

run().catch((e) => {
  console.error(e);
  process.exit(1);
});
