// Orders API — Café Boreal.
// Crea pedidos con ítems y calcula el total (el trigger de la BD también lo
// mantiene, aquí lo devolvemos ya calculado en la respuesta).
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
  console.log(`[orders] ${req.method} ${req.path}`);
  next();
});

// ------------------------- Health ------------------------------------------
app.get('/api/orders/healthz', async (_req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ status: 'ok', service: 'orders-api', db: 'up' });
  } catch (e) {
    res.status(503).json({ status: 'error', service: 'orders-api', db: 'down', detail: e.message });
  }
});

// ------------------------- Listado / detalle -------------------------------
// GET /api/orders?estado=nuevo&limit=50
app.get('/api/orders', async (req, res) => {
  const limit  = Math.min(parseInt(req.query.limit || '50', 10), 200);
  const offset = parseInt(req.query.offset || '0', 10);
  const estado = req.query.estado;
  try {
    const params = [limit, offset];
    let where = '';
    if (estado) {
      params.push(estado);
      where = `WHERE estado = $${params.length}`;
    }
    const r = await pool.query(
      `SELECT o.id, o.customer_id, o.estado, o.total, o.created_at, o.updated_at,
              c.nombre AS customer_nombre, c.email AS customer_email
         FROM cafeboreal.orders o
         JOIN cafeboreal.customers c ON c.id = o.customer_id
         ${where}
        ORDER BY o.id DESC LIMIT $1 OFFSET $2`,
      params);
    res.json({ items: r.rows, count: r.rowCount, limit, offset });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// GET /api/orders/:id  → incluye ítems
app.get('/api/orders/:id', async (req, res) => {
  try {
    const o = await pool.query(
      `SELECT o.*, c.nombre AS customer_nombre, c.email AS customer_email
         FROM cafeboreal.orders o
         JOIN cafeboreal.customers c ON c.id = o.customer_id
        WHERE o.id = $1`, [req.params.id]);
    if (o.rowCount === 0) return res.status(404).json({ error: 'not found' });
    const it = await pool.query(
      `SELECT oi.id, oi.product_id, p.sku, p.nombre AS producto,
              oi.cantidad, oi.precio_unitario,
              (oi.cantidad * oi.precio_unitario) AS subtotal
         FROM cafeboreal.order_items oi
         JOIN cafeboreal.catalog p ON p.id = oi.product_id
        WHERE oi.order_id = $1
        ORDER BY oi.id`, [req.params.id]);
    res.json({ ...o.rows[0], items: it.rows });
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// ------------------------- Crear pedido con ítems --------------------------
// POST /api/orders
// body: { customer_id: 1, items: [ { product_id: 5, cantidad: 2 }, ... ] }
// Calcula precio_unitario tomando el precio ACTUAL del producto.
app.post('/api/orders', async (req, res) => {
  const { customer_id, items } = req.body || {};
  if (!customer_id || !Array.isArray(items) || items.length === 0) {
    return res.status(400).json({ error: 'customer_id e items[] son requeridos' });
  }
  for (const it of items) {
    if (!it.product_id || !Number.isInteger(it.cantidad) || it.cantidad <= 0) {
      return res.status(400).json({ error: 'cada item requiere product_id y cantidad > 0' });
    }
  }

  const client = await pool.connect();
  try {
    await client.query('BEGIN');

    // Verificar cliente
    const cu = await client.query(
      'SELECT id FROM cafeboreal.customers WHERE id = $1 AND activo = true',
      [customer_id]);
    if (cu.rowCount === 0) {
      await client.query('ROLLBACK');
      return res.status(400).json({ error: 'customer_id inexistente o inactivo' });
    }

    // Crear pedido (estado default: nuevo)
    const o = await client.query(
      'INSERT INTO cafeboreal.orders (customer_id) VALUES ($1) RETURNING id',
      [customer_id]);
    const orderId = o.rows[0].id;

    // Insertar ítems con precio actual del producto
    for (const it of items) {
      const p = await client.query(
        'SELECT id, precio, stock FROM cafeboreal.catalog WHERE id = $1 AND activo = true',
        [it.product_id]);
      if (p.rowCount === 0) throw new Error(`producto ${it.product_id} no encontrado o inactivo`);
      if (p.rows[0].stock < it.cantidad) {
        throw new Error(`stock insuficiente para producto ${it.product_id}`);
      }
      await client.query(
        `INSERT INTO cafeboreal.order_items (order_id, product_id, cantidad, precio_unitario)
         VALUES ($1, $2, $3, $4)`,
        [orderId, it.product_id, it.cantidad, p.rows[0].precio]);
      // Descontar stock
      await client.query(
        'UPDATE cafeboreal.catalog SET stock = stock - $1, updated_at = NOW() WHERE id = $2',
        [it.cantidad, it.product_id]);
    }

    await client.query('COMMIT');

    // Leer el pedido completo (el trigger ya calculó total)
    const full = await pool.query(
      `SELECT o.*,
              (SELECT json_agg(json_build_object(
                    'id', oi.id, 'product_id', oi.product_id,
                    'cantidad', oi.cantidad, 'precio_unitario', oi.precio_unitario,
                    'subtotal', oi.cantidad * oi.precio_unitario))
                 FROM cafeboreal.order_items oi WHERE oi.order_id = o.id) AS items
         FROM cafeboreal.orders o WHERE o.id = $1`, [orderId]);
    res.status(201).json(full.rows[0]);
  } catch (e) {
    await client.query('ROLLBACK');
    res.status(400).json({ error: e.message });
  } finally {
    client.release();
  }
});

// PATCH /api/orders/:id/estado
app.patch('/api/orders/:id/estado', async (req, res) => {
  const { estado } = req.body || {};
  const valid = ['nuevo','pagado','enviado','entregado','cancelado'];
  if (!valid.includes(estado)) {
    return res.status(400).json({ error: `estado inválido; usar uno de: ${valid.join(', ')}` });
  }
  try {
    const r = await pool.query(
      `UPDATE cafeboreal.orders SET estado = $1, updated_at = NOW()
        WHERE id = $2 RETURNING *`, [estado, req.params.id]);
    if (r.rowCount === 0) return res.status(404).json({ error: 'not found' });
    res.json(r.rows[0]);
  } catch (e) { res.status(500).json({ error: e.message }); }
});

// ------------------------- Shutdown -----------------------------------------
const server = app.listen(PORT, () => {
  console.log(`[orders] listening on :${PORT} → ${DB_HOST}:${DB_PORT}/${DB_NAME}`);
});
process.on('SIGTERM', () => { console.log('[orders] SIGTERM, closing.'); server.close(() => pool.end()); });
