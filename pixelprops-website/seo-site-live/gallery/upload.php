<?php
// Pixel Props gallery: receives a photo, video or video link from the form on led-prop-gallery.html.
// Nothing goes on the site from here: everything waits in the private folder until it is approved
// on the admin page (gallery/admin/).
//
// GET upload.php?status tells the gallery page whether public uploads are switched on
// ('uploads_enabled' in config.php). When they are off, every upload is refused.
declare(strict_types=1);

header('Cache-Control: no-store');
header('X-Robots-Tag: noindex');
header('X-Content-Type-Options: nosniff');

require __DIR__ . '/lib.php';

$wantsJson = stripos((string) ($_SERVER['HTTP_ACCEPT'] ?? ''), 'application/json') !== false;

function pg_reply(bool $ok, string $msg, int $code = 200)
{
    global $wantsJson;
    http_response_code($code);
    if ($wantsJson) {
        header('Content-Type: application/json; charset=utf-8');
        echo json_encode(['ok' => $ok, 'message' => $msg]);
    } else {
        header('Content-Type: text/html; charset=utf-8');
        echo '<!doctype html><html lang="en-GB"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">'
            . '<meta name="robots" content="noindex"><title>Pixel Props gallery</title></head>'
            . '<body style="margin:0;background:#0B0D10;color:#E9EEF5;font:18px/1.5 Inter,system-ui,sans-serif">'
            . '<div style="max-width:640px;margin:64px auto;padding:0 24px"><h1 style="font-family:\'Exo 2\',sans-serif">'
            . ($ok ? 'Thank you!' : 'Sorry, that didn\'t work') . '</h1><p>' . pg_e($msg) . '</p>'
            . '<p><a style="color:#FF8A3D" href="/led-prop-gallery.html">Back to the gallery</a></p></div></body></html>';
    }
    exit;
}

$enabled = pg_uploads_enabled();

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'GET' && isset($_GET['status'])) {
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode(['uploads' => $enabled]);
    exit;
}
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    pg_reply(false, 'Please use the form on the gallery page.', 405);
}
if (!$enabled) {
    pg_reply(false, 'Uploads are switched off at the moment. Please share your photo or video in the Facebook group or email contact@pixelprops.co.uk and we\'ll add it.', 403);
}

// The whole upload was bigger than PHP allows: PHP then gives us an empty form.
if (empty($_POST) && (int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 0) {
    pg_reply(false, 'That file is too big. Photos can be up to 10 MB and videos up to 100 MB.', 413);
}

// Spam checks: a hidden field people never see, and forms sent back faster than a person could fill them in.
if (trim((string) ($_POST['website'] ?? '')) !== '') {
    pg_reply(true, 'Thanks, we have got it.');
}
$t = (int) ($_POST['t'] ?? 0);
if ($t > 0 && (time() - intdiv($t, 1000)) < 3) {
    pg_reply(false, 'That was very quick! Please try again.', 400);
}
if (($_POST['consent'] ?? '') !== 'yes') {
    pg_reply(false, 'Please tick the box to say you made this and are happy for it to go on the site.', 400);
}

try {
    $db = pg_db();
    $visitor = pg_visitor($db);
    if (!pg_rate_ok($db, $visitor)) {
        pg_reply(false, 'You have sent a lot in the last hour. Please try again a bit later.', 429);
    }
    if (pg_pending_count($db) >= (int) pg_config()['max_pending']) {
        pg_reply(false, 'The gallery inbox is full right now. Please try again in a few days.', 503);
    }
    $item = pg_receive($db, $_POST, $_FILES);
    $db->prepare('INSERT INTO uploads (visitor, ts) VALUES (?, ?)')->execute([$visitor, time()]);
    pg_notify($item['kind'], $item['propName']);
    pg_reply(true, 'Thank you! We will have a look and it will appear in the gallery once it is approved.');
} catch (InvalidArgumentException $e) {
    pg_reply(false, $e->getMessage(), $e->getCode() === 413 ? 413 : 400);
} catch (Throwable $e) {
    error_log('Pixel Props gallery: ' . $e->getMessage());
    pg_reply(false, 'Something went wrong on our side. Please try again later, or email contact@pixelprops.co.uk.', 500);
}
