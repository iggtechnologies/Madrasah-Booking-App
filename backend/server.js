const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '.env') });
const express = require('express');
const cors = require('cors');
const { initDb, isPg } = require('./db');
const { router: authRouter } = require('./routes/auth');
const apiRouter = require('./routes/api');

const app = express();
const PORT = process.env.PORT || 4000;

app.use(cors());
app.use(express.json({ limit: '5mb' }));

app.get('/health', (req, res) => {
  res.json({ ok: true, db: isPg() ? 'postgres' : 'local' });
});

app.use('/api/auth', authRouter);
app.use('/api', apiRouter);

initDb()
  .then(() => {
    app.listen(PORT, '0.0.0.0', () => {
      console.log(`Madrasah Room Booking API listening on http://0.0.0.0:${PORT}`);
    });
  })
  .catch((err) => {
    console.error('Failed to initialize database:', err);
    process.exit(1);
  });
