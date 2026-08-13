-- =============================================================================
-- Café Boreal — Seed reproducible: 50 productos, 10 clientes, 5 pedidos.
-- Requiere haber corrido 00-schema.sql primero.
-- La clave de cifrado se pasa como parámetro psql:
--   psql -v ENC_KEY="'<clave-base64>'" -f 01-seed.sql
-- =============================================================================

SET search_path TO cafeboreal, public;
BEGIN;

-- -----------------------------------------------------------------------------
-- 50 productos (temáticos: cafés, tés, pastelería, insumos, mercancía)
-- INSERT idempotente vía ON CONFLICT(sku).
-- -----------------------------------------------------------------------------
INSERT INTO catalog (sku, nombre, descripcion, precio, stock, imagen_url) VALUES
  -- Cafés grano (10)
  ('CB-CAF-001','Café Boreal Tostado Medio 340g','Grano arábica lavado, notas a cacao y caramelo.',6500,80,'/img/cafe/tm340.jpg'),
  ('CB-CAF-002','Café Boreal Tostado Oscuro 340g','Grano robusto, cuerpo intenso y final ahumado.',6800,60,'/img/cafe/to340.jpg'),
  ('CB-CAF-003','Café Boreal Descafeinado 340g','Descafeinado por método Swiss Water.',7900,40,'/img/cafe/dc340.jpg'),
  ('CB-CAF-004','Café Boreal Orgánico 340g','Certificado orgánico USDA, sin pesticidas.',8500,35,'/img/cafe/org340.jpg'),
  ('CB-CAF-005','Café Boreal Honey Process 340g','Proceso miel, dulzor pronunciado.',9200,25,'/img/cafe/hn340.jpg'),
  ('CB-CAF-006','Café Boreal Espresso Blend 1kg','Mezcla optimizada para espresso.',18500,20,'/img/cafe/esp1k.jpg'),
  ('CB-CAF-007','Café Boreal Filtro Blend 1kg','Perfil para métodos manuales V60/Chemex.',18500,20,'/img/cafe/flt1k.jpg'),
  ('CB-CAF-008','Café Boreal Microlote Tarrazú 250g','Microlote SHB de Tarrazú.',12500,15,'/img/cafe/tar250.jpg'),
  ('CB-CAF-009','Café Boreal Microlote Naranjo 250g','Microlote de la zona del Naranjo.',12500,15,'/img/cafe/nar250.jpg'),
  ('CB-CAF-010','Café Boreal Molido Grueso 340g','Molienda para prensa francesa.',6700,45,'/img/cafe/mg340.jpg'),
  -- Tés e infusiones (8)
  ('CB-TEA-001','Té Verde Sencha 100g','Sencha de primera cosecha.',4200,30,'/img/te/sencha.jpg'),
  ('CB-TEA-002','Té Negro Earl Grey 100g','Negro con aceite de bergamota.',3800,35,'/img/te/earlgrey.jpg'),
  ('CB-TEA-003','Té Chai Especiado 100g','Cardamomo, canela, jengibre, clavo.',3900,30,'/img/te/chai.jpg'),
  ('CB-TEA-004','Manzanilla Orgánica 50g','Manzanilla premium.',2200,50,'/img/te/manz.jpg'),
  ('CB-TEA-005','Infusión Frutos Rojos 100g','Mezcla de arándano, mora y fresa.',3600,40,'/img/te/frutosr.jpg'),
  ('CB-TEA-006','Yerba Mate Tradicional 500g','Mate argentino tradicional.',5200,25,'/img/te/mate.jpg'),
  ('CB-TEA-007','Té Blanco Silver Needle 50g','Té blanco premium.',7200,15,'/img/te/silvern.jpg'),
  ('CB-TEA-008','Rooibos Vainilla 100g','Rooibos sudafricano con vainilla.',3500,35,'/img/te/rooibos.jpg'),
  -- Pastelería (10)
  ('CB-PAS-001','Croissant Mantequilla','Hojaldre artesanal 24h de fermentación.',1500,50,'/img/pas/croi.jpg'),
  ('CB-PAS-002','Croissant de Almendras','Con crema de almendras y láminas tostadas.',1900,40,'/img/pas/croialm.jpg'),
  ('CB-PAS-003','Pain au Chocolat','Con chocolate belga 70%.',1900,40,'/img/pas/pauch.jpg'),
  ('CB-PAS-004','Muffin de Arándanos','Con arándanos frescos.',1300,60,'/img/pas/muffar.jpg'),
  ('CB-PAS-005','Brownie Doble Chocolate','Cacao y chispas de chocolate 70%.',1600,45,'/img/pas/brwn.jpg'),
  ('CB-PAS-006','Cheesecake Individual','Base de galleta y queso crema.',2500,30,'/img/pas/chsk.jpg'),
  ('CB-PAS-007','Cinnamon Roll','Rollo de canela con glaseado.',1800,35,'/img/pas/cinn.jpg'),
  ('CB-PAS-008','Galleta de Avena','Sin azúcar refinada.',900,80,'/img/pas/gav.jpg'),
  ('CB-PAS-009','Bagel Multigrano','Con semillas de girasol y linaza.',1400,45,'/img/pas/bagel.jpg'),
  ('CB-PAS-010','Scone de Frutos Secos','Con arándanos deshidratados y nuez.',1500,40,'/img/pas/scone.jpg'),
  -- Bebidas frías (7)
  ('CB-BEB-001','Cold Brew Botella 350ml','Extracción en frío 18h.',2800,60,'/img/beb/cb350.jpg'),
  ('CB-BEB-002','Nitro Cold Brew 300ml','Cold brew con nitrógeno.',3500,40,'/img/beb/nitro.jpg'),
  ('CB-BEB-003','Iced Latte 400ml','Espresso con leche fría.',2900,50,'/img/beb/ilatte.jpg'),
  ('CB-BEB-004','Frappe Mocha 400ml','Blend con hielo, cacao y crema.',3200,40,'/img/beb/fmocha.jpg'),
  ('CB-BEB-005','Té Helado Melocotón 400ml','Té negro con melocotón natural.',2400,55,'/img/beb/thmelo.jpg'),
  ('CB-BEB-006','Limonada de Menta 400ml','Limón, menta fresca y azúcar de caña.',2200,60,'/img/beb/limmen.jpg'),
  ('CB-BEB-007','Kombucha Jengibre 330ml','Kombucha artesanal.',3800,30,'/img/beb/kombu.jpg'),
  -- Insumos y accesorios (8)
  ('CB-ACC-001','Prensa Francesa 350ml','Vidrio borosilicato, filtro doble malla.',15500,20,'/img/acc/frenchp.jpg'),
  ('CB-ACC-002','Prensa Francesa 1L','Para 4-5 tazas.',22500,15,'/img/acc/frenchp1l.jpg'),
  ('CB-ACC-003','V60 Hario Cerámica','Dripper V60 tamaño 02.',18900,18,'/img/acc/v60.jpg'),
  ('CB-ACC-004','Chemex 6 Tazas','Con 100 filtros incluidos.',48500,10,'/img/acc/chemex.jpg'),
  ('CB-ACC-005','Molino Manual Timemore C2','Rebabas cónicas de acero.',52500,12,'/img/acc/molino.jpg'),
  ('CB-ACC-006','Aeropress Original','Con 350 filtros de papel.',42000,14,'/img/acc/aeropress.jpg'),
  ('CB-ACC-007','Balanza Digital 0.1g','Con timer integrado.',28900,20,'/img/acc/balanza.jpg'),
  ('CB-ACC-008','Hervidor Cuello Cisne 1L','Control de flujo para métodos manuales.',36800,15,'/img/acc/gooseneck.jpg'),
  -- Mercancía (7)
  ('CB-MER-001','Taza Café Boreal 300ml','Cerámica con logo.',4500,80,'/img/mer/taza300.jpg'),
  ('CB-MER-002','Termo Café Boreal 500ml','Acero doble pared.',9800,45,'/img/mer/termo.jpg'),
  ('CB-MER-003','Camiseta Café Boreal M','Algodón orgánico talla M.',7500,25,'/img/mer/camm.jpg'),
  ('CB-MER-004','Camiseta Café Boreal L','Algodón orgánico talla L.',7500,25,'/img/mer/caml.jpg'),
  ('CB-MER-005','Bolsa Reusable Café Boreal','Lona 100% algodón.',3800,60,'/img/mer/bolsa.jpg'),
  ('CB-MER-006','Gorra Café Boreal','Bordado en frente.',6900,30,'/img/mer/gorra.jpg'),
  ('CB-MER-007','Libreta Barista','A5, tapa dura.',4200,40,'/img/mer/libreta.jpg')
ON CONFLICT (sku) DO NOTHING;

-- -----------------------------------------------------------------------------
-- 10 clientes con IDENTIDAD CIFRADA (cédulas costarricenses simuladas)
-- Se usa la función helper cafeboreal.encrypt_identity + :ENC_KEY (psql var).
-- ON CONFLICT sobre email para idempotencia.
-- -----------------------------------------------------------------------------
INSERT INTO customers (nombre, email, identidad_cifrada, telefono, direccion) VALUES
  ('María González Pérez',    'maria.gonzalez@example.cr',    cafeboreal.encrypt_identity('108730456', :ENC_KEY), '+506 8888-0001', 'San José, Barrio Escalante'),
  ('Carlos Vargas Solano',    'carlos.vargas@example.cr',     cafeboreal.encrypt_identity('205670123', :ENC_KEY), '+506 8888-0002', 'Alajuela Centro'),
  ('Ana Jiménez Rodríguez',   'ana.jimenez@example.cr',       cafeboreal.encrypt_identity('112340789', :ENC_KEY), '+506 8888-0003', 'Heredia, San Rafael'),
  ('Luis Fernando Mora',      'luis.mora@example.cr',         cafeboreal.encrypt_identity('304560234', :ENC_KEY), '+506 8888-0004', 'Cartago, Tres Ríos'),
  ('Sofía Ramírez Chaves',    'sofia.ramirez@example.cr',     cafeboreal.encrypt_identity('115560891', :ENC_KEY), '+506 8888-0005', 'San José, Sabana Oeste'),
  ('Diego Alvarado Ruiz',     'diego.alvarado@example.cr',    cafeboreal.encrypt_identity('402340567', :ENC_KEY), '+506 8888-0006', 'Guanacaste, Liberia'),
  ('Valeria Castro Herrera',  'valeria.castro@example.cr',    cafeboreal.encrypt_identity('118990234', :ENC_KEY), '+506 8888-0007', 'San José, Curridabat'),
  ('Andrés Solís Gamboa',     'andres.solis@example.cr',      cafeboreal.encrypt_identity('114560123', :ENC_KEY), '+506 8888-0008', 'Heredia Centro'),
  ('Camila Rojas Fernández',  'camila.rojas@example.cr',      cafeboreal.encrypt_identity('303450678', :ENC_KEY), '+506 8888-0009', 'Cartago Centro'),
  ('Rodrigo Arce Araya',      'rodrigo.arce@example.cr',      cafeboreal.encrypt_identity('117890456', :ENC_KEY), '+506 8888-0010', 'Alajuela, San Isidro')
ON CONFLICT (email) DO NOTHING;

-- -----------------------------------------------------------------------------
-- 5 pedidos de ejemplo (el trigger recalcula orders.total automáticamente)
-- Solo se insertan si el cliente aún no tiene pedidos (idempotencia por cliente).
-- -----------------------------------------------------------------------------
DO $seed_orders$
DECLARE
    v_customer_email TEXT;
    v_customer_id    INTEGER;
    v_order_id       INTEGER;
    v_estado         TEXT;
    v_items          JSONB;
    v_item           JSONB;
    v_product        RECORD;
BEGIN
    FOR v_customer_email, v_estado, v_items IN
        SELECT * FROM (VALUES
            ('maria.gonzalez@example.cr', 'pagado',    '[{"sku":"CB-CAF-001","qty":2},{"sku":"CB-PAS-001","qty":3}]'::jsonb),
            ('carlos.vargas@example.cr',  'enviado',   '[{"sku":"CB-CAF-006","qty":1},{"sku":"CB-ACC-003","qty":1}]'::jsonb),
            ('ana.jimenez@example.cr',    'nuevo',     '[{"sku":"CB-BEB-001","qty":4},{"sku":"CB-TEA-002","qty":1}]'::jsonb),
            ('luis.mora@example.cr',      'entregado', '[{"sku":"CB-CAF-008","qty":2},{"sku":"CB-ACC-006","qty":1}]'::jsonb),
            ('sofia.ramirez@example.cr',  'pagado',    '[{"sku":"CB-MER-002","qty":2},{"sku":"CB-CAF-002","qty":1}]'::jsonb)
        ) AS s(email, estado, items)
    LOOP
        SELECT id INTO v_customer_id FROM cafeboreal.customers WHERE email = v_customer_email;
        IF v_customer_id IS NULL THEN CONTINUE; END IF;
        -- Idempotencia: solo si el cliente aún no tiene pedidos.
        IF EXISTS (SELECT 1 FROM cafeboreal.orders WHERE customer_id = v_customer_id) THEN CONTINUE; END IF;

        INSERT INTO cafeboreal.orders (customer_id, estado)
             VALUES (v_customer_id, v_estado)
          RETURNING id INTO v_order_id;

        FOR v_item IN SELECT * FROM jsonb_array_elements(v_items)
        LOOP
            SELECT id, precio INTO v_product FROM cafeboreal.catalog WHERE sku = v_item->>'sku';
            IF v_product.id IS NULL THEN CONTINUE; END IF;
            INSERT INTO cafeboreal.order_items (order_id, product_id, cantidad, precio_unitario)
                 VALUES (v_order_id, v_product.id, (v_item->>'qty')::INTEGER, v_product.precio);
        END LOOP;
    END LOOP;
END $seed_orders$;

COMMIT;

-- -----------------------------------------------------------------------------
-- Verificación rápida (se ejecuta post-commit)
-- -----------------------------------------------------------------------------
\echo ''
\echo '--- Conteos ---'
SELECT 'catalog'   AS tabla, COUNT(*) FROM cafeboreal.catalog
UNION ALL
SELECT 'customers',           COUNT(*) FROM cafeboreal.customers
UNION ALL
SELECT 'orders',              COUNT(*) FROM cafeboreal.orders
UNION ALL
SELECT 'order_items',         COUNT(*) FROM cafeboreal.order_items;

\echo ''
\echo '--- Cliente 1: cómo se ve en BD (identidad CIFRADA, bytea) ---'
SELECT id, nombre, email, encode(identidad_cifrada, 'base64') AS identidad_bytea_b64
  FROM cafeboreal.customers ORDER BY id LIMIT 1;

\echo ''
\echo '--- Cliente 1: cómo lo ve la API (identidad EN CLARO tras descifrar) ---'
SELECT id, nombre, email,
       cafeboreal.decrypt_identity(identidad_cifrada, :ENC_KEY) AS identidad_clara
  FROM cafeboreal.customers ORDER BY id LIMIT 1;
