// Simple Express app that connects to PostgreSQL and counts visits
const express = require('express');
const { Pool } = require('pg');

const app = express();
const port = process.env.PORT || 3000;

const dbConfig = {
  host: process.env.DB_HOST,
  user: process.env.DB_USER,
  password: process.env.DB_PASS,
  database: process.env.DB_NAME,
  port: process.env.DB_PORT ? parseInt(process.env.DB_PORT) : 5432,
  ssl: process.env.DB_SSL === 'true' ? { rejectUnauthorized: false } : false
};

const pool = new Pool(dbConfig);

async function ensureSchema() {
  await pool.query(`
    CREATE TABLE IF NOT EXISTS visits (
      id SERIAL PRIMARY KEY,
      ts TIMESTAMP NOT NULL DEFAULT NOW(),
      ua TEXT
    );
  `);
}

app.get('/', async (req, res) => {
  try {
    await ensureSchema();
    await pool.query('INSERT INTO visits(ua) VALUES($1);', [req.headers['user-agent'] || null]);
    const { rows } = await pool.query('SELECT COUNT(*)::int AS total FROM visits;');
    res.json({
      ok: true,
      message: 'Hello from KIU app 👋',
      total_visits: rows[0].total,
      db_host: dbConfig.host
    });
  } catch (err) {
    console.error(err);
    res.status(500).json({ ok: false, error: err.message });
  }
});

app.get('/health', (req, res) => res.send('ok'));

app.listen(port, () => console.log(`App listening on port ${port}`));
