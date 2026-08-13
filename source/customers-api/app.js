// Customers API — Café Boreal.
// CRUD de clientes. La identidad se guarda CIFRADA en BD (pgp_sym_encrypt AES-256)
// y se sirve EN CLARO por API tras descifrar con la clave del Secret K8s.
const express = require('express');
const { Pool } = require('pg');

const PORT     = parseInt(process.env.PORT || '3000', 10);
const DB_HOST  = process.env.DB_HOST || 'postgres.cafeboreal.svc.cluster.local';
const DB_PORT  = parseInt(process.env.DB_PORT || '5432', 10);
const DB_NAME  = process.env.DB_NAME || 'cafeboreal';
const DB_USER  = process.env.DB_USER || 'cafeboreal';
const DB_PASS  = process.env.DB_PASSWORD || 'cafeboreal';
const ENC_KEY  = process.env.ENC_KEY; // Del Secret encryption-key-v1

if (!ENC_KEY) {
  console.error('[customers] FATAL: ENC_KEY no está definida. Chequear Secret montado.');
  process.exit(1);
}

const pool = new Pool({
  host: DB_HOST, port: DB_PORT, database: DB_NAME,
  user: DB_USER, password: DB_PASS,
  max: 5, idleTimeoutMillis: 30000,
});

const app = express();
app.use(express.json({ limit: '256kb' }));

app.use((req, _res, next) => {
  console.log(`[customers] ${req.method} ${req.path}`);
  next();
});

// Enmascarar email en logs (política N3): m***@***.cr
function maskEmail(e) {
  if (!e) return e;
  const [u, d] = e.split('@');
  return `${u[0]}***@${(d || '').replace(/^[^.]+/, '***')}`;
}

// ------------------------- Health ------------------------------------------
app.get('/api/customers/healthz', async (_req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ status: 'ok', service: 'customers-api', db: 'up' });
  } catch (e) {
    res.status(503).json({ status: 'error', service: 'customers-api', db: 'down', detail: e.message });
  }
});

// ------------------------- CRUD --------------------------------------------
// GET /api/customers?limit=50&offset=0  → identidad EN CLARO (descifrada)
app.get('/api/customers', async (req, res) => {
  const limit  = Math.min(parseInt(req.query.limit || '50', 10), 200);
  const offset = parseInt(req.query.offset || '0', 10);
  try {
    const r = await pool.query(
      `SELECT id, nombre, email,
              cafeboreal.decrypt_identity(identidad_cifrada, $1) AS identidad,
              telefono, direccion, activo, created_at, updated_at
         FROM cafeboreal.customers
        WHERE activo = true
        ORDER BY id LIMIT $2 OFFSET $3`,
      [ENC_KEY, limit, offset]);
    res.json({ items: r.rows, count: r.rowCount, limit, offset });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// GET /api/customers/:id  → identidad EN CLARO
app.get('/api/customers/:id', async (req, res) => {
  try {
    const r = await pool.query(
      `SELECT id, nombre, email,
              cafeboreal.decrypt_identity(identidad_cifrada, $1) AS identidad,
              telefono, direccion, activo, created_at, updated_at
         FROM cafeboreal.customers
        WHERE id = $2`,
      [ENC_KEY, req.params.id]);
    if (r.rowCount === 0) return res.status(404).json({ error: 'not found' });
    res.json(r.rows[0]);
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// POST /api/customers  → guarda identidad CIFRADA
app.post('/api/customers', async (req, res) => {
  const { nombre, email, identidad, telefono, direccion } = req.body || {};
  if (!nombre || !email || !identidad) {
    return res.status(400).json({ error: 'nombre, email e identidad son requeridos' });
  }
  console.log(`[customers] POST create user=${maskEmail(email)} identidad=***`);
  try {
    const r = await pool.query(
      `INSERT INTO cafeboreal.customers
         (nombre, email, identidad_cifrada, telefono, direccion)
       VALUES ($1, $2, cafeboreal.encrypt_identity($3, $4), $5, $6)
       RETURNING id, nombre, email,
                 cafeboreal.decrypt_identity(identidad_cifrada, $4) AS identidad,
                 telefono, direccion, activo, created_at, updated_at`,
      [nombre, email, identidad, ENC_KEY, telefono || null, direccion || null]);
    res.status(201).json(r.rows[0]);
  } catch (e) {
    if (e.code === '23505') return res.status(409).json({ error: 'email duplicado' });
    res.status(500).json({ error: e.message });
  }
});

// PUT /api/customers/:id  → re-cifra identidad si viene en el body
app.put('/api/customers/:id', async (req, res) => {
  const { nombre, email, identidad, telefono, direccion, activo } = req.body || {};
  try {
    const r = await pool.query(
      `UPDATE cafeboreal.customers
          SET nombre = COALESCE($1, nombre),
              email  = COALESCE($2, email),
              identidad_cifrada = CASE WHEN $3::text IS NOT NULL
                                       THEN cafeboreal.encrypt_identity($3, $7)
                                       ELSE identidad_cifrada END,
              telefono  = COALESCE($4, telefono),
              direccion = COALESCE($5, direccion),
              activo    = COALESCE($6, activo),
              updated_at = NOW()
        WHERE id = $8
        RETURNING id, nombre, email,
                  cafeboreal.decrypt_identity(identidad_cifrada, $7) AS identidad,
                  telefono, direccion, activo, created_at, updated_at`,
      [nombre, email, identidad, telefono, direccion, activo, ENC_KEY, req.params.id]);
    if (r.rowCount === 0) return res.status(404).json({ error: 'not found' });
    res.json(r.rows[0]);
  } catch (e) {
    if (e.code === '23505') return res.status(409).json({ error: 'email duplicado' });
    res.status(500).json({ error: e.message });
  }
});

// DELETE /api/customers/:id  (soft delete)
app.delete('/api/customers/:id', async (req, res) => {
  try {
    const r = await pool.query(
      `UPDATE cafeboreal.customers SET activo = false, updated_at = NOW()
        WHERE id = $1 RETURNING id`, [req.params.id]);
    if (r.rowCount === 0) return res.status(404).json({ error: 'not found' });
    res.status(204).end();
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// ------------------------- Shutdown -----------------------------------------
const server = app.listen(PORT, () => {
  console.log(`[customers] listening on :${PORT} → ${DB_HOST}:${DB_PORT}/${DB_NAME}`);
  console.log(`[customers] ENC_KEY length=${ENC_KEY.length} (should be ~44 for base64-encoded 32B)`);
});
process.on('SIGTERM', () => { console.log('[customers] SIGTERM, closing.'); server.close(() => pool.end()); });
