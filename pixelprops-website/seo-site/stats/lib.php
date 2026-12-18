<?php
// Pixel Props stats: shared code for hit.php and the dashboard.
declare(strict_types=1);

function pp_config(): array
{
    static $cfg = null;
    if ($cfg === null) {
        $cfg = require __DIR__ . '/config.php';
    }
    return $cfg;
}

function pp_db(): PDO
{
    static $db = null;
    if ($db !== null) {
        return $db;
    }
    $db = new PDO('sqlite:' . pp_config()['db_path']);
    $db->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
    $db->exec('PRAGMA journal_mode = WAL');
    $db->exec('PRAGMA busy_timeout = 3000');
    $db->exec('CREATE TABLE IF NOT EXISTS hits (
        id INTEGER PRIMARY KEY,
        ts INTEGER NOT NULL,
        day TEXT NOT NULL,
        path TEXT NOT NULL,
        ref TEXT NOT NULL DEFAULT "",
        device TEXT NOT NULL,
        browser TEXT NOT NULL,
        visitor TEXT NOT NULL
    )');
    $db->exec('CREATE INDEX IF NOT EXISTS hits_day ON hits(day)');
    // One random salt per day. Old salts are deleted, so yesterday's visitor codes can never be linked to anyone.
    $db->exec('CREATE TABLE IF NOT EXISTS salts (day TEXT PRIMARY KEY, salt TEXT NOT NULL)');
    return $db;
}

function pp_today(): string
{
    return gmdate('Y-m-d');
}

function pp_daily_salt(PDO $db, string $day): string
{
    $q = $db->prepare('SELECT salt FROM salts WHERE day = ?');
    $q->execute([$day]);
    $salt = $q->fetchColumn();
    if ($salt === false) {
        $salt = bin2hex(random_bytes(32));
        $db->prepare('INSERT OR IGNORE INTO salts (day, salt) VALUES (?, ?)')->execute([$day, $salt]);
        $q->execute([$day]);
        $salt = (string) $q->fetchColumn();
        $db->prepare('DELETE FROM salts WHERE day < ?')->execute([$day]);
    }
    return (string) $salt;
}

function pp_device(int $width): string
{
    if ($width <= 0) {
        return 'Unknown';
    }
    if ($width < 600) {
        return 'Phone';
    }
    if ($width < 1024) {
        return 'Tablet';
    }
    return 'Desktop';
}

function pp_browser(string $ua): string
{
    $checks = [
        'Facebook app' => '/FBAN|FBAV|FB_IAB/',
        'Instagram app' => '/Instagram/',
        'Edge' => '/Edg\//',
        'Samsung Internet' => '/SamsungBrowser/',
        'Opera' => '/OPR\//',
        'Firefox' => '/Firefox\//',
        'Chrome' => '/Chrome\//',
        'Safari' => '/Safari\//',
    ];
    foreach ($checks as $name => $re) {
        if (preg_match($re, $ua)) {
            return $name;
        }
    }
    return 'Other';
}

function pp_is_bot(string $ua): bool
{
    return $ua === '' || (bool) preg_match('/bot|crawl|spider|slurp|headless|preview|fetch|monitor|curl|wget|python|scrapy/i', $ua);
}

function pp_ref_host(string $ref): string
{
    if ($ref === '') {
        return '';
    }
    $host = strtolower((string) parse_url($ref, PHP_URL_HOST));
    $host = preg_replace('/^(www\.|m\.|l\.|lm\.)/', '', $host) ?? '';
    if ($host === '' || strlen($host) > 100 || !preg_match('/^[a-z0-9.-]+$/', $host)) {
        return '';
    }
    foreach (pp_config()['own_hosts'] as $own) {
        $own = preg_replace('/^www\./', '', strtolower($own));
        if ($host === $own) {
            return '';
        }
    }
    return $host;
}
