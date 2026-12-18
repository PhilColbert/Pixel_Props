# Pixel Props gallery: setup

The gallery page lets people send in photos, videos and video links. **Nothing appears on the site until you approve it** on the admin page. It runs on your own server with PHP and SQLite, like the stats page.

## Files (all in `seo-site/`)

| File | What it does |
|---|---|
| `led-prop-gallery.html` | The gallery page and the upload form. Reads `media/gallery/gallery.json`. |
| `gallery/upload.php` | Receives uploads. Checks them and puts them in the private waiting folder. |
| `gallery/lib.php` | Shared code. Blocked from the web. |
| `gallery/config.php` | Settings (folders, size limits, email, ffmpeg). Blocked from the web. No password in it. |
| `gallery/.htaccess` | Blocks `config.php` and `lib.php`. |
| `gallery/admin/index.php` | Admin page: approve or delete. `https://www.pixelprops.co.uk/gallery/admin/` |
| `gallery/admin/file.php` | Shows waiting photos/videos to the admin page only. |
| `gallery/admin/.htaccess` | Password for the admin page (same password file as the stats page). |
| `media/gallery/` | Approved photos and videos, and `gallery.json`. |
| `media/gallery/.htaccess` | Only lets media files and `gallery.json` be opened, and stops anything there running as a script. |

Waiting uploads and the database live in `/var/lib/pixelprops-gallery/`, **outside** the website, so nobody can open them.

## 0. Before you start

- The gallery code works on **PHP 7.0 or newer** (your server has PHP 7.0).
- It needs the PHP SQLite and mbstring modules; your server has `gd` and `exif` but not SQLite yet. Without SQLite the admin page says so instead of breaking. Without mbstring it still works.
- **Public uploads are switched off** (`'uploads_enabled' => false` in `gallery/config.php`). The gallery page then shows a friendly line pointing people to the Facebook group and email instead of the form. You can still add photos and videos yourself on the admin page, and they show in the gallery.

## 1. Let `.htaccess` files work (important)

The site's `.htaccess` files use redirects, `Options`, `AddType` and passwords. If Apache only allows passwords (`AllowOverride AuthConfig Limit`, as in STATS-SETUP.md), these folders will give "500 Internal Server Error". In the site's Apache config:

```apache
<Directory /var/www/pixelprops>
    AllowOverride All
</Directory>
```

(`/var/www/pixelprops` is the website folder; use yours). Also make sure `mod_rewrite` and `mod_headers` are on:

```bash
sudo a2enmod rewrite headers
sudo systemctl reload apache2
```

## 2. PHP extensions

```bash
php -m | grep -iE 'gd|sqlite|exif|mbstring|fileinfo'
```

You need `gd` (resizes photos and removes location data), `pdo_sqlite`, `mbstring`; `exif` is nice to have (turns phone photos the right way up). On Debian or Ubuntu:

```bash
sudo apt install php-gd php-sqlite3 php-mbstring
```

## 3. ffmpeg (strongly recommended)

Videos from phones often hold the place they were filmed. With ffmpeg, the gallery converts every approved video to MP4, removes that data, checks the length (60 seconds) and makes a still picture for it. Without it, videos go on the site exactly as sent, and the admin page warns you.

```bash
sudo apt install ffmpeg
```

The paths are in `gallery/config.php` (`/usr/bin/ffmpeg`, `/usr/bin/ffprobe`). PHP's `shell_exec` must be allowed (it usually is).

## 4. Upload size limits

PHP stops big uploads before the gallery sees them. Set these in the `php.ini` your site uses (for Apache with mod_php: `/etc/php/8.x/apache2/php.ini`; for PHP-FPM: `/etc/php/8.x/fpm/php.ini`):

```ini
upload_max_filesize = 110M
post_max_size = 120M
max_execution_time = 300
max_input_time = 300
memory_limit = 256M
```

Then `sudo systemctl reload apache2` (or restart php-fpm). Check disk space too: 100 videos at 100 MB is 10 GB before conversion.

## 5. Private folder

```bash
sudo mkdir -p /var/lib/pixelprops-gallery
sudo chown www-data:www-data /var/lib/pixelprops-gallery
sudo chmod 750 /var/lib/pixelprops-gallery
```

The web server must also be able to write to `media/gallery/` in the website:

```bash
sudo chown www-data:www-data /var/www/pixelprops/media/gallery
```

## 6. Password for the admin page

It uses the same password file as the stats page. If you set that up already, there is nothing to do. If not:

```bash
sudo htpasswd -c /etc/apache2/.htpasswd-pixelprops phil
```

Only open `/gallery/admin/` over **https**, because the password is sent with each page.

**Safety net:** if the password step is missing, the admin page shows nothing.

## 7. Email when something new arrives

`notify_email` in `gallery/config.php` is `contact@pixelprops.co.uk`. The server needs to be able to send mail (PHP's `mail()`), e.g. with `sudo apt install msmtp-mta` set up for your email provider, or postfix. Use a `from_email` on your own domain so it doesn't land in spam. Set `notify_email` to `''` to switch emails off.

## 8. Check it works

1. Open `https://www.pixelprops.co.uk/led-prop-gallery.html`, send a photo, a short video and a YouTube link.
2. Open `https://www.pixelprops.co.uk/gallery/admin/`, sign in, approve them.
3. Back on the gallery page, they should show up. Try the filters, play the video, click the YouTube one.
4. Check these are **blocked** (should say Forbidden or Not Found):
   - `https://www.pixelprops.co.uk/gallery/config.php`
   - `https://www.pixelprops.co.uk/gallery/lib.php`
   - `https://www.pixelprops.co.uk/media/gallery/` (no file list)
5. Check `https://www.pixelprops.co.uk/gallery/admin/` asks for the password.

If something fails, PHP's error log has lines starting `Pixel Props gallery:`.

## Spam and limits

- A hidden field that only bots fill in, and forms sent back in under 3 seconds are refused.
- 5 uploads per visitor per hour (`max_uploads_per_hour`). The IP address itself is never stored, same as the stats.
- At most 300 items waiting at once (`max_pending`).

## Taking something down

Open the admin page and press **Delete** on it. The files are removed for good and the gallery updates straight away.

## Backups

Approved files are in `media/gallery/`. The list of items is in `/var/lib/pixelprops-gallery/gallery.sqlite`. Back up both.
