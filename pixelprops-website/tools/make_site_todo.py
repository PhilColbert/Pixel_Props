"""Scan seo-site and write SITE-TODO.md (one level up from seo-site).

Run from seo-site:  python ../tools/make_site_todo.py
It only reads the pages; it never changes them. Re-run any time to refresh the
automatic parts (orange notes, photo boxes, missing files, thin pages).
"""
import collections, datetime, glob, html, io, os, re, struct

SITE = os.getcwd()
OUT = os.path.join(os.path.dirname(SITE), 'SITE-TODO.md')
TODAY = datetime.date.today().strftime('%d %B %Y').lstrip('0')


def text_of(fragment):
    return re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]+>', ' ', fragment))).strip()


def img_size(path):
    try:
        with open(path, 'rb') as f:
            d = f.read(200000)
        if d[:8] == b'\x89PNG\r\n\x1a\n':
            return struct.unpack('>II', d[16:24])
        if d[:2] == b'\xff\xd8':
            i = 2
            while i < len(d):
                if d[i] != 0xFF:
                    i += 1; continue
                m = d[i + 1]
                if m in (0xC0, 0xC1, 0xC2):
                    h, w = struct.unpack('>HH', d[i + 5:i + 9]); return w, h
                i += 2 + struct.unpack('>H', d[i + 2:i + 4])[0]
    except Exception:
        pass
    return None


pages = sorted(glob.glob('*.html'))
conf = collections.OrderedDict()      # page -> list of (where, text)
shots = collections.OrderedDict()     # page -> list of (what, file)
missing = collections.OrderedDict()   # page -> set of files
words, noindex, small_imgs = {}, set(), {}

for p in pages:
    t = io.open(p, encoding='utf-8').read()
    if re.search(r'<meta name="robots"[^>]*noindex', t):
        noindex.add(p)
    body = t[t.find('</header>') + 9 if '</header>' in t else 0: t.find('<footer') if '<footer' in t else len(t)]
    body_nojs = re.sub(r'<(script|style)\b.*?</\1>', ' ', body, flags=re.S)
    words[p] = len(text_of(body_nojs).split())
    heads = [(m.start(), text_of(m.group(1))) for m in re.finditer(r'<h[23][^>]*>(.*?)</h[23]>', body, re.S)]
    seen = set()
    for m in re.finditer(r'<span class="tbc"[^>]*>(.*?)</span>', body, re.S):
        note = text_of(m.group(1))
        where = ''
        for pos, h in heads:
            if pos < m.start():
                where = h
        key = (where, note)
        if key in seen:
            continue
        seen.add(key)
        conf.setdefault(p, []).append(key)
    for m in re.finditer(r'<div class="shot"[^>]*aria-label="([^"]*)"[^>]*>.*?<code>([^<]*)</code>', body, re.S):
        shots.setdefault(p, []).append((html.unescape(m.group(1)).replace('Photo to come: ', '').replace('Photo coming soon: ', ''), m.group(2)))
    for s in re.findall(r'(?:src|href|data-model|poster)="([^"#?]+\.(?:jpg|jpeg|png|webp|svg|mp4|stl|gif|csv|pdf))"', t):
        s = html.unescape(s)
        if not s.startswith(('http', 'mailto')) and not os.path.exists(__import__('urllib.parse').parse.unquote(s)):
            missing.setdefault(p, set()).add(s)

for f in sorted(glob.glob('images/**/*.*', recursive=True)):
    sz = img_size(f)
    if sz and max(sz) < 1000 and not f.endswith('logo.png'):
        small_imgs[f] = sz

public = [p for p in pages if p not in noindex]
thin = sorted([(words[p], p) for p in public if words[p] < 300 and p not in ('site-map.html',)])
n_conf = sum(len(v) for v in conf.values())
n_shots = sum(len(v) for v in shots.values())
n_missing = sum(len(v) for v in missing.values())

# ---------------------------------------------------------------- the hand-written groups
G = collections.OrderedDict()
G['1. Quick wins (an hour or less each)'] = [
    'Answer the orange notes on the beginner page and the install page first: they are the pages new people land on. `install-firmware-and-app.html` still needs the Android and iPhone app links.',
    'Add the 30-LED warning to the web flasher page, next to the Connect button: "Never plug the ESP32 into a computer with more than 30 LEDs connected." `web-flasher.html` (the flasher is its own piece of work, so it wasn\'t changed).',
    'Decide whether to add `Disallow: /seo-site/` to `robots.txt` while the test copy sits in /seo-site/ on the server (stops Google crawling the test copy).',
    'The top menu wraps to two rows on laptop screens since "Start here" was added. Pick one: leave it, shorten a label (e.g. "Now & next" to "News"), or drop "Start here" from the menu (it\'s also a button on the home page). Every page.',
    'Decide the badges: "New website coming soon", "Ready" / "In development" on prop pages. `index.html`, prop pages.',
    'Footer: decide whether the GitHub link stays (it can look complicated to beginners). Every page.',
    'Flame torch: say what it\'s used for in the dragon build (melting the lead for the weights?) or remove it. `build-led-dragon-staff.html`.',
    'Check the licence wording everywhere matches: free to build and perform (including paid shows); ask first only to build props to sell. Footer, `about.html`, GitHub README/LICENSE.',
]
G['2. Photos and videos to take'] = [
    'Home page hero: a big, sharp lights-on photo (at least 1600 px wide). `images/hero-led-hoop.jpg` is small. `index.html`.',
    'Beginner page: a real photo of an ESP32-S3 mini wired to an APA102 strip (box is ready: `images/esp32-s3-mini-apa102-wired-photo.jpg`), and one of the arrows on a real strip. `build-your-first-led-prop.html`.',
    'For every prop page: lights-off photo, lights-on photo, long-exposure light trail, a POV picture in the air, and one in someone\'s hand. Props with no proper photo yet: levi wand, sword, laser poi, laser hoop (and contact poi, rope dart, handles, grenades, fans only have one small photo each).',
    'Dragon staff video showing one picture across all three spokes: the headline video for the site. `led-dragon-staff.html`.',
    'A 30 to 60 second demo video per prop (YouTube, keyword title), to embed on each prop page and in the gallery.',
    'App walkthrough video, and a "put your own photo on the prop" video. `led-prop-app.html`.',
    'Build photos for every step of the dragon staff guide (the grey "Photo to come" boxes list each shot and its file name). `build-led-dragon-staff.html`. Same for the other build guides once they\'re checked.',
    'Screenshots for the install page: web flasher connect, installing, the app finding a prop, Wi-Fi update. `install-firmware-and-app.html`.',
    'Ask the Facebook group for gallery photos and videos (with permission). `led-prop-gallery.html`.',
    'Share image (1200 x 630) for Facebook/WhatsApp previews, ideally one per prop page.',
]
G['3. Info only you know'] = [
    'App store links: Google Play (or APK) and the App Store (or TestFlight). `install-firmware-and-app.html`, `led-prop-app.html`.',
    'What the LEDs show the very first time after flashing ("they just flash": which colour, how many times?). `build-your-first-led-prop.html`.',
    'Spec table for each prop: LED count, length or size, weight, battery, run time, charge time. Every prop page.',
    'Battery details: cell type and size (e.g. 18650), capacity, how charging works on a strip build without the custom board. `led-prop-battery-and-power.html`.',
    'Wiring: battery voltage and whether the LEDs run straight from the cell; wire size. `wire-apa102-hd107-leds-to-esp32.html`.',
    'Balancing: which weights you use and how close the spokes need to be. `balance-a-spinning-led-prop.html`.',
    'Dragon staff parts: what each printed part holds, how many of each to print, and print settings (material, layer height, infill, walls, supports). `led-dragon-staff-3d-model.html`, the 4 part pages, `download-3d-print-files.html`.',
    'Is the battery cap the same as the Lid part, or a separate part? `build-led-dragon-staff.html`.',
    'Dragon build: hours per step, how many of each part, the tools list check (M3/M4 taps and drills, lead, safety glasses). `build-led-dragon-staff.html`.',
    'Which USB chip the recommended boards use (CP210x or CH340), so the driver advice is right. `build-your-first-led-prop.html`, `esp32-serial-monitor.html`.',
]
G['4. Text to write or check'] = [
    'Check all 12 draft build guides. They are best guesses: parts, LED counts, steps, skill level and time all need your eye. Each starts with "Draft: best guesses, P to check". Files: `build-*.html` (made by `tools/prop_guides.py`).',
    'Thin pages (under 300 words) need more text: what it is, specs, how it\'s made, what it does in the app. See the list below.',
    'FAQ page: battery life, how tough the props are, what pictures work, GIFs, which phones, what POV is, how to film LED props.',
    '"Which prop is right for me?" page (comparing sizes and skill levels).',
    '"How to film LED props" guide (shutter 1/25 to 1/30 s, low ISO, LEDs at 12 to 25 %, dark background).',
    'A short news post for each firmware release (the "Now & next" page could hold these). `now-and-next.html`.',
    'Soldering basics and lithium battery safety page (the beginner page covers the basics; batteries need their own).',
    'Common mistakes box on each build guide (LED direction, data/clock swapped, battery polarity).',
]
G['5. 3D print files'] = [
    'Dragon staff 4-spoke version: export the files into `led-props-stl/pixel-dragon-staff/4-spoke/` and the site can show them like the 3-spoke.',
    'The Switch / USB cover part left the folder earlier: put it back if it\'s still a part, and its page will come back on the next build.',
    'Rename "spoke bolt cutter 20m,m.stl" to a tidy name if you like (the page shows it as "Spoke bolt cutter (20 mm)"), and confirm what it is (a guide for cutting the spoke bolts to 20 mm?).',
    'STL files for every other prop (hoop, poi, contact poi, fans, grenades, handles, sword, rope dart, levi wand, laser props), in `led-props-stl/<prop>/`.',
    'Pick STL or 3MF for downloads. `download-3d-print-files.html`.',
    'Optional later: an exploded / assembly animation of the dragon parts (only if you want it).',
]
G['6. App, firmware and web flasher'] = [
    'ESP32-S3 build for the web flasher (you said it\'s coming shortly), so the beginner page\'s ESP32-S3 mini works end to end. `web-flasher.html`.',
    'Test the serial monitor with a real ESP32 (Chrome or Edge on a computer): connect, restart board, copy, save. `esp32-serial-monitor.html`.',
    'App permissions list (Bluetooth, location, photos) for the app page and store listings. `led-prop-app.html`.',
    'Download links for firmware files and a user guide PDF, and a changelog per release. `esp32-led-prop-firmware.html`.',
    'Flutter web version of the app stalls on the second page (from the old to-do).',
]
G['7. Before going live'] = [
    'Read every page on a phone and on a PC (nothing has been checked on a real phone yet).',
    'Copy `seo-site` over `seo-site-live`, including the `js/` folder (3D viewer, 2.1 MB) and `led-props-stl/` (3D files). Don\'t upload `gallery/admin` data or `stats/`.',
    'Keep a backup of the old live site first.',
    'Check the site opens on https://www.pixelprops.co.uk/ (with https and www).',
    'Gallery uploads need PHP with SQLite on the server; check before relying on it. `led-prop-gallery.html`.',
    'Keep ledhoop.co.uk running for OTA updates even though the site no longer mentions it.',
    'Google Search Console: add the site, submit `sitemap.xml` (48 pages), request indexing.',
    'Re-run the SEO audit about a month after going live.',
]
G['8. Later ideas'] = [
    'Kits, boards and spares pages (friendly "ask in the group", not a shop).',
    'Downloadable POV picture packs per prop and LED count; community pattern gallery.',
    'Testimonials from the Facebook group (with permission).',
    'VideoObject schema once videos are uploaded (needs upload dates).',
    'Separate stick poi pages: 36 px, 72 px (5050), 128HD; and a contact poi page split from the props page if wanted.',
    'Privacy and terms pages if anything is ever sold.',
]

# ---------------------------------------------------------------- write it
o = []
w = o.append
w('# Pixel Props website: full to-do list\n')
w(f'Made {TODAY} by scanning every page in `seo-site` (`python ../tools/make_site_todo.py` from `seo-site` makes a fresh copy).\n')
w('Tick items with `[x]` as you go. Page names are the files in `seo-site`.\n')
w('## Summary\n')
w(f'- {len(pages)} pages in `seo-site` ({len(public)} open to Google, {len(noindex)} hidden).')
w(f'- {n_conf} orange "P to confirm" notes on {len(conf)} pages (listed by page at the bottom).')
w(f'- {n_shots} "Photo to come" boxes on {len(shots)} pages.')
w(f'- {len(thin)} public pages under 300 words.')
w(f'- {n_missing} files linked from pages that are not in the folder.')
w(f'- {len(small_imgs)} photos under 1000 px wide that would look better bigger.')
for g, items in G.items():
    w(f'- {g}: {len(items)} items')
w('')
for g, items in G.items():
    w(f'## {g}\n')
    for it in items:
        w(f'- [ ] {it}')
    if g.startswith('2.'):
        if small_imgs:
            w('\nSmall photos to replace with bigger ones:\n')
            for f, (a, b) in small_imgs.items():
                w(f'- [ ] `{f}` is {a} x {b} px')
    if g.startswith('4.') and thin:
        w('\nThin pages (word count):\n')
        for n, p in thin:
            w(f'- [ ] `{p}`: {n} words')
    if g.startswith('7.') and missing:
        w('\nFiles linked from pages but missing from the folder:\n')
        for p, fs in missing.items():
            for f in sorted(fs):
                w(f'- [ ] `{p}` links to `{f}`')
    w('')

w('## Every photo box, by page\n')
w('Each grey box on the site says what photo goes there and the file name to save it as. Save the photo with that name in `seo-site` and the box can be swapped for it.\n')
for p, items in shots.items():
    w(f'### `{p}` ({len(items)})\n')
    for what, f in items:
        w(f'- [ ] {what} → `{f}`')
    w('')

w('## Every orange "P to confirm" note, by page\n')
w('Grouped by the heading they sit under. The 12 draft build guides repeat many of the same questions; answering the dragon staff ones first will settle a lot of the others.\n')
for p, items in conf.items():
    w(f'### `{p}` ({len(items)})\n')
    for where, note in items:
        note = note.strip('[]').replace('P to confirm: ', '')
        w(f'- [ ] {("**" + where + "**: ") if where else ""}{note}')
    w('')

w('## Pulled in from the older lists\n')
w('Still-open items from `WEBSITE-TODO.md`, `TODO.md` and `MEDIA-AND-CONTENT-WISHLIST.md` are folded into the groups above (photos and videos, FAQ, spec tables, filming guide, kits/boards/spares, go-live steps, Search Console, Flutter web). Those files are unchanged; items already done since (start here page, web flasher, install page, gallery page, build guides, site map) are left out here.\n')

io.open(OUT, 'w', encoding='utf-8').write('\n'.join(o) + '\n')
print('wrote', OUT, '| notes', n_conf, '| photo boxes', n_shots, '| thin', len(thin), '| missing', n_missing, '| small images', len(small_imgs))
