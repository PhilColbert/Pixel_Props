# DIY laser poi: how to build it: fill-in sheet

Draft made from best guesses. Fix anything marked [P to confirm], then ask Claude to update the page.

Skill required: Advanced [P to confirm]
Build time: [P to confirm: about 3 hours per poi]

## Part 1: Before you start

### Step 1.1: What you will build
Photo: images/build/laser-poi-finished.jpg
Text: Poi with lasers.
Text: [P to confirm: check this description]
Text: This guide builds one poi. Repeat it for the second one.

### Step 1.2: Skills you need
Photo: images/build/skills-soldering.jpg
- Basic soldering: wires onto pads, then heat shrink
- 3D printing, or someone who can print the parts for you
- Using a phone app
- No coding: the firmware is ready to install
Tip: Skill level guess: Advanced [P to confirm: check]

### Step 1.3: How long it takes
Photo: images/build/laser-poi-parts-laid-out.jpg
- Building: [P to confirm: about 3 hours per poi]
- Installing the firmware: a few minutes

### Step 1.4: How the build goes
Photo: images/build/laser-poi-overview.jpg
Text: First you install the firmware on the bare ESP32 board and check it appears in the app. Then you print the head, fit and wire the laser modules, fit the electronics and battery, test everything, and close it up. [P to confirm: check]

---

## Part 2: What you need (parts and tools)

### Step 2.1: Prop materials
Photo: images/build/parts/laser-poi-materials.jpg
Text: [P to confirm: one line about the materials]

### Step 2.2: Electronics
Photo: images/build/parts/laser-poi-electronics.jpg
Text: [P to confirm: one line]

### Step 2.3: Tools
Photo: images/build/tools/tools-together.jpg
Text: A basic soldering kit covers most of it.

### Step 2.4: Downloads
Photo: images/build/downloads-page.png
- 3D print files [P to confirm: add this prop to the downloads page]
- The firmware: nothing to download, the web flasher installs it
- The Pixel Props app

---

## Part 3: Flash the ESP32 first

### Step 3.1: Plug in the bare board
Photo: images/build/flash-01-usb.jpg
Text: Plug the bare ESP32 board into your computer with a USB data cable.

### Step 3.2: Install with the web flasher
Photo: images/build/pixel-props-web-flasher.png
Text: Open the web flasher in Chrome or Edge. Press Connect, choose the board's USB port, then Install. Full instructions are on the install page.
Warning: Don't unplug the board while it is installing.

### Step 3.3: Check it shows up in the app
Photo: images/build/flash-02-app.png
Text: Power the board again and check it appears in the Pixel Props app.

---

## Part 4: Build the laser poi

### Step 4.1: Print the head
Photo: images/build/laser-poi-print-the-head.jpg
Text: Print the poi head parts. [P to confirm: guess: check how you do it]

### Step 4.2: Fit the lasers
Photo: images/build/laser-poi-fit-the-lasers.jpg
Text: Fit the laser modules in the head. [P to confirm: guess: check how you do it]

### Step 4.3: Fit the electronics and battery
Photo: images/build/laser-poi-fit-the-electronics-and-battery.jpg
Text: The board, switch and battery go in the head. [P to confirm: guess: check how you do it]

### Step 4.4: Wire it up
Photo: images/build/laser-poi-wiring.jpg
Text: Battery + goes through the switch to the board and the LED power. See our LED wiring guide and battery and power guide.
Text: Cover every joint with heat shrink.

---

## Part 5: Finish and test

### Step 5.1: Test before closing
Photo: images/build/laser-poi-test.jpg
Text: In the app's Prop settings, set the prop type to laser poi and the LED count to [P to confirm: how many lasers], then try a pattern and check every LED lights.
Warning: Only close it up when everything works.

### Step 5.2: Put it together
Photo: images/build/laser-poi-assembly.jpg
Text: [P to confirm: how it closes up]

### Step 5.3: Check the balance
Photo: images/build/laser-poi-balance.jpg
Text: A spinning prop should be evenly balanced, or it wobbles. See our balancing guide. [P to confirm: what to balance on this prop]

### Step 5.4: First light
Photo: images/build/laser-poi-first-light.jpg
Text: Send a pattern or picture from the app and try it out in a dark room.

### Step 5.5: Updates over Wi-Fi
Photo: images/build/app-wifi-update.png
Text: From now on, new firmware comes over Wi-Fi: in the app, open Install new prop software and enter your Wi-Fi details.

---
