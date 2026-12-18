# Pixel Props website – to-do

Working copy: `seo-site/` (the SEO version of the site). Tone for every page: friendly and helpful, "we want to help you", not a sales pitch. No "first", "only" or "best" claims.

Items marked **(P)** need information, photos or a decision from Phil.

## 1. Before uploading seo-site

- [ ] Test the new `.htaccess` redirects on the host (http→https, non-www→www, old page names→new) and check they don't loop with any redirect the host already does
- [ ] Check every page on a phone (mobile layout)
- [ ] Check the remaining pages by eye in a browser
- [ ] **(P)** Keep or remove the "New website coming soon" badge
- [ ] **(P)** Write the Laser Hoop text
- [ ] **(P)** Set Levi Wand and Laser Poi badges to Ready or Prototype
- [ ] Upload seo-site
- [ ] Set up Google Search Console and Bing Webmaster Tools, verify the domain and submit `sitemap.xml`
- [ ] Request indexing of the home page and dragon staff page in Search Console

## 2. Prop pages

Each prop gets its own page: photos, spec table, embedded video, keyword alt text, Product schema.

Done in seo-site: `led-dragon-staff.html`, `led-pixel-poi.html`, `led-hoop.html`, `led-pixel-fans.html`

- [ ] HD dragon staff page (1,200+ LEDs): specs, photos, video when ready. **Part done:** "Coming soon" section on `led-dragon-staff.html`, teasers on the home and now-and-next pages
- [ ] Poi grenades page (`led-poi-grenades.html`)
- [ ] Stick poi page: 36px, 72px (5050 LEDs), 128HD
- [ ] LED fans page: expand (currently about 190 words)
- [ ] Levi wand page (`led-levi-wand.html`)
- [ ] Pixel handles page (`led-pixel-handles.html`)
- [ ] Pixel sword page (`led-pixel-sword.html`)
- [ ] Spec table on every prop page
- [ ] **(P)** Specs for each prop: LED count and type, length, weight, battery, run time, charge time, status, what's in the box

## 3. Shop: kits, boards and spares

- [ ] **(P)** Choose how to take payment: shop platform, PayPal/Stripe buttons, or orders by email
- [ ] **(P)** Product list with prices: kits, boards (main ESP32 board, dragon staff spoke board), spares
- [ ] Shop page, plus a page per kit and board, with Product schema (price and stock)
- [ ] Delivery page: UK, EU and worldwide rates (check Royal Mail rules for lithium batteries)
- [ ] Returns and warranty page (UK online buyers get 14 days to cancel)
- [ ] Privacy policy and terms of sale
- [ ] Product photos for every kit, board and spare

## 4. Build, install and download pages

All written for beginners: plain words, one step per photo, a "what you need" box at the top.

- [ ] Build guide for each prop: hoop, stick poi 36/72/128HD, contact poi, dragon staff, fans, grenades, handles, sword, rope dart, levi wand. Cover both the custom board and off-the-shelf parts
  - [x] Dragon staff guide built in seo-site (16 Dec 2026): `build-led-dragon-staff.html`, wiring diagram `diagrams/led-dragon-staff-wiring.svg`, parts list `bom/led-dragon-staff-bom.csv`. Parts and steps, flash first, "Done?" ticks with progress bar
  - [ ] Dragon staff guide: fill in the orange [P to confirm] notes (battery, tube, print settings, second-end wiring, shops, costs, times)
  - [ ] Dragon staff guide: take the photos (file names are shown in each photo box)
  - [ ] Next guides: copy `build-template.html` (see `BUILD-GUIDE-TEMPLATE.md`)
- [ ] BOM (bill of materials) for each prop: part, quantity, where to buy, rough cost, downloadable CSV
- [ ] Simple illustrated wiring diagram for each prop: clear picture of each chip, switch, battery and LED strip, colour-coded wires
- [ ] Firmware install page: first flash over USB, then Wi-Fi (OTA) updates
- [ ] App install page: Android and iPhone, first connection, troubleshooting
- [ ] Support ESP32-S3 boards as well as the original ESP32 (only these two: the firmware needs Bluetooth and two cores). **Part done:** the web flasher (`web-flasher.html`) works on the original ESP32 (tested 16 Dec 2026 on a 4MB board). For now it stops on an S3 board with "This board is an ESP32-S3"
  - [ ] **(P)** Choose the S3 LED pins: GPIO 23 and 25 don't exist on the S3 and GPIO 27 is used by the flash on most S3 modules, so LED outputs 2 and 3 need new pins
  - [ ] **(P)** Agree one Wi-Fi update file per chip on the server (e.g. `pixel_props_s3.bin`), with the updater checking the chip type before it writes. ESP32 props keep `pixel_props.bin`
  - [ ] S3 builds of the updater and the firmware, with their own `sdkconfig.defaults` (the `BTDM_*` Bluetooth settings are ESP32-only)
  - [ ] Web flasher: pick the files by chip (the S3 bootloader goes at 0x0, not 0x1000)
  - [ ] Website remembers which board was flashed (ESP32 or S3) and then shows the matching instructions and pins on the install and build pages
- [ ] Downloads page: app store links, firmware releases with notes, 3D print files, PCB files, user guide PDF
- [ ] **(P)** Parts lists, wiring, print files and photos for each build

## 5. Photos and videos

Shoot every prop the same way. Name files with keywords, e.g. `led-dragon-staff-long-exposure.jpg`.

Per prop:
- [ ] Unlit product photo on a plain dark background (whole prop + close-up)
- [ ] 2–3 lit long-exposure spinning photos
- [ ] POV picture-in-the-air photo
- [ ] In-hand or performer photo (shows size)
- [ ] Detail shots: switch, charging port, battery, tether, 3D printed parts, boards
- [ ] "What's in the box" flat-lay (for shop items)
- [ ] 30–60 s demo video, filmed in the dark, landscape

Headline videos:
- [ ] Dragon staff: one picture across all three spokes
- [ ] Dragon staff playing an animated GIF
- [ ] Same picture on hoop, poi and dragon staff
- [ ] App walkthrough: find prop, send pattern, image editor, sequences
- [ ] Put your own photo on a prop
- [ ] Several props linked together
- [ ] Wi-Fi firmware update
- [ ] Build videos / time-lapses for each prop
- [ ] Vertical cuts for YouTube Shorts, Instagram, TikTok
- [ ] Workshop and maker photos
- [ ] **(P)** Performer photos or videos from the Facebook group (with permission)

Filming settings: shutter 1/25–1/30 s, low ISO, LEDs at 12–25% brightness, dark background, auto-exposure off, 60 fps for spinning shots.

## 6. Other content

- [ ] Getting started / FAQ page
- [ ] "Why Pixel Props" section: phone app for every prop, Wi-Fi updates, one picture across the dragon staff spokes, open source
- [ ] "Which prop or poi size is right for me?" guide
- [ ] Batteries and safety page (charging, storage, travelling with lithium batteries)
- [ ] Free pattern and image pack download
- [ ] Gallery and quotes from Facebook group members (with permission)
- [ ] "How to film LED props" guide
- [ ] Turn the progress page into a post per firmware/app release
- [ ] Embed videos on every prop page, with VideoObject schema (needs upload dates)
- [ ] SoftwareApplication schema on the app page

## 7. Gallery: photo and video uploads

A community gallery of people spinning Pixel Props, with a simple way for anyone to send in their photos and videos.

- [x] Built in seo-site (16 Dec 2026): `led-prop-gallery.html`, `gallery/` (upload + admin), `media/gallery/`. Set-up steps in `GALLERY-SETUP.md`. **Still to do:** set it up and test it on the host
- [ ] Gallery page (`led-prop-gallery.html`): photo and video grid, filter by prop and by photo/video, credit under each one, keyword alt text
- [ ] Videos play in the gallery: YouTube/Vimeo embeds that only load when clicked (keeps the page fast), and uploaded clips in a simple video player with a poster image
- [ ] Upload form: name or nickname, which prop, short caption, then a photo, a short video file, or a video link (YouTube, Instagram, TikTok, Facebook), and a tick box: "I made this and I'm happy for it to go on the Pixel Props site"
- [ ] Direct video uploads (agreed): MP4/MOV/WebM only, short clips (e.g. up to 60 s / 100 MB), raise the host's upload size limit (`upload_max_filesize`, `post_max_size`) and check disk space. Video links also accepted
- [ ] Make a poster image for each uploaded video (needs ffmpeg on the host, or ask for a still photo with the upload); optionally shrink large videos
- [ ] Uploads go into a waiting folder, never straight onto the site. A password-protected admin page (like `stats/`) to approve or delete each one
- [ ] Safety on uploads: photos JPG/PNG/WebP only (e.g. 10 MB), videos MP4/MOV/WebM only, check the file really is what it says, rename every file, strip location (EXIF/GPS) data from photos, resize photos for the web, block running scripts in the upload folder
- [ ] Spam protection: hidden honeypot field and a limit on uploads per hour (no CAPTCHA needed to start)
- [ ] Email Phil when a new photo or video is waiting
- [ ] Privacy note on the form: what is kept, how to ask for a photo or video to be removed
- [ ] Add the gallery to the menu or footer, and to `sitemap.xml`
- [ ] **(P)** Seed the gallery with 10–20 photos and a few videos from the Facebook group and YouTube channel (with permission)
- [ ] VideoObject schema for gallery videos (name, thumbnail, upload date)
- [ ] Later: "photo/video of the month" post

## 8. More ideas (all agreed)

- [ ] Online POV image converter: upload a picture, preview it on 36, 72 and 128 LEDs, and download a file the right size for the prop
- [x] Write the Pixel Props web flasher (USB, from the browser), nothing to install. Built: web-flasher.html, linked from the install page and build guides. Still to do: test it on a real board. The build guides already have a "Open the web flasher" button waiting for the link
- [ ] Compatibility chart: which firmware and app versions work with which props and boards
- [ ] "Register interest" form for kits and boards (no payment, just let people know when they are ready)
- [ ] Help / contact form that shows the troubleshooting tips first, then lets people send a message
- [ ] Repairs and spares page: what can be fixed, how to send a prop in, spare parts
- [ ] How to contribute page: code, patterns, testing, translations, photos, build guides
- [ ] Printable quick-start card for each prop (charge, switch on, connect the app, change pattern)

- [ ] POV preview in the browser: pick or upload a picture and see how it will look spinning on a hoop, poi or dragon staff (fun, shareable, good for search)
- [ ] Community pattern and picture library: upload, browse and download patterns for each prop and LED count, and later download straight into the app
- [ ] "Made with Pixel Props" builds: people share their own builds with photos, parts and notes
- [ ] Battery and run-time calculator: LED count + battery size → rough run time and charge time
- [ ] Beginner glossary: POV, APA102, ESP32, OTA, BOM, flow arts terms, linked from the build guides
- [ ] Printable build checklist for each prop (PDF)
- [ ] Help and questions: link to GitHub Discussions (or a simple forum) so answers stay findable, plus a "report a problem" form that opens a GitHub issue
- [ ] Email updates: optional sign-up for new firmware/app releases and build guides (no spam)
- [ ] Events and meetups page: workshops, jams and shows where Pixel Props are spun
- [ ] Opt-in map of builders and spinners (rough area only) so people can find others nearby
- [ ] Thanks / contributors page: testers, code helpers, pattern makers, photographers
- [ ] Site search once there are lots of build pages
- [ ] Accessibility check: contrast, keyboard use, captions on videos
- [ ] Later: other languages for the main pages

## 9. Ongoing

- [ ] Retitle YouTube videos with keywords (e.g. "LED dragon staff – one picture across all three spokes") and link to the site
- [ ] Put keywords in the App Store and Google Play titles/descriptions, with a link to the site
- [ ] Link the site from the GitHub README, the Facebook group and ledhoop.co.uk
- [ ] Share build logs on r/poi, r/flowarts, r/esp32, Home of Poi forums, Hackaday.io, Instructables
- [ ] Check Search Console monthly for which keywords bring impressions

## Reference

- SEO plan: https://claude.ai/artifact/RCJgAFKmiQgAH7rnJSNB1L
- Competitor review: https://claude.ai/artifact/Y1yiKgTAzBje1E4Ah8Saa2
- claude-seo audit report: `C:\esp\seo-audits\www.pixelprops.co.uk-audit\`

## Home page picture

- [ ] Replace the home page picture: save the new photo as `seo-site/images/hero-led-hoop.jpg` (same name, so nothing else changes). Landscape, at least 1600 px wide, then update `width`/`height` on its `<img>` in index.html to the new size. The current one is the 500 px LED hoop photo.

## Pages showing "coming soon"

- [ ] Dragon staff build guide: the live page (build-led-dragon-staff.html) says "coming soon". The full guide is in `drafts/build-led-dragon-staff.html`. When it is finished: set it to True in `READY` at the top of the guide section in `tools/build_guide.py`, run the script from seo-site, add the page back to sitemap.xml, and change the "Build guide: coming soon" button and text on led-dragon-staff.html.
