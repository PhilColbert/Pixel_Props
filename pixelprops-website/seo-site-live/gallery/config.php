<?php
// Pixel Props gallery: settings. See GALLERY-SETUP.md.
// This file is blocked from the web by gallery/.htaccess. There is no password in here:
// the admin page uses the same Apache password file as the stats page.

return [
    // Public uploads from the gallery page. Keep this false until the server is updated:
    // the gallery still shows everything you approve, and you can still add photos and videos
    // yourself on the admin page (gallery/admin/). Set to true to turn the public form on.
    'uploads_enabled' => false,

    // Private folder for uploads waiting for approval and the gallery database.
    // Keep it OUTSIDE the website folder. The web server user must be able to write to it.
    'storage_dir' => '/var/lib/pixelprops-gallery',

    // Public folder (inside the website) where approved photos and videos are copied,
    // and the web address it is served from. gallery.json is written here too.
    'public_dir' => __DIR__ . '/../media/gallery',
    'public_url' => '/media/gallery',

    // Who gets an email when something new is waiting. Leave empty ('') to switch emails off.
    'notify_email' => 'contact@pixelprops.co.uk',
    // The "From" address for those emails. Use an address on your own domain.
    'from_email' => 'gallery@pixelprops.co.uk',

    // Size limits. PHP's own limits must be at least this big (see GALLERY-SETUP.md).
    'max_image_bytes' => 10 * 1024 * 1024,   // 10 MB
    'max_video_bytes' => 100 * 1024 * 1024,  // 100 MB
    'max_video_seconds' => 60,                // only checked when ffprobe is set below

    // Photos are resized so the longest side is at most this many pixels.
    'image_max_side' => 1600,
    'thumb_max_side' => 600,

    // Optional tools. Install with: sudo apt install ffmpeg
    // With them: video length is checked, a still image (poster) is made for each video,
    // and on approval videos are converted to MP4 with location and other metadata removed.
    // Leave as '' if not installed.
    'ffmpeg'  => '/usr/bin/ffmpeg',
    'ffprobe' => '/usr/bin/ffprobe',

    // Spam protection: uploads allowed per visitor per hour, and most items waiting at once.
    'max_uploads_per_hour' => 5,
    'max_pending' => 300,

    // Props people can choose from. The key is saved, the value is shown.
    'props' => [
        'hoop' => 'Pixel Hoop (LED hoop)',
        'poi' => 'Pixel Poi',
        'stick-poi' => 'Stick poi',
        'contact-poi' => 'Contact poi',
        'dragon-staff' => 'LED dragon staff',
        'fans' => 'LED pixel fans',
        'grenades' => 'Poi grenades',
        'handles' => 'Pixel handles',
        'sword' => 'Pixel sword',
        'rope-dart' => 'Pixel rope dart',
        'levi-wand' => 'Levi wand',
        'laser' => 'Laser poi / laser hoop',
        'other' => 'Something else',
    ],
];
