<?php
// Pixel Props gallery: shared code for upload.php and the admin page.
// Blocked from the web by gallery/.htaccess.
declare(strict_types=1);

function pg_config(): array
{
    static $cfg = null;
    if ($cfg === null) {
        $cfg = require __DIR__ . '/config.php';
    }
    return $cfg;
}

/** Private storage folder (outside the website). Makes the folders it needs. */
function pg_storage(): string
{
    $dir = rtrim((string) pg_config()['storage_dir'], '/');
    foreach ([$dir, $dir . '/pending'] as $d) {
        if (!is_dir($d) && !@mkdir($d, 0750, true)) {
            throw new RuntimeException('Cannot create folder ' . $d);
        }
    }
    // Safety net: if someone points storage_dir inside the website, block it from the web.
    $root = realpath((string) ($_SERVER['DOCUMENT_ROOT'] ?? ''));
    $real = realpath($dir);
    if ($root && $real && strpos($real . '/', rtrim($root, '/') . '/') === 0 && !is_file($dir . '/.htaccess')) {
        @file_put_contents($dir . '/.htaccess', "Require all denied\n");
    }
    return $dir;
}

function pg_public_dir(): string
{
    $dir = rtrim((string) pg_config()['public_dir'], '/');
    if (!is_dir($dir) && !@mkdir($dir, 0755, true)) {
        throw new RuntimeException('Cannot create folder ' . $dir);
    }
    return $dir;
}

function pg_db(): PDO
{
    static $db = null;
    if ($db !== null) {
        return $db;
    }
    if (!class_exists('PDO') || !in_array('sqlite', PDO::getAvailableDrivers(), true)) {
        throw new RuntimeException('PHP SQLite is not installed (sudo apt install php7.0-sqlite3, then reload Apache).');
    }
    $db = new PDO('sqlite:' . pg_storage() . '/gallery.sqlite');
    $db->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
    $db->setAttribute(PDO::ATTR_DEFAULT_FETCH_MODE, PDO::FETCH_ASSOC);
    $db->exec('PRAGMA journal_mode = WAL');
    $db->exec('PRAGMA busy_timeout = 5000');
    $db->exec('CREATE TABLE IF NOT EXISTS items (
        id TEXT PRIMARY KEY,
        status TEXT NOT NULL,            -- pending or approved
        kind TEXT NOT NULL,              -- image, video or link
        prop TEXT NOT NULL,
        name TEXT NOT NULL,
        caption TEXT NOT NULL DEFAULT "",
        created INTEGER NOT NULL,
        approved INTEGER,
        file TEXT,                       -- file name (no folder)
        thumb TEXT,
        poster TEXT,
        width INTEGER,
        height INTEGER,
        mime TEXT,
        url TEXT,
        youtube TEXT,
        vimeo TEXT,
        warning TEXT NOT NULL DEFAULT ""
    )');
    $db->exec('CREATE INDEX IF NOT EXISTS items_status ON items(status)');
    $db->exec('CREATE TABLE IF NOT EXISTS uploads (visitor TEXT NOT NULL, ts INTEGER NOT NULL)');
    $db->exec('CREATE TABLE IF NOT EXISTS salts (day TEXT PRIMARY KEY, salt TEXT NOT NULL)');
    $db->exec('CREATE TABLE IF NOT EXISTS secrets (name TEXT PRIMARY KEY, value TEXT NOT NULL)');
    return $db;
}

/** A code for this visitor today. The IP address itself is never stored (same idea as the stats page). */
function pg_visitor(PDO $db): string
{
    $day = gmdate('Y-m-d');
    $q = $db->prepare('SELECT salt FROM salts WHERE day = ?');
    $q->execute([$day]);
    $salt = $q->fetchColumn();
    if ($salt === false) {
        $db->prepare('INSERT OR IGNORE INTO salts (day, salt) VALUES (?, ?)')->execute([$day, bin2hex(random_bytes(32))]);
        $q->execute([$day]);
        $salt = (string) $q->fetchColumn();
        $db->prepare('DELETE FROM salts WHERE day < ?')->execute([$day]);
    }
    $ip = (string) ($_SERVER['REMOTE_ADDR'] ?? '');
    return substr(hash('sha256', $salt . '|' . $ip), 0, 20);
}

/** True if this visitor may upload again. Also forgets uploads older than a day. */
function pg_rate_ok(PDO $db, string $visitor): bool
{
    $db->prepare('DELETE FROM uploads WHERE ts < ?')->execute([time() - 86400]);
    $q = $db->prepare('SELECT COUNT(*) FROM uploads WHERE visitor = ? AND ts > ?');
    $q->execute([$visitor, time() - 3600]);
    return (int) $q->fetchColumn() < (int) pg_config()['max_uploads_per_hour'];
}

function pg_pending_count(PDO $db): int
{
    return (int) $db->query("SELECT COUNT(*) FROM items WHERE status = 'pending'")->fetchColumn();
}

function pg_id(): string
{
    return bin2hex(random_bytes(12));
}

/** Public uploads switch ('uploads_enabled' in config.php). Off unless set to true. */
function pg_uploads_enabled(): bool
{
    return (pg_config()['uploads_enabled'] ?? false) === true;
}

/**
 * Checks one photo, video or video link from a form and saves it as a waiting item.
 * Used by upload.php (the public form) and the admin page's "Add to the gallery" form.
 * Throws InvalidArgumentException with a friendly message if something is wrong (code 413 = too big).
 * Returns ['id' => ..., 'kind' => ..., 'propName' => ...].
 */
function pg_receive(PDO $db, array $post, array $files): array
{
    $cfg = pg_config();
    $name = pg_text((string) ($post['name'] ?? ''), 60);
    $caption = pg_text((string) ($post['caption'] ?? ''), 200);
    $prop = (string) ($post['prop'] ?? '');
    $link = trim((string) ($post['link'] ?? ''));
    $file = $files['media'] ?? null;
    $hasFile = is_array($file) && ($file['error'] ?? UPLOAD_ERR_NO_FILE) !== UPLOAD_ERR_NO_FILE;

    if ($name === '') {
        throw new InvalidArgumentException('Please add your name or nickname, so we can credit you.');
    }
    if (!isset($cfg['props'][$prop])) {
        throw new InvalidArgumentException('Please choose which prop it is.');
    }
    if (!$hasFile && $link === '') {
        throw new InvalidArgumentException('Please choose a photo or video, or paste a video link.');
    }
    if ($hasFile && $link !== '') {
        throw new InvalidArgumentException('Please send either a file or a link, not both.');
    }

    $id = pg_id();
    $dir = pg_storage() . '/pending';
    $row = ['kind' => 'link', 'file' => null, 'thumb' => null, 'poster' => null, 'width' => null, 'height' => null,
        'mime' => null, 'url' => null, 'youtube' => null, 'vimeo' => null, 'warning' => ''];

    if ($hasFile) {
        $err = (int) $file['error'];
        if ($err === UPLOAD_ERR_INI_SIZE || $err === UPLOAD_ERR_FORM_SIZE) {
            throw new InvalidArgumentException('That file is too big. Photos can be up to 10 MB and videos up to 100 MB.', 413);
        }
        if ($err !== UPLOAD_ERR_OK || !is_uploaded_file((string) $file['tmp_name'])) {
            throw new InvalidArgumentException('The upload did not finish. Please try again.');
        }
        $tmp = (string) $file['tmp_name'];
        $size = (int) filesize($tmp);

        if (@getimagesize($tmp) !== false) {
            if ($size > (int) $cfg['max_image_bytes']) {
                throw new InvalidArgumentException('That photo is too big. Photos can be up to 10 MB.', 413);
            }
            list($f, $th, $w, $h, $mime) = pg_process_image($tmp, $dir, $id);
            $row = array_merge($row, ['kind' => 'image', 'file' => $f, 'thumb' => $th, 'width' => $w, 'height' => $h, 'mime' => $mime]);
        } else {
            list($ext, $mime) = pg_check_video($tmp);
            if ($size > (int) $cfg['max_video_bytes']) {
                throw new InvalidArgumentException('That video is too big. Videos can be up to 100 MB.', 413);
            }
            $f = $id . '-original.' . $ext;
            if (!move_uploaded_file($tmp, $dir . '/' . $f)) {
                throw new RuntimeException('Could not save the video.');
            }
            @chmod($dir . '/' . $f, 0640);
            $secs = pg_video_seconds($dir . '/' . $f);
            if ($secs !== null && $secs > (float) $cfg['max_video_seconds'] + 1) {
                @unlink($dir . '/' . $f);
                throw new InvalidArgumentException('That video is a bit long. Please send a clip of up to ' . (int) $cfg['max_video_seconds'] . ' seconds.');
            }
            if ($secs === null && pg_tool('ffprobe') !== '') {
                @unlink($dir . '/' . $f);
                throw new InvalidArgumentException('That video could not be read. Please try an MP4 file.');
            }
            $poster = pg_make_poster($dir . '/' . $f, $dir, $id);
            $row = array_merge($row, ['kind' => 'video', 'file' => $f, 'poster' => $poster, 'mime' => $mime,
                'warning' => pg_tool('ffmpeg') === '' ? 'ffmpeg is not set up: this video will go on the site as it is, and may hold location data.' : '']);
        }
    } else {
        $l = pg_parse_link($link);
        $row = array_merge($row, ['kind' => 'link', 'url' => $l['url'], 'youtube' => $l['youtube'], 'vimeo' => $l['vimeo']]);
    }

    $db->prepare('INSERT INTO items (id, status, kind, prop, name, caption, created, file, thumb, poster, width, height, mime, url, youtube, vimeo, warning)
        VALUES (?, \'pending\', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)')
        ->execute([$id, $row['kind'], $prop, $name, $caption, time(), $row['file'], $row['thumb'], $row['poster'],
            $row['width'], $row['height'], $row['mime'], $row['url'], $row['youtube'], $row['vimeo'], $row['warning']]);
    return ['id' => $id, 'kind' => $row['kind'], 'propName' => (string) $cfg['props'][$prop]];
}

/** Clean one line of text from the form. */
function pg_text(string $s, int $max): string
{
    $s = preg_replace('/[\x00-\x1F\x7F]+/u', ' ', $s) ?? '';
    $s = trim(preg_replace('/\s+/u', ' ', $s) ?? '');
    if (function_exists('mb_substr')) {
        return mb_substr($s, 0, $max);
    }
    // Without mbstring: cut by characters using a UTF-8 regex.
    return preg_match('/^.{0,' . $max . '}/us', $s, $m) ? $m[0] : substr($s, 0, $max);
}

// ---------------------------------------------------------------- photos

/**
 * Checks a photo and saves a resized copy and a thumbnail in $dir.
 * Re-saving the picture removes all EXIF data, including GPS location.
 * Returns [file, thumb, width, height, mime].
 */
function pg_process_image(string $tmp, string $dir, string $id): array
{
    if (!function_exists('imagecreatefromstring')) {
        throw new RuntimeException('The PHP GD extension is not installed.');
    }
    $info = @getimagesize($tmp);
    if ($info === false || !in_array($info[2], [IMAGETYPE_JPEG, IMAGETYPE_PNG, defined('IMAGETYPE_WEBP') ? IMAGETYPE_WEBP : 18], true)) {
        throw new InvalidArgumentException('Please send a JPG, PNG or WebP photo.');
    }
    list($w, $h) = $info;
    if ($w < 200 || $h < 200) {
        throw new InvalidArgumentException('That photo is very small. Please send a bigger one.');
    }
    if ($w * $h > 50000000) {
        throw new InvalidArgumentException('That photo has too many pixels. Please send a smaller one.');
    }
    $src = @imagecreatefromstring((string) file_get_contents($tmp));
    if ($src === false) {
        throw new InvalidArgumentException('That photo could not be opened. Please try another.');
    }
    // Turn phone photos the right way up before the EXIF data is thrown away.
    if ($info[2] === IMAGETYPE_JPEG && function_exists('exif_read_data')) {
        $exif = @exif_read_data($tmp);
        $o = (int) ($exif['Orientation'] ?? 1);
        $rot = [3 => 180, 6 => -90, 8 => 90][$o] ?? 0;
        if ($rot !== 0) {
            $r = imagerotate($src, $rot, 0);
            if ($r !== false) {
                imagedestroy($src);
                $src = $r;
            }
        }
    }
    $useWebp = function_exists('imagewebp');
    $ext = $useWebp ? 'webp' : 'jpg';
    $mime = $useWebp ? 'image/webp' : 'image/jpeg';
    $file = $id . '.' . $ext;
    $thumb = $id . '-thumb.' . $ext;
    list($fw, $fh) = pg_save_resized($src, $dir . '/' . $file, (int) pg_config()['image_max_side'], $useWebp);
    pg_save_resized($src, $dir . '/' . $thumb, (int) pg_config()['thumb_max_side'], $useWebp);
    imagedestroy($src);
    return [$file, $thumb, $fw, $fh, $mime];
}

function pg_save_resized($src, string $path, int $max, bool $webp): array
{
    $w = imagesx($src);
    $h = imagesy($src);
    $scale = min(1.0, $max / max($w, $h));
    $nw = max(1, (int) round($w * $scale));
    $nh = max(1, (int) round($h * $scale));
    $dst = imagecreatetruecolor($nw, $nh);
    // Dark background for see-through PNGs, to match the site.
    imagefill($dst, 0, 0, imagecolorallocate($dst, 11, 13, 16));
    imagecopyresampled($dst, $src, 0, 0, 0, 0, $nw, $nh, $w, $h);
    $ok = $webp ? imagewebp($dst, $path, 82) : imagejpeg($dst, $path, 85);
    imagedestroy($dst);
    if (!$ok) {
        throw new RuntimeException('Could not save ' . $path);
    }
    return [$nw, $nh];
}

// ---------------------------------------------------------------- videos

/** Checks a video by its first bytes (not by its name). Returns [ext, mime]. */
function pg_check_video(string $tmp): array
{
    $fh = fopen($tmp, 'rb');
    $head = $fh ? (string) fread($fh, 16) : '';
    if ($fh) {
        fclose($fh);
    }
    if (strlen($head) >= 12 && substr($head, 4, 4) === 'ftyp') {
        $brand = substr($head, 8, 4);
        return $brand === 'qt  ' ? ['mov', 'video/quicktime'] : ['mp4', 'video/mp4'];
    }
    if (substr($head, 0, 4) === "\x1A\x45\xDF\xA3") {
        return ['webm', 'video/webm'];
    }
    throw new InvalidArgumentException('Please send an MP4, MOV or WebM video.');
}

function pg_tool(string $name): string
{
    $p = (string) (pg_config()[$name] ?? '');
    if (!function_exists('shell_exec')) {
        return '';
    }
    return ($p !== '' && @is_file($p) && @is_executable($p)) ? $p : '';
}

/** Video length in seconds, or null if ffprobe is not set up. */
function pg_video_seconds(string $path)
{
    $probe = pg_tool('ffprobe');
    if ($probe === '') {
        return null;
    }
    $cmd = escapeshellarg($probe) . ' -v error -show_entries format=duration -of default=nw=1:nk=1 ' . escapeshellarg($path) . ' 2>/dev/null';
    $out = trim((string) shell_exec($cmd));
    return is_numeric($out) ? (float) $out : null;
}

/** Makes a still picture from the video. Returns the file name or null. */
function pg_make_poster(string $video, string $dir, string $id)
{
    $ff = pg_tool('ffmpeg');
    if ($ff === '') {
        return null;
    }
    $poster = $id . '-poster.jpg';
    $cmd = escapeshellarg($ff) . ' -y -v error -ss 1 -i ' . escapeshellarg($video)
        . ' -frames:v 1 -vf "scale=\'min(1280,iw)\':-2" -q:v 4 ' . escapeshellarg($dir . '/' . $poster) . ' 2>/dev/null';
    shell_exec($cmd);
    if (!is_file($dir . '/' . $poster)) {
        // Very short clips: take the first frame instead.
        shell_exec(str_replace(' -ss 1 ', ' ', $cmd));
    }
    return is_file($dir . '/' . $poster) ? $poster : null;
}

/**
 * Converts a video to MP4 (H.264), at most 1280 px wide, with all metadata (including location) removed.
 * Returns the new file name, or null if ffmpeg is not set up or it failed.
 */
function pg_convert_video(string $src, string $dir, string $id)
{
    $ff = pg_tool('ffmpeg');
    if ($ff === '') {
        return null;
    }
    $out = $id . '.mp4';
    $tmp = $dir . '/' . $id . '-converting.mp4';
    $cmd = escapeshellarg($ff) . ' -y -v error -i ' . escapeshellarg($src)
        . ' -map 0:v:0 -map 0:a:0? -map_metadata -1 -map_chapters -1'
        . ' -vf "scale=\'if(gt(iw,ih),min(1280,iw),-2)\':\'if(gt(iw,ih),-2,min(1280,ih))\'"'
        . ' -c:v libx264 -preset veryfast -crf 26 -pix_fmt yuv420p -c:a aac -b:a 128k -movflags +faststart '
        . escapeshellarg($tmp) . ' 2>/dev/null';
    shell_exec($cmd);
    if (!is_file($tmp) || filesize($tmp) < 1000) {
        @unlink($tmp);
        return null;
    }
    rename($tmp, $dir . '/' . $out);
    return $out;
}

// ---------------------------------------------------------------- video links

/** Checks a video link. Only a few well-known video sites are allowed. */
function pg_parse_link(string $url): array
{
    $url = trim($url);
    if (strlen($url) > 300 || !preg_match('#^https?://#i', $url) || filter_var($url, FILTER_VALIDATE_URL) === false) {
        throw new InvalidArgumentException('That video link does not look right. Please copy it again.');
    }
    $host = strtolower((string) parse_url($url, PHP_URL_HOST));
    $host = preg_replace('/^(www\.|m\.)/', '', $host);
    $allowed = ['youtube.com', 'youtu.be', 'vimeo.com', 'instagram.com', 'tiktok.com', 'facebook.com', 'fb.watch'];
    if (!in_array($host, $allowed, true)) {
        throw new InvalidArgumentException('Please use a link from YouTube, Vimeo, Instagram, TikTok or Facebook.');
    }
    $yt = null;
    $vimeo = null;
    if (preg_match('#(?:youtube\.com/(?:watch\?(?:.*&)?v=|shorts/|embed/|live/)|youtu\.be/)([A-Za-z0-9_-]{11})#', $url, $m)) {
        $yt = $m[1];
    } elseif ($host === 'vimeo.com' && preg_match('#vimeo\.com/(\d{5,12})#', $url, $m)) {
        $vimeo = $m[1];
    }
    return ['url' => $url, 'youtube' => $yt, 'vimeo' => $vimeo];
}

// ---------------------------------------------------------------- publishing

/** Writes media/gallery/gallery.json from the approved items. The gallery page reads it. */
function pg_write_json(PDO $db)
{
    $props = pg_config()['props'];
    $base = rtrim((string) pg_config()['public_url'], '/');
    $rows = $db->query("SELECT * FROM items WHERE status = 'approved' ORDER BY approved DESC")->fetchAll();
    $items = [];
    foreach ($rows as $r) {
        $it = [
            'id' => $r['id'],
            'type' => $r['kind'],
            'prop' => $r['prop'],
            'propName' => $props[$r['prop']] ?? 'Something else',
            'name' => $r['name'],
            'caption' => $r['caption'],
            'date' => gmdate('Y-m-d', (int) $r['approved']),
        ];
        if ($r['file']) {
            $it['src'] = $base . '/' . $r['file'];
            $it['mime'] = $r['mime'];
        }
        if ($r['thumb']) {
            $it['thumb'] = $base . '/' . $r['thumb'];
        }
        if ($r['poster']) {
            $it['poster'] = $base . '/' . $r['poster'];
        }
        if ($r['width']) {
            $it['width'] = (int) $r['width'];
            $it['height'] = (int) $r['height'];
        }
        foreach (['url', 'youtube', 'vimeo'] as $k) {
            if ($r[$k]) {
                $it[$k] = $r[$k];
            }
        }
        $items[] = $it;
    }
    $json = json_encode(['updated' => gmdate('c'), 'items' => $items], JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE | JSON_PRETTY_PRINT);
    $dir = pg_public_dir();
    $tmp = $dir . '/gallery.json.tmp';
    file_put_contents($tmp, $json);
    rename($tmp, $dir . '/gallery.json');
}

/** Moves a waiting item into the public gallery. Videos are converted first when ffmpeg is set up. */
function pg_approve(PDO $db, string $id): string
{
    $q = $db->prepare("SELECT * FROM items WHERE id = ? AND status = 'pending'");
    $q->execute([$id]);
    $r = $q->fetch();
    if (!$r) {
        return 'That item has already gone.';
    }
    $from = pg_storage() . '/pending';
    $to = pg_public_dir();
    $note = 'Approved.';
    if ($r['kind'] === 'video') {
        @set_time_limit(900);
        $converted = pg_convert_video($from . '/' . $r['file'], $from, $id);
        if ($converted !== null) {
            @unlink($from . '/' . $r['file']);
            $r['file'] = $converted;
            $r['mime'] = 'video/mp4';
        } else {
            $note = 'Approved. ffmpeg is not set up, so the video was not converted and may still hold location data.';
        }
        if (!$r['poster']) {
            $r['poster'] = pg_make_poster($from . '/' . $r['file'], $from, $id);
        }
    }
    foreach (['file', 'thumb', 'poster'] as $k) {
        if ($r[$k] && is_file($from . '/' . $r[$k])) {
            rename($from . '/' . $r[$k], $to . '/' . $r[$k]);
            @chmod($to . '/' . $r[$k], 0644);
        }
    }
    $db->prepare("UPDATE items SET status = 'approved', approved = ?, file = ?, mime = ?, poster = ? WHERE id = ?")
        ->execute([time(), $r['file'], $r['mime'], $r['poster'], $id]);
    pg_write_json($db);
    return $note;
}

/** Deletes an item and its files, waiting or approved. */
function pg_delete(PDO $db, string $id)
{
    $q = $db->prepare('SELECT * FROM items WHERE id = ?');
    $q->execute([$id]);
    $r = $q->fetch();
    if (!$r) {
        return;
    }
    $dir = $r['status'] === 'approved' ? pg_public_dir() : pg_storage() . '/pending';
    foreach (['file', 'thumb', 'poster'] as $k) {
        if ($r[$k]) {
            @unlink($dir . '/' . basename((string) $r[$k]));
        }
    }
    $db->prepare('DELETE FROM items WHERE id = ?')->execute([$id]);
    if ($r['status'] === 'approved') {
        pg_write_json($db);
    }
}

function pg_notify(string $kind, string $prop)
{
    $to = (string) pg_config()['notify_email'];
    if ($to === '' || !function_exists('mail')) {
        return;
    }
    $from = (string) pg_config()['from_email'];
    $what = ['image' => 'photo', 'video' => 'video', 'link' => 'video link'][$kind] ?? 'item';
    $body = "A new $what ($prop) is waiting for you in the Pixel Props gallery.\n\n"
        . "Approve or delete it here:\nhttps://www.pixelprops.co.uk/gallery/admin/\n";
    $headers = 'From: Pixel Props gallery <' . $from . ">\r\nContent-Type: text/plain; charset=utf-8";
    @mail($to, 'New ' . $what . ' for the Pixel Props gallery', $body, $headers);
}

/** A secret kept in the database, made the first time it is needed (used for the admin form tokens). */
function pg_secret(PDO $db, string $name): string
{
    $q = $db->prepare('SELECT value FROM secrets WHERE name = ?');
    $q->execute([$name]);
    $v = $q->fetchColumn();
    if ($v === false) {
        $db->prepare('INSERT OR IGNORE INTO secrets (name, value) VALUES (?, ?)')->execute([$name, bin2hex(random_bytes(32))]);
        $q->execute([$name]);
        $v = $q->fetchColumn();
    }
    return (string) $v;
}

function pg_e($s): string
{
    return htmlspecialchars((string) $s, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}
