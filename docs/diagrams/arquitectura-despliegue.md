# Diagrama de despliegue — Café Boreal

Componentes situados en su host / proceso / namespace real.

```mermaid
flowchart TB
    subgraph Host["🖥️  VM Ubuntu 26.04 LTS (4 vCPU · 12 GB · 80 GB)"]
      subgraph HostProc["Procesos del host"]
        NG[Nginx<br/>:80/:443]
        AP[Apache<br/>127.0.0.1:8081]
        MA[(MariaDB<br/>127.0.0.1:3306)]
      end
      subgraph K3s["k3s (single-node)"]
        subgraph NsCB["ns: cafeboreal"]
          POD1[catalog-api<br/>2×]
          POD2[customers-api<br/>2×]
          POD3[orders-api<br/>2×]
          POD4[(postgres<br/>PVC 5Gi)]
          CJ[CronJob<br/>pg-backup 03:00]
          SEC1[[Secret<br/>postgres-credentials]]
          SEC2[[Secret<br/>encryption-key-v1]]
        end
        subgraph NsIN["ns: ingress-nginx"]
          IN[ingress-nginx controller<br/>hostPort 8080/8443]
        end
        subgraph NsMon["ns: monitoring"]
          PR[Prometheus]
          LO[Loki]
          PT[Promtail<br/>DaemonSet]
          GR[Grafana<br/>NodePort 30555]
        end
      end
      UFW{{UFW: 22, 80, 443 only}}
    end
    U[👤 Cliente HTTP/HTTPS]

    U -->|:443| UFW --> NG
    NG -->|127.0.0.1:8080| IN
    NG -->|127.0.0.1:8081| AP
    AP --> MA

    IN --> POD1 & POD2 & POD3
    POD1 & POD2 & POD3 -->|:5432| POD4

    POD2 -.-> SEC2
    POD1 & POD2 & POD3 -.-> SEC1

    PT -.-> LO
    PR -.-> POD1 & POD2 & POD3 & POD4
    GR -.-> PR & LO
```

## Puertos expuestos (perspectiva externa a la VM)

| Puerto host | Protocolo | Uso |
|---|---|---|
| 22  | SSH | Administración |
| 80  | HTTP | Redirect → 443 |
| 443 | HTTPS | Panel Admin + APIs (`/api/*`) + Legado (`/legacy/*`) |

Puertos internos (loopback / hostPort del cluster):

| Puerto | Uso |
|---|---|
| 3306 | MariaDB (loopback) |
| 5432 | Postgres (ClusterIP, no expuesto al host) |
| 8080 | ingress-nginx HTTP (Nginx del host lo consume) |
| 8081 | Apache legacy (loopback) |
| 8443 | ingress-nginx HTTPS (no usado; Nginx del host termina TLS) |
| 9080 | Promtail (interno DaemonSet) |
| 9090 | Prometheus (ClusterIP) |
| 3100 | Loki (ClusterIP) |
| 30555 | Grafana (NodePort) |
```
