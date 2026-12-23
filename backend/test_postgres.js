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
  assert(health.status === 200 && health.body.ok === true, 'health failed');
  assert(health.body.db === 'postgres', `expected postgres db, got ${health.body.db}`);

  const check = await req('GET', '/api/auth/check/12345678');
  assert(check.status === 200 && check.body.its === '12345678', 'check ITS failed');

  let token;
  let didSetup = false;
  if (check.body.needsPasswordSetup) {
    const setup = await req('POST', '/api/auth/setup-password', {
      its: '12345678',
      password: 'pgtestpassword',
    });
    assert(setup.status === 200 && setup.body.token, 'setup-password failed');
    token = setup.body.token;
    didSetup = true;
  } else {
    const login = await req('POST', '/api/auth/login', {
      its: '12345678',
      password: 'pgtestpassword',
    });
    assert(login.status === 200 && login.body.token, 'login failed (if you already set a custom password, skip this test)');
    token = login.body.token;
  }

  // Test creating & deleting a temporary room in Postgres
  const addedRoom = await req('POST', '/api/rooms', { name: 'PG Temp Room', capacity: 15 }, token);
  assert(addedRoom.status === 201 && addedRoom.body.id, 'create room failed');

  const delRoom = await req('DELETE', `/api/rooms/${addedRoom.body.id}`, null, token);
  assert(delRoom.status === 200, 'delete room failed');

  // Test creating & deleting a temporary block in Postgres
  const addedBlock = await req(
    'POST',
    '/api/blocks',
    { mode: 'date', date: '2027-12-31', room: 'all', reason: 'PG Test Block' },
    token
  );
  assert(addedBlock.status === 201 && addedBlock.body.id, 'create block failed');

  const delBlock = await req('DELETE', `/api/blocks/${addedBlock.body.id}`, null, token);
  assert(delBlock.status === 200, 'delete block failed');

  if (didSetup) {
    await req('DELETE', '/api/roster/12345678/session', null, token);
  }

  console.log('ALL POSTGRES INTEGRATION TESTS PASSED!');
}

run().catch((e) => {
  console.error(e);
  process.exit(1);
});
