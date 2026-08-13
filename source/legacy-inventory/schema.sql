-- MariaDB schema para el módulo legado.
-- El inventario legado es paralelo al catálogo microservicios (fuente distinta
-- de existencias), lo que permite comparación desde el Panel Admin.

CREATE DATABASE IF NOT EXISTS cafeboreal_legacy
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

USE cafeboreal_legacy;

CREATE TABLE IF NOT EXISTS inventory (
    sku            VARCHAR(32) PRIMARY KEY,
    nombre         VARCHAR(160) NOT NULL,
    ubicacion      VARCHAR(64)  NOT NULL DEFAULT 'BODEGA-01',
    existencias    INT UNSIGNED NOT NULL DEFAULT 0,
    ultima_entrada DATE         NOT NULL DEFAULT (CURRENT_DATE),
    updated_at     TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP
                                              ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- Usuario read-only para la API PHP (least privilege)
CREATE USER IF NOT EXISTS 'cafeboreal_ro'@'localhost'
    IDENTIFIED BY 'cafeboreal_ro_pw';
GRANT SELECT ON cafeboreal_legacy.* TO 'cafeboreal_ro'@'localhost';
FLUSH PRIVILEGES;
