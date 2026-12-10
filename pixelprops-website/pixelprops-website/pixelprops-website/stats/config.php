<?php
// Pixel Props stats: settings.
// Keep the database OUTSIDE the website folder, so nobody can download it.
// Create the folder once and let the web server write to it (see STATS-SETUP.md).

return [
    // Full path to the SQLite database file. The folder must exist and be writable by the web server user.
    'db_path' => '/var/lib/pixelprops-stats/stats.sqlite',

    // Pages that are counted. Anything else sent to hit.php is ignored.
    'pages' => [
        '/'                  => 'Home',
        '/index.html'        => 'Home',
        '/about.html'        => 'About',
        '/props.html'        => 'Props',
        '/videos.html'       => 'Videos',
        '/app.html'          => 'App',
        '/firmware.html'     => 'Firmware',
        '/hardware.html'     => 'Hardware',
        '/now-and-next.html' => 'Now & next',
        '/progress.html'     => 'Progress',
    ],

    // Your own site names: visits from these are not shown as referrers.
    'own_hosts' => ['pixelprops.co.uk', 'www.pixelprops.co.uk'],

    // Delete raw page views older than this many days (0 = keep for ever).
    'keep_days' => 730,
];
