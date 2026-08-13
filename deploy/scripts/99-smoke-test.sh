#!/usr/bin/env bash
# 99-smoke-test.sh — Verifica que la Sección 1 está OK.
# Exit code 0 = todo bien. No requiere sudo.
set -uo pipefail

pass=0
fail=0

check() {
  local name="$1"; shift
  if "$@" >/dev/null 2>&1; then
    printf "  [OK]   %s\n" "$name"
    pass=$((pass+1))
  else
    printf "  [FAIL] %s\n" "$name"
    fail=$((fail+1))
  fi
}

echo "=== Smoke test Sección 1 ==="

echo "-- Servicios base --"
check "docker instalado"          command -v docker
check "docker corriendo"          docker info
check "kubectl instalado"         command -v kubectl
check "k3s activo"                systemctl is-active k3s
check "nginx activo"              systemctl is-active nginx
check "ufw activo"                bash -c 'sudo ufw status | grep -q "Status: active"'

echo "-- Kubernetes --"
check "nodo Ready"                bash -c 'kubectl get nodes | grep -q " Ready "'
check "namespace cafeboreal"      kubectl get ns cafeboreal
check "postgres pod Running"      bash -c 'kubectl -n cafeboreal get pod -l app=postgres | grep -q " Running "'
check "postgres SVC existe"       kubectl -n cafeboreal get svc postgres
check "sin CrashLoopBackOff"      bash -c '! kubectl get pods -A --no-headers | grep -q CrashLoopBackOff'

echo "-- HTTPS y Nginx --"
check "HTTPS responde 200"        bash -c 'curl -sk -o /dev/null -w "%{http_code}" https://localhost/ | grep -q 200'
check "HTTP redirige (301/308)"   bash -c 'curl -s -o /dev/null -w "%{http_code}" http://localhost/ | grep -qE "30[18]"'
check "cert válido (CN localhost)" bash -c 'openssl s_client -connect localhost:443 -servername localhost </dev/null 2>/dev/null | openssl x509 -noout -subject | grep -q "CN.*localhost"'
check "frase antifraude en nginx.conf" grep -q "Café Boreal ITI-522" /etc/nginx/nginx.conf

echo
echo "=== Resultado: $pass OK / $fail FAIL ==="
[[ $fail -eq 0 ]] && exit 0 || exit 1
