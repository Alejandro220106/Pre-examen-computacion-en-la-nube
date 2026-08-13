-- Seed del inventario legado. Existencias intencionalmente distintas del
-- catálogo microservicios para hacer visible la comparación en el Panel.
USE cafeboreal_legacy;

INSERT INTO inventory (sku, nombre, ubicacion, existencias, ultima_entrada) VALUES
  ('CB-CAF-001','Café Boreal Tostado Medio 340g','BODEGA-A1', 78,'2026-08-10'),
  ('CB-CAF-002','Café Boreal Tostado Oscuro 340g','BODEGA-A1', 55,'2026-08-09'),
  ('CB-CAF-003','Café Boreal Descafeinado 340g','BODEGA-A1',  38,'2026-08-08'),
  ('CB-CAF-004','Café Boreal Orgánico 340g','BODEGA-A2',      33,'2026-08-11'),
  ('CB-CAF-005','Café Boreal Honey Process 340g','BODEGA-A2', 24,'2026-08-05'),
  ('CB-CAF-006','Café Boreal Espresso Blend 1kg','BODEGA-A3', 18,'2026-08-11'),
  ('CB-CAF-007','Café Boreal Filtro Blend 1kg','BODEGA-A3',   19,'2026-08-11'),
  ('CB-CAF-008','Café Boreal Microlote Tarrazú 250g','BODEGA-A3', 14,'2026-08-07'),
  ('CB-CAF-009','Café Boreal Microlote Naranjo 250g','BODEGA-A3', 14,'2026-08-07'),
  ('CB-CAF-010','Café Boreal Molido Grueso 340g','BODEGA-A1', 41,'2026-08-06'),
  ('CB-TEA-001','Té Verde Sencha 100g','BODEGA-B1',            29,'2026-08-04'),
  ('CB-TEA-002','Té Negro Earl Grey 100g','BODEGA-B1',         34,'2026-08-04'),
  ('CB-TEA-003','Té Chai Especiado 100g','BODEGA-B1',          28,'2026-08-04'),
  ('CB-TEA-004','Manzanilla Orgánica 50g','BODEGA-B1',         48,'2026-08-04'),
  ('CB-TEA-005','Infusión Frutos Rojos 100g','BODEGA-B1',      39,'2026-08-04'),
  ('CB-ACC-001','Prensa Francesa 350ml','BODEGA-C1',           19,'2026-08-01'),
  ('CB-ACC-003','V60 Hario Cerámica','BODEGA-C1',              17,'2026-08-01'),
  ('CB-ACC-006','Aeropress Original','BODEGA-C1',              13,'2026-08-01'),
  ('CB-MER-001','Taza Café Boreal 300ml','BODEGA-D1',          76,'2026-08-02'),
  ('CB-MER-002','Termo Café Boreal 500ml','BODEGA-D1',         42,'2026-08-02')
ON DUPLICATE KEY UPDATE
  nombre         = VALUES(nombre),
  ubicacion      = VALUES(ubicacion),
  existencias    = VALUES(existencias),
  ultima_entrada = VALUES(ultima_entrada);
