# Pixel Props website: to-do list

Last updated: 16 December 2026.

- `[x]` = done
- `[ ]` = still to do
- **Part done** = some of it works; the note says what is left

Tone for every page: friendly and helpful ("we want to help you"), not selling. No "first", "only" or "best" claims. Keep everything as simple as possible.

Files:
- `seo-site/`: the new SEO version of the site (not live yet)
- `pixelprops-website/pixelprops-website/`: the current live site
- `SEO-SITE-NOTES.md`: what changed in `seo-site` and the competitor review
- `MEDIA-AND-CONTENT-WISHLIST.md`: full photo and video shot list
- Audit report: `C:\esp\seo-audits\www.pixelprops.co.uk-audit\`


## Go live with the SEO site

- [x] SEO audit of the live site (score 62/100).
- [x] Build `seo-site`: keyword page names, titles, descriptions, H1s, alt text, sitemap, redirects.
- [x] New prop pages: LED dragon staff, LED pixel poi, smart LED hoop, LED pixel fans.
- [x] Dragon staff page leads with "one picture across all three spokes".
- [x] Friendly tone across all pages.
- [ ] Read through every page in `seo-site` on a phone and a PC.
- [ ] Test `.htaccess` on the host (Apache). Check it doesn't loop with any redirect the host already does.
- [ ] Sort HTTPS on the server (http and non-www should go to https://www.). The `.htaccess` does this once it works.
- [ ] Upload `seo-site` to the host. Keep a copy of the old site first.
- [ ] Check the old addresses (props.html, app.html etc.) redirect to the new ones.
- [ ] Set up Google Search Console, submit `sitemap.xml`, request indexing of the new pages.
- [ ] Get a free Google PageSpeed API key and re-run the audit to measure speed.
- [ ] Decide on the "New website coming soon" badge, the Laser Hoop placeholder text and the Ready / In development badges.
- [ ] Re-run the SEO audit about a month after going live (mid-January 2027).


## Props still to add (one page each)

Each page: what it is, photos, video, spec table, how to build it, what's in the app, and a link to its build guide and BOM.

- [x] LED dragon staff
- [x] Smart LED hoop
- [x] LED pixel poi (overview). **Part done:** needs the stick poi split out below.
- [x] LED pixel fans. **Part done:** only about 190 words; needs specs, photos and a video.
- [ ] Stick poi 36px
- [ ] Stick poi 72px (5050 LEDs)
- [ ] Stick poi 128HD
- [ ] Poi grenades
- [ ] Pixel handles
- [ ] Pixel sword
- [ ] Levi wand
- [ ] Contact poi (currently a section on the props page)
- [ ] Rope dart, laser poi, laser hoop (later)


## Build guides (one per prop)

Everything as simple and friendly as possible: short steps, a photo for every step, nothing assumed.

- [ ] A build page for each prop: tools needed, time it takes, difficulty, step-by-step with photos.
- [ ] BOM (bill of materials) for each prop: part, quantity, where to buy, rough cost. Also a download (CSV or PDF).
- [ ] Simple wiring diagrams for each prop, with clear graphics: each chip, switch, battery, LED strip and connector drawn and labelled, with wire colours.
- [ ] Two versions where it applies: with the custom Pixel Props board, and with off-the-shelf parts.
- [ ] 3D print files for each prop (STL), with print settings.
- [ ] "Common mistakes" box on each guide (wrong LED direction, data/clock swapped, battery polarity).
- [ ] A "start here" page: which prop to build first, what you need, skills needed.
- [ ] Soldering basics and safety page (lithium batteries, charging).


## Install and downloads

- [ ] Downloads page: Android APK, App Store link, firmware files, user guide PDF. **Part done:** there are app and firmware pages, but no download links on them.
- [ ] Install the app: step by step for Android (APK and Play Store) and iPhone.
- [ ] Flash the firmware the first time (USB): step by step with screenshots.
- [ ] Update over Wi-Fi: step by step (green bar, white flash).
- [ ] Set up a new prop in the app: prop type and LED count.
- [ ] Build a web flasher (flash from the browser, no tools to install).
- [ ] Troubleshooting page: won't connect, wrong colours, LEDs flicker, won't charge, won't update.
- [ ] Add Flutter to the website (web version of the app / PWA). It stalls on the second page.
- [ ] Changelog page for each firmware and app release.


## Kits, boards and spares

- [ ] Kits page: what each kit contains, which prop it builds, status (available / coming soon / ask in the group).
- [ ] Boards page: the Pixel Props board(s), dragon staff spoke board, what each connection does, photos and diagrams.
- [ ] Spares page: batteries, tethers, handles, ends, LED strips, chargers.
- [ ] Simple way to ask for one: link to the Facebook group / email, or a short form. Keep it friendly, not a shop.
- [ ] If selling: UK shipping, warranty / repairs, returns, privacy and terms pages.


## Photos and videos

See `MEDIA-AND-CONTENT-WISHLIST.md` for the full shot list.

- [ ] For each prop: lights-off photo, lights-on photo, long-exposure light-trail photo, POV picture photo, photo in someone's hand.
- [ ] Dragon staff video showing one picture across all three spokes. This is the main video for the site.
- [ ] A 30–60 second demo video for each prop, on YouTube with keyword titles, embedded on its page.
- [ ] App walkthrough video, and "put your own photo on the prop" video.
- [ ] Several props linked together video.
- [ ] Build guide videos.
- [ ] Community gallery: photos of people spinning Pixel Props (with permission).
- [ ] Give image files keyword names (e.g. `led-dragon-staff-long-exposure.jpg`).
- [ ] Embed the videos and add VideoObject schema (needs the upload dates).


## Helpful content

- [ ] FAQ page: battery life, how tough the props are, what pictures work, GIFs, which phones, what POV is, how to film LED props.
- [ ] Spec table on every prop page: LEDs, length/size, weight, battery, run time, charge time.
- [ ] "Which prop / which poi size is right for me?" page.
- [ ] "How to film LED props" guide (shutter 1/25–1/30 s, low ISO, LEDs at 12–25%, dark background).
- [ ] Downloadable POV picture packs for each prop and LED count.
- [ ] Community pattern gallery: share and download patterns (see the main TODO).
- [ ] News page: a short post for each firmware release.
- [ ] Testimonials from the Facebook group (with permission).
- [ ] Upload all designs so far.


## Getting found

- [ ] Link GitHub ↔ website both ways.
- [ ] Post in r/poi, Home of Poi forums and flow-arts groups (friendly, sharing the project).
- [ ] Send the open-source project to Hackaday.
- [ ] YouTube: keyword titles and descriptions with a link back to the matching page.
- [ ] Change `http://www.ledhoop.co.uk/` links to https if that site supports it.
- [ ] Optional: `llms.txt` so AI assistants can describe the project.
