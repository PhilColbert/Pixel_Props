# Pixel Props website: full to-do list

Made 18 December 2026 by scanning every page in `seo-site` (`python ../tools/make_site_todo.py` from `seo-site` makes a fresh copy).

Tick items with `[x]` as you go. Page names are the files in `seo-site`.

## Summary

- 49 pages in `seo-site` (48 open to Google, 1 hidden).
- 545 orange "P to confirm" notes on 23 pages (listed by page at the bottom).
- 414 "Photo to come" boxes on 19 pages.
- 14 public pages under 300 words.
- 0 files linked from pages that are not in the folder.
- 7 photos under 1000 px wide that would look better bigger.
- 1. Quick wins (an hour or less each): 8 items
- 2. Photos and videos to take: 10 items
- 3. Info only you know: 10 items
- 4. Text to write or check: 8 items
- 5. 3D print files: 6 items
- 6. App, firmware and web flasher: 5 items
- 7. Before going live: 8 items
- 8. Later ideas: 6 items

## 1. Quick wins (an hour or less each)

- [ ] Answer the orange notes on the beginner page and the install page first: they are the pages new people land on. `install-firmware-and-app.html` still needs the Android and iPhone app links.
- [ ] Add the 30-LED warning to the web flasher page, next to the Connect button: "Never plug the ESP32 into a computer with more than 30 LEDs connected." `web-flasher.html` (the flasher is its own piece of work, so it wasn't changed).
- [ ] Decide whether to add `Disallow: /seo-site/` to `robots.txt` while the test copy sits in /seo-site/ on the server (stops Google crawling the test copy).
- [ ] The top menu wraps to two rows on laptop screens since "Start here" was added. Pick one: leave it, shorten a label (e.g. "Now & next" to "News"), or drop "Start here" from the menu (it's also a button on the home page). Every page.
- [ ] Decide the badges: "New website coming soon", "Ready" / "In development" on prop pages. `index.html`, prop pages.
- [ ] Footer: decide whether the GitHub link stays (it can look complicated to beginners). Every page.
- [ ] Flame torch: say what it's used for in the dragon build (melting the lead for the weights?) or remove it. `build-led-dragon-staff.html`.
- [ ] Check the licence wording everywhere matches: free to build and perform (including paid shows); ask first only to build props to sell. Footer, `about.html`, GitHub README/LICENSE.

## 2. Photos and videos to take

- [ ] Home page hero: a big, sharp lights-on photo (at least 1600 px wide). `images/hero-led-hoop.jpg` is small. `index.html`.
- [ ] Beginner page: a real photo of an ESP32-S3 mini wired to an APA102 strip (box is ready: `images/esp32-s3-mini-apa102-wired-photo.jpg`), and one of the arrows on a real strip. `build-your-first-led-prop.html`.
- [ ] For every prop page: lights-off photo, lights-on photo, long-exposure light trail, a POV picture in the air, and one in someone's hand. Props with no proper photo yet: levi wand, sword, laser poi, laser hoop (and contact poi, rope dart, handles, grenades, fans only have one small photo each).
- [ ] Dragon staff video showing one picture across all three spokes: the headline video for the site. `led-dragon-staff.html`.
- [ ] A 30 to 60 second demo video per prop (YouTube, keyword title), to embed on each prop page and in the gallery.
- [ ] App walkthrough video, and a "put your own photo on the prop" video. `led-prop-app.html`.
- [ ] Build photos for every step of the dragon staff guide (the grey "Photo to come" boxes list each shot and its file name). `build-led-dragon-staff.html`. Same for the other build guides once they're checked.
- [ ] Screenshots for the install page: web flasher connect, installing, the app finding a prop, Wi-Fi update. `install-firmware-and-app.html`.
- [ ] Ask the Facebook group for gallery photos and videos (with permission). `led-prop-gallery.html`.
- [ ] Share image (1200 x 630) for Facebook/WhatsApp previews, ideally one per prop page.

Small photos to replace with bigger ones:

- [ ] `images\custom-pcb-charger-2022.jpg` is 483 x 600 px
- [ ] `images\custom-pcb-first-2022.jpg` is 483 x 600 px
- [ ] `images\dragon-staff.jpg` is 544 x 726 px
- [ ] `images\hero-led-hoop.jpg` is 500 x 333 px
- [ ] `images\led-hoop.jpg` is 500 x 333 px
- [ ] `images\pixel-fans.jpg` is 958 x 718 px
- [ ] `images\pixel-handles.jpg` is 894 x 670 px

## 3. Info only you know

- [ ] App store links: Google Play (or APK) and the App Store (or TestFlight). `install-firmware-and-app.html`, `led-prop-app.html`.
- [ ] What the LEDs show the very first time after flashing ("they just flash": which colour, how many times?). `build-your-first-led-prop.html`.
- [ ] Spec table for each prop: LED count, length or size, weight, battery, run time, charge time. Every prop page.
- [ ] Battery details: cell type and size (e.g. 18650), capacity, how charging works on a strip build without the custom board. `led-prop-battery-and-power.html`.
- [ ] Wiring: battery voltage and whether the LEDs run straight from the cell; wire size. `wire-apa102-hd107-leds-to-esp32.html`.
- [ ] Balancing: which weights you use and how close the spokes need to be. `balance-a-spinning-led-prop.html`.
- [ ] Dragon staff parts: what each printed part holds, how many of each to print, and print settings (material, layer height, infill, walls, supports). `led-dragon-staff-3d-model.html`, the 4 part pages, `download-3d-print-files.html`.
- [ ] Is the battery cap the same as the Lid part, or a separate part? `build-led-dragon-staff.html`.
- [ ] Dragon build: hours per step, how many of each part, the tools list check (M3/M4 taps and drills, lead, safety glasses). `build-led-dragon-staff.html`.
- [ ] Which USB chip the recommended boards use (CP210x or CH340), so the driver advice is right. `build-your-first-led-prop.html`, `esp32-serial-monitor.html`.

## 4. Text to write or check

- [ ] Check all 12 draft build guides. They are best guesses: parts, LED counts, steps, skill level and time all need your eye. Each starts with "Draft: best guesses, P to check". Files: `build-*.html` (made by `tools/prop_guides.py`).
- [ ] Thin pages (under 300 words) need more text: what it is, specs, how it's made, what it does in the app. See the list below.
- [ ] FAQ page: battery life, how tough the props are, what pictures work, GIFs, which phones, what POV is, how to film LED props.
- [ ] "Which prop is right for me?" page (comparing sizes and skill levels).
- [ ] "How to film LED props" guide (shutter 1/25 to 1/30 s, low ISO, LEDs at 12 to 25 %, dark background).
- [ ] A short news post for each firmware release (the "Now & next" page could hold these). `now-and-next.html`.
- [ ] Soldering basics and lithium battery safety page (the beginner page covers the basics; batteries need their own).
- [ ] Common mistakes box on each build guide (LED direction, data/clock swapped, battery polarity).

Thin pages (word count):

- [ ] `led-pixel-prop-videos.html`: 130 words
- [ ] `laser-poi.html`: 181 words
- [ ] `laser-hoop.html`: 185 words
- [ ] `led-levi-wand.html`: 190 words
- [ ] `led-pixel-handles.html`: 195 words
- [ ] `led-contact-poi.html`: 199 words
- [ ] `led-pixel-rope-dart.html`: 202 words
- [ ] `led-pixel-grenades.html`: 206 words
- [ ] `led-pixel-sword.html`: 206 words
- [ ] `led-dragon-staff-part-lid.html`: 214 words
- [ ] `led-dragon-staff-part-pebble-hub.html`: 227 words
- [ ] `led-dragon-staff-part-spoke-bolt-cutter.html`: 235 words
- [ ] `led-pixel-fans.html`: 238 words
- [ ] `led-dragon-staff-part-end-cap.html`: 240 words

## 5. 3D print files

- [ ] Dragon staff 4-spoke version: export the files into `led-props-stl/pixel-dragon-staff/4-spoke/` and the site can show them like the 3-spoke.
- [ ] The Switch / USB cover part left the folder earlier: put it back if it's still a part, and its page will come back on the next build.
- [ ] Rename "spoke bolt cutter 20m,m.stl" to a tidy name if you like (the page shows it as "Spoke bolt cutter (20 mm)"), and confirm what it is (a guide for cutting the spoke bolts to 20 mm?).
- [ ] STL files for every other prop (hoop, poi, contact poi, fans, grenades, handles, sword, rope dart, levi wand, laser props), in `led-props-stl/<prop>/`.
- [ ] Pick STL or 3MF for downloads. `download-3d-print-files.html`.
- [ ] Optional later: an exploded / assembly animation of the dragon parts (only if you want it).

## 6. App, firmware and web flasher

- [ ] ESP32-S3 build for the web flasher (you said it's coming shortly), so the beginner page's ESP32-S3 mini works end to end. `web-flasher.html`.
- [ ] Test the serial monitor with a real ESP32 (Chrome or Edge on a computer): connect, restart board, copy, save. `esp32-serial-monitor.html`.
- [ ] App permissions list (Bluetooth, location, photos) for the app page and store listings. `led-prop-app.html`.
- [ ] Download links for firmware files and a user guide PDF, and a changelog per release. `esp32-led-prop-firmware.html`.
- [ ] Flutter web version of the app stalls on the second page (from the old to-do).

## 7. Before going live

- [ ] Read every page on a phone and on a PC (nothing has been checked on a real phone yet).
- [ ] Copy `seo-site` over `seo-site-live`, including the `js/` folder (3D viewer, 2.1 MB) and `led-props-stl/` (3D files). Don't upload `gallery/admin` data or `stats/`.
- [ ] Keep a backup of the old live site first.
- [ ] Check the site opens on https://www.pixelprops.co.uk/ (with https and www).
- [ ] Gallery uploads need PHP with SQLite on the server; check before relying on it. `led-prop-gallery.html`.
- [ ] Keep ledhoop.co.uk running for OTA updates even though the site no longer mentions it.
- [ ] Google Search Console: add the site, submit `sitemap.xml` (48 pages), request indexing.
- [ ] Re-run the SEO audit about a month after going live.

## 8. Later ideas

- [ ] Kits, boards and spares pages (friendly "ask in the group", not a shop).
- [ ] Downloadable POV picture packs per prop and LED count; community pattern gallery.
- [ ] Testimonials from the Facebook group (with permission).
- [ ] VideoObject schema once videos are uploaded (needs upload dates).
- [ ] Separate stick poi pages: 36 px, 72 px (5050), 128HD; and a contact poi page split from the props page if wanted.
- [ ] Privacy and terms pages if anything is ever sold.

## Every photo box, by page

Each grey box on the site says what photo goes there and the file name to save it as. Save the photo with that name in `seo-site` and the box can be swapped for it.

### `balance-a-spinning-led-prop.html` (4)

- [ ] An unbalanced prop wobbling as it spins → `images/build/balance-wobble.jpg`
- [ ] A spoke on a small digital scale → `images/build/balance-scale.jpg`
- [ ] Spokes evenly spaced around a hub → `images/build/balance-spacing.jpg`
- [ ] A slow-motion phone video of a prop spinning → `images/build/balance-slow-motion.jpg`

### `build-laser-hoop.html` (28)

- [ ] The finished laser hoop → `images/build/laser-hoop-finished.jpg`
- [ ] Hands soldering a wire onto an LED strip pad → `images/build/skills-soldering.jpg`
- [ ] The parts laid out on the bench → `images/build/laser-hoop-parts-laid-out.jpg`
- [ ] The stages of the build → `images/build/laser-hoop-overview.jpg`
- [ ] All the prop materials together → `images/build/parts/laser-hoop-materials.jpg`
- [ ] All the electronics together → `images/build/parts/laser-hoop-electronics.jpg`
- [ ] The tools laid out → `images/build/tools/tools-together.jpg`
- [ ] Soldering iron, solder and flux → `images/build/tools/soldering-iron.jpg`
- [ ] Wire strippers → `images/build/tools/wire-strippers.jpg`
- [ ] Side cutters → `images/build/tools/side-cutters.jpg`
- [ ] Multimeter → `images/build/tools/multimeter.jpg`
- [ ] Heat gun or lighter for heat shrink → `images/build/tools/heat-gun.jpg`
- [ ] USB data cable and a computer → `images/build/tools/usb-cable-computer.jpg`
- [ ] Phone with the Pixel Props app → `images/build/tools/phone-app.jpg`
- [ ] 3D printer (or printed parts from the group) → `images/build/tools/3d-printer.jpg`
- [ ] Screenshot: the downloads → `images/build/downloads-page.png`
- [ ] The bare ESP32 board plugged into a laptop by USB → `images/build/flash-01-usb.jpg`
- [ ] Screenshot: the web flasher installing → `images/build/pixel-props-web-flasher.png`
- [ ] Screenshot: the board in the app → `images/build/flash-02-app.png`
- [ ] [P to confirm: photo: cut the tubing] → `images/build/laser-hoop-cut-the-tubing.jpg`
- [ ] [P to confirm: photo: fit the lasers] → `images/build/laser-hoop-fit-the-lasers.jpg`
- [ ] [P to confirm: photo: fit the electronics and battery] → `images/build/laser-hoop-fit-the-electronics-and-battery.jpg`
- [ ] [P to confirm: photo of the wiring] → `images/build/laser-hoop-wiring.jpg`
- [ ] The prop open on the bench, all LEDs lit → `images/build/laser-hoop-test.jpg`
- [ ] [P to confirm: photo] → `images/build/laser-hoop-assembly.jpg`
- [ ] Checking the balance → `images/build/laser-hoop-balance.jpg`
- [ ] The laser hoop showing a pattern → `images/build/laser-hoop-first-light.jpg`
- [ ] Screenshot: Install new prop software → `images/build/app-wifi-update.png`

### `build-laser-poi.html` (28)

- [ ] The finished laser poi → `images/build/laser-poi-finished.jpg`
- [ ] Hands soldering a wire onto an LED strip pad → `images/build/skills-soldering.jpg`
- [ ] The parts laid out on the bench → `images/build/laser-poi-parts-laid-out.jpg`
- [ ] The stages of the build → `images/build/laser-poi-overview.jpg`
- [ ] All the prop materials together → `images/build/parts/laser-poi-materials.jpg`
- [ ] All the electronics together → `images/build/parts/laser-poi-electronics.jpg`
- [ ] The tools laid out → `images/build/tools/tools-together.jpg`
- [ ] Soldering iron, solder and flux → `images/build/tools/soldering-iron.jpg`
- [ ] Wire strippers → `images/build/tools/wire-strippers.jpg`
- [ ] Side cutters → `images/build/tools/side-cutters.jpg`
- [ ] Multimeter → `images/build/tools/multimeter.jpg`
- [ ] Heat gun or lighter for heat shrink → `images/build/tools/heat-gun.jpg`
- [ ] USB data cable and a computer → `images/build/tools/usb-cable-computer.jpg`
- [ ] Phone with the Pixel Props app → `images/build/tools/phone-app.jpg`
- [ ] 3D printer (or printed parts from the group) → `images/build/tools/3d-printer.jpg`
- [ ] Screenshot: the downloads → `images/build/downloads-page.png`
- [ ] The bare ESP32 board plugged into a laptop by USB → `images/build/flash-01-usb.jpg`
- [ ] Screenshot: the web flasher installing → `images/build/pixel-props-web-flasher.png`
- [ ] Screenshot: the board in the app → `images/build/flash-02-app.png`
- [ ] [P to confirm: photo: print the head] → `images/build/laser-poi-print-the-head.jpg`
- [ ] [P to confirm: photo: fit the lasers] → `images/build/laser-poi-fit-the-lasers.jpg`
- [ ] [P to confirm: photo: fit the electronics and battery] → `images/build/laser-poi-fit-the-electronics-and-battery.jpg`
- [ ] [P to confirm: photo of the wiring] → `images/build/laser-poi-wiring.jpg`
- [ ] The prop open on the bench, all LEDs lit → `images/build/laser-poi-test.jpg`
- [ ] [P to confirm: photo] → `images/build/laser-poi-assembly.jpg`
- [ ] Checking the balance → `images/build/laser-poi-balance.jpg`
- [ ] The laser poi showing a pattern → `images/build/laser-poi-first-light.jpg`
- [ ] Screenshot: Install new prop software → `images/build/app-wifi-update.png`

### `build-led-dragon-staff.html` (47)

- [ ] Hands soldering a wire onto an LED strip pad → `images/build/led-dragon-staff-skills-soldering.jpg`
- [ ] The parts laid out on the bench before starting → `images/build/led-dragon-staff-time-parts-laid-out.jpg`
- [ ] The four stages: board, spokes, wiring, finished staff → `images/build/led-dragon-staff-overview.jpg`
- [ ] All the electronics together → `images/build/parts/led-dragon-staff-electronics.jpg`
- [ ] The tools laid out → `images/build/tools/tools-together.jpg`
- [ ] Soldering iron, solder and flux → `images/build/tools/soldering-iron.jpg`
- [ ] Wire strippers → `images/build/tools/wire-strippers.jpg`
- [ ] Side cutters → `images/build/tools/side-cutters.jpg`
- [ ] Multimeter → `images/build/tools/multimeter.jpg`
- [ ] Heat gun or lighter for heat shrink → `images/build/tools/heat-gun.jpg`
- [ ] 3D printer (or printed parts from the group) → `images/build/tools/3d-printer.jpg`
- [ ] USB data cable and a computer → `images/build/tools/usb-cable-computer.jpg`
- [ ] Phone with the Pixel Props app → `images/build/tools/phone-app.jpg`
- [ ] Small digital scale (0.1 g), for balancing the spokes → `images/build/tools/digital-scale.jpg`
- [ ] Drill (a drill press makes it easier) → `images/build/tools/drill.jpg`
- [ ] 2.5 mm drill bit (for M3 threads) → `images/build/tools/drill-bit-2-5mm.jpg`
- [ ] 3.3 mm drill bit (for M4 threads) → `images/build/tools/drill-bit-3-3mm.jpg`
- [ ] M3 tap and M4 tap, with a tap wrench → `images/build/tools/m3-m4-taps.jpg`
- [ ] Disposable gloves, for handling lead → `images/build/tools/gloves.jpg`
- [ ] Safety glasses → `images/build/tools/safety-glasses.jpg`
- [ ] Flame torch → `images/build/tools/flame-torch.jpg`
- [ ] Lead cutter (strong scissors will do) → `images/build/tools/lead-cutter.jpg`
- [ ] Screenshot: the 3D print files download page → `images/build/downloads-page.png`
- [ ] The bare ESP32 board plugged into a laptop by USB → `images/build/led-dragon-staff-flash-01-usb.jpg`
- [ ] Screenshot: the web flasher installing → `images/build/pixel-props-web-flasher.png`
- [ ] Screenshot: the new board in the app's list of props nearby → `images/build/led-dragon-staff-flash-02-app.png`
- [ ] A few finished lead weights next to a spoke tip → `images/build/led-dragon-staff-weights-finished.jpg`
- [ ] Lead being cut into short pieces → `images/build/led-dragon-staff-weights-cut.jpg`
- [ ] Drilling the centre of a lead weight → `images/build/led-dragon-staff-weights-drill.jpg`
- [ ] Tapping an M3 thread into a lead weight with a tap wrench → `images/build/led-dragon-staff-weights-tap.jpg`
- [ ] A lead weight on the digital scale → `images/build/led-dragon-staff-weights-weigh.jpg`
- [ ] The printed staff ends, battery cap and spoke holders laid out → `images/build/led-dragon-staff-step-4-1-printed-parts.jpg`
- [ ] The LED spokes cut and tinned, arrows pointing outwards → `images/build/led-dragon-staff-step-4-2-led-spokes.jpg`
- [ ] An unbalanced staff wobbling as it spins → `images/build/led-dragon-staff-balance-why.jpg`
- [ ] A finished spoke with its end cap on a small digital scale → `images/build/led-dragon-staff-balance-weigh.jpg`
- [ ] Adding a small weight inside a spoke's end cap → `images/build/led-dragon-staff-balance-add-weight.jpg`
- [ ] The spokes evenly spaced around the hub, weights at the same height → `images/build/led-dragon-staff-balance-spacing.jpg`
- [ ] Close-up of a spoke's four hub-end wires → `images/build/led-dragon-staff-step-4-3-spoke-wires.jpg`
- [ ] The MPU9250 board wired to the ESP32 with four wires → `images/build/led-dragon-staff-step-4-4-motion-sensor.jpg`
- [ ] The battery, switch and divider resistors wired up → `images/build/led-dragon-staff-step-4-5-power.jpg`
- [ ] The staff open on the bench, all spokes lit with a test pattern → `images/build/led-dragon-staff-step-5-1-test.jpg`
- [ ] The electronics sliding into the staff tube → `images/build/led-dragon-staff-step-5-2-assembly.jpg`
- [ ] Both staff ends with their spokes fitted, on the scale → `images/build/led-dragon-staff-balance-ends.jpg`
- [ ] Balancing the finished staff on a finger at the centre → `images/build/led-dragon-staff-step-5-3-balance.jpg`
- [ ] The dragon staff spinning, one picture across all its spokes (long exposure) → `images/build/led-dragon-staff-step-5-4-first-spin.jpg`
- [ ] A slow-motion phone video of the staff spinning → `images/build/led-dragon-staff-balance-slow-motion.jpg`
- [ ] Screenshot: Install new prop software in the app → `images/build/led-dragon-staff-step-5-5-wifi-update.png`

### `build-led-hoop.html` (29)

- [ ] The finished pixel hoop → `images/build/led-hoop-finished.jpg`
- [ ] Hands soldering a wire onto an LED strip pad → `images/build/skills-soldering.jpg`
- [ ] The parts laid out on the bench → `images/build/led-hoop-parts-laid-out.jpg`
- [ ] The stages of the build → `images/build/led-hoop-overview.jpg`
- [ ] All the prop materials together → `images/build/parts/led-hoop-materials.jpg`
- [ ] All the electronics together → `images/build/parts/led-hoop-electronics.jpg`
- [ ] The tools laid out → `images/build/tools/tools-together.jpg`
- [ ] Soldering iron, solder and flux → `images/build/tools/soldering-iron.jpg`
- [ ] Wire strippers → `images/build/tools/wire-strippers.jpg`
- [ ] Side cutters → `images/build/tools/side-cutters.jpg`
- [ ] Multimeter → `images/build/tools/multimeter.jpg`
- [ ] Heat gun or lighter for heat shrink → `images/build/tools/heat-gun.jpg`
- [ ] USB data cable and a computer → `images/build/tools/usb-cable-computer.jpg`
- [ ] Phone with the Pixel Props app → `images/build/tools/phone-app.jpg`
- [ ] 3D printer (or printed parts from the group) → `images/build/tools/3d-printer.jpg`
- [ ] Screenshot: the downloads → `images/build/downloads-page.png`
- [ ] The bare ESP32 board plugged into a laptop by USB → `images/build/flash-01-usb.jpg`
- [ ] Screenshot: the web flasher installing → `images/build/pixel-props-web-flasher.png`
- [ ] Screenshot: the board in the app → `images/build/flash-02-app.png`
- [ ] [P to confirm: photo: cut the tubing] → `images/build/led-hoop-cut-the-tubing.jpg`
- [ ] [P to confirm: photo: fit the led strip] → `images/build/led-hoop-fit-the-led-strip.jpg`
- [ ] [P to confirm: photo: fit the electronics and battery] → `images/build/led-hoop-fit-the-electronics-and-battery.jpg`
- [ ] [P to confirm: photo: add the foam inserts] → `images/build/led-hoop-add-the-foam-inserts.jpg`
- [ ] [P to confirm: photo of the wiring] → `images/build/led-hoop-wiring.jpg`
- [ ] The prop open on the bench, all LEDs lit → `images/build/led-hoop-test.jpg`
- [ ] [P to confirm: photo] → `images/build/led-hoop-assembly.jpg`
- [ ] Checking the balance → `images/build/led-hoop-balance.jpg`
- [ ] The pixel hoop showing a pattern → `images/build/led-hoop-first-light.jpg`
- [ ] Screenshot: Install new prop software → `images/build/app-wifi-update.png`

### `build-led-pixel-fans.html` (29)

- [ ] The finished pixel fans → `images/build/led-pixel-fans-finished.jpg`
- [ ] Hands soldering a wire onto an LED strip pad → `images/build/skills-soldering.jpg`
- [ ] The parts laid out on the bench → `images/build/led-pixel-fans-parts-laid-out.jpg`
- [ ] The stages of the build → `images/build/led-pixel-fans-overview.jpg`
- [ ] All the prop materials together → `images/build/parts/led-pixel-fans-materials.jpg`
- [ ] All the electronics together → `images/build/parts/led-pixel-fans-electronics.jpg`
- [ ] The tools laid out → `images/build/tools/tools-together.jpg`
- [ ] Soldering iron, solder and flux → `images/build/tools/soldering-iron.jpg`
- [ ] Wire strippers → `images/build/tools/wire-strippers.jpg`
- [ ] Side cutters → `images/build/tools/side-cutters.jpg`
- [ ] Multimeter → `images/build/tools/multimeter.jpg`
- [ ] Heat gun or lighter for heat shrink → `images/build/tools/heat-gun.jpg`
- [ ] USB data cable and a computer → `images/build/tools/usb-cable-computer.jpg`
- [ ] Phone with the Pixel Props app → `images/build/tools/phone-app.jpg`
- [ ] 3D printer (or printed parts from the group) → `images/build/tools/3d-printer.jpg`
- [ ] Screenshot: the downloads → `images/build/downloads-page.png`
- [ ] The bare ESP32 board plugged into a laptop by USB → `images/build/flash-01-usb.jpg`
- [ ] Screenshot: the web flasher installing → `images/build/pixel-props-web-flasher.png`
- [ ] Screenshot: the board in the app → `images/build/flash-02-app.png`
- [ ] [P to confirm: photo: print the hub] → `images/build/led-pixel-fans-print-the-hub.jpg`
- [ ] [P to confirm: photo: prepare the led spokes] → `images/build/led-pixel-fans-prepare-the-led-spokes.jpg`
- [ ] [P to confirm: photo: fit the spokes] → `images/build/led-pixel-fans-fit-the-spokes.jpg`
- [ ] [P to confirm: photo: fit the electronics and battery] → `images/build/led-pixel-fans-fit-the-electronics-and-battery.jpg`
- [ ] [P to confirm: photo of the wiring] → `images/build/led-pixel-fans-wiring.jpg`
- [ ] The prop open on the bench, all LEDs lit → `images/build/led-pixel-fans-test.jpg`
- [ ] [P to confirm: photo] → `images/build/led-pixel-fans-assembly.jpg`
- [ ] Checking the balance → `images/build/led-pixel-fans-balance.jpg`
- [ ] The pixel fans showing a pattern → `images/build/led-pixel-fans-first-light.jpg`
- [ ] Screenshot: Install new prop software → `images/build/app-wifi-update.png`

### `build-led-pixel-poi.html` (30)

- [ ] The finished pixel poi → `images/build/led-pixel-poi-finished.jpg`
- [ ] Hands soldering a wire onto an LED strip pad → `images/build/skills-soldering.jpg`
- [ ] The parts laid out on the bench → `images/build/led-pixel-poi-parts-laid-out.jpg`
- [ ] The stages of the build → `images/build/led-pixel-poi-overview.jpg`
- [ ] All the prop materials together → `images/build/parts/led-pixel-poi-materials.jpg`
- [ ] All the electronics together → `images/build/parts/led-pixel-poi-electronics.jpg`
- [ ] The tools laid out → `images/build/tools/tools-together.jpg`
- [ ] Soldering iron, solder and flux → `images/build/tools/soldering-iron.jpg`
- [ ] Wire strippers → `images/build/tools/wire-strippers.jpg`
- [ ] Side cutters → `images/build/tools/side-cutters.jpg`
- [ ] Multimeter → `images/build/tools/multimeter.jpg`
- [ ] Heat gun or lighter for heat shrink → `images/build/tools/heat-gun.jpg`
- [ ] USB data cable and a computer → `images/build/tools/usb-cable-computer.jpg`
- [ ] Phone with the Pixel Props app → `images/build/tools/phone-app.jpg`
- [ ] 3D printer (or printed parts from the group) → `images/build/tools/3d-printer.jpg`
- [ ] Screenshot: the downloads → `images/build/downloads-page.png`
- [ ] The bare ESP32 board plugged into a laptop by USB → `images/build/flash-01-usb.jpg`
- [ ] Screenshot: the web flasher installing → `images/build/pixel-props-web-flasher.png`
- [ ] Screenshot: the board in the app → `images/build/flash-02-app.png`
- [ ] [P to confirm: photo: print the head] → `images/build/led-pixel-poi-print-the-head.jpg`
- [ ] [P to confirm: photo: prepare the led strip] → `images/build/led-pixel-poi-prepare-the-led-strip.jpg`
- [ ] [P to confirm: photo: fit the strip in the tube] → `images/build/led-pixel-poi-fit-the-strip-in-the-tube.jpg`
- [ ] [P to confirm: photo: fit the electronics and battery] → `images/build/led-pixel-poi-fit-the-electronics-and-battery.jpg`
- [ ] [P to confirm: photo: add the tether] → `images/build/led-pixel-poi-add-the-tether.jpg`
- [ ] [P to confirm: photo of the wiring] → `images/build/led-pixel-poi-wiring.jpg`
- [ ] The prop open on the bench, all LEDs lit → `images/build/led-pixel-poi-test.jpg`
- [ ] [P to confirm: photo] → `images/build/led-pixel-poi-assembly.jpg`
- [ ] Checking the balance → `images/build/led-pixel-poi-balance.jpg`
- [ ] The pixel poi showing a pattern → `images/build/led-pixel-poi-first-light.jpg`
- [ ] Screenshot: Install new prop software → `images/build/app-wifi-update.png`

### `build-pixel-contact-poi.html` (29)

- [ ] The finished pixel contact poi → `images/build/pixel-contact-poi-finished.jpg`
- [ ] Hands soldering a wire onto an LED strip pad → `images/build/skills-soldering.jpg`
- [ ] The parts laid out on the bench → `images/build/pixel-contact-poi-parts-laid-out.jpg`
- [ ] The stages of the build → `images/build/pixel-contact-poi-overview.jpg`
- [ ] All the prop materials together → `images/build/parts/pixel-contact-poi-materials.jpg`
- [ ] All the electronics together → `images/build/parts/pixel-contact-poi-electronics.jpg`
- [ ] The tools laid out → `images/build/tools/tools-together.jpg`
- [ ] Soldering iron, solder and flux → `images/build/tools/soldering-iron.jpg`
- [ ] Wire strippers → `images/build/tools/wire-strippers.jpg`
- [ ] Side cutters → `images/build/tools/side-cutters.jpg`
- [ ] Multimeter → `images/build/tools/multimeter.jpg`
- [ ] Heat gun or lighter for heat shrink → `images/build/tools/heat-gun.jpg`
- [ ] USB data cable and a computer → `images/build/tools/usb-cable-computer.jpg`
- [ ] Phone with the Pixel Props app → `images/build/tools/phone-app.jpg`
- [ ] 3D printer (or printed parts from the group) → `images/build/tools/3d-printer.jpg`
- [ ] Screenshot: the downloads → `images/build/downloads-page.png`
- [ ] The bare ESP32 board plugged into a laptop by USB → `images/build/flash-01-usb.jpg`
- [ ] Screenshot: the web flasher installing → `images/build/pixel-props-web-flasher.png`
- [ ] Screenshot: the board in the app → `images/build/flash-02-app.png`
- [ ] [P to confirm: photo: print the parts] → `images/build/pixel-contact-poi-print-the-parts.jpg`
- [ ] [P to confirm: photo: prepare the led strip] → `images/build/pixel-contact-poi-prepare-the-led-strip.jpg`
- [ ] [P to confirm: photo: fit the strip] → `images/build/pixel-contact-poi-fit-the-strip.jpg`
- [ ] [P to confirm: photo: fit the electronics and battery] → `images/build/pixel-contact-poi-fit-the-electronics-and-battery.jpg`
- [ ] [P to confirm: photo of the wiring] → `images/build/pixel-contact-poi-wiring.jpg`
- [ ] The prop open on the bench, all LEDs lit → `images/build/pixel-contact-poi-test.jpg`
- [ ] [P to confirm: photo] → `images/build/pixel-contact-poi-assembly.jpg`
- [ ] Checking the balance → `images/build/pixel-contact-poi-balance.jpg`
- [ ] The pixel contact poi showing a pattern → `images/build/pixel-contact-poi-first-light.jpg`
- [ ] Screenshot: Install new prop software → `images/build/app-wifi-update.png`

### `build-pixel-grenades.html` (28)

- [ ] The finished pixel grenades → `images/build/pixel-grenades-finished.jpg`
- [ ] Hands soldering a wire onto an LED strip pad → `images/build/skills-soldering.jpg`
- [ ] The parts laid out on the bench → `images/build/pixel-grenades-parts-laid-out.jpg`
- [ ] The stages of the build → `images/build/pixel-grenades-overview.jpg`
- [ ] All the prop materials together → `images/build/parts/pixel-grenades-materials.jpg`
- [ ] All the electronics together → `images/build/parts/pixel-grenades-electronics.jpg`
- [ ] The tools laid out → `images/build/tools/tools-together.jpg`
- [ ] Soldering iron, solder and flux → `images/build/tools/soldering-iron.jpg`
- [ ] Wire strippers → `images/build/tools/wire-strippers.jpg`
- [ ] Side cutters → `images/build/tools/side-cutters.jpg`
- [ ] Multimeter → `images/build/tools/multimeter.jpg`
- [ ] Heat gun or lighter for heat shrink → `images/build/tools/heat-gun.jpg`
- [ ] USB data cable and a computer → `images/build/tools/usb-cable-computer.jpg`
- [ ] Phone with the Pixel Props app → `images/build/tools/phone-app.jpg`
- [ ] 3D printer (or printed parts from the group) → `images/build/tools/3d-printer.jpg`
- [ ] Screenshot: the downloads → `images/build/downloads-page.png`
- [ ] The bare ESP32 board plugged into a laptop by USB → `images/build/flash-01-usb.jpg`
- [ ] Screenshot: the web flasher installing → `images/build/pixel-props-web-flasher.png`
- [ ] Screenshot: the board in the app → `images/build/flash-02-app.png`
- [ ] [P to confirm: photo: print the body and base] → `images/build/pixel-grenades-print-the-body-and-base.jpg`
- [ ] [P to confirm: photo: fit the leds] → `images/build/pixel-grenades-fit-the-leds.jpg`
- [ ] [P to confirm: photo: fit the electronics and battery] → `images/build/pixel-grenades-fit-the-electronics-and-battery.jpg`
- [ ] [P to confirm: photo: close the twist-lock] → `images/build/pixel-grenades-close-the-twist-lock.jpg`
- [ ] [P to confirm: photo of the wiring] → `images/build/pixel-grenades-wiring.jpg`
- [ ] The prop open on the bench, all LEDs lit → `images/build/pixel-grenades-test.jpg`
- [ ] [P to confirm: photo] → `images/build/pixel-grenades-assembly.jpg`
- [ ] The pixel grenades showing a pattern → `images/build/pixel-grenades-first-light.jpg`
- [ ] Screenshot: Install new prop software → `images/build/app-wifi-update.png`

### `build-pixel-handles.html` (28)

- [ ] The finished pixel handles → `images/build/pixel-handles-finished.jpg`
- [ ] Hands soldering a wire onto an LED strip pad → `images/build/skills-soldering.jpg`
- [ ] The parts laid out on the bench → `images/build/pixel-handles-parts-laid-out.jpg`
- [ ] The stages of the build → `images/build/pixel-handles-overview.jpg`
- [ ] All the prop materials together → `images/build/parts/pixel-handles-materials.jpg`
- [ ] All the electronics together → `images/build/parts/pixel-handles-electronics.jpg`
- [ ] The tools laid out → `images/build/tools/tools-together.jpg`
- [ ] Soldering iron, solder and flux → `images/build/tools/soldering-iron.jpg`
- [ ] Wire strippers → `images/build/tools/wire-strippers.jpg`
- [ ] Side cutters → `images/build/tools/side-cutters.jpg`
- [ ] Multimeter → `images/build/tools/multimeter.jpg`
- [ ] Heat gun or lighter for heat shrink → `images/build/tools/heat-gun.jpg`
- [ ] USB data cable and a computer → `images/build/tools/usb-cable-computer.jpg`
- [ ] Phone with the Pixel Props app → `images/build/tools/phone-app.jpg`
- [ ] 3D printer (or printed parts from the group) → `images/build/tools/3d-printer.jpg`
- [ ] Screenshot: the downloads → `images/build/downloads-page.png`
- [ ] The bare ESP32 board plugged into a laptop by USB → `images/build/flash-01-usb.jpg`
- [ ] Screenshot: the web flasher installing → `images/build/pixel-props-web-flasher.png`
- [ ] Screenshot: the board in the app → `images/build/flash-02-app.png`
- [ ] [P to confirm: photo: print the handle] → `images/build/pixel-handles-print-the-handle.jpg`
- [ ] [P to confirm: photo: fit the led strip] → `images/build/pixel-handles-fit-the-led-strip.jpg`
- [ ] [P to confirm: photo: fit the electronics and battery] → `images/build/pixel-handles-fit-the-electronics-and-battery.jpg`
- [ ] [P to confirm: photo of the wiring] → `images/build/pixel-handles-wiring.jpg`
- [ ] The prop open on the bench, all LEDs lit → `images/build/pixel-handles-test.jpg`
- [ ] [P to confirm: photo] → `images/build/pixel-handles-assembly.jpg`
- [ ] Checking the balance → `images/build/pixel-handles-balance.jpg`
- [ ] The pixel handles showing a pattern → `images/build/pixel-handles-first-light.jpg`
- [ ] Screenshot: Install new prop software → `images/build/app-wifi-update.png`

### `build-pixel-levi-wand.html` (29)

- [ ] The finished pixel levi wand → `images/build/pixel-levi-wand-finished.jpg`
- [ ] Hands soldering a wire onto an LED strip pad → `images/build/skills-soldering.jpg`
- [ ] The parts laid out on the bench → `images/build/pixel-levi-wand-parts-laid-out.jpg`
- [ ] The stages of the build → `images/build/pixel-levi-wand-overview.jpg`
- [ ] All the prop materials together → `images/build/parts/pixel-levi-wand-materials.jpg`
- [ ] All the electronics together → `images/build/parts/pixel-levi-wand-electronics.jpg`
- [ ] The tools laid out → `images/build/tools/tools-together.jpg`
- [ ] Soldering iron, solder and flux → `images/build/tools/soldering-iron.jpg`
- [ ] Wire strippers → `images/build/tools/wire-strippers.jpg`
- [ ] Side cutters → `images/build/tools/side-cutters.jpg`
- [ ] Multimeter → `images/build/tools/multimeter.jpg`
- [ ] Heat gun or lighter for heat shrink → `images/build/tools/heat-gun.jpg`
- [ ] USB data cable and a computer → `images/build/tools/usb-cable-computer.jpg`
- [ ] Phone with the Pixel Props app → `images/build/tools/phone-app.jpg`
- [ ] 3D printer (or printed parts from the group) → `images/build/tools/3d-printer.jpg`
- [ ] Screenshot: the downloads → `images/build/downloads-page.png`
- [ ] The bare ESP32 board plugged into a laptop by USB → `images/build/flash-01-usb.jpg`
- [ ] Screenshot: the web flasher installing → `images/build/pixel-props-web-flasher.png`
- [ ] Screenshot: the board in the app → `images/build/flash-02-app.png`
- [ ] [P to confirm: photo: prepare the tube] → `images/build/pixel-levi-wand-prepare-the-tube.jpg`
- [ ] [P to confirm: photo: fit the led strip] → `images/build/pixel-levi-wand-fit-the-led-strip.jpg`
- [ ] [P to confirm: photo: fit the electronics and battery] → `images/build/pixel-levi-wand-fit-the-electronics-and-battery.jpg`
- [ ] [P to confirm: photo: fit the end caps] → `images/build/pixel-levi-wand-fit-the-end-caps.jpg`
- [ ] [P to confirm: photo of the wiring] → `images/build/pixel-levi-wand-wiring.jpg`
- [ ] The prop open on the bench, all LEDs lit → `images/build/pixel-levi-wand-test.jpg`
- [ ] [P to confirm: photo] → `images/build/pixel-levi-wand-assembly.jpg`
- [ ] Checking the balance → `images/build/pixel-levi-wand-balance.jpg`
- [ ] The pixel levi wand showing a pattern → `images/build/pixel-levi-wand-first-light.jpg`
- [ ] Screenshot: Install new prop software → `images/build/app-wifi-update.png`

### `build-pixel-rope-dart.html` (29)

- [ ] The finished pixel rope dart → `images/build/pixel-rope-dart-finished.jpg`
- [ ] Hands soldering a wire onto an LED strip pad → `images/build/skills-soldering.jpg`
- [ ] The parts laid out on the bench → `images/build/pixel-rope-dart-parts-laid-out.jpg`
- [ ] The stages of the build → `images/build/pixel-rope-dart-overview.jpg`
- [ ] All the prop materials together → `images/build/parts/pixel-rope-dart-materials.jpg`
- [ ] All the electronics together → `images/build/parts/pixel-rope-dart-electronics.jpg`
- [ ] The tools laid out → `images/build/tools/tools-together.jpg`
- [ ] Soldering iron, solder and flux → `images/build/tools/soldering-iron.jpg`
- [ ] Wire strippers → `images/build/tools/wire-strippers.jpg`
- [ ] Side cutters → `images/build/tools/side-cutters.jpg`
- [ ] Multimeter → `images/build/tools/multimeter.jpg`
- [ ] Heat gun or lighter for heat shrink → `images/build/tools/heat-gun.jpg`
- [ ] USB data cable and a computer → `images/build/tools/usb-cable-computer.jpg`
- [ ] Phone with the Pixel Props app → `images/build/tools/phone-app.jpg`
- [ ] 3D printer (or printed parts from the group) → `images/build/tools/3d-printer.jpg`
- [ ] Screenshot: the downloads → `images/build/downloads-page.png`
- [ ] The bare ESP32 board plugged into a laptop by USB → `images/build/flash-01-usb.jpg`
- [ ] Screenshot: the web flasher installing → `images/build/pixel-props-web-flasher.png`
- [ ] Screenshot: the board in the app → `images/build/flash-02-app.png`
- [ ] [P to confirm: photo: print the dart] → `images/build/pixel-rope-dart-print-the-dart.jpg`
- [ ] [P to confirm: photo: fit the leds] → `images/build/pixel-rope-dart-fit-the-leds.jpg`
- [ ] [P to confirm: photo: fit the electronics and battery] → `images/build/pixel-rope-dart-fit-the-electronics-and-battery.jpg`
- [ ] [P to confirm: photo: attach the rope] → `images/build/pixel-rope-dart-attach-the-rope.jpg`
- [ ] [P to confirm: photo of the wiring] → `images/build/pixel-rope-dart-wiring.jpg`
- [ ] The prop open on the bench, all LEDs lit → `images/build/pixel-rope-dart-test.jpg`
- [ ] [P to confirm: photo] → `images/build/pixel-rope-dart-assembly.jpg`
- [ ] Checking the balance → `images/build/pixel-rope-dart-balance.jpg`
- [ ] The pixel rope dart showing a pattern → `images/build/pixel-rope-dart-first-light.jpg`
- [ ] Screenshot: Install new prop software → `images/build/app-wifi-update.png`

### `build-pixel-sword.html` (29)

- [ ] The finished pixel sword → `images/build/pixel-sword-finished.jpg`
- [ ] Hands soldering a wire onto an LED strip pad → `images/build/skills-soldering.jpg`
- [ ] The parts laid out on the bench → `images/build/pixel-sword-parts-laid-out.jpg`
- [ ] The stages of the build → `images/build/pixel-sword-overview.jpg`
- [ ] All the prop materials together → `images/build/parts/pixel-sword-materials.jpg`
- [ ] All the electronics together → `images/build/parts/pixel-sword-electronics.jpg`
- [ ] The tools laid out → `images/build/tools/tools-together.jpg`
- [ ] Soldering iron, solder and flux → `images/build/tools/soldering-iron.jpg`
- [ ] Wire strippers → `images/build/tools/wire-strippers.jpg`
- [ ] Side cutters → `images/build/tools/side-cutters.jpg`
- [ ] Multimeter → `images/build/tools/multimeter.jpg`
- [ ] Heat gun or lighter for heat shrink → `images/build/tools/heat-gun.jpg`
- [ ] USB data cable and a computer → `images/build/tools/usb-cable-computer.jpg`
- [ ] Phone with the Pixel Props app → `images/build/tools/phone-app.jpg`
- [ ] 3D printer (or printed parts from the group) → `images/build/tools/3d-printer.jpg`
- [ ] Screenshot: the downloads → `images/build/downloads-page.png`
- [ ] The bare ESP32 board plugged into a laptop by USB → `images/build/flash-01-usb.jpg`
- [ ] Screenshot: the web flasher installing → `images/build/pixel-props-web-flasher.png`
- [ ] Screenshot: the board in the app → `images/build/flash-02-app.png`
- [ ] [P to confirm: photo: print the hilt] → `images/build/pixel-sword-print-the-hilt.jpg`
- [ ] [P to confirm: photo: prepare the blade] → `images/build/pixel-sword-prepare-the-blade.jpg`
- [ ] [P to confirm: photo: fit the electronics and battery] → `images/build/pixel-sword-fit-the-electronics-and-battery.jpg`
- [ ] [P to confirm: photo: fix the blade to the hilt] → `images/build/pixel-sword-fix-the-blade-to-the-hilt.jpg`
- [ ] [P to confirm: photo of the wiring] → `images/build/pixel-sword-wiring.jpg`
- [ ] The prop open on the bench, all LEDs lit → `images/build/pixel-sword-test.jpg`
- [ ] [P to confirm: photo] → `images/build/pixel-sword-assembly.jpg`
- [ ] Checking the balance → `images/build/pixel-sword-balance.jpg`
- [ ] The pixel sword showing a pattern → `images/build/pixel-sword-first-light.jpg`
- [ ] Screenshot: Install new prop software → `images/build/app-wifi-update.png`

### `build-template.html` (20)

- [ ] Photo of the finished prop → `images/[prop-keyword].jpg`
- [ ] [P to confirm: photo] → `images/build/[prop-keyword]-skills.jpg`
- [ ] [P to confirm: photo] → `images/build/[prop-keyword]-time.jpg`
- [ ] [P to confirm: photo] → `images/build/[prop-keyword]-overview.jpg`
- [ ] [P to confirm: photo of the materials] → `images/build/parts/[prop-keyword]-materials.jpg`
- [ ] [P to confirm: photo of the electronics] → `images/build/parts/[prop-keyword]-electronics.jpg`
- [ ] [P to confirm: photo of the tools] → `images/build/tools/tools-together.jpg`
- [ ] Soldering iron, solder and flux → `images/build/tools/soldering-iron.jpg`
- [ ] USB data cable and a computer → `images/build/tools/usb-cable-computer.jpg`
- [ ] [P to confirm: tool] → `images/build/tools/[tool-keyword].jpg`
- [ ] [P to confirm: screenshot] → `images/build/downloads-page.png`
- [ ] The bare ESP32 board plugged in by USB → `images/build/[prop-keyword]-flash-01-usb.jpg`
- [ ] Screenshot: the web flasher → `images/build/pixel-props-web-flasher.png`
- [ ] Screenshot: the board in the app → `images/build/[prop-keyword]-flash-02-app.png`
- [ ] [P to confirm: photo description] → `images/build/[prop-keyword]-step-4-1-[what].jpg`
- [ ] [P to confirm: photo of the wiring] → `images/build/[prop-keyword]-step-4-2-wiring.jpg`
- [ ] Wiring diagram → `diagrams/[prop-keyword]-wiring.svg`
- [ ] The prop open on the bench, all LEDs lit → `images/build/[prop-keyword]-step-5-1-test.jpg`
- [ ] [P to confirm: photo] → `images/build/[prop-keyword]-step-5-2-assembly.jpg`
- [ ] Screenshot: Install new prop software → `images/build/app-wifi-update.png`

### `build-your-first-led-prop.html` (1)

- [ ] a real ESP32-S3 mini wired to an APA102 LED strip → `images/esp32-s3-mini-apa102-wired-photo.jpg`

### `download-3d-print-files.html` (2)

- [ ] A printed staff end coming off the printer → `images/build/3d-print-slicer.jpg`
- [ ] The printed parts for the LED dragon staff laid out → `images/build/dragon-staff-printed-parts.jpg`

### `install-firmware-and-app.html` (15)

- [ ] A bare ESP32 board → `images/install/esp32-board.jpg`
- [ ] A USB cable plugged into a laptop → `images/install/usb-cable-laptop.jpg`
- [ ] A phone showing the Pixel Props app → `images/install/phone-app.jpg`
- [ ] The ESP32 board plugged into a laptop by USB → `images/install/flash-01-plug-in.jpg`
- [ ] Screenshot: the Pixel Props web flasher → `images/install/web-flasher-connect.png`
- [ ] Screenshot: the web flasher installing, with its progress bar → `images/install/web-flasher-installing.png`
- [ ] Screenshot: a terminal running the install commands → `images/install/esp-idf-terminal.png`
- [ ] Screenshot: the Pixel Props app on an Android phone → `images/install/app-android.png`
- [ ] Screenshot: the Pixel Props app on an iPhone → `images/install/app-iphone.png`
- [ ] Screenshot: the phone asking to allow Bluetooth → `images/install/app-bluetooth-permission.png`
- [ ] Screenshot: Pixel Props nearby, listing a prop → `images/install/app-props-nearby.png`
- [ ] Screenshot: Prop settings with name, prop type and LED count → `images/install/app-prop-settings.png`
- [ ] Photo: the prop lit up with a rainbow pattern → `images/install/first-pattern.jpg`
- [ ] Screenshot: Install new prop software in the app → `images/install/app-wifi-update.png`
- [ ] Photo: the green progress bar on the LEDs during an update → `images/install/ota-green-bar.jpg`

### `led-prop-battery-and-power.html` (4)

- [ ] The battery used in a Pixel Prop → `images/build/battery.jpg`
- [ ] A prop charging from USB → `images/build/charging.jpg`
- [ ] The power switch wired between the battery and the board → `images/build/power-switch.jpg`
- [ ] The two divider resistors on the board → `images/build/battery-divider.jpg`

### `wire-apa102-hd107-leds-to-esp32.html` (5)

- [ ] Close-up of an APA102 strip showing the four pads → `images/build/apa102-pads.jpg`
- [ ] The ESP32 board with the LED pins marked → `images/build/esp32-led-pins.jpg`
- [ ] The LED + and GND wires going to the power rail → `images/build/led-power-wires.jpg`
- [ ] Data and clock wires soldered to the strip input → `images/build/led-data-clock.jpg`
- [ ] Screenshot: Prop settings with the LED count → `images/install/app-prop-settings.png`

## Every orange "P to confirm" note, by page

Grouped by the heading they sit under. The 12 draft build guides repeat many of the same questions; answering the dragon staff ones first will settle a lot of the others.

### `balance-a-spinning-led-prop.html` (1)

- [ ] **Weight times distance**: weights used and how close they need to be

### `build-laser-hoop.html` (36)

- [ ] Draft: best guesses, P to check
- [ ] about 6 hours
- [ ] check
- [ ] **Step 1.1: What you will build**: check this description
- [ ] **Step 1.2: Skills you need**: check
- [ ] **Step 1.3: How long it takes**: about 6 hours
- [ ] **Step 1.4: How the build goes**: check
- [ ] **Step 2.1: Prop materials**: one line about the materials
- [ ] **Step 2.1: Prop materials**: qty
- [ ] **Step 2.1: Prop materials**: notes
- [ ] **Step 2.1: Prop materials**: shop
- [ ] **Step 2.1: Prop materials**: cost
- [ ] **Step 2.2: Electronics**: one line
- [ ] **Step 2.2: Electronics**: shop
- [ ] **Step 2.2: Electronics**: cost
- [ ] **Step 2.2: Electronics**: how many
- [ ] **Step 2.2: Electronics**: which lasers, power class and how they are switched
- [ ] **Step 2.2: Electronics**: cell type and size
- [ ] **Step 2.2: Electronics**: type
- [ ] **Step 2.2: Electronics**: values
- [ ] **Step 2.4: Downloads**: add this prop to the downloads page
- [ ] **Build the laser hoop**: photo: cut the tubing
- [ ] **Step 4.1: Cut the tubing**: guess: check how you do it
- [ ] **Step 4.1: Cut the tubing**: photo: fit the lasers
- [ ] **Step 4.2: Fit the lasers**: guess: check how you do it
- [ ] **Step 4.2: Fit the lasers**: photo: fit the electronics and battery
- [ ] **Step 4.3: Fit the electronics and battery**: guess: check how you do it
- [ ] **Step 4.3: Fit the electronics and battery**: photo of the wiring
- [ ] **Step 4.4: Wire it up**: which pins drive the lasers
- [ ] **Step 5.1: Test before closing**: how many lasers
- [ ] **Step 5.1: Test before closing**: photo
- [ ] **Step 5.2: Put it together**: how it closes up
- [ ] **Step 5.3: Check the balance**: what to balance on this prop
- [ ] **Stay safe**: laser class and any local rules
- [ ] **Troubleshooting**: what you see
- [ ] **Troubleshooting**: what to try

### `build-laser-poi.html` (36)

- [ ] Draft: best guesses, P to check
- [ ] about 3 hours per poi
- [ ] check
- [ ] **Step 1.1: What you will build**: check this description
- [ ] **Step 1.2: Skills you need**: check
- [ ] **Step 1.3: How long it takes**: about 3 hours per poi
- [ ] **Step 1.4: How the build goes**: check
- [ ] **Step 2.1: Prop materials**: one line about the materials
- [ ] **Step 2.1: Prop materials**: qty
- [ ] **Step 2.1: Prop materials**: notes
- [ ] **Step 2.1: Prop materials**: shop
- [ ] **Step 2.1: Prop materials**: cost
- [ ] **Step 2.2: Electronics**: one line
- [ ] **Step 2.2: Electronics**: shop
- [ ] **Step 2.2: Electronics**: cost
- [ ] **Step 2.2: Electronics**: how many
- [ ] **Step 2.2: Electronics**: which lasers, power class and how they are switched
- [ ] **Step 2.2: Electronics**: cell type and size
- [ ] **Step 2.2: Electronics**: type
- [ ] **Step 2.2: Electronics**: values
- [ ] **Step 2.4: Downloads**: add this prop to the downloads page
- [ ] **Build the laser poi**: photo: print the head
- [ ] **Step 4.1: Print the head**: guess: check how you do it
- [ ] **Step 4.1: Print the head**: photo: fit the lasers
- [ ] **Step 4.2: Fit the lasers**: guess: check how you do it
- [ ] **Step 4.2: Fit the lasers**: photo: fit the electronics and battery
- [ ] **Step 4.3: Fit the electronics and battery**: guess: check how you do it
- [ ] **Step 4.3: Fit the electronics and battery**: photo of the wiring
- [ ] **Step 4.4: Wire it up**: which pins drive the lasers
- [ ] **Step 5.1: Test before closing**: how many lasers
- [ ] **Step 5.1: Test before closing**: photo
- [ ] **Step 5.2: Put it together**: how it closes up
- [ ] **Step 5.3: Check the balance**: what to balance on this prop
- [ ] **Stay safe**: laser class and any local rules
- [ ] **Troubleshooting**: what you see
- [ ] **Troubleshooting**: what to try

### `build-led-dragon-staff.html` (42)

- [ ] **Step 1.3: How long it takes**: hours
- [ ] **Step 2.1: Prop materials**: how many
- [ ] **Step 2.1: Prop materials**: check: what it holds
- [ ] **Step 2.1: Prop materials**: cost of filament
- [ ] **Step 2.1: Prop materials**: check
- [ ] **Step 2.1: Prop materials**: what it is: a guide for cutting the spoke bolts to 20 mm?
- [ ] **Step 2.1: Prop materials**: check: which tube, and where it goes
- [ ] **Step 2.1: Prop materials**: material, length, diameter
- [ ] **Step 2.1: Prop materials**: shop
- [ ] **Step 2.1: Prop materials**: cost
- [ ] **Step 2.1: Prop materials**: what and how long
- [ ] **Step 2.1: Prop materials**: is this the lid above, or a separate part? Threaded or snap-fit; the notes say a snap-fit is being tried
- [ ] **Step 2.1: Prop materials**: STL
- [ ] **Step 2.1: Prop materials**: how much
- [ ] **Step 2.1: Prop materials**: what form: rod, sheet or offcuts
- [ ] **Step 2.1: Prop materials**: the notes mention M3 lead slugs
- [ ] **Step 2.2: Electronics**: shop
- [ ] **Step 2.2: Electronics**: cost
- [ ] **Step 2.2: Electronics**: how many
- [ ] **Step 2.2: Electronics**: cell type and size; the notes mention a 14500 cell
- [ ] **Step 2.2: Electronics**: type
- [ ] **Step 2.2: Electronics**: which charger
- [ ] **Step 2.2: Electronics**: check
- [ ] **Step 2.2: Electronics**: length
- [ ] **Step 2.2: Electronics**: gauge
- [ ] **Step 2.2: Electronics**: which and how many
- [ ] **Step 4.1: What the weights are**: where they fit, which thread (M3 or M4) goes where, and their size and weight
- [ ] **Step 4.2: Cut the lead**: what lead you start from, e.g. rod or sheet, and how long each piece is
- [ ] **Step 4.2: Cut the lead**: what for: e.g. melting or shaping the lead
- [ ] **Step 4.5: Check and trim**: target weights
- [ ] **Step 5.1: Print the parts**: settings: material, infill, supports
- [ ] **Step 5.2: Prepare the LED spokes**: how it is held
- [ ] **Step 5.5: Even them out (static balance)**: how close: within how many grams
- [ ] **Step 5.5: Even them out (static balance)**: slug weight, and how much difference each mm of position makes
- [ ] **Step 5.5: Even them out (static balance)**: how: glue, tape or a screw
- [ ] **Step 5.7: Wire the spoke strips**: how it is wired
- [ ] **Step 5.8: Wire the motion sensor**: check your breakout
- [ ] **Step 6.2: Put it together**: where each part goes
- [ ] **Step 6.3: Match the two ends**: where on the end
- [ ] **Troubleshooting**: driver note for some boards
- [ ] **Troubleshooting**: app setting for spin direction / axis
- [ ] **Troubleshooting**: how to calibrate

### `build-led-hoop.html` (35)

- [ ] Draft: best guesses, P to check
- [ ] about 6 hours
- [ ] check
- [ ] **Step 1.1: What you will build**: check this description
- [ ] **Step 1.2: Skills you need**: check
- [ ] **Step 1.3: How long it takes**: about 6 hours
- [ ] **Step 1.4: How the build goes**: check
- [ ] **Step 2.1: Prop materials**: one line about the materials
- [ ] **Step 2.1: Prop materials**: qty
- [ ] **Step 2.1: Prop materials**: notes
- [ ] **Step 2.1: Prop materials**: shop
- [ ] **Step 2.1: Prop materials**: cost
- [ ] **Step 2.2: Electronics**: shop
- [ ] **Step 2.2: Electronics**: cost
- [ ] **Step 2.2: Electronics**: 330 to 370
- [ ] **Step 2.2: Electronics**: how many
- [ ] **Step 2.2: Electronics**: cell type and size
- [ ] **Step 2.2: Electronics**: type
- [ ] **Step 2.2: Electronics**: values
- [ ] **Step 2.4: Downloads**: add this prop to the downloads page
- [ ] **Build the pixel hoop**: photo: cut the tubing
- [ ] **Step 4.1: Cut the tubing**: guess: check how you do it
- [ ] **Step 4.1: Cut the tubing**: photo: fit the led strip
- [ ] **Step 4.2: Fit the LED strip**: guess: check how you do it
- [ ] **Step 4.2: Fit the LED strip**: photo: fit the electronics and battery
- [ ] **Step 4.3: Fit the electronics and battery**: guess: check how you do it
- [ ] **Step 4.3: Fit the electronics and battery**: photo: add the foam inserts
- [ ] **Step 4.4: Add the foam inserts**: guess: check how you do it
- [ ] **Step 4.4: Add the foam inserts**: photo of the wiring
- [ ] **Step 5.1: Test before closing**: 330 to 370
- [ ] **Step 5.1: Test before closing**: photo
- [ ] **Step 5.2: Put it together**: how it closes up
- [ ] **Step 5.3: Check the balance**: what to balance on this prop
- [ ] **Troubleshooting**: what you see
- [ ] **Troubleshooting**: what to try

### `build-led-pixel-fans.html` (36)

- [ ] Draft: best guesses, P to check
- [ ] about 4 hours per fan
- [ ] check
- [ ] **Step 1.1: What you will build**: check this description
- [ ] **Step 1.2: Skills you need**: check
- [ ] **Step 1.3: How long it takes**: about 4 hours per fan
- [ ] **Step 1.4: How the build goes**: check
- [ ] **Step 2.1: Prop materials**: one line about the materials
- [ ] **Step 2.1: Prop materials**: qty
- [ ] **Step 2.1: Prop materials**: notes
- [ ] **Step 2.1: Prop materials**: shop
- [ ] **Step 2.1: Prop materials**: cost
- [ ] **Step 2.2: Electronics**: shop
- [ ] **Step 2.2: Electronics**: cost
- [ ] **Step 2.2: Electronics**: 30 per spoke
- [ ] **Step 2.2: Electronics**: how many
- [ ] **Step 2.2: Electronics**: cell type and size
- [ ] **Step 2.2: Electronics**: type
- [ ] **Step 2.2: Electronics**: values
- [ ] **Step 2.2: Electronics**: is one fitted on this prop?
- [ ] **Step 2.4: Downloads**: add this prop to the downloads page
- [ ] **Build the pixel fans**: photo: print the hub
- [ ] **Step 4.1: Print the hub**: guess: check how you do it
- [ ] **Step 4.1: Print the hub**: photo: prepare the led spokes
- [ ] **Step 4.2: Prepare the LED spokes**: guess: check how you do it
- [ ] **Step 4.2: Prepare the LED spokes**: photo: fit the spokes
- [ ] **Step 4.3: Fit the spokes**: guess: check how you do it
- [ ] **Step 4.3: Fit the spokes**: photo: fit the electronics and battery
- [ ] **Step 4.4: Fit the electronics and battery**: guess: check how you do it
- [ ] **Step 4.4: Fit the electronics and battery**: photo of the wiring
- [ ] **Step 5.1: Test before closing**: 30 per spoke
- [ ] **Step 5.1: Test before closing**: photo
- [ ] **Step 5.2: Put it together**: how it closes up
- [ ] **Step 5.3: Check the balance**: what to balance on this prop
- [ ] **Troubleshooting**: what you see
- [ ] **Troubleshooting**: what to try

### `build-led-pixel-poi.html` (37)

- [ ] Draft: best guesses, P to check
- [ ] about 2 hours per poi
- [ ] check
- [ ] **Step 1.1: What you will build**: check this description
- [ ] **Step 1.2: Skills you need**: check
- [ ] **Step 1.3: How long it takes**: about 2 hours per poi
- [ ] **Step 1.4: How the build goes**: check
- [ ] **Step 2.1: Prop materials**: one line about the materials
- [ ] **Step 2.1: Prop materials**: qty
- [ ] **Step 2.1: Prop materials**: notes
- [ ] **Step 2.1: Prop materials**: shop
- [ ] **Step 2.1: Prop materials**: cost
- [ ] **Step 2.2: Electronics**: shop
- [ ] **Step 2.2: Electronics**: cost
- [ ] **Step 2.2: Electronics**: 36 or 72 (the long poi is 72 pixels)
- [ ] **Step 2.2: Electronics**: how many
- [ ] **Step 2.2: Electronics**: cell type and size
- [ ] **Step 2.2: Electronics**: type
- [ ] **Step 2.2: Electronics**: values
- [ ] **Step 2.4: Downloads**: add this prop to the downloads page
- [ ] **Build the pixel poi**: photo: print the head
- [ ] **Step 4.1: Print the head**: guess: check how you do it
- [ ] **Step 4.1: Print the head**: photo: prepare the led strip
- [ ] **Step 4.2: Prepare the LED strip**: guess: check how you do it
- [ ] **Step 4.2: Prepare the LED strip**: photo: fit the strip in the tube
- [ ] **Step 4.3: Fit the strip in the tube**: guess: check how you do it
- [ ] **Step 4.3: Fit the strip in the tube**: photo: fit the electronics and battery
- [ ] **Step 4.4: Fit the electronics and battery**: guess: check how you do it
- [ ] **Step 4.4: Fit the electronics and battery**: photo: add the tether
- [ ] **Step 4.5: Add the tether**: guess: check how you do it
- [ ] **Step 4.5: Add the tether**: photo of the wiring
- [ ] **Step 5.1: Test before closing**: 36 or 72 (the long poi is 72 pixels)
- [ ] **Step 5.1: Test before closing**: photo
- [ ] **Step 5.2: Put it together**: how it closes up
- [ ] **Step 5.3: Check the balance**: what to balance on this prop
- [ ] **Troubleshooting**: what you see
- [ ] **Troubleshooting**: what to try

### `build-pixel-contact-poi.html` (34)

- [ ] Draft: best guesses, P to check
- [ ] about 2 hours per poi
- [ ] check
- [ ] **Step 1.1: What you will build**: check this description
- [ ] **Step 1.2: Skills you need**: check
- [ ] **Step 1.3: How long it takes**: about 2 hours per poi
- [ ] **Step 1.4: How the build goes**: check
- [ ] **Step 2.1: Prop materials**: one line about the materials
- [ ] **Step 2.1: Prop materials**: qty
- [ ] **Step 2.1: Prop materials**: notes
- [ ] **Step 2.1: Prop materials**: shop
- [ ] **Step 2.1: Prop materials**: cost
- [ ] **Step 2.2: Electronics**: shop
- [ ] **Step 2.2: Electronics**: cost
- [ ] **Step 2.2: Electronics**: how many
- [ ] **Step 2.2: Electronics**: cell type and size
- [ ] **Step 2.2: Electronics**: type
- [ ] **Step 2.2: Electronics**: values
- [ ] **Step 2.4: Downloads**: add this prop to the downloads page
- [ ] **Build the pixel contact poi**: photo: print the parts
- [ ] **Step 4.1: Print the parts**: guess: check how you do it
- [ ] **Step 4.1: Print the parts**: photo: prepare the led strip
- [ ] **Step 4.2: Prepare the LED strip**: guess: check how you do it
- [ ] **Step 4.2: Prepare the LED strip**: photo: fit the strip
- [ ] **Step 4.3: Fit the strip**: guess: check how you do it
- [ ] **Step 4.3: Fit the strip**: photo: fit the electronics and battery
- [ ] **Step 4.4: Fit the electronics and battery**: guess: check how you do it
- [ ] **Step 4.4: Fit the electronics and battery**: photo of the wiring
- [ ] **Step 5.1: Test before closing**: how many
- [ ] **Step 5.1: Test before closing**: photo
- [ ] **Step 5.2: Put it together**: how it closes up
- [ ] **Step 5.3: Check the balance**: what to balance on this prop
- [ ] **Troubleshooting**: what you see
- [ ] **Troubleshooting**: what to try

### `build-pixel-grenades.html` (33)

- [ ] Draft: best guesses, P to check
- [ ] about 2 hours each
- [ ] check
- [ ] **Step 1.1: What you will build**: check this description
- [ ] **Step 1.2: Skills you need**: check
- [ ] **Step 1.3: How long it takes**: about 2 hours each
- [ ] **Step 1.4: How the build goes**: check
- [ ] **Step 2.1: Prop materials**: one line about the materials
- [ ] **Step 2.1: Prop materials**: qty
- [ ] **Step 2.1: Prop materials**: notes
- [ ] **Step 2.1: Prop materials**: shop
- [ ] **Step 2.1: Prop materials**: cost
- [ ] **Step 2.2: Electronics**: shop
- [ ] **Step 2.2: Electronics**: cost
- [ ] **Step 2.2: Electronics**: how many
- [ ] **Step 2.2: Electronics**: cell type and size
- [ ] **Step 2.2: Electronics**: type
- [ ] **Step 2.2: Electronics**: values
- [ ] **Step 2.4: Downloads**: add this prop to the downloads page
- [ ] **Build the pixel grenades**: photo: print the body and base
- [ ] **Step 4.1: Print the body and base**: guess: check how you do it
- [ ] **Step 4.1: Print the body and base**: photo: fit the leds
- [ ] **Step 4.2: Fit the LEDs**: guess: check how you do it
- [ ] **Step 4.2: Fit the LEDs**: photo: fit the electronics and battery
- [ ] **Step 4.3: Fit the electronics and battery**: guess: check how you do it
- [ ] **Step 4.3: Fit the electronics and battery**: photo: close the twist-lock
- [ ] **Step 4.4: Close the twist-lock**: guess: check how you do it
- [ ] **Step 4.4: Close the twist-lock**: photo of the wiring
- [ ] **Step 5.1: Test before closing**: how many
- [ ] **Step 5.1: Test before closing**: photo
- [ ] **Step 5.2: Put it together**: how it closes up
- [ ] **Troubleshooting**: what you see
- [ ] **Troubleshooting**: what to try

### `build-pixel-handles.html` (32)

- [ ] Draft: best guesses, P to check
- [ ] about 2 hours per handle
- [ ] check
- [ ] **Step 1.1: What you will build**: check this description
- [ ] **Step 1.2: Skills you need**: check
- [ ] **Step 1.3: How long it takes**: about 2 hours per handle
- [ ] **Step 1.4: How the build goes**: check
- [ ] **Step 2.1: Prop materials**: one line about the materials
- [ ] **Step 2.1: Prop materials**: qty
- [ ] **Step 2.1: Prop materials**: notes
- [ ] **Step 2.1: Prop materials**: shop
- [ ] **Step 2.1: Prop materials**: cost
- [ ] **Step 2.2: Electronics**: shop
- [ ] **Step 2.2: Electronics**: cost
- [ ] **Step 2.2: Electronics**: how many
- [ ] **Step 2.2: Electronics**: cell type and size
- [ ] **Step 2.2: Electronics**: type
- [ ] **Step 2.2: Electronics**: values
- [ ] **Step 2.4: Downloads**: add this prop to the downloads page
- [ ] **Build the pixel handles**: photo: print the handle
- [ ] **Step 4.1: Print the handle**: guess: check how you do it
- [ ] **Step 4.1: Print the handle**: photo: fit the led strip
- [ ] **Step 4.2: Fit the LED strip**: guess: check how you do it
- [ ] **Step 4.2: Fit the LED strip**: photo: fit the electronics and battery
- [ ] **Step 4.3: Fit the electronics and battery**: guess: check how you do it
- [ ] **Step 4.3: Fit the electronics and battery**: photo of the wiring
- [ ] **Step 5.1: Test before closing**: how many
- [ ] **Step 5.1: Test before closing**: photo
- [ ] **Step 5.2: Put it together**: how it closes up
- [ ] **Step 5.3: Check the balance**: what to balance on this prop
- [ ] **Troubleshooting**: what you see
- [ ] **Troubleshooting**: what to try

### `build-pixel-levi-wand.html` (34)

- [ ] Draft: best guesses, P to check
- [ ] about 3 hours
- [ ] check
- [ ] **Step 1.1: What you will build**: check this description
- [ ] **Step 1.2: Skills you need**: check
- [ ] **Step 1.3: How long it takes**: about 3 hours
- [ ] **Step 1.4: How the build goes**: check
- [ ] **Step 2.1: Prop materials**: one line about the materials
- [ ] **Step 2.1: Prop materials**: qty
- [ ] **Step 2.1: Prop materials**: notes
- [ ] **Step 2.1: Prop materials**: shop
- [ ] **Step 2.1: Prop materials**: cost
- [ ] **Step 2.2: Electronics**: shop
- [ ] **Step 2.2: Electronics**: cost
- [ ] **Step 2.2: Electronics**: how many
- [ ] **Step 2.2: Electronics**: cell type and size
- [ ] **Step 2.2: Electronics**: type
- [ ] **Step 2.2: Electronics**: values
- [ ] **Step 2.4: Downloads**: add this prop to the downloads page
- [ ] **Build the pixel levi wand**: photo: prepare the tube
- [ ] **Step 4.1: Prepare the tube**: guess: check how you do it
- [ ] **Step 4.1: Prepare the tube**: photo: fit the led strip
- [ ] **Step 4.2: Fit the LED strip**: guess: check how you do it
- [ ] **Step 4.2: Fit the LED strip**: photo: fit the electronics and battery
- [ ] **Step 4.3: Fit the electronics and battery**: guess: check how you do it
- [ ] **Step 4.3: Fit the electronics and battery**: photo: fit the end caps
- [ ] **Step 4.4: Fit the end caps**: guess: check how you do it
- [ ] **Step 4.4: Fit the end caps**: photo of the wiring
- [ ] **Step 5.1: Test before closing**: how many
- [ ] **Step 5.1: Test before closing**: photo
- [ ] **Step 5.2: Put it together**: how it closes up
- [ ] **Step 5.3: Check the balance**: what to balance on this prop
- [ ] **Troubleshooting**: what you see
- [ ] **Troubleshooting**: what to try

### `build-pixel-rope-dart.html` (34)

- [ ] Draft: best guesses, P to check
- [ ] about 3 hours
- [ ] check
- [ ] **Step 1.1: What you will build**: check this description
- [ ] **Step 1.2: Skills you need**: check
- [ ] **Step 1.3: How long it takes**: about 3 hours
- [ ] **Step 1.4: How the build goes**: check
- [ ] **Step 2.1: Prop materials**: one line about the materials
- [ ] **Step 2.1: Prop materials**: qty
- [ ] **Step 2.1: Prop materials**: notes
- [ ] **Step 2.1: Prop materials**: shop
- [ ] **Step 2.1: Prop materials**: cost
- [ ] **Step 2.2: Electronics**: shop
- [ ] **Step 2.2: Electronics**: cost
- [ ] **Step 2.2: Electronics**: how many
- [ ] **Step 2.2: Electronics**: cell type and size
- [ ] **Step 2.2: Electronics**: type
- [ ] **Step 2.2: Electronics**: values
- [ ] **Step 2.4: Downloads**: add this prop to the downloads page
- [ ] **Build the pixel rope dart**: photo: print the dart
- [ ] **Step 4.1: Print the dart**: guess: check how you do it
- [ ] **Step 4.1: Print the dart**: photo: fit the leds
- [ ] **Step 4.2: Fit the LEDs**: guess: check how you do it
- [ ] **Step 4.2: Fit the LEDs**: photo: fit the electronics and battery
- [ ] **Step 4.3: Fit the electronics and battery**: guess: check how you do it
- [ ] **Step 4.3: Fit the electronics and battery**: photo: attach the rope
- [ ] **Step 4.4: Attach the rope**: guess: check how you do it
- [ ] **Step 4.4: Attach the rope**: photo of the wiring
- [ ] **Step 5.1: Test before closing**: how many
- [ ] **Step 5.1: Test before closing**: photo
- [ ] **Step 5.2: Put it together**: how it closes up
- [ ] **Step 5.3: Check the balance**: what to balance on this prop
- [ ] **Troubleshooting**: what you see
- [ ] **Troubleshooting**: what to try

### `build-pixel-sword.html` (34)

- [ ] Draft: best guesses, P to check
- [ ] about 4 hours
- [ ] check
- [ ] **Step 1.1: What you will build**: check this description
- [ ] **Step 1.2: Skills you need**: check
- [ ] **Step 1.3: How long it takes**: about 4 hours
- [ ] **Step 1.4: How the build goes**: check
- [ ] **Step 2.1: Prop materials**: one line about the materials
- [ ] **Step 2.1: Prop materials**: qty
- [ ] **Step 2.1: Prop materials**: notes
- [ ] **Step 2.1: Prop materials**: shop
- [ ] **Step 2.1: Prop materials**: cost
- [ ] **Step 2.2: Electronics**: shop
- [ ] **Step 2.2: Electronics**: cost
- [ ] **Step 2.2: Electronics**: how many
- [ ] **Step 2.2: Electronics**: cell type and size
- [ ] **Step 2.2: Electronics**: type
- [ ] **Step 2.2: Electronics**: values
- [ ] **Step 2.4: Downloads**: add this prop to the downloads page
- [ ] **Build the pixel sword**: photo: print the hilt
- [ ] **Step 4.1: Print the hilt**: guess: check how you do it
- [ ] **Step 4.1: Print the hilt**: photo: prepare the blade
- [ ] **Step 4.2: Prepare the blade**: guess: check how you do it
- [ ] **Step 4.2: Prepare the blade**: photo: fit the electronics and battery
- [ ] **Step 4.3: Fit the electronics and battery**: guess: check how you do it
- [ ] **Step 4.3: Fit the electronics and battery**: photo: fix the blade to the hilt
- [ ] **Step 4.4: Fix the blade to the hilt**: guess: check how you do it
- [ ] **Step 4.4: Fix the blade to the hilt**: photo of the wiring
- [ ] **Step 5.1: Test before closing**: how many
- [ ] **Step 5.1: Test before closing**: photo
- [ ] **Step 5.2: Put it together**: how it closes up
- [ ] **Step 5.3: Check the balance**: what to balance on this prop
- [ ] **Troubleshooting**: what you see
- [ ] **Troubleshooting**: what to try

### `build-template.html` (45)

- [ ] one friendly paragraph: what this guide builds, and that the group is there to help
- [ ] time
- [ ] yes/no
- [ ] **Step 1.1: What you will build**: two sentences
- [ ] **Step 1.1: What you will build**: photo
- [ ] **Step 1.2: Skills you need**: skill
- [ ] **Step 1.2: Skills you need**: photo
- [ ] **Step 1.3: How long it takes**: time per stage
- [ ] **Step 1.3: How long it takes**: photo
- [ ] **Step 1.4: How the build goes**: the main stages
- [ ] **What you need (parts and tools)**: photo of the materials
- [ ] **Step 2.1: Prop materials**: one line
- [ ] **Step 2.1: Prop materials**: part
- [ ] **Step 2.1: Prop materials**: qty
- [ ] **Step 2.1: Prop materials**: notes
- [ ] **Step 2.1: Prop materials**: shop
- [ ] **Step 2.1: Prop materials**: cost
- [ ] **Step 2.1: Prop materials**: photo of the electronics
- [ ] **Step 2.2: Electronics**: one line
- [ ] **Step 2.2: Electronics**: shop
- [ ] **Step 2.2: Electronics**: cost
- [ ] **Step 2.2: Electronics**: part
- [ ] **Step 2.2: Electronics**: qty
- [ ] **Step 2.2: Electronics**: notes
- [ ] **Step 2.2: Electronics**: photo of the tools
- [ ] **Step 2.3: Tools**: one line
- [ ] **Step 2.3: Tools**: tool
- [ ] **Step 2.3: Tools**: screenshot
- [ ] **Step 2.4: Downloads**: add this prop's section to the downloads page
- [ ] **Build the [prop name]**: photo description
- [ ] **Step 4.1: [P to confirm: step title]**: step title
- [ ] **Step 4.1: [P to confirm: step title]**: 2 to 4 short sentences
- [ ] **Step 4.1: [P to confirm: step title]**: optional tip
- [ ] **Step 4.1: [P to confirm: step title]**: photo of the wiring
- [ ] **Step 4.2: Wire it up**: the connections
- [ ] **Step 4.2: Wire it up**: optional warning
- [ ] **Step 4.2: Wire it up**: other
- [ ] **Step 4.2: Wire it up**: pin
- [ ] **Step 5.1: Test before closing**: photo
- [ ] **Step 5.2: Put it together**: how
- [ ] **Stay safe**: anything special for this prop
- [ ] **Common mistakes**: mistake
- [ ] **Troubleshooting**: what you see
- [ ] **Troubleshooting**: what to try
- [ ] **Next steps**: where to go next

### `download-3d-print-files.html` (8)

- [ ] STL or 3MF?
- [ ] **Download, slice, print**: material e.g. PETG or PLA, layer height, infill, walls, supports
- [ ] **LED dragon staff: parts to print**: check: what it holds
- [ ] **LED dragon staff: parts to print**: how many
- [ ] **LED dragon staff: parts to print**: check
- [ ] **LED dragon staff: parts to print**: what it is: a guide for cutting the spoke bolts to 20 mm?
- [ ] **LED dragon staff: parts to print**: check: which tube, and where it goes
- [ ] **LED dragon staff: parts to print**: any other printed parts

### `install-firmware-and-app.html` (6)

- [ ] check
- [ ] **Step 3.1: Android**: link: Google Play or APK
- [ ] **Step 3.2: iPhone**: link: App Store or TestFlight
- [ ] **Step 3.3: Allow Bluetooth**: any other permissions the app asks for
- [ ] **Stay safe**: check
- [ ] **Troubleshooting**: USB driver note for your board, if any

### `led-dragon-staff-3d-model.html` (28)

- [ ] **Pebble hub**: check: what it holds
- [ ] **Pebble hub**: how many
- [ ] **Pebble hub**: e.g. PETG or PLA
- [ ] **Pebble hub**: e.g. 0.2 mm
- [ ] **Pebble hub**: %
- [ ] **Pebble hub**: yes/no, where
- [ ] **Pebble hub**: orientation
- [ ] **Lid**: check
- [ ] **Lid**: how many
- [ ] **Lid**: e.g. PETG or PLA
- [ ] **Lid**: e.g. 0.2 mm
- [ ] **Lid**: %
- [ ] **Lid**: yes/no, where
- [ ] **Lid**: orientation
- [ ] **Spoke bolt cutter (20 mm)**: what it is: a guide for cutting the spoke bolts to 20 mm?
- [ ] **Spoke bolt cutter (20 mm)**: how many
- [ ] **Spoke bolt cutter (20 mm)**: e.g. PETG or PLA
- [ ] **Spoke bolt cutter (20 mm)**: e.g. 0.2 mm
- [ ] **Spoke bolt cutter (20 mm)**: %
- [ ] **Spoke bolt cutter (20 mm)**: yes/no, where
- [ ] **Spoke bolt cutter (20 mm)**: orientation
- [ ] **End cap (20 mm tube)**: check: which tube, and where it goes
- [ ] **End cap (20 mm tube)**: how many
- [ ] **End cap (20 mm tube)**: e.g. PETG or PLA
- [ ] **End cap (20 mm tube)**: e.g. 0.2 mm
- [ ] **End cap (20 mm tube)**: %
- [ ] **End cap (20 mm tube)**: yes/no, where
- [ ] **End cap (20 mm tube)**: orientation

### `led-dragon-staff-part-end-cap.html` (7)

- [ ] **About this part**: check: which tube, and where it goes
- [ ] **About this part**: how many
- [ ] **About this part**: e.g. PETG or PLA
- [ ] **About this part**: e.g. 0.2 mm
- [ ] **About this part**: %
- [ ] **About this part**: yes/no, where
- [ ] **About this part**: orientation

### `led-dragon-staff-part-lid.html` (7)

- [ ] **About this part**: check
- [ ] **About this part**: how many
- [ ] **About this part**: e.g. PETG or PLA
- [ ] **About this part**: e.g. 0.2 mm
- [ ] **About this part**: %
- [ ] **About this part**: yes/no, where
- [ ] **About this part**: orientation

### `led-dragon-staff-part-pebble-hub.html` (7)

- [ ] **About this part**: check: what it holds
- [ ] **About this part**: how many
- [ ] **About this part**: e.g. PETG or PLA
- [ ] **About this part**: e.g. 0.2 mm
- [ ] **About this part**: %
- [ ] **About this part**: yes/no, where
- [ ] **About this part**: orientation

### `led-dragon-staff-part-spoke-bolt-cutter.html` (7)

- [ ] **About this part**: what it is: a guide for cutting the spoke bolts to 20 mm?
- [ ] **About this part**: how many
- [ ] **About this part**: e.g. PETG or PLA
- [ ] **About this part**: e.g. 0.2 mm
- [ ] **About this part**: %
- [ ] **About this part**: yes/no, where
- [ ] **About this part**: orientation

### `led-prop-battery-and-power.html` (4)

- [ ] **Which battery**: cell type and size, e.g. 18650, and capacity
- [ ] **Charging the battery**: how charging works on a strip build without the custom board
- [ ] **Wiring the switch**: check
- [ ] **The battery level divider**: 33k and 150k

### `wire-apa102-hd107-leds-to-esp32.html` (2)

- [ ] **Power the strip from the battery**: battery voltage, and whether the LEDs run straight from the cell
- [ ] **Power the strip from the battery**: wire size

## Pulled in from the older lists

Still-open items from `WEBSITE-TODO.md`, `TODO.md` and `MEDIA-AND-CONTENT-WISHLIST.md` are folded into the groups above (photos and videos, FAQ, spec tables, filming guide, kits/boards/spares, go-live steps, Search Console, Flutter web). Those files are unchanged; items already done since (start here page, web flasher, install page, gallery page, build guides, site map) are left out here.

