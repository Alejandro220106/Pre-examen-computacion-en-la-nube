# Política de Clasificación de Datos — Café Boreal S.R.L.

**Versión:** 1.0 · **Fecha:** 2026-08-13 · **Alcance:** todos los datos manejados por la plataforma de gestión (microservicios + legado).

---

## 1. Niveles de clasificación

| Nivel | Nombre | Descripción | Ejemplos |
|-------|--------|-------------|----------|
| **N1** | Público | Se puede publicar sin restricción. | Catálogo de productos, precios, imágenes, contenido del sitio, comunicados. |
| **N2** | Interno | Uso interno de la empresa; no confidencial pero no publicable. | Estados de pedido, métricas operativas, logs de aplicación no personales, inventario legado. |
| **N3** | Confidencial (PII) | Información personal identificable de clientes o del personal. Sujeta a Ley 8968 (Protección de la Persona frente al Tratamiento de sus Datos Personales, Costa Rica). | Nombre + email de cliente, dirección, teléfono. |
| **N4** | Restringido (sensible) | Subset de N3 con impacto legal/financiero mayor si se filtra. | **Número de identidad (cédula)**, credenciales, claves de cifrado, tokens de sesión, contraseñas hasheadas. |

> El examen requiere ≥3 niveles; usamos 4 para separar PII general de PII sensible (identidad).

---

## 2. Matriz de controles por nivel

| Control | N1 Público | N2 Interno | N3 PII | N4 Restringido |
|---|:-:|:-:|:-:|:-:|
| **Cifrado en tránsito (TLS)** | ✅ | ✅ | ✅ | ✅ |
| **Cifrado en reposo — disco** | opcional | ✅ | ✅ | ✅ |
| **Cifrado a nivel de columna** | — | — | opcional | **obligatorio** (AES-256, pgcrypto) |
| **Acceso solo autenticado** | — | ✅ | ✅ | ✅ |
| **Autorización por rol (RBAC)** | — | ✅ | ✅ | ✅ |
| **Enmascaramiento en logs** | — | — | ✅ | ✅ |
| **Auditoría de accesos** | — | opcional | ✅ | ✅ |
| **Retención mínima / máxima** | indefinida | 2 años | 5 años (Ley) | 5 años (Ley) |
| **Backup incluye** | ✅ | ✅ | ✅ (cifrado) | ✅ (cifrado, clave separada) |
| **Borrado seguro al eliminar** | — | — | ✅ | ✅ (con verificación) |

---

## 3. Aplicación al proyecto

| Dato | Tabla / Campo | Nivel | Control implementado |
|---|---|---|---|
| Nombre, precio, stock, descripción, imagen del producto | `catalog.*` | N1 | TLS in-transit; PVC en reposo. |
| Estado / total del pedido | `orders.*` | N2 | TLS; auth requerido en API. |
| SKU, existencias legado | `legacy.inventory.*` (MariaDB) | N2 | TLS; API PHP requiere token. |
| Email del cliente | `customers.email` | N3 | TLS; PVC. Enmascarado en logs (`m***@***.cr`). |
| Nombre / dirección / teléfono del cliente | `customers.*` | N3 | Igual que email. |
| **Número de identidad** | `customers.identidad_cifrada` (BYTEA) | **N4** | **AES-256 vía `pgp_sym_encrypt`; clave en Secret K8s `encryption-key-v1`; nunca se loguea en claro; se descifra solo al servir la API autenticada.** |
| Clave de cifrado | Secret `encryption-key-v1` | N4 | RBAC K8s: solo namespace `cafeboreal`; no expuesta al frontend. Rotable ([[rotacion-clave]]). |
| Contraseña de Postgres | Secret `postgres-credentials` | N4 | Igual que anterior. |
| Certificado TLS de Nginx | `/etc/nginx/certs/server.key` | N4 | Chmod 600, propietario `root`. No commitear. |

---

## 4. Roles y responsabilidades

| Rol | Puede leer | Puede escribir | Puede rotar claves |
|---|---|---|---|
| `admin` (panel) | N1–N4 (identidad en claro) | N1–N3 | ✅ |
| `operador` (panel) | N1–N3 | N1–N2 | ❌ |
| `api-service-account` | según su microservicio | según su microservicio | ❌ |
| Backup automatizado | dump cifrado (opaco) | ❌ | ❌ |
| Auditor externo | N1–N2 y hash de auditoría | ❌ | ❌ |

En este examen los roles se simulan a nivel de aplicación (autenticación básica en el panel); la infraestructura K8s ya aplica RBAC por namespace.

---

## 5. Ciclo de vida del dato

1. **Ingesta** — el frontend envía la identidad en claro por HTTPS. La API la cifra con la clave del Secret y almacena solo el bytea.
2. **Consulta operativa (panel admin)** — la API descifra al servir; el frontend muestra en claro. La respuesta HTTPS termina en el navegador.
3. **Consulta desde reportería / BI** — usa la vista `v_customers_plain(:key)` solo con clave, o vistas enmascaradas si no hay clave.
4. **Backup** — el `pg_dump` incluye el bytea cifrado; el dump completo se protege con permisos de archivo. Restore reproduce el estado cifrado.
5. **Rotación de clave** — ver [Procedimiento de Rotación](rotacion-clave.md).
6. **Eliminación** — `DELETE ... WHERE id = ?` + `VACUUM FULL` para retirar la fila del heap. Backups anteriores se conservan hasta expirar retención.

---

## 6. Enlaces

- [Threat Model (STRIDE)](threat-model.md) — pendiente Sección 4.
- [Runbook de operación](runbook.md) — pendiente Sección 6.
- [Procedimiento de rotación de clave](rotacion-clave.md).
