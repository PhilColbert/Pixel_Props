<?php
// Pixel Props gallery admin: shows a waiting photo or video (they are kept outside the website).
// Behind the same password as the rest of gallery/admin/.
declare(strict_types=1);

require __DIR__ . '/../lib.php';

if (($_SERVER['PHP_AUTH_USER'] ?? $_SERVER['REMOTE_USER'] ?? '') === '') {
    http_response_code(403);
    exit('The password is not set up yet. See GALLERY-SETUP.md.');
}

$id = (string) ($_GET['id'] ?? '');
$which = (string) ($_GET['f'] ?? 'file');
if (!preg_match('/^[a-f0-9]{24}$/', $id) || !in_array($which, ['file', 'thumb', 'poster'], true)) {
    http_response_code(404);
    exit;
}
$q = pg_db()->prepare("SELECT * FROM items WHERE id = ? AND status = 'pending'");
$q->execute([$id]);
$r = $q->fetch();
$name = $r ? (string) $r[$which] : '';
$path = pg_storage() . '/pending/' . basename($name);
if ($name === '' || !is_file($path)) {
    http_response_code(404);
    exit;
}
$mime = $which === 'file' ? (string) $r['mime'] : ($which === 'poster' ? 'image/jpeg' : (string) $r['mime']);
$size = filesize($path);

header('Content-Type: ' . $mime);
header('X-Content-Type-Options: nosniff');
header('Content-Disposition: inline');
header('Cache-Control: private, no-store');
header('Accept-Ranges: bytes');

// Videos on iPhones need "range" requests to play.
$start = 0;
$end = $size - 1;
if (isset($_SERVER['HTTP_RANGE']) && preg_match('/bytes=(\d*)-(\d*)/', (string) $_SERVER['HTTP_RANGE'], $m)) {
    if ($m[1] === '' && $m[2] !== '') {
        $start = max(0, $size - (int) $m[2]);
    } else {
        $start = (int) $m[1];
        if ($m[2] !== '') {
            $end = min($end, (int) $m[2]);
        }
    }
    if ($start > $end || $start >= $size) {
        http_response_code(416);
        header('Content-Range: bytes */' . $size);
        exit;
    }
    http_response_code(206);
    header('Content-Range: bytes ' . $start . '-' . $end . '/' . $size);
}
header('Content-Length: ' . ($end - $start + 1));

$fh = fopen($path, 'rb');
fseek($fh, $start);
$left = $end - $start + 1;
while ($left > 0 && !feof($fh)) {
    $chunk = fread($fh, (int) min(65536, $left));
    if ($chunk === false) {
        break;
    }
    echo $chunk;
    $left -= strlen($chunk);
    flush();
}
fclose($fh);
