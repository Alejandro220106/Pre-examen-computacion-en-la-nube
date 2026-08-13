# SLA interno y comparativa de modelos de despliegue

---

## 1. SLA interno (SLOs y presupuesto de error)

Definido para la plataforma Café Boreal en **operación normal** dentro de la VM del examen. En producción real se reajustarían con datos históricos.

### 1.1 SLIs y SLOs

| SLI | Definición | SLO objetivo | Ventana | Presupuesto de error |
|-----|------------|--------------|---------|----------------------|
| **Disponibilidad** | % de requests HTTPS a `/api/*` con status < 500 | **99.5 %** | 30 días rolling | 0.5 % = 3 h 36 min/mes |
| **Latencia p95** | p95 de `request_time` de Nginx para `/api/*` | **≤ 300 ms** | 24 h rolling | 5 % del tráfico puede exceder |
| **MTTR** | Tiempo medio de recuperación de un incidente crítico (Sev-1) | **≤ 30 min** | 90 días | — |
| **Durabilidad de datos** | Datos recuperables desde backup en < 15 min | **100 %** | por incidente | 0 pérdida |

### 1.2 Consecuencias del presupuesto de error

Cuando el error budget se consume:

- **50 % consumido** → congelar deploys no críticos por 24 h.
- **80 % consumido** → todo cambio requiere revisión del par (Arce + Solis).
- **100 % agotado** → freeze total hasta cerrar el mes rolling; foco en confiabilidad.

### 1.3 Cómo se mide en este proyecto

- **Disponibilidad**: `nginx_ingress_controller_requests{status!~"5.."} / nginx_ingress_controller_requests` en Prometheus.
- **Latencia p95**: histograma de `nginx_ingress_controller_request_duration_seconds` o el reporte de `ab` durante pruebas de carga.
- **MTTR**: registro manual en `docs/bitacora.md` por incidente.

---

## 2. Comparativa on-premise vs IaaS vs PaaS vs Híbrido

### 2.1 Supuestos

- MiPyME cafetera, catálogo ~200 SKUs, ~50 pedidos/día proyectado a 500 pedidos/día en 2 años.
- Necesita: 3 microservicios + 1 legado PHP + BD relacional + observabilidad.
- Equipo técnico: 1 admin part-time (equivalente al del examen).
- Región: Costa Rica; presupuesto restringido.

### 2.2 Tabla comparativa

| Dimensión | On-premise (VM propia) | IaaS (Azure VM, AWS EC2, GCP CE) | PaaS (Azure App Service, Google Cloud Run) | Híbrido (App Service + BD on-prem) |
|---|---|---|---|---|
| **CAPEX inicial** | 💰💰 Servidor físico (~$1500 una vez) | 💰 Cero | 💰 Cero | 💰 Servidor local moderado |
| **OPEX mensual** *(estimado)* | 💰 $30 (energía, ISP dedicado) | 💰💰 $80–200 (VM 4vCPU 12GB + disco + tráfico) | 💰💰💰 $150–400 (por servicio; escala con requests) | 💰💰 $80–150 |
| **Setup inicial** | 🕐🕐🕐 días–semanas (compra, instalación, red) | 🕐 horas | 🕐 minutos | 🕐🕐 días |
| **Tiempo de mantenimiento** | 🕐🕐🕐 alto (parches SO, backups, hardware) | 🕐🕐 medio (parches SO, no hardware) | 🕐 bajo (solo la app) | 🕐🕐 medio |
| **Escalabilidad automática** | ❌ Manual (comprar HW) | ⚠️ Autoscaling manual/scripts | ✅ Nativa | ⚠️ Mixta |
| **Alta disponibilidad multi-AZ** | ❌ Requiere segundo sitio | ✅ Configurable con costo | ✅ Incluida | ⚠️ Solo la parte cloud |
| **Cumplimiento (datos en CR)** | ✅ Soberanía total | ⚠️ Depende de región (Azure: Brasil/EU/US; sin CR) | ⚠️ Igual | ✅ Datos sensibles quedan en CR |
| **Control del stack** | ✅ Total (kernel, red, disco) | ✅ Alto | ⚠️ Solo la app | ⚠️ Mixto |
| **Vendor lock-in** | ❌ Ninguno | 🟡 Medio (imagen, red) | 🔴 Alto (runtime, secrets, DB) | 🟡 Medio |
| **DR / backup** | ✅ Manual (procedimiento propio) | ✅ Snapshots + rsync | ✅ Automático incluido | ⚠️ Cada parte por su lado |
| **Latencia a usuarios CR** | ✅ LAN | ⚠️ 40–80 ms desde regiones cercanas | ⚠️ 40–80 ms | ✅ Datos sensibles en LAN |
| **Costo total 2 años (aprox)** | ~$2500 | ~$3800 | ~$6800 | ~$4200 |
| **Riesgo operativo** | 🔴 Alto (single point of failure físico) | 🟡 Medio | 🟢 Bajo | 🟡 Medio |

*Precios aproximados 2026 en USD, cargas medias.*

### 2.3 Conclusión argumentada — recomendación para Café Boreal

**Recomendación: Híbrido con Azure App Service + PostgreSQL on-prem en fase 1**, migración a **PaaS puro (Azure App Service + Azure Database for PostgreSQL)** en fase 2 (año 2+).

#### Por qué NO on-premise puro
- La MiPyME no tiene capacidad para gestionar hardware, redundancia eléctrica ni DR.
- Un servidor físico que se cae los martes tarda 3-5 días en reemplazarse — inaceptable para un negocio B2C.
- El costo total en 2 años es el más bajo **solo si no hay fallas mayores**; una restauración desde cero requiere expertise que no está.

#### Por qué NO PaaS puro **en fase 1**
- Los datos personales (identidades cifradas) tienen implicaciones de Ley 8968; la política interna prefiere mantenerlos físicamente en Costa Rica hasta obtener asesoría legal.
- El equipo actual (1 admin part-time) necesita subir la curva; empezar híbrido reduce el radio del cambio.

#### Por qué IaaS es una alternativa aceptable, pero no óptima
- El costo/beneficio no compensa vs PaaS: sigues cargando con la operación del SO, sin la elasticidad real.

#### Fase 1 (año 1) — arquitectura híbrida
- **Frontend + APIs** → Azure App Service (Linux, Docker containers).
- **PostgreSQL** → servidor on-prem endurecido (VM propia o equivalente al del examen).
- **Legacy XAMPP** → contenedor en el mismo servidor on-prem.
- **Nginx** → reemplazado por el reverse proxy de App Service.
- Beneficio: mismo diseño de microservicios; se sube al PaaS **solo** lo stateless.

#### Fase 2 (año 2+) — PaaS puro
- **PostgreSQL** → Azure Database for PostgreSQL Flexible Server, con Point-in-Time Recovery.
- **Legacy** → o se migra a un microservicio moderno, o se contiene en App Service Docker.
- **Observabilidad** → Application Insights + Log Analytics (Prometheus/Loki quedan solo para on-prem).
- El equipo ya se acostumbró a operar en la nube; el riesgo residual de lock-in se compensa con la reducción de OPEX operativa.

#### Justificación económica
- Año 1 híbrido: ~$1800 (VM on-prem amortizada + App Service básico).
- Año 2 PaaS puro: ~$3600.
- **Total 2 años: ~$5400** vs $6800 PaaS puro desde día 1 vs $2500 on-prem puro con alto riesgo.
- La diferencia con on-prem puro (~$2900) se justifica con **evitar 1 día de outage en año 1** (costo estimado del outage: ~$4000 en ventas perdidas + reputación).
