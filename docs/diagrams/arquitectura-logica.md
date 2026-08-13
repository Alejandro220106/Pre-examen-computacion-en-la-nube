# Diagrama lógico — Café Boreal

Componentes y flujos de datos, independiente de dónde corre físicamente cada pieza.

```mermaid
flowchart TB
    U[👤 Usuario / Admin]
    subgraph Frontal["Capa frontal (HTTPS)"]
      NG[Nginx + TLS autofirmado]
    end
    subgraph API["Microservicios (Node/Express)"]
      CA[Catalog API]
      CU[Customers API<br/>🔐 cifra identidad]
      OR[Orders API]
    end
    subgraph Persist["Persistencia"]
      PG[(PostgreSQL 16<br/>schema cafeboreal)]
      MA[(MariaDB<br/>cafeboreal_legacy)]
      SK[[Secret K8s<br/>encryption-key-v1<br/>AES-256]]
    end
    subgraph Legacy["Módulo legado"]
      AP[Apache + PHP<br/>/legacy/inventory]
    end
    subgraph Obs["Observabilidad"]
      PR[Prometheus + cAdvisor]
      LO[Loki + Promtail]
      GR[Grafana]
    end

    U -->|HTTPS| NG
    NG -->|/api/catalog/*| CA
    NG -->|/api/customers/*| CU
    NG -->|/api/orders/*| OR
    NG -->|/legacy/*| AP

    CA --> PG
    CU --> PG
    CU -.lee ENC_KEY.-> SK
    OR --> PG
    AP --> MA

    PR -.scrape metrics.-> CA & CU & OR & PG & AP
    LO -.pull logs vía Promtail.-> CA & CU & OR & PG & AP
    GR -.query.-> PR
    GR -.query.-> LO
```

## Notas

- La identidad del cliente **nunca** sale de `customers-api` sin descifrar; se descifra solo al servir a la API, con la clave del Secret.
- El legado NO comparte BD con los microservicios; es intencional (comparación de inventario en el Panel).
- Grafana queda con datasources autoprovisionados (Prometheus + Loki) y un dashboard "Overview" precargado.
