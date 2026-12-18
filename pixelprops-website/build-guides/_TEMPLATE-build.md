# [Prop name]: build guide (fill-in sheet)

## How to fill this in

- Copy this file and name it after the prop, e.g. `led-pixel-poi-build.md`.
- Write after each `[fill in]`, replacing it. The hint in brackets says what to put.
- To skip a line (no tip, no warning), leave it blank. To skip a whole step, delete it.
- **Photos:** put them in `seo-site/images/build/`, using the names given (part photos in `images/build/parts/`, tools in `images/build/tools/`). Use the prop's keyword in each name, e.g. `led-pixel-poi-step-4-2-wiring.jpg`. Landscape 4:3 works best.
- Don't worry about formatting. When you're done, tell me and I'll turn it into the web page.

ESP32 pins the firmware uses (for reference):
- LED output 1: data GPIO 4, clock GPIO 12
- LED outputs 2 and 3: data 25 / clock 27, data 21 / clock 23
- LED output 4 (four-spoke dragon staff): data 19 / clock 22
- LEDs: APA102 or HD107 only (not SK9822), 144 LEDs per metre on every prop except the HD poi
- Motion sensor: SDA GPIO 5, SCL GPIO 18
- Battery level: GPIO 34 (and 35)

---

## Part 1: Before you start

### Step 1.1: What you will build
Photo: images/[prop-keyword].jpg
Text: [fill in] (two sentences: what the finished prop does)

### Step 1.2: Skills you need
Photo: images/build/[prop-keyword]-skills.jpg
Text:
- [fill in] (e.g. basic soldering)
- [fill in] (e.g. 3D printing)
- Using a phone app

### Step 1.3: How long it takes
Photo: images/build/[prop-keyword]-time.jpg
Skill required: [fill in] (Beginner / Intermediate / Advanced, shown as a bar under the heading)
Printing time: [fill in]
Build time: [fill in] (shown under the heading as "Time:", e.g. about 4 hours per side)

### Step 1.4: How the build goes
Photo: images/build/[prop-keyword]-overview.jpg
Text: Install the firmware first, then [fill in] (the main stages), then test before closing.

---

## Part 2: What you need (parts and tools)

### Step 2.1: Prop materials
Photo: images/build/parts/[prop-keyword]-materials.jpg

| Part | Qty | Notes | Where to buy | Rough cost | Photo filename |
|---|---|---|---|---|---|
| [fill in] | [fill in] | [fill in] | [fill in] | [fill in] | parts/[part-keyword].jpg |

### Step 2.2: Electronics
Photo: images/build/parts/[prop-keyword]-electronics.jpg

| Part | Qty | Notes | Where to buy | Rough cost | Photo filename |
|---|---|---|---|---|---|
| ESP32 board | 1 | 4, 8 or 16 MB flash, or the Pixel Props board | [fill in] | [fill in] | parts/esp32-board.jpg |
| [fill in] (LED strip: APA102 or HD107 only, 144 LEDs/m unless it is the HD poi, how many LEDs) | [fill in] | [fill in] | [fill in] | [fill in] | parts/[part-keyword].jpg |
| [fill in] (battery) | | | | | |
| [fill in] (switch, charger, wire, heat shrink…) | | | | | |

### Step 2.3: Tools
Photo: images/build/tools/tools-together.jpg

| Tool | Photo filename |
|---|---|
| Soldering iron, solder and flux | tools/soldering-iron.jpg |
| USB data cable and a computer | tools/usb-cable-computer.jpg |
| Phone with the Pixel Props app | tools/phone-app.jpg |
| [fill in] | tools/[tool-keyword].jpg |

### Step 2.4: Downloads
- 3D print files (STL): [fill in] (link, or delete)
- 3D print files: add this prop's section to download-3d-print-files.html (no GitHub links in build guides)
- Firmware: nothing to download, the web flasher installs it (install-firmware-and-app.html)

---

## Part 3: Flash the ESP32 first

(Usually the same for every prop: leave it as it is unless something is different.)

### Step 3.1: Plug in the bare board
Photo: images/build/[prop-keyword]-flash-01-usb.jpg
Text: Plug the bare ESP32 board into your computer with a USB data cable.

### Step 3.2: Install with the web flasher
Photo: images/build/pixel-props-web-flasher.png
Text: Open the web flasher in Chrome or Edge, press Connect, choose the board, then Install.
Warning: Don't unplug the board while it's installing.

### Step 3.3: Check it shows up in the app
Photo: images/build/[prop-keyword]-flash-02-app.png
Text: Power the board again and check it appears in the Pixel Props app.

---

## Part 4: Build the [prop name]

### Step 4.1: [fill in] (step title)
Photo: images/build/[prop-keyword]-step-4-1-[what].jpg
Text: [fill in] (2 to 4 short sentences)
Tip:
Warning:

### Step 4.2: Wire it up
Photo: images/build/[prop-keyword]-step-4-2-wiring.jpg
Text: [fill in] (which wire goes to which pin)
Tip:
Warning:

### Step 4.3: [fill in] (copy this block for more steps)
Photo: images/build/[prop-keyword]-step-4-3-[what].jpg
Text: [fill in]
Tip:
Warning:

---

## Part 5: Finish and test

### Step 5.1: Test before closing
Photo: images/build/[prop-keyword]-step-5-1-test.jpg
Text: In the app's Prop settings, set the prop type to [fill in] and the LED count to [fill in]. Check every LED lights.
Warning: Only close it up when everything works.

### Step 5.2: Put it together
Photo: images/build/[prop-keyword]-step-5-2-assembly.jpg
Text: [fill in]

### Step 5.3: Updates over Wi-Fi
Text: From now on, new firmware comes over Wi-Fi from the app (Install new prop software).

---

## Stay safe
- Never short a lithium battery's + and -.
- Charge with a proper charger, and don't leave it charging unattended.
- Solder in a ventilated room.
- [fill in] (anything special for this prop)

## Common mistakes
- Soldering before installing the firmware.
- [fill in]

## Troubleshooting
| What you see | What to try |
|---|---|
| [fill in] | [fill in] |
