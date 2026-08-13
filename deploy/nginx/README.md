# Nginx frontal

- `nginx.conf` — configuración canónica. Se copia a `/etc/nginx/nginx.conf` por `deploy/scripts/03-nginx.sh`.
- `certs/` — CA local y certificado de servidor. **No se commitea** (excluido en `.gitignore`). Se regenera con `deploy/scripts/02-tls-certs.sh`.

## Reglas de ruteo

| Ruta pública                    | Destino interno              | Sección |
|--------------------------------|------------------------------|---------|
| `https://localhost/`            | landing HTML                 | v1      |
| `https://localhost/api/*`       | `http://127.0.0.1:8080` (ingress-nginx) | v3 |
| `https://localhost/legacy/*`    | `http://127.0.0.1:8081/legacy/` (Apache XAMPP) | v4 |

## Regenerar certs
```bash
sudo bash deploy/scripts/02-tls-certs.sh --force
sudo bash deploy/scripts/03-nginx.sh
```
