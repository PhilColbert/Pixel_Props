<?php
// Pixel Props gallery admin: approve or delete photos and videos sent in from the gallery page.
// Behind the Apache password in gallery/admin/.htaccess (the same one as the stats page).
declare(strict_types=1);

header('Cache-Control: no-store');
header('X-Robots-Tag: noindex, nofollow');
header('X-Frame-Options: DENY');
header('X-Content-Type-Options: nosniff');

require __DIR__ . '/../lib.php';

// Safety net: never show anything if the password step is missing.
if (($_SERVER['PHP_AUTH_USER'] ?? $_SERVER['REMOTE_USER'] ?? '') === '') {
    http_response_code(403);
    exit('The gallery admin password is not set up yet. See GALLERY-SETUP.md.');
}

try {
    $db = pg_db();
} catch (Throwable $e) {
    http_response_code(500);
    exit('The gallery cannot start: ' . pg_e($e->getMessage()) . ' See GALLERY-SETUP.md.');
}
$token = hash_hmac('sha256', 'gallery-admin', pg_secret($db, 'admin'));
$props = pg_config()['props'];

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'POST') {
    if (empty($_POST) && (int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 0) {
        header('Location: ./?msg=' . rawurlencode('That file is bigger than PHP allows. See "upload limits" in SERVER-SETUP-DEBIAN9.md.'), true, 303);
        exit;
    }
    $origin = (string) ($_SERVER['HTTP_ORIGIN'] ?? '');
    $host = (string) ($_SERVER['HTTP_HOST'] ?? '');
    $okOrigin = $origin === '' || parse_url($origin, PHP_URL_HOST) === $host;
    if (!$okOrigin || !hash_equals($token, (string) ($_POST['token'] ?? ''))) {
        http_response_code(400);
        exit('That form was out of date. Please go back and reload the page.');
    }
    $id = (string) ($_POST['id'] ?? '');
    $action = (string) ($_POST['action'] ?? '');
    $msg = 'Nothing changed.';
    if ($action === 'add') {
        try {
            $item = pg_receive($db, $_POST, $_FILES);
            $msg = 'Added to the gallery. ' . pg_approve($db, $item['id']);
        } catch (InvalidArgumentException $e) {
            $msg = $e->getMessage();
        } catch (Throwable $e) {
            error_log('Pixel Props gallery: ' . $e->getMessage());
            $msg = 'Something went wrong: ' . $e->getMessage();
        }
    } elseif (preg_match('/^[a-f0-9]{24}$/', $id)) {
        try {
            if ($action === 'approve') {
                $msg = pg_approve($db, $id);
            } elseif ($action === 'delete') {
                pg_delete($db, $id);
                $msg = 'Deleted.';
            }
        } catch (Throwable $e) {
            error_log('Pixel Props gallery: ' . $e->getMessage());
            $msg = 'Something went wrong: ' . $e->getMessage();
        }
    }
    header('Location: ./?msg=' . rawurlencode($msg), true, 303);
    exit;
}

$pending = $db->query("SELECT * FROM items WHERE status = 'pending' ORDER BY created ASC")->fetchAll();
$approved = $db->query("SELECT * FROM items WHERE status = 'approved' ORDER BY approved DESC")->fetchAll();
$pub = rtrim((string) pg_config()['public_url'], '/');
$msg = (string) ($_GET['msg'] ?? '');

function preview(array $r, bool $pending, string $pub): string
{
    $src = function (string $f) use ($r, $pending, $pub): string {
        return $pending ? 'file.php?id=' . $r['id'] . '&f=' . $f : $pub . '/' . rawurlencode((string) $r[$f]);
    };
    if ($r['kind'] === 'image') {
        return '<a href="' . pg_e($src('file')) . '" target="_blank" rel="noopener"><img src="' . pg_e($src('thumb')) . '" alt=""></a>';
    }
    if ($r['kind'] === 'video') {
        $poster = $r['poster'] ? ' poster="' . pg_e($src('poster')) . '"' : '';
        return '<video controls preload="metadata" playsinline' . $poster . ' src="' . pg_e($src('file')) . '"></video>';
    }
    $out = '<p class="link">Video link: <a href="' . pg_e($r['url']) . '" target="_blank" rel="noopener noreferrer">' . pg_e($r['url']) . '</a></p>';
    if ($r['youtube']) {
        $out .= '<img src="https://i.ytimg.com/vi/' . pg_e($r['youtube']) . '/hqdefault.jpg" alt="">';
    }
    return $out;
}

function card(array $r, bool $pending, string $pub, array $props, string $token): string
{
    $kind = ['image' => 'Photo', 'video' => 'Video', 'link' => 'Video link'][$r['kind']] ?? $r['kind'];
    $when = gmdate('j M Y H:i', (int) ($pending ? $r['created'] : $r['approved']));
    $out = '<div class="card">' . preview($r, $pending, $pub)
        . '<p><b>' . pg_e($kind) . '</b> · ' . pg_e($props[$r['prop']] ?? $r['prop']) . ' · ' . pg_e($when) . '</p>'
        . '<p>By <b>' . pg_e($r['name']) . '</b>' . ($r['caption'] !== '' ? ': ' . pg_e($r['caption']) : '') . '</p>';
    if ($r['warning'] !== '') {
        $out .= '<p class="warn">' . pg_e($r['warning']) . '</p>';
    }
    $out .= '<form method="post" class="actions"><input type="hidden" name="token" value="' . pg_e($token) . '">'
        . '<input type="hidden" name="id" value="' . pg_e($r['id']) . '">';
    if ($pending) {
        $out .= '<button name="action" value="approve" class="ok">Approve</button>';
    }
    $out .= '<button name="action" value="delete" class="del" onclick="return confirm(\'Delete this for good?\')">Delete</button></form></div>';
    return $out;
}
?>
<!doctype html>
<html lang="en-GB">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex, nofollow">
<title>Gallery admin – Pixel Props</title>
<link rel="icon" href="/favicon.ico" sizes="any">
<style>
*{box-sizing:border-box;min-width:0}
body{margin:0;background:#0B0D10;color:#E9EEF5;font:16px/1.5 Inter,system-ui,sans-serif}
a{color:#FF8A3D}
.wrap{max-width:1200px;margin:0 auto;padding:16px 24px 48px}
h1,h2{font-family:'Exo 2',system-ui,sans-serif}
h1{font-size:30px;margin:16px 0 4px}
h2{font-size:22px;margin:32px 0 12px}
.muted{color:#8A96A8}
.msg{background:#0E3A44;color:#40E0FF;border-radius:8px;padding:10px 14px}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(280px,1fr));gap:16px}
.card{background:#151A21;border:1px solid #273140;border-radius:12px;padding:14px;display:flex;flex-direction:column;gap:6px}
.card img,.card video{width:100%;max-height:360px;object-fit:contain;background:#000;border-radius:8px}
.card p{margin:0}
.warn{color:#FFD23D;font-size:14px}
.link{word-break:break-all;font-size:14px}
.actions{display:flex;gap:8px;margin-top:6px}
button{min-height:40px;padding:0 16px;border-radius:8px;border:1px solid #273140;font-weight:600;cursor:pointer;font-size:15px}
.ok{background:#3DFF8A;color:#0B0D10;border-color:#3DFF8A}
.del{background:#151A21;color:#FF8A8A}
.add{background:#151A21;border:1px solid #273140;border-radius:12px;padding:16px;display:grid;gap:12px;max-width:640px}
.add label{display:flex;flex-direction:column;gap:4px;font-weight:600}
.add input[type=text],.add input[type=url],.add select{min-height:40px;background:#0B0D10;color:#E9EEF5;border:1px solid #273140;border-radius:8px;padding:6px 10px;font-size:16px}
.add button{justify-self:start}
</style>
</head>
<body>
<div class="wrap">
<p><a href="/led-prop-gallery.html">← Gallery</a> · <a href="/stats/">Stats</a></p>
<h1>Gallery admin</h1>
<p class="muted">Nothing goes on the site until you press Approve. Delete removes the files for good.</p>
<?php if ($msg !== ''): ?><p class="msg"><?= pg_e($msg) ?></p><?php endif; ?>
<p class="muted">Public uploads are <b><?= pg_uploads_enabled() ? 'ON' : 'OFF' ?></b> (<code>uploads_enabled</code> in gallery/config.php).</p>
<h2>Add to the gallery</h2>
<form method="post" enctype="multipart/form-data" class="add">
<input type="hidden" name="token" value="<?= pg_e($token) ?>">
<label>Name for the credit <input type="text" name="name" maxlength="60" required></label>
<label>Prop <select name="prop" required><option value="">Choose a prop</option><?php foreach ($props as $k => $v): ?><option value="<?= pg_e($k) ?>"><?= pg_e($v) ?></option><?php endforeach; ?></select></label>
<label>Caption (optional) <input type="text" name="caption" maxlength="200"></label>
<label>Photo or video <input type="file" name="media" accept="image/jpeg,image/png,image/webp,video/mp4,video/quicktime,video/webm"></label>
<label>…or a video link <input type="url" name="link" maxlength="300" placeholder="https://"></label>
<button name="action" value="add" class="ok">Add to the gallery</button>
<p class="muted">Goes straight into the gallery (no approval step). Only add things you have permission to use.</p>
</form>
<h2>Waiting (<?= count($pending) ?>)</h2>
<?php if (!$pending): ?><p class="muted">Nothing waiting.</p><?php endif; ?>
<div class="grid"><?php foreach ($pending as $r) { echo card($r, true, $pub, $props, $token); } ?></div>
<h2>In the gallery (<?= count($approved) ?>)</h2>
<?php if (!$approved): ?><p class="muted">Nothing approved yet.</p><?php endif; ?>
<div class="grid"><?php foreach ($approved as $r) { echo card($r, false, $pub, $props, $token); } ?></div>
</div>
</body>
</html>
