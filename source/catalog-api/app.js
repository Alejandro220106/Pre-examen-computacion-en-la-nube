// Catalog API — Café Boreal.
// CRUD de productos. Persistencia: Postgres (schema cafeboreal.catalog).
const express = require('express');
const { Pool } = require('pg');

const PORT     = parseInt(process.env.PORT || '3000', 10);
const DB_HOST  = process.env.DB_HOST || 'postgres.cafeboreal.svc.cluster.local';
const DB_PORT  = parseInt(process.env.DB_PORT || '5432', 10);
const DB_NAME  = process.env.DB_NAME || 'cafeboreal';
const DB_USER  = process.env.DB_USER || 'cafeboreal';
const DB_PASS  = process.env.DB_PASSWORD || 'cafeboreal';

const pool = new Pool({
  host: DB_HOST, port: DB_PORT, database: DB_NAME,
  user: DB_USER, password: DB_PASS,
  max: 5, idleTimeoutMillis: 30000,
});

const app = express();
app.use(express.json({ limit: '256kb' }));

app.use((req, _res, next) => {
  console.log(`[catalog] ${req.method} ${req.path}`);
  next();
});

// ------------------------- Health / readiness -------------------------------
app.get('/api/catalog/healthz', async (_req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ status: 'ok', service: 'catalog-api', db: 'up' });
  } catch (e) {
    res.status(503).json({ status: 'error', service: 'catalog-api', db: 'down', detail: e.message });
  }
});

// ------------------------- CRUD --------------------------------------------
// GET /api/catalog?limit=50&offset=0&activo=true
app.get('/api/catalog', async (req, res) => {
  const limit  = Math.min(parseInt(req.query.limit || '50', 10), 200);
  const offset = parseInt(req.query.offset || '0', 10);
  const activo = req.query.activo;
  try {
    const params = [limit, offset];
    let where = '';
    if (activo === 'true' || activo === 'false') {
      params.push(activo === 'true');
      where = `WHERE activo = $${params.length}`;
    }
    const q = `SELECT id, sku, nombre, descripcion, precio, stock, imagen_url, activo,
                      created_at, updated_at
                 FROM cafeboreal.catalog ${where}
                ORDER BY id LIMIT $1 OFFSET $2`;
    const r = await pool.query(q, params);
    res.json({ items: r.rows, count: r.rowCount, limit, offset });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// GET /api/catalog/:id
app.get('/api/catalog/:id', async (req, res) => {
  try {
    const r = await pool.query(
      'SELECT * FROM cafeboreal.catalog WHERE id = $1', [req.params.id]);
    if (r.rowCount === 0) return res.status(404).json({ error: 'not found' });
    res.json(r.rows[0]);
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// POST /api/catalog
app.post('/api/catalog', async (req, res) => {
  const { sku, nombre, descripcion, precio, stock, imagen_url, activo } = req.body || {};
  if (!sku || !nombre || precio == null) {
    return res.status(400).json({ error: 'sku, nombre y precio son requeridos' });
  }
  try {
    const r = await pool.query(
      `INSERT INTO cafeboreal.catalog
         (sku, nombre, descripcion, precio, stock, imagen_url, activo)
       VALUES ($1,$2,$3,$4,$5,$6,COALESCE($7,true))
       RETURNING *`,
      [sku, nombre, descripcion || null, precio, stock || 0, imagen_url || null, activo]);
    res.status(201).json(r.rows[0]);
  } catch (e) {
    if (e.code === '23505') return res.status(409).json({ error: 'sku duplicado' });
    res.status(500).json({ error: e.message });
  }
});

// PUT /api/catalog/:id
app.put('/api/catalog/:id', async (req, res) => {
  const { nombre, descripcion, precio, stock, imagen_url, activo } = req.body || {};
  try {
    const r = await pool.query(
      `UPDATE cafeboreal.catalog
          SET nombre      = COALESCE($1, nombre),
              descripcion = COALESCE($2, descripcion),
              precio      = COALESCE($3, precio),
              stock       = COALESCE($4, stock),
              imagen_url  = COALESCE($5, imagen_url),
              activo      = COALESCE($6, activo),
              updated_at  = NOW()
        WHERE id = $7
        RETURNING *`,
      [nombre, descripcion, precio, stock, imagen_url, activo, req.params.id]);
    if (r.rowCount === 0) return res.status(404).json({ error: 'not found' });
    res.json(r.rows[0]);
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// DELETE /api/catalog/:id  (soft delete)
app.delete('/api/catalog/:id', async (req, res) => {
  try {
    const r = await pool.query(
      `UPDATE cafeboreal.catalog SET activo = false, updated_at = NOW()
        WHERE id = $1 RETURNING id`, [req.params.id]);
    if (r.rowCount === 0) return res.status(404).json({ error: 'not found' });
    res.status(204).end();
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// ------------------------- Shutdown -----------------------------------------
const server = app.listen(PORT, () => {
  console.log(`[catalog] listening on :${PORT} → ${DB_HOST}:${DB_PORT}/${DB_NAME}`);
});
process.on('SIGTERM', () => { console.log('[catalog] SIGTERM, closing.'); server.close(() => pool.end()); });
