<?php
// Pixel Props stats: settings.
// Keep the database OUTSIDE the website folder, so nobody can download it.
// Create the folder once and let the web server write to it (see STATS-SETUP.md).

return [
    // Full path to the SQLite database file. The folder must exist and be writable by the web server user.
    'db_path' => '/var/lib/pixelprops-stats/stats.sqlite',

    // Pages that are counted. Anything else sent to hit.php is ignored.
    'pages' => [
        '/'                                 => 'Home',
        '/index.html'                       => 'Home',
        '/about.html'                       => 'About',
        '/led-pixel-props.html'             => 'Props',
        '/led-dragon-staff.html'            => 'LED dragon staff',
        '/led-pixel-poi.html'               => 'LED pixel poi',
        '/led-hoop.html'                    => 'Smart LED hoop',
        '/led-pixel-fans.html'              => 'LED pixel fans',
        '/led-contact-poi.html'             => 'LED contact poi',
        '/led-pixel-grenades.html'          => 'LED pixel grenades',
        '/led-pixel-handles.html'           => 'LED pixel handles',
        '/led-pixel-sword.html'             => 'LED pixel sword',
        '/led-pixel-rope-dart.html'         => 'LED pixel rope dart',
        '/led-levi-wand.html'               => 'LED pixel levi wand',
        '/laser-poi.html'                   => 'Laser poi',
        '/laser-hoop.html'                  => 'Laser hoop',
        '/build-led-dragon-staff.html'      => 'Dragon staff build guide',
        '/install-firmware-and-app.html'    => 'Install firmware and app',
        '/web-flasher.html'                 => 'Web flasher',
        '/led-prop-gallery.html'            => 'Gallery',
        '/led-pixel-prop-videos.html'       => 'Videos',
        '/led-prop-app.html'                => 'App',
        '/esp32-led-prop-firmware.html'     => 'Firmware',
        '/diy-led-pixel-prop-hardware.html' => 'Hardware',
        '/now-and-next.html'                => 'Now & next',
        '/progress.html'                    => 'Progress',
    ],

    // Your own site names: visits from these are not shown as referrers.
    'own_hosts' => ['pixelprops.co.uk', 'www.pixelprops.co.uk'],

    // Delete raw page views older than this many days (0 = keep for ever).
    'keep_days' => 730,
];
