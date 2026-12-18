# SEO site: changes and competitor review (16 Dec 2026)

The new site is in `seo-site\`. It started as a copy of `pixelprops-website\pixelprops-website\` (the local copy, which has one difference from the live site: a placeholder Laser Hoop text on the props page). The original files are untouched. Nothing has been uploaded.

## Files changed in seo-site

| File | Change |
|---|---|
| props.html → **led-pixel-props.html** | Renamed. New title/description, H1 "Every LED pixel prop, one system.", keyword intro, H2s "Pixel Hoop: smart LED hoop", "LED Pixel Poi", "LED Dragon Staff", "LED Pixel Fans", a "More about…" button in each of those 4 sections, ItemList schema now points to the new pages |
| app.html → **led-prop-app.html** | Renamed. New title/description, H1 "The Pixel Props LED prop app" |
| firmware.html → **esp32-led-prop-firmware.html** | Renamed. New title/description, H1 "One open-source ESP32 firmware for every LED prop." |
| hardware.html → **diy-led-pixel-prop-hardware.html** | Renamed. New title/description, H1 "What is inside an LED pixel prop." |
| videos.html → **led-pixel-prop-videos.html** | Renamed. New title/description, H1, keyword H2 per video, intro names the props shown |
| index.html | New title/description, H1 "LED pixel props that light up your flow.", new first paragraph, new "What are LED pixel props?" section linking to the 4 prop pages, "The props" → "Our LED pixel props" |
| about.html | New title only |
| now-and-next.html, progress.html | Links/tagline/footer/alt only |
| All pages | Every internal link, canonical and og:url updated; home links go to `/`; header tagline "LED flow props" → "LED pixel props"; new footer column linking the 4 prop pages; keyword alt text on all 17 images |
| **led-dragon-staff.html** (new) | Main keyword page (≈450 words): LED dragon staff / LED pixel staff / LED pixel dragon staff / pixel dragon staff. Spokes, GIF animations, spoke board, firmware/app. Product + BreadcrumbList schema |
| **led-pixel-poi.html** (new) | Poi 36/72/128HD, contact poi, video link, Product schema |
| **led-hoop.html** (new) | Hoop specs, history, video link, Product schema |
| **led-pixel-fans.html** (new) | Fans (≈190 words: the site has few facts about them yet), Product schema |
| sitemap.xml | 13 URLs with new names, lastmod 2026-12-16 |
| .htaccess (new) | 301s: http→https, no-www→www, /index.html→/, the 5 old page names → new names. Nothing else |

All new text uses only facts already on the site. Product schema has no price, availability or ratings.

## Left alone (your call)
- "New website coming soon" badge, the Laser Hoop placeholder text, the Ready / In development badges, design, CSS and JS.
- Main menu: the 4 new pages aren't in it (it's already full). They're linked from the home page, props page and footer.
- VideoObject schema: the videos have no upload dates, which Google requires, so I left it out. Videos are still links rather than embeds.
- Security headers (HSTS etc.): not added.

## Not tested
- The .htaccess hasn't been run on Apache. Test it on the host first: if the server already redirects or `mod_rewrite` is off it could loop or 500.
- I checked links in a local server and looked at the home, dragon staff and props pages in a browser, not every page on mobile.

## Competitor review

**Ignis Pixel (ignispixel.com)** is the strongest SEO competitor. It's a shop with 14 languages, GBP currency and one page per product. Each product page has a technical spec table (pixels/LEDs, rows per second, length, weight, battery mAh, brightness, run time), a "set includes" list, downloads (software, PDF guide, picture pack), a demo video, a product FAQ and reviews. The site also has a long FAQ (durability, battery, images, GIFs, music sync, how to film LED props), a compare-models page, warranty, shipping and returns pages, a support centre and trust lines ("12,000+ items sold", review score). Keywords it targets: pixel poi, digital poi, LED props, pixel staff, LED juggling.

**Pyroterra** (pyroterra.com → pyroterra.cz) is mainly a Czech fire and light show company. Its Visual Poi pages are thin and image-heavy, and sales go to the Lighttoys shop (which blocked my fetch). Its strong point is **visualpoi.zone**: a community pattern library with over 6,000 graphics, author profiles and uploads.

**EasyPixel**: I couldn't find its site (easypixel.pro / .com.ua / easypixelpoi.com don't exist; easy-pixel.com has an expired certificate). If you have the address, I'll review it.

Home of Poi (the big retailer) and Flowtoys also rank for "LED dragon staff" and "pixel poi".

### What Pixel Props is missing, and how to get above them
1. **Spec tables on every prop page** (LED count, length, weight, battery, run time, rows/s). Ignis ranks partly on this. You only have bullet points, and the fans page has almost none.
2. **FAQ page with FAQ schema**: battery life, durability, what images work, GIFs, POV, which phone, "how is this different from Ignis/Flowtoys". Questions match how people search.
3. **"How to film LED props" guide**: Ignis gets traffic from this. Easy to write, and it brings in links.
4. **Pattern / image library** (downloadable POV images per prop and LED count), copying visualpoi.zone. Pages like this attract links and come up in searches for "pixel poi images".
5. **Build guides** (your "coming shortly"): "DIY LED dragon staff", "DIY pixel poi ESP32". Nobody else ranks for open-source/DIY. This is your niche, and Adafruit's tutorials show demand.
6. **Comparison pages**: "Pixel Props vs Ignis Pixel poi", "best LED dragon staff" (fair, factual).
7. **Embedded videos per prop**, plus new videos with keyword titles on YouTube ("LED dragon staff animation").
8. **Trust/conversion**: a clear "how to get one / waitlist" route, a photo gallery of the community, testimonials from the Facebook group.
9. **Policy pages** if you sell: warranty, shipping (UK), returns, privacy.
10. **Links**: get listed on Home of Poi forums, r/poi, flow-arts directories and Hackaday (open-source ESP32 projects do well there). Link GitHub ↔ site.
11. **Blog / changelog** per firmware release ("Firmware 2.7: animated GIFs on the dragon staff"). Fresh, keyword-rich and easy to keep up.
12. Later: Google Search Console + sitemap submit, and a PageSpeed API key so the audit can measure speed.

Sources: ignispixel.com (home, Poi 104 HD product page, FAQ), pyroterra.cz, pyroterra.cz/visual-poi, visualpoi.zone, homeofpoi.com product listings, flowtoys.com dragon staff listing, Adafruit Learn POV guides.
