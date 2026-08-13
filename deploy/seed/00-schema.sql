-- =============================================================================
-- Café Boreal — Schema base para Catalog, Customers y Orders.
-- Base: PostgreSQL 16 con extensión pgcrypto.
-- Cifrado: pgp_sym_encrypt(text, key, 'cipher-algo=aes256').
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Schema propio para no ensuciar public y facilitar backup selectivo.
CREATE SCHEMA IF NOT EXISTS cafeboreal;
SET search_path TO cafeboreal, public;

-- -----------------------------------------------------------------------------
-- catalog: productos ofrecidos
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS catalog (
    id           SERIAL PRIMARY KEY,
    sku          VARCHAR(32) UNIQUE NOT NULL,
    nombre       VARCHAR(160) NOT NULL,
    descripcion  TEXT,
    precio       NUMERIC(10,2) NOT NULL CHECK (precio >= 0),
    stock        INTEGER NOT NULL DEFAULT 0 CHECK (stock >= 0),
    imagen_url   VARCHAR(500),
    activo       BOOLEAN NOT NULL DEFAULT TRUE,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_catalog_activo ON catalog(activo);
CREATE INDEX IF NOT EXISTS idx_catalog_nombre ON catalog USING gin (to_tsvector('spanish', nombre));

-- -----------------------------------------------------------------------------
-- customers: clientes — el número de identidad va CIFRADO en la columna bytea.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS customers (
    id                  SERIAL PRIMARY KEY,
    nombre              VARCHAR(160) NOT NULL,
    email               VARCHAR(200) UNIQUE NOT NULL,
    -- Identidad (cédula) CIFRADA. NUNCA guardar en claro.
    identidad_cifrada   BYTEA NOT NULL,
    telefono            VARCHAR(40),
    direccion           TEXT,
    activo              BOOLEAN NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_customers_email ON customers(email);

-- -----------------------------------------------------------------------------
-- orders + order_items
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS orders (
    id           SERIAL PRIMARY KEY,
    customer_id  INTEGER NOT NULL REFERENCES customers(id) ON DELETE RESTRICT,
    estado       VARCHAR(20) NOT NULL DEFAULT 'nuevo'
                 CHECK (estado IN ('nuevo','pagado','enviado','entregado','cancelado')),
    total        NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (total >= 0),
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_orders_customer ON orders(customer_id);
CREATE INDEX IF NOT EXISTS idx_orders_estado   ON orders(estado);

CREATE TABLE IF NOT EXISTS order_items (
    id              SERIAL PRIMARY KEY,
    order_id        INTEGER NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    product_id      INTEGER NOT NULL REFERENCES catalog(id) ON DELETE RESTRICT,
    cantidad        INTEGER NOT NULL CHECK (cantidad > 0),
    precio_unitario NUMERIC(10,2) NOT NULL CHECK (precio_unitario >= 0),
    UNIQUE (order_id, product_id)
);

CREATE INDEX IF NOT EXISTS idx_order_items_order ON order_items(order_id);

-- -----------------------------------------------------------------------------
-- Trigger para mantener orders.total sincronizado con la suma de items
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION cafeboreal.fn_recalc_order_total()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE cafeboreal.orders
       SET total = COALESCE((
               SELECT SUM(cantidad * precio_unitario)
                 FROM cafeboreal.order_items
                WHERE order_id = COALESCE(NEW.order_id, OLD.order_id)
           ), 0),
           updated_at = NOW()
     WHERE id = COALESCE(NEW.order_id, OLD.order_id);
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_recalc_order_total ON order_items;
CREATE TRIGGER trg_recalc_order_total
    AFTER INSERT OR UPDATE OR DELETE ON order_items
    FOR EACH ROW EXECUTE FUNCTION cafeboreal.fn_recalc_order_total();

-- -----------------------------------------------------------------------------
-- Funciones helper de cifrado. La clave se pasa como parámetro; NO se guarda en
-- la BD. Las APIs la leen del Secret K8s (encryption-key-v1) como env var.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION cafeboreal.encrypt_identity(p_plain TEXT, p_key TEXT)
RETURNS BYTEA AS $$
    SELECT pgp_sym_encrypt(p_plain, p_key, 'cipher-algo=aes256');
$$ LANGUAGE SQL IMMUTABLE;

CREATE OR REPLACE FUNCTION cafeboreal.decrypt_identity(p_cipher BYTEA, p_key TEXT)
RETURNS TEXT AS $$
    SELECT pgp_sym_decrypt(p_cipher, p_key);
$$ LANGUAGE SQL IMMUTABLE;

-- Vista helper: expone la identidad en claro cuando se le pasa la clave.
-- Uso desde la API:
--   SELECT * FROM v_customers_plain(current_setting('cafeboreal.enc_key'));
CREATE OR REPLACE FUNCTION cafeboreal.v_customers_plain(p_key TEXT)
RETURNS TABLE (
    id INTEGER, nombre VARCHAR, email VARCHAR, identidad TEXT,
    telefono VARCHAR, direccion TEXT, activo BOOLEAN,
    created_at TIMESTAMPTZ, updated_at TIMESTAMPTZ
) AS $$
    SELECT id, nombre, email,
           pgp_sym_decrypt(identidad_cifrada, p_key) AS identidad,
           telefono, direccion, activo, created_at, updated_at
      FROM cafeboreal.customers;
$$ LANGUAGE SQL STABLE;

-- Fin schema.
