# How to make a build guide for the next prop

The dragon staff guide (`seo-site/build-led-dragon-staff.html`) is the model. `seo-site/build-template.html` is the same page with every prop detail swapped for an orange **[P to confirm: …]** note. The template page has `noindex` so search engines skip it, and it isn't in the sitemap or menus.

## The layout (keep it the same for every prop)

1. **Contents box** with jump links to every part and step, and a count of ticked steps per part.
2. **Progress card**: "3 of 21 steps done", a progress bar, a "Start the build / Continue where you left off" button, "Copy my progress link" and "Reset progress".
3. **Part 1: Before you start**: what you will build, skills you need, how long it takes, how the build goes.
4. **Part 2: What you need (parts and tools)**: prop materials and electronics as tables with a picture for each part, the tools with pictures, and the downloads.
5. **Part 3: Flash the ESP32 first**: plug in the bare board, install with the web flasher, check it shows up in the app. Always before any soldering.
6. **Part 4: Build the [prop]**: one step per job. The wiring diagram and pin table go inside the wiring step.
7. **Part 5: Finish and test**: test before closing, put it together, first use, Wi-Fi updates.
8. **Stay safe**, **Common mistakes**, **Troubleshooting** (a "what you see / what to try" table), **Next steps**.

Each step has:

- a photo (or a dashed "Photo to come" box showing the description and the file name to use)
- 2 to 4 short sentences, or a short list
- an optional blue **Tip** or orange **Warning**
- a **Done?** tick box

Steps get links like `#step-4-3` (part 4, step 3), so you can send someone straight to one step.

## Progress ticks

- Ticks are saved in the visitor's browser only (`localStorage`, one entry per guide). There is no account and no cookies, and nothing is sent anywhere.
- "Copy my progress link" makes a link like `build-led-dragon-staff.html#done=1-1.1-2.3-1`. Opening it on another device adds those ticks there, then tidies the address bar.
- "Reset progress" asks on the page (Yes / Cancel) before clearing the ticks.
- If you add, remove or reorder steps, the step numbers change, so some people's ticks may move to a different step. Try to add new steps at the end of a part.

## Making the next guide

The guides are made by a small script, so the header, menu, footer and styles always match the rest of the site.

1. Open `tools/build_guide.py`. Copy the `dragon = dict(...)` block, rename it (for example `poi = dict(...)`), and fill in the new prop's text, parts, tools, steps and pins. Use `conf('…')` for anything still to check; it shows as an orange **[P to confirm: …]** note.
2. Add a `render(poi, 'build-led-pixel-poi.html')` line at the bottom, and a CSV block if you want a parts list download.
3. Run it from the `seo-site` folder:

   ```
   cd seo-site
   python ../tools/build_guide.py
   ```

4. For the wiring diagram, copy `tools/wiring_svg.py`, change the parts and pins, and run it with the output file:

   ```
   python ../tools/wiring_svg.py diagrams/led-pixel-poi-wiring.svg
   ```

5. Add the new page to `sitemap.xml`, link it from the prop's own page with a "Build your own" section, and from the LED props drop-down if you like.

If you'd rather edit by hand, copy `build-template.html` and replace the orange notes. Keep the class names (`step`, `done-box`, `part`), because the progress script relies on them.

## Rules for the content

- **Only facts you know.** Anything unsure stays an orange **[P to confirm: …]** note until checked. Never guess part numbers, battery sizes, prices or shops.
- **GPIO pins** come from the firmware (`pixelprops/main/main.cpp`). The current ones are listed below.

  | Connection | GPIO |
  |---|---|
  | LED output 1 (data / clock) | 4 / 12 |
  | LED output 2 | 25 / 27 |
  | LED output 3 | 21 / 23 |
  | LED output 4 (4-spoke dragon) | 19 / 22 |
  | Motion sensor (SDA / SCL) | 5 / 18 |
  | Battery level | 34 (and 35) |

- **LEDs**: always say APA102 or HD107 only. Don't suggest SK9822 or other look-alikes. Strips are 144 LEDs per metre on every prop except the HD poi.
- **Friendly tone**: "we are happy to help", no sales talk, no "first / only / best".
- **Photo file names** use keywords: `images/build/led-pixel-poi-step-4-2-wiring.jpg`. Part photos go in `images/build/parts/`, tools in `images/build/tools/`.
- **Wire colours** are the same in every diagram: red for +, grey for GND, green for data, yellow for clock, purple for the motion sensor and light blue for the battery level.
- **No HowTo structured data** until the steps and photos are final. Each page has a BreadcrumbList only.

## Files

| File | What |
|---|---|
| `seo-site/build-led-dragon-staff.html` | Dragon staff build guide |
| `seo-site/build-template.html` | Blank template (noindex) |
| `seo-site/diagrams/led-dragon-staff-wiring.svg` | Dragon staff wiring diagram |
| `seo-site/bom/led-dragon-staff-bom.csv` | Dragon staff parts list (opens in Excel) |
| `tools/build_guide.py` | Makes the guides, the template and the CSV |
| `tools/wiring_svg.py` | Makes the dragon staff wiring diagram |
