<?php
// Pixel Props stats: counts one page view. Called by the small script at the bottom of each page.
// No cookies. The IP address is never stored: it is mixed with a random salt that changes every day
// and is then thrown away, so a visitor can only be counted once per day, never followed.
declare(strict_types=1);

header('Cache-Control: no-store');
header('X-Robots-Tag: noindex');

if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    http_response_code(405);
    exit;
}

require __DIR__ . '/stats/lib.php';

$raw = file_get_contents('php://input', false, null, 0, 2048);
$in = json_decode((string) $raw, true);
if (!is_array($in)) {
    http_response_code(400);
    exit;
}

$ua = substr((string) ($_SERVER['HTTP_USER_AGENT'] ?? ''), 0, 400);
if (pp_is_bot($ua)) {
    http_response_code(204);
    exit;
}

$pages = pp_config()['pages'];
$path = (string) ($in['p'] ?? '');
if (!isset($pages[$path])) {
    http_response_code(204);
    exit;
}
$path = $path === '/' ? '/index.html' : $path;

try {
    $db = pp_db();
    $day = pp_today();
    $ip = (string) ($_SERVER['REMOTE_ADDR'] ?? '');
    $visitor = substr(hash('sha256', pp_daily_salt($db, $day) . '|' . $ip . '|' . $ua), 0, 16);

    $db->prepare('INSERT INTO hits (ts, day, path, ref, device, browser, visitor) VALUES (?, ?, ?, ?, ?, ?, ?)')
        ->execute([
            time(),
            $day,
            $path,
            pp_ref_host((string) ($in['r'] ?? '')),
            pp_device((int) ($in['w'] ?? 0)),
            pp_browser($ua),
            $visitor,
        ]);

    // Now and then, delete page views older than keep_days.
    $keep = (int) pp_config()['keep_days'];
    if ($keep > 0 && random_int(1, 200) === 1) {
        $db->prepare('DELETE FROM hits WHERE day < ?')->execute([gmdate('Y-m-d', time() - $keep * 86400)]);
    }
} catch (Throwable $e) {
    error_log('Pixel Props stats: ' . $e->getMessage());
}
http_response_code(204);
