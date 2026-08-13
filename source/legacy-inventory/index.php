<?php
// Café Boreal — Legacy Inventory API (LAMP style).
// Endpoint: GET /legacy/inventory[?sku=XXX]
// Servido por Apache/PHP, datos en MariaDB local (loopback).
declare(strict_types=1);
header('Content-Type: application/json; charset=utf-8');
header('X-Frase-Antifraude: Café Boreal ITI-522 — Arce & Solis — 13/08/2026');

$DB_HOST = getenv('LEGACY_DB_HOST') ?: '127.0.0.1';
$DB_NAME = getenv('LEGACY_DB_NAME') ?: 'cafeboreal_legacy';
$DB_USER = getenv('LEGACY_DB_USER') ?: 'cafeboreal_ro';
$DB_PASS = getenv('LEGACY_DB_PASS') ?: 'cafeboreal_ro_pw';

try {
    $pdo = new PDO(
        "mysql:host=$DB_HOST;dbname=$DB_NAME;charset=utf8mb4",
        $DB_USER, $DB_PASS,
        [
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES   => false,
        ]
    );
} catch (Throwable $e) {
    http_response_code(503);
    echo json_encode(['status' => 'error', 'db' => 'down', 'detail' => $e->getMessage()]);
    exit;
}

// Router mínimo por PATH_INFO / REQUEST_URI
$path = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH) ?: '/';
$path = preg_replace('#^/legacy#', '', $path);

if ($path === '/healthz') {
    echo json_encode([
        'status'  => 'ok',
        'service' => 'legacy-inventory',
        'db'      => 'up',
        'php'     => PHP_VERSION,
    ]);
    exit;
}

if ($path === '/inventory') {
    $sku = isset($_GET['sku']) ? trim((string)$_GET['sku']) : '';
    try {
        if ($sku !== '') {
            $st = $pdo->prepare(
                'SELECT sku, nombre, ubicacion, existencias, ultima_entrada
                   FROM inventory WHERE sku = :sku'
            );
            $st->execute([':sku' => $sku]);
            $row = $st->fetch();
            if (!$row) { http_response_code(404); echo json_encode(['error' => 'sku no encontrado']); exit; }
            echo json_encode($row);
            exit;
        }
        // Listado completo (limit razonable)
        $limit = min((int)($_GET['limit'] ?? 200), 500);
        $st = $pdo->prepare(
            'SELECT sku, nombre, ubicacion, existencias, ultima_entrada
               FROM inventory ORDER BY sku LIMIT :lim'
        );
        $st->bindValue(':lim', $limit, PDO::PARAM_INT);
        $st->execute();
        echo json_encode([
            'source'      => 'legacy-mariadb',
            'count'       => $st->rowCount(),
            'items'       => $st->fetchAll(),
        ]);
        exit;
    } catch (Throwable $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
        exit;
    }
}

http_response_code(404);
echo json_encode([
    'error'         => 'endpoint no encontrado',
    'available'     => ['/legacy/healthz', '/legacy/inventory', '/legacy/inventory?sku=<SKU>'],
]);
