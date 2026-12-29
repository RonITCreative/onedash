<?php
$uriPath = (string)parse_url((string)($_SERVER['REQUEST_URI'] ?? '/'), PHP_URL_PATH);

if (preg_match('#^/(assets|pics)/([A-Za-z0-9._/-]+)$#', $uriPath, $m)) {
    $prefix = $m[1];
    $rel = ltrim($m[2], '/');
    if (strpos($rel, '..') === false) {
        $assetCandidates = [
            __DIR__ . '/' . $prefix . '/' . $rel,
            __DIR__ . '/dist/' . $prefix . '/' . $rel,
            dirname(__DIR__) . '/frontend/dist/' . $prefix . '/' . $rel,
            dirname(__DIR__) . '/frontend/public/' . $prefix . '/' . $rel,
        ];
        foreach ($assetCandidates as $assetFile) {
            if (is_file($assetFile)) {
                $ext = strtolower(pathinfo($assetFile, PATHINFO_EXTENSION));
                $mimeMap = [
                    'js'    => 'application/javascript; charset=UTF-8',
                    'mjs'   => 'application/javascript; charset=UTF-8',
                    'css'   => 'text/css; charset=UTF-8',
                    'svg'   => 'image/svg+xml',
                    'png'   => 'image/png',
                    'jpg'   => 'image/jpeg',
                    'jpeg'  => 'image/jpeg',
                    'webp'  => 'image/webp',
                    'woff'  => 'font/woff',
                    'woff2' => 'font/woff2',
                    'json'  => 'application/json; charset=UTF-8',
                ];
                if (!headers_sent()) {
                    header_remove('X-Powered-By');
                    header('X-Content-Type-Options: nosniff');
                    header('Content-Type: ' . ($mimeMap[$ext] ?? 'application/octet-stream'));
                    $cacheControl = ($prefix === 'assets')
                        ? 'public, max-age=31536000, immutable'
                        : 'public, max-age=86400';
                    header('Cache-Control: ' . $cacheControl);
                }
                readfile($assetFile);
                exit;
            }
        }
    }
    http_response_code(404);
    exit;
}

$candidates = [
    __DIR__ . '/index.html',
    __DIR__ . '/dist/index.html',
    dirname(__DIR__) . '/frontend/dist/index.html',
];
foreach ($candidates as $spaEntry) {
    if (is_file($spaEntry)) {
        if (!headers_sent()) {
            header_remove('X-Powered-By');
            header('X-Frame-Options: SAMEORIGIN');
            header('X-Content-Type-Options: nosniff');
            header('Referrer-Policy: strict-origin-when-cross-origin');
            header('Content-Type: text/html; charset=UTF-8');
            header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');
        }
        readfile($spaEntry);
        exit;
    }
}

http_response_code(503);
echo 'React application build not found. Run npm run build inside frontend/.';
