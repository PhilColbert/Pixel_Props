<?php
// Pixel Props stats dashboard. The web server asks for the password (see STATS-SETUP.md).
declare(strict_types=1);

header('Cache-Control: no-store');
header('X-Robots-Tag: noindex, nofollow');

// Safety net: if the web server is not asking for a password, show nothing.
$user = $_SERVER['REMOTE_USER'] ?? $_SERVER['REDIRECT_REMOTE_USER'] ?? $_SERVER['PHP_AUTH_USER'] ?? '';
if ($user === '') {
    http_response_code(403);
    echo 'Password protection is not set up for /stats yet. See STATS-SETUP.md.';
    exit;
}

require __DIR__ . '/lib.php';

function e(string $s): string
{
    return htmlspecialchars($s, ENT_QUOTES, 'UTF-8');
}

$ranges = [7 => 'Last 7 days', 30 => 'Last 30 days', 90 => 'Last 90 days', 365 => 'Last 12 months'];
$days = (int) ($_GET['days'] ?? 30);
if (!isset($ranges[$days])) {
    $days = 30;
}
$from = gmdate('Y-m-d', time() - ($days - 1) * 86400);
$today = pp_today();
$names = pp_config()['pages'];

$error = '';
try {
    $db = pp_db();

    $q = $db->prepare('SELECT COUNT(*) AS views, COUNT(DISTINCT day || visitor) AS visitors FROM hits WHERE day >= ?');
    $q->execute([$from]);
    $tot = $q->fetch(PDO::FETCH_ASSOC);

    $q = $db->prepare('SELECT COUNT(*) AS views, COUNT(DISTINCT visitor) AS visitors FROM hits WHERE day = ?');
    $q->execute([$today]);
    $now = $q->fetch(PDO::FETCH_ASSOC);

    $q = $db->prepare('SELECT day, COUNT(*) AS views, COUNT(DISTINCT visitor) AS visitors FROM hits WHERE day >= ? GROUP BY day');
    $q->execute([$from]);
    $byDay = [];
    foreach ($q->fetchAll(PDO::FETCH_ASSOC) as $r) {
        $byDay[$r['day']] = $r;
    }

    $top = function (string $col, int $limit = 10) use ($db, $from): array {
        $q = $db->prepare("SELECT $col AS k, COUNT(*) AS n, COUNT(DISTINCT day || visitor) AS v FROM hits WHERE day >= ? GROUP BY $col ORDER BY n DESC LIMIT $limit");
        $q->execute([$from]);
        return $q->fetchAll(PDO::FETCH_ASSOC);
    };
    $pages = $top('path');
    $refs = $top("CASE WHEN ref = '' THEN '(direct or unknown)' ELSE ref END");
    $devices = $top('device', 5);
    $browsers = $top('browser', 8);
} catch (Throwable $ex) {
    $error = 'Could not open the stats database. Check db_path in stats/config.php and that the web server can write to its folder.';
    $tot = ['views' => 0, 'visitors' => 0];
    $now = $tot;
    $byDay = $pages = $refs = $devices = $browsers = [];
}

// Daily series, every day in the range (zero when there were no views).
$series = [];
for ($i = $days - 1; $i >= 0; $i--) {
    $d = gmdate('Y-m-d', time() - $i * 86400);
    $series[] = ['day' => $d, 'views' => (int) ($byDay[$d]['views'] ?? 0), 'visitors' => (int) ($byDay[$d]['visitors'] ?? 0)];
}
// Group by week for the 12-month view, so the bars stay readable.
if ($days === 365) {
    $weeks = [];
    foreach (array_chunk($series, 7) as $chunk) {
        $weeks[] = ['day' => $chunk[0]['day'], 'views' => array_sum(array_column($chunk, 'views')), 'visitors' => array_sum(array_column($chunk, 'visitors'))];
    }
    $series = $weeks;
}
$max = max(1, ...array_column($series, 'views'));

function bars(array $rows, int $total, callable $label): string
{
    if (!$rows) {
        return '<p class="muted">No views yet.</p>';
    }
    $out = '<ul class="bars">';
    $max = max(1, (int) $rows[0]['n']);
    foreach ($rows as $r) {
        $pct = round(100 * (int) $r['n'] / $max, 1);
        $share = $total > 0 ? round(100 * (int) $r['n'] / $total) : 0;
        $out .= '<li><span class="fill" style="width:' . $pct . '%"></span><span class="lbl">' . e($label((string) $r['k'])) . '</span><span class="num">' . number_format((int) $r['n']) . ' <small>' . $share . '%</small></span></li>';
    }
    return $out . '</ul>';
}
$views = (int) $tot['views'];
?>
<!doctype html>
<html lang="en-GB">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex, nofollow">
<title>Stats – Pixel Props</title>
<link rel="icon" href="/favicon.ico" sizes="any">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link href="https://fonts.googleapis.com/css2?family=Exo+2:wght@600;700;800&amp;family=Inter:wght@400;500;600&amp;display=swap" rel="stylesheet">
<style>
*{box-sizing:border-box;min-width:0}
body{margin:0;background:#0B0D10;color:#E9EEF5;font:16px/1.5 Inter,system-ui,sans-serif}
a{color:#FF8A3D}
h1,h2,.big{font-family:'Exo 2',sans-serif}
header{background:#151A21;border-bottom:2px solid #FF8A3D}
.wrap{max-width:1200px;margin:0 auto;padding:16px 24px}
header .wrap{display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap}
.brand{display:flex;align-items:center;gap:12px;text-decoration:none;color:#E9EEF5}
.brand img{width:40px;height:40px;border-radius:10px}
.brand b{font-family:'Exo 2',sans-serif;font-size:20px}
.brand b span{color:#FF8A3D}
nav.range{display:flex;gap:6px;flex-wrap:wrap}
nav.range a{min-height:40px;display:inline-flex;align-items:center;padding:0 14px;border-radius:8px;border:1px solid #273140;color:#E9EEF5;text-decoration:none;font-weight:600;font-size:14px}
nav.range a[aria-current]{background:#0E3A44;color:#40E0FF;border-color:#0E3A44}
h1{font-size:32px;margin:28px 0 4px}
.muted{color:#8A96A8}
.tiles{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:12px;margin:24px 0}
.tile{background:#151A21;border:1px solid #273140;border-radius:12px;padding:18px 20px}
.tile .big{font-size:36px;font-weight:800;line-height:1.1}
.tile .lab{color:#8A96A8;font-size:14px}
.card{background:#151A21;border:1px solid #273140;border-radius:12px;padding:20px;margin-bottom:16px}
.card h2{font-size:20px;margin:0 0 14px}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(320px,1fr));gap:16px}
.chart{display:flex;align-items:flex-end;gap:2px;height:180px;border-bottom:1px solid #273140}
.chart div{flex:1;background:#40E0FF;border-radius:3px 3px 0 0;min-height:1px;position:relative}
.chart div:hover{background:#FF8A3D}
.axis{display:flex;justify-content:space-between;color:#8A96A8;font-size:13px;margin-top:6px}
.bars{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:6px}
.bars li{position:relative;display:flex;justify-content:space-between;gap:12px;padding:7px 10px;border-radius:6px;overflow:hidden}
.bars .fill{position:absolute;inset:0 auto 0 0;background:#0E3A44;z-index:0}
.bars .lbl,.bars .num{position:relative;z-index:1}
.bars .lbl{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.bars .num{font-variant-numeric:tabular-nums;white-space:nowrap}
.bars small{color:#8A96A8}
.err{background:#2B1F16;border:1px solid #FF8A3D;border-radius:12px;padding:16px;margin:16px 0}
footer{color:#8A96A8;font-size:14px;padding:24px 0 40px}
</style>
</head>
<body>
<header><div class="wrap">
<a class="brand" href="/"><img src="/images/pixel-props-logo.png" alt=""><b>Pixel <span>Props</span> stats</b></a>
<nav class="range" aria-label="Date range">
<?php foreach ($ranges as $d => $label): ?>
<a href="?days=<?= $d ?>"<?= $d === $days ? ' aria-current="page"' : '' ?>><?= e($label) ?></a>
<?php endforeach; ?>
</nav>
</div></header>
<main class="wrap">
<h1><?= e($ranges[$days]) ?></h1>
<p class="muted">Counted without cookies. Bots are left out. Times are UTC.</p>
<?php if ($error): ?><div class="err"><?= e($error) ?></div><?php endif; ?>

<div class="tiles">
<div class="tile"><div class="big"><?= number_format($views) ?></div><div class="lab">Page views</div></div>
<div class="tile"><div class="big"><?= number_format((int) $tot['visitors']) ?></div><div class="lab">Visitors (counted once a day)</div></div>
<div class="tile"><div class="big"><?= (int) $tot['visitors'] > 0 ? number_format($views / (int) $tot['visitors'], 1) : '0' ?></div><div class="lab">Pages per visit</div></div>
<div class="tile"><div class="big" style="color:#40E0FF"><?= number_format((int) $now['views']) ?></div><div class="lab">Views today, by <?= number_format((int) $now['visitors']) ?> <?= (int) $now['visitors'] === 1 ? 'visitor' : 'visitors' ?></div></div>
</div>

<section class="card">
<h2>Page views <?= $days === 365 ? 'per week' : 'per day' ?></h2>
<div class="chart" role="img" aria-label="Bar chart of page views over the selected range">
<?php foreach ($series as $s): ?>
<div style="height:<?= round(100 * $s['views'] / $max, 1) ?>%" title="<?= e($s['day']) ?>: <?= $s['views'] ?> views, <?= $s['visitors'] ?> visitors"></div>
<?php endforeach; ?>
</div>
<div class="axis"><span><?= e($series[0]['day']) ?></span><span>Busiest: <?= number_format($max) ?></span><span><?= e($today) ?></span></div>
</section>

<div class="grid">
<section class="card"><h2>Top pages</h2><?= bars($pages, $views, function ($k) use ($names) { return ($names[$k] ?? $k) . '  ' . $k; }) ?></section>
<section class="card"><h2>Where visitors came from</h2><?= bars($refs, $views, function ($k) { return $k; }) ?></section>
<section class="card"><h2>Devices</h2><?= bars($devices, $views, function ($k) { return $k; }) ?></section>
<section class="card"><h2>Browsers</h2><?= bars($browsers, $views, function ($k) { return $k; }) ?></section>
</div>
<footer>Pixel Props stats · data kept on your own server · <a href="/">Back to the website</a></footer>
</main>
</body>
</html>
