# LED dragon staff: build guide (fill-in sheet)

## How to fill this in

- Write after each `[fill in]`, replacing it. The hint in brackets says what to put.
- Things marked **(from repo – check)** I took from the firmware, site or notes. Correct them if they're wrong, or delete the mark if they're right.
- To skip a line (no tip, no warning), leave it blank.
- **Photos:** put them in `seo-site/images/build/`, using the file name given (part photos in `images/build/parts/`, tools in `images/build/tools/`). Landscape 4:3 works best, and JPG is fine.
- Don't worry about formatting. When you're done, tell me and I'll turn it into the web page.

---

## Part 1: Before you start

### Step 1.1: What you will build
3D model: led-props-stl/pixel-dragon-staff/3-spoke/COMPLETE-pixel-dragon-3-spoke.stl (turn and zoom; only shows once it has loaded)
Photo underneath: images/led-dragon-staff-3-spoke-head.jpg (already on the site)
Text: A dragon staff with three or four LED spokes at each end. The spokes share one picture: each draws its own slice, and the motion sensor keeps it steady and upright. It plays patterns, sequences, your own pictures and animated GIFs from the app. After the first install, updates come over Wi-Fi. (from repo – check)

One side: This guide builds one side (one end) of the staff. Both ends are identical, so repeat the steps for the other end.
Tip: You could print the second end in a different colour, for show or to make the staff your own.

### Step 1.2: Skills you need
Photo: images/build/led-dragon-staff-skills-soldering.jpg
Text:
- Basic soldering: wires onto pads, then heat shrink
- 3D printing, or someone who can print the parts for you
- Using a phone app
- No coding: the firmware is ready to install
- [fill in] (anything else, or leave blank)
Tip: New to soldering? Practise on a spare bit of LED strip first.

### Step 1.3: How long it takes
Photo: images/build/led-dragon-staff-time-parts-laid-out.jpg
Skill required: Intermediate
Printing time: [fill in] (roughly how many hours)
Build time: about 4 hours per side (about 8 hours for both ends)
Installing the firmware: a few minutes

### Step 1.4: How the build goes
Photo: images/build/led-dragon-staff-overview.jpg
Text: First you install the firmware on the bare ESP32 board and check it appears in the app. Then you print the ends, wire the spokes, sensor and power, test everything, and close it up.
Tip: Decide on three or four spokes per end before you buy: it changes how many LED strips and spoke tubes you need. You choose it in the app's Prop settings.

---

## Part 2: What you need (parts and tools)

### Step 2.1: Prop materials
3D viewer: the dragon staff in 3D (led-props-stl/pixel-dragon-staff/3-spoke/COMPLETE-pixel-dragon-3-spoke.stl). If it can't load it shows images/led-dragon-staff-3-spoke-head.jpg.
Text: The physical parts of the staff, for one end. Click a printed part's name to open its own page, with the part in 3D, the download and how to print it.
Link: Open the 3D model and parts (led-dragon-staff-3d-model.html). Each printed part, its file, counts and print settings are listed there: edit DRAGON_PARTS and PRINT_SETTINGS in tools\build_guide.py.

| Part | Qty | Notes | Where to buy | Rough cost | Photo filename |
|---|---|---|---|---|---|
| 3D printed: Pebble hub (links to led-dragon-staff-part-pebble-hub.html) | [fill in] | The hub at the end of the staff that the spokes fit into. [fill in] (what it holds) | Print it yourself: download | [fill in] (filament cost) | parts/led-dragon-staff-pebble-hub.jpg |
| 3D printed: Lid (links to led-dragon-staff-part-lid.html) | [fill in] | The lid that closes the hub. [fill in] (check) | Print it yourself: download | [fill in] | parts/led-dragon-staff-lid.jpg |
| 3D printed: Spoke bolt cutter (20 mm) (links to led-dragon-staff-part-spoke-bolt-cutter.html) | [fill in] | [fill in] (what it is: a guide for cutting the spoke bolts to 20 mm?) | Print it yourself: download | [fill in] | parts/led-dragon-staff-spoke-bolt-cutter.jpg |
| 3D printed: End cap (20 mm tube) (links to led-dragon-staff-part-end-cap.html) | [fill in] | A cap for the end of a 20 mm tube. [fill in] (which tube, where it goes) | Print it yourself: download | [fill in] | parts/led-dragon-staff-end-cap.jpg |
| Staff tube | 1 | [fill in] (material, length, diameter) | [fill in] | [fill in] | parts/led-dragon-staff-tube.jpg |
| Spoke tubes or rails | 6 or 8 | One per spoke: 3 or 4 at each end. [fill in] (what they are, how long) | [fill in] | [fill in] | parts/led-dragon-staff-spoke-tube.jpg |
| Battery cap | 1 | [fill in] (is this the lid above, or a separate part? threaded or snap-fit? notes say a snap-fit is being tried) | [fill in] | [fill in] | parts/led-dragon-staff-battery-cap.jpg |
| Lead, for the balance weights (made in Part 4) | [fill in] (how much) | [fill in] (rod, sheet or offcuts?) | [fill in] | [fill in] | parts/led-dragon-staff-lead.jpg |
| Balance weights | [fill in] | [fill in] (notes mention M3 lead slugs) | [fill in] | [fill in] | parts/led-dragon-staff-weights.jpg |
| [fill in] (anything else) | | | | | |

### Step 2.2: Electronics
Photo: images/build/parts/led-dragon-staff-electronics.jpg

| Part | Qty | Notes | Where to buy | Rough cost | Photo filename |
|---|---|---|---|---|---|
| ESP32 board | 1 | Any ESP32 with 4, 8 or 16 MB flash, or the Pixel Props board (charger built in, micro USB). Must bring out GPIO 4, 12, 25, 27, 21, 23, 5, 18, 34, plus 19 and 22 for four spokes (from repo – check). [fill in] (which board you use) | [fill in] | [fill in] | parts/esp32-board.jpg |
| APA102 or HD107 LED strip, 144 LEDs/m | 3 spokes per end: 180 LEDs (1.25 m). 4 spokes per end: 232 LEDs (1.61 m) | 30 LEDs per spoke on a three-spoke staff, 29 on a four-spoke staff. APA102 or HD107 only, 6.94 mm spacing | [fill in] | [fill in] | parts/apa102-led-strip-144.jpg |
| MPU9250 motion sensor breakout | 1 | Keeps the picture still and upright. Without it the dragon uses the speed slider (from repo – check) | [fill in] | [fill in] | parts/mpu9250-motion-sensor.jpg |
| Lithium battery | [fill in] | [fill in] (cell type and size; notes mention a 14500) | [fill in] | [fill in] | parts/lithium-battery.jpg |
| On/off switch | 1 | [fill in] (type) | [fill in] | [fill in] | parts/switch.jpg |
| USB charger board | 1 | Not needed with the Pixel Props board. [fill in] (which charger) | [fill in] | [fill in] | parts/usb-charger-board.jpg |
| Resistor 33 kΩ | 1 | Battery level divider, top. Worked out from the firmware sum 183/150 (from repo – check; the TODO says "can't remember") | [fill in] | [fill in] | parts/resistor-33k.jpg |
| Resistor 150 kΩ | 1 | Battery level divider, bottom (from repo – check) | [fill in] | [fill in] | parts/resistor-150k.jpg |
| Silicone wire for power | [fill in] | [fill in] (gauge) | [fill in] | [fill in] | parts/silicone-wire.jpg |
| Thin wire for data and clock | [fill in] | [fill in] (gauge) | [fill in] | [fill in] | parts/thin-wire.jpg |
| Connectors | [fill in] | [fill in] (which, if any) | [fill in] | [fill in] | parts/connectors.jpg |
| Heat shrink | a few | Covers every joint | [fill in] | [fill in] | parts/heat-shrink.jpg |
| [fill in] (anything else) | | | | | |

Tip: Buy one spare ESP32 board: they are cheap, and handy if one turns out faulty.
Warning: Use APA102 or HD107 LEDs only. Other LEDs such as SK9822 look similar but won't work properly with Pixel Props.

### Step 2.3: Tools
Photo: images/build/tools/tools-together.jpg

| Tool | Photo filename |
|---|---|
| Soldering iron, solder and flux | tools/soldering-iron.jpg |
| Wire strippers | tools/wire-strippers.jpg |
| Side cutters | tools/side-cutters.jpg |
| Multimeter | tools/multimeter.jpg |
| Heat gun or lighter for heat shrink | tools/heat-gun.jpg |
| 3D printer (or printed parts from the group) | tools/3d-printer.jpg |
| USB data cable and a computer | tools/usb-cable-computer.jpg |
| Phone with the Pixel Props app | tools/phone-app.jpg |
| Small digital scale (0.1 g), for balancing the spokes | tools/digital-scale.jpg |
| Drill (a drill press makes it easier) | tools/drill.jpg |
| 2.5 mm drill bit (for M3 threads) | tools/drill-bit-2-5mm.jpg |
| 3.3 mm drill bit (for M4 threads) | tools/drill-bit-3-3mm.jpg |
| M3 tap and M4 tap, with a tap wrench | tools/m3-m4-taps.jpg |
| Disposable gloves, for handling lead | tools/gloves.jpg |
| Safety glasses | tools/safety-glasses.jpg |
| Flame torch | tools/flame-torch.jpg |
| Lead cutter (strong scissors will do) | tools/lead-cutter.jpg |
| [fill in] (anything else, e.g. glue) | |

### Step 2.4: Downloads
Photo: images/build/downloads-page.png
No GitHub links here: it looks too complicated for beginners.
- 3D print files: download-3d-print-files.html#dragon-staff (one Download button per part)
- Firmware: nothing to download, the web flasher installs it (install-firmware-and-app.html)
- The Pixel Props app: led-prop-app.html
- Wiring diagram: diagrams/led-dragon-staff-wiring.svg (done)

---

## Part 3: Flash the ESP32 first

Intro: Do this before any soldering. If the bare board takes the firmware and shows up in the app, you know it's good.

### Step 3.1: Plug in the bare board
Photo: images/build/led-dragon-staff-flash-01-usb.jpg
Text: Plug the ESP32 board into your computer with a USB cable. Nothing else connected to it yet.
Tip: Some USB cables only charge. If nothing happens, try another cable.
Warning:

### Step 3.2: Install with the web flasher
Photo: images/build/pixel-props-web-flasher.png
Text: Open the web flasher in Chrome or Edge, press Connect, choose the board's USB port, then Install. Full instructions: install-firmware-and-app.html
Tip:
Warning: Don't unplug the board while it's installing.

### Step 3.3: Check it shows up in the app
Photo: images/build/led-dragon-staff-flash-02-app.png
Text: Power the board again, open the Pixel Props app and look in the list of props nearby. If it's there, the board is ready to build with.
Tip: [fill in] (e.g. what name a new board shows up as)

---

## Part 4: Making the lead weights
Intro: Small lead weights are what you use to balance the spokes. You make them from lead, then drill and tap a thread so they screw firmly into place.

### Step 4.1: What the weights are
Photo: images/build/led-dragon-staff-weights-finished.jpg
Text: A small piece of lead with a threaded hole, so it screws into place and won't move when the staff spins.
Where they fit: [fill in]
Which thread goes where (M3 or M4): [fill in]
Size and weight of one weight: [fill in]
Warning: Lead is toxic. Gloves and safety glasses, no eating or drinking while working, wash hands, keep away from children and pets, sweep up shavings.

### Step 4.2: Cut the lead
Photo: images/build/led-dragon-staff-weights-cut.jpg
Text: Cut with a lead cutter, or strong scissors.
What the flame torch is used for: [fill in]
Warning: Flame torch: heat-proof surface, nothing flammable nearby, safety glasses, don't breathe fumes, keep water away from hot lead, let it cool before touching.
What lead you start from (rod, sheet...): [fill in]
How long each piece is: [fill in]

### Step 4.3: Drill the hole
Photo: images/build/led-dragon-staff-weights-drill.jpg
Text: 2.5 mm for M3, 3.3 mm for M4 (standard tap drill sizes). Clamp it, drill slowly and straight.
Anything else (e.g. drill right through or not): [fill in]

### Step 4.4: Tap the thread
Photo: images/build/led-dragon-staff-weights-tap.jpg
Text: Tap in a tap wrench, gently (no cutting fluid needed, lead is soft), backing off every turn or two.

### Step 4.5: Check and trim
Photo: images/build/led-dragon-staff-weights-weigh.jpg
Text: Check the thread on its screw, weigh it, file a little off for lighter ones.
Target weights: [fill in]
Screws used (size, length): [fill in]

---

## Part 5: Build the dragon staff
Intro: These steps build one end of the staff. When it is done, repeat them for the other end: both ends are identical.

### Step 5.1: Print the parts
Photo: images/build/led-dragon-staff-step-4-1-printed-parts.jpg
Text: Print the two staff ends and the battery cap. [fill in] (material, infill, supports, layer height)
Tip: Both ends are the same part, so you can print them in different colours for show, or to personalise your staff.
Warning:

### Step 5.2: Prepare the LED spokes
Photo: images/build/led-dragon-staff-step-4-2-led-spokes.jpg
Text: For this end, cut three lengths of 30 LEDs (three-spoke) or four lengths of 29 LEDs (four-spoke), so six or eight in total for both ends. Cut across the copper pads. Tin the four pads (+, GND, data, clock) at the hub end of each. [fill in] (how each strip is held in its spoke tube or rail)
Tip: The arrows on the strip point away from the hub. LED 1 sits nearest the staff. (from repo – check)
Warning:

### Step 5.3: Why balance matters
Photo: images/build/led-dragon-staff-balance-why.jpg
Text: Now the spokes are made, balance them before wiring. If one spoke is heavier than the others, the staff pulls to that side as it spins. The spokes on each end should match each other; the two ends are matched later. More: balance-a-spinning-led-prop.html

### Step 5.4: Weigh every spoke
Photo: images/build/led-dragon-staff-balance-weigh.jpg
Text: Weigh each finished spoke (strip, tube and end cap) on a 0.1 g scale, write the weights down and find the heaviest.

### Step 5.5: Even them out (static balance)
Photo: images/build/led-dragon-staff-balance-add-weight.jpg
Text: What has to match is each spoke's weight multiplied by its distance from the centre, so weight near the tip counts most. Add weight to the lighter spokes until they match the heaviest.
How close they need to be: [fill in] (within how many grams)
Weight used: [fill in] (M3 lead slug or washers? how much does one slug weigh?)
How much difference each mm of position makes: [fill in] (a note mentions about 0.74 g per mm: what does that figure refer to?)
How the weight is fixed: [fill in] (glue, tape or a screw?)

### Step 5.6: Line them up (dynamic balance)
Photo: images/build/led-dragon-staff-balance-spacing.jpg
Text: Weights at the same distance along every spoke; spokes square to the staff and evenly spaced (120° on three spokes, 90° on four).

### Step 5.7: Wire the spoke strips
Photo: images/build/led-dragon-staff-step-4-3-spoke-wires.jpg
Text: Each spoke has its own data and clock pins; all spokes share + and GND. Spoke 1 to GPIO 4 (data) and 12 (clock), spoke 2 to 25 and 27, spoke 3 to 21 and 23. Four-spoke staff: spoke 4 to GPIO 19 (data) and 22 (clock). (from repo – check)
Second end of the staff: [fill in] (how the spokes at the other end are wired: same pins in parallel, in series, or their own board?)
Tip: Spokes 2 and 3 swapped? No need to re-solder: type *dpins in the app's diagnostics screen. (from repo – check)
Warning:

### Step 5.8: Wire the motion sensor
Photo: images/build/led-dragon-staff-step-4-4-motion-sensor.jpg
Text: Four wires: 3.3V, GND, SDA to GPIO 5 and SCL to GPIO 18. (from repo – check)
Where it sits: [fill in] (where in the staff the sensor goes, and which way round)
Warning: Use 3.3V, not 5V. [fill in] (check this for the breakout you use)

### Step 5.9: Wire power, switch and battery level
Photo: images/build/led-dragon-staff-step-4-5-power.jpg
Text: Battery + goes through the switch to the board and the LED power rail. The two resistors make the battery level divider into GPIO 34. Cover every joint with heat shrink. (from repo – check)
[fill in] (where the switch and charging socket go)
Warning: Fit the switch before connecting the battery, and never let + and - touch.

### Step 5.10: [fill in] (add more steps if needed, or delete this one)
Photo: images/build/led-dragon-staff-step-4-6-[what].jpg
Text: [fill in]
Tip:
Warning:

---

## Part 6: Finish and test

### Step 6.1: Test before closing
Photo: images/build/led-dragon-staff-step-5-1-test.jpg
Text: Hold the staff still while it switches on: the motion sensor measures its still reading at start-up. In the app's Prop settings, set the prop type to dragon staff, the LED count to 30 and 3 spokes (or 29 and 4 spokes for a four-spoke staff). Save, then check every spoke lights the right way round and the battery level shows. (from repo – check)
Warning: Only close the staff up when everything works.

### Step 6.2: Put it together
Photo: images/build/led-dragon-staff-step-5-2-assembly.jpg
Text: [fill in] (where the electronics and battery go, how the ends and spokes fit on)

### Step 6.3: Match the two ends
Photo: images/build/led-dragon-staff-balance-ends.jpg
Text: Once both ends are built, weigh each complete end and add weight to the lighter one.
Where on the end the weight goes: [fill in]

### Step 6.4: Check the whole staff balances
Photo: images/build/led-dragon-staff-step-5-3-balance.jpg
Text: Rest the finished staff on one finger at its middle. It should sit level. If one end drops, add weight to the other end (step 6.3).

### Step 6.5: First spin
Photo: images/build/led-dragon-staff-step-5-4-first-spin.jpg
Text: Send a picture from the app and spin it in a dark room. If the picture smears or turns, see Troubleshooting.
Tip: Bold, simple pictures with a few bright colours look best. (from repo – check)

### Step 6.6: Test spin and look for wobble
Photo: images/build/led-dragon-staff-balance-slow-motion.jpg
Text: Spin it gently, then film it in slow motion on a phone. If one side swings out, that side is heavy.

### Step 6.7: Updates over Wi-Fi
Photo: images/build/led-dragon-staff-step-5-5-wifi-update.png
Text: From now on, new firmware comes over Wi-Fi: in the app, open Install new prop software and enter your Wi-Fi details. (from repo – check)

---

## Stay safe
- Never short a lithium battery's + and -. Tape the ends while you work.
- Use a battery with protection, charge it with a proper charger, and don't leave it charging unattended.
- Don't use a battery that is swollen, dented or gets hot.
- Solder in a ventilated room, and put the iron back in its stand every time.
- LEDs at full white get hot and draw a lot of current: keep the brightness sensible.
- Check the staff for loose parts before spinning near people.
- Lead is toxic: gloves when making the weights, wash your hands, no eating or drinking, keep it away from children and pets.
- Flame torch: heat-proof surface, nothing flammable nearby, safety glasses, keep water away from hot lead, let it cool before handling.
- [fill in] (anything else)

## Common mistakes
- Soldering before installing the firmware.
- Using SK9822 or other look-alike LEDs: use APA102 or HD107 only.
- Setting 3 spokes in the app on a four-spoke staff, or 4 on a three-spoke one.
- Strip the wrong way round: LED 1 must be at the hub end.
- Data and clock swapped on a spoke: that spoke stays dark or flickers.
- SDA and SCL swapped: the prop can't find the motion sensor.
- Closing the staff before testing every spoke.
- Moving the staff while it switches on.
- [fill in] (any you've seen people make)

## Troubleshooting
| What you see | What to try |
|---|---|
| The web flasher can't find the board | Another USB cable or port, Chrome or Edge. [fill in] (driver note for some boards?) |
| The board doesn't show up in the app | Check it's powered and the install finished. Reopen the app, keep the phone close. |
| One spoke stays dark | Check + and GND, then data and clock. LED 1 at the hub end. |
| Spokes 2 and 3 are swapped | Type *dpins in the app's diagnostics screen (from repo – check) |
| The picture smears or turns | Switch off and on holding it still. [fill in] (the app setting for spin direction / axis) |
| No motion sensor found | Check 3.3V, GND, SDA/SCL not swapped. The dragon still works with the speed slider. |
| Battery level looks wrong | Check the divider resistors and the wire to GPIO 34. [fill in] (how to calibrate) |
| [fill in] | [fill in] |
