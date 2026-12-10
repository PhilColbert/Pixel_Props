# Pixel Props stats: setup

A small, private stats page for the website. It runs on your own server with PHP and SQLite.

- **No cookies, so no cookie banner.** IP addresses are never stored: each one is mixed with a random code that changes every day and is then deleted. So a visitor is counted once a day, and can't be followed from day to day.
- **Counted:** page views, visitors per day, top pages, the sites people came from, phone, tablet or desktop, and browser.
- **Left out:** bots and search-engine crawlers, and visitors whose browser asks not to be tracked ("Do Not Track").

## Files

| File | What it does |
|---|---|
| `hit.php` | Counts a page view. Each page calls it with a tiny script at the bottom. Must stay public. |
| `stats/index.php` | The dashboard at `https://www.pixelprops.co.uk/stats/`. Behind a password. |
| `stats/lib.php` | Shared code. |
| `stats/config.php` | Settings: where the database lives, which pages are counted, how long to keep data. |
| `stats/.htaccess` | Password protection for Apache. |

## 1. Check PHP has SQLite

```bash
php -m | grep -i sqlite
```

You should see `pdo_sqlite`. If not, install it, for example on Debian or Ubuntu:

```bash
sudo apt install php-sqlite3
```

Then restart Apache or PHP-FPM.

## 2. Make the database folder (outside the website)

The database goes in `/var/lib/pixelprops-stats/` so it can never be downloaded. Change `db_path` in `stats/config.php` to use another folder.

```bash
sudo mkdir -p /var/lib/pixelprops-stats
sudo chown www-data:www-data /var/lib/pixelprops-stats
sudo chmod 750 /var/lib/pixelprops-stats
```

`www-data` is the web server user on Debian and Ubuntu. On other systems it may be `apache` or `nginx`.

## 3. Set the password

### Apache

Make the password file outside the website folder. It asks you to type the password:

```bash
sudo htpasswd -c /etc/apache2/.htpasswd-pixelprops phil
```

(`htpasswd` comes with `apache2-utils`.)

`stats/.htaccess` already points to that file. Apache has to allow `.htaccess` to set passwords: in the site's config, the website folder needs at least:

```apache
<Directory /var/www/pixelprops>
    AllowOverride AuthConfig Limit
</Directory>
```

Then reload Apache with `sudo systemctl reload apache2`.

### nginx

nginx ignores `.htaccess`. Make the password file in the same way (`htpasswd` from `apache2-utils`):

```bash
sudo htpasswd -c /etc/nginx/.htpasswd-pixelprops phil
```

Then add this inside the site's `server { }` block, above any general `location ~ \.php$` block:

```nginx
location ^~ /stats/ {
    auth_basic "Pixel Props stats";
    auth_basic_user_file /etc/nginx/.htpasswd-pixelprops;

    location ~ ^/stats/(config|lib)\.php$ { deny all; }
    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:/run/php/php-fpm.sock;   # use your PHP-FPM socket
    }
}
```

Then run `sudo nginx -t && sudo systemctl reload nginx`.

**Safety net:** if the password step is missing, `stats/index.php` shows nothing and says the password isn't set up yet.

## 4. Use HTTPS

The password is sent with each request, so only open `/stats/` over `https://`. If the site doesn't have a certificate yet, Let's Encrypt (`certbot`) is free.

## 5. Check it works

1. Open a few pages of the website (not from `file://`, and with "Do Not Track" off).
2. Open `https://www.pixelprops.co.uk/stats/` and sign in. The views should show straight away.

If it says it can't open the database, check `db_path` in `stats/config.php`, and that the web server user owns the folder. PHP's error log also has a line starting `Pixel Props stats:`.

## Backups

All the stats are in one file, `/var/lib/pixelprops-stats/stats.sqlite`. Copy it to back up. It deletes page views older than 2 years by itself (`keep_days` in `stats/config.php`).
