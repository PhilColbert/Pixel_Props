# Pixel Props: to-do list

Last updated: 15 December 2026, checked against the code.

- `[x]` = done
- `[ ]` = still to do
- **Part done** = some of it works; the note says what is left

**** My dump of stuff

Gemini has micro and dma access…. Be good to share clk?


Still amount to standby


Phone prop controller , fades, colours , patterns , hits of colours . Hues, words , smiles etc  - like a drum kitt
Password protect connection for prop 
New sequencing page for multiple props with music waveform.
Main is driving everything
Remember we could have a satellite transmitter.




Transmitter - https://www.printables.com/model/127253-t-beam-v1x-case-for-meshtastic/files - page on website about this how to set up and buy .


See if we can create the diagnostic page to tell me what the staff is doing
Order dragon tubing
Hd107s hd bars
First update - wifi no saved stuff, why
Paid app subscriptyion
Find esp32 watch and sort 
Led pulsing in update
Sort flasher leds 
Add swapping pins into prop settings
3d viewer different colours for website.
Black noise remover - extreme 
Environment for esp32/s3
Change sliderfs to nice graphic ones, brightrness to have a 1-7 with 67 in the red. Info icon next to it 
Need to be able to choose led count for dragon
Startup - bat lights - 7 and nice rainbow effect 
Add practice ends to site for sale 



Needs 3rd bolt on cover.
End caps center sort need more pla 
Wiring tube for pogo
Look into making rails a bit bigger, angled off the deck, to get more weight in right place
Maybe reduce hub weight a little ?


Move to dma and one clk wire
CREATE multiple board compilation env



## Test next

In the firmware but not yet confirmed on a real prop:

- [x] 4-bit patterns (e.g. the atom) still look right with the smaller colour table. 8-bit ones do.


## Firmware

### Dragon animations

- [ ] Keep both ends of the staff on the same frame: share the start time over Bluetooth and work out the frame from the clock.
- [ ] On the ESP32-PICO-V3-02 (2MB PSRAM), a whole animation could be kept in memory.
- [ ] Compression for images and animations (line compression for BMPs), for more image space. **Marked as important.**

### General
Move uploader into pixelprops.
Make first page of dragon have moving gfx mad thing

- [ ] sort all custom cards out abd ability to go into seq
- [ ] upload music to see the graph and show current sequence against, let user map seq to music
- [ ] Add ability to create a release with the esp32 silent and ble downt to a min
- [ ] Add the accelerometer code to the poi and hoop.
- [ ] When the prop isn't moving, switch all LEDs off apart from a power-saving sequence. **Part done:** the dragon plays its standby rainbow. Still to add to the poi, and to save power.
- [ ] Look into GPIO wake with the current USB dev board.
- [ ] Last session stats: speeds, accelerometer info? On the other CPU, maybe save as we go, then on the next connection open and transfer to the app. The app stores dates, times used and all info.
- [ ] Angle of spokes (later).
- [ ] Test the battery voltage against the ADC and confirm. Think we need two resistors, can't remember.

### More than one prop

- [ ] Multiple prop upload: show on the start screen that one is connected, then work out the best way to sync them all.
- [ ] Add a pattern delay for the master when slaves are connected, so they match.
- [ ] Be able to run different patterns on connected props (2 sequences or something).

## Free up RAM

Measure first, and don't change anything without a clear yes.

More flash storage doesn't give more RAM. Only about 34K is spare in normal use (64K free during an update, after the 30K pattern buffer is released).

- [ ] Measure first: at start-up, print the free heap, the largest single free block, and each task's unused stack, so the real numbers are known. **Part done:** the free memory and largest block are printed; the task stacks aren't.
- [ ] Bluetooth task stacks: `CONFIG_BT_BTC_TASK_STACK_SIZE` and `CONFIG_BT_BTU_TASK_STACK_SIZE` are 16384 each. Try 6-8K each. Saves about 16-20K. Check the stacks don't overflow.
- [ ] Fewer Bluetooth connections: `CONFIG_BTDM_CTRL_BLE_MAX_CONN=9` and `CONFIG_BT_ACL_CONNECTIONS=7`. Try 3-4 (phone, the other end of the staff, multi-prop). Saves about 5-10K. Check multi-prop still connects.
- [ ] `sequence_to_save[7000]` is always in RAM. Borrow it only while a sequence is being received. Saves 7K. Careful: it also holds the default sequence.
- [ ] Move the default start-up sequence out of RAM. At the moment it is typed into `sequence_to_save[7000]` (main.cpp line 251), so the whole 7K sits in RAM from power-on. Keep the default as a `const` string, which stays in flash, and copy it only when it's needed (writing `/sequence.seq` the first time). Then `sequence_to_save` can be borrowed only while a sequence is loaded or received (item above). Saves about 7K. Check the first-run write and sequence uploads still work.
- [ ] `CONFIG_BTDM_SCAN_DUPL_CACHE_SIZE=200`: reduce. Saves about 1-2K.
- [ ] Bigger job: switch from Bluedroid to NimBLE Bluetooth. Saves about 50K or more, but all the prop's Bluetooth code changes.

## Starter patterns

Starter patterns held by the app instead of the firmware. **Part done.**

- [ ] One starter pack per prop type. The current built-ins are strips for hoops and poi; the dragon needs its own 71x71 starter image.
- [ ] Packs are chosen by prop type (e.g. `starter_h`, `starter_d` for the dragon).
- [ ] After a Wi-Fi update: the new firmware downloads the starter patterns and sequence itself (it has just used Wi-Fi, so the details work). It knows it has just updated by keeping the last firmware version it ran in its settings; a different version means "just updated", done once. Only files missing from the prop are fetched, so the user's own patterns are never overwritten. If it fails, it tries again at the next few start-ups. Done by the main firmware, not the updater (the updater has about 23K spare and no file-system code).
- [ ] After Reset prop from the app: the app sends them over Bluetooth.
- [ ] Replace the last hardcoded pattern with one made by the program, plus one simple sequence. Should the updater install the sample patterns and sequence at boot, or the main app, or something?

## App

### Patterns and sequences

- [ ] Share a pattern with people. **Part done:** My Patterns can be shared as one backup; sharing a single pattern isn't there yet.
- [ ] Before a reset, check whether to save the sequence and My Patterns. **Part done:** it offers a patterns backup, but not the sequence.

### Image editor

- [ ] Add a banner: text that fills the space, with length, colour and font, and a scroll bar on the bottom of the pixels to move. **Part done:** there is a Text tool.
- [ ] Any picture on the staff: choose an effect such as pulse, colour cycle, flicker, glitch, neon start-up, shatter, melt or burn. Add as a filter in the app.

### Set-up and look

- [ ] Add fans to the dragon selector.
- [ ] Add a start-up question: what size of dragon or fans, how many pixels, and the size of the black circle.
- [ ] Create a how-to when you open the app for the first time, showing how to work it, plus a video and manual.
- [ ] Different colour themes.
- [ ] Test on smaller phones and in landscape mode.
- [ ] Check on other phones.
- [ ] AI to restructure the code into readable sections.

### "Start from" picture ideas

- [ ] Search the web for pictures (option 1): type keywords, see a grid of pictures, tap one and it goes through the Photo size page (frame or dragon circle, then "How it will look").
  - Use Pixabay with the illustration and vector filters, as bold, simple pictures look far better on LEDs than photos. (Unsplash and Pexels are mostly photos.)
  - Pixabay pictures are free to use. Searching needs a key: don't put it in the app, but route searches through the website (ledhoop.co.uk), which also allows changing providers without an app update.
  - Only works when the phone is online.
- [ ] AI-made pictures (option 3): type what you want and an AI image service draws it in an LED-friendly style (bold, simple, bright colours on black), then it goes through the Photo size page.
  - Gives any subject and the best-looking results, but costs money for every picture.
  - Needs an account with an AI image service, and the key kept on the website (ledhoop.co.uk), not in the app.
  - Only works when the phone is online. Decide on a limit per user to control the cost.

- [ ] Just thought of a cool idea: load your favourite AI and say "create me a star image with rainbow or whatever and upload to my prop", and it would appear, if it can hear you or if you had a Bluetooth mic on. You could change patterns with voice. **Part done:** voice commands can already change patterns.

## Website

- [ ] Sort HTTPS. We also need to make auto-update on the server or my PC.
- [ ] Look at SEO for the website. **Part done:** page descriptions, `sitemap.xml` and `robots.txt` are there.
- [ ] Build a web flasher.
- [ ] Add a downloads page for the APK and firmware. **Part done:** there are app and firmware pages, but no download links on them.
- [ ] Add Flutter to the website. It stalls on the second page? It pairs the prop, so can we work with that to make the web version work? Then I can just install it on iPhone as a PWA, or go to Wi-Fi?
- [ ] Upload all designs so far.

## Hardware

- [ ] Look into a latch circuit, and order parts.
- [ ] Create a wiring diagram for all props, and build instructions.
- [ ] Battery cap: the wire is bent from the wire entrance back on itself, then uncoils as we take the lid off. Knotted both at the bottom of the hub and inside the cap. Ask AI for more ideas?
- [ ] Fallback if the thread (items 520-540) fails testing: snap-fit instead. A blob/bump on the outside of the cap engages a matching blob/recess inside the tube. The TPU hub flexes outward to let the blob pass, then snaps back to hold the cap. Not designed yet, sizes TBD.

### New chip (ESP32-S3)

- [ ] Battery divider: the S3 reads up to about 3.1V, but the current 183/150 divider gives about 3.4V at 4.2V. Change it (for example two equal resistors) and the number in getBattery().

### USB on the props (no more taking them apart)

- [ ] Future props: wire the USB socket's data lines to the board, not just charging. On the S3, D- goes to GPIO19 and D+ to GPIO20 (no extra chip). On a classic ESP32 you need a USB-serial chip plus the auto-reset transistors.
- [ ] USB-C socket with 5.1k resistors on CC1/CC2; keep a known data cable with the props.
- [ ] Make BOOT (GPIO0) reachable (a tiny button or a pad) to recover a prop if the firmware stops USB working.

### Big storage for animations: SD NAND

An "SD NAND" chip is a soldered-on chip that works exactly like an SD card: no socket to shake loose, built-in wear levelling and ECC.

- [ ] Buy to test: Adafruit SPI Flash SD Card - XTSD (ADA4899), £9.20 for 512MB at The Pi Hut (also 2GB and 4GB). Wire 3V, GND, SCK, MOSI, MISO, CS to the AtomS3R and use the normal ESP32 Arduino SD library. 1-bit SPI only, a few MB/s, enough for dragon frames.
- [ ] Measure read speed and the time to load one dragon frame (71x71, about 5KB).
- [ ] For our own board later: bare chips such as CS Semiconductor CSNP4GCR01 (4Gb, about 480MB usable, under £3 at LCSC, 6x8mm LGA-8), wired in 4-bit SD mode for about 15MB/s reads.
- [ ] 480MB holds about 95,000 dragon frames (about an hour at 30 frames a second).

### Our own circuit board (later)

- [ ] Based on the ESP32-S3-PICO-1-N8R8 (7x7mm; 8MB flash and 8MB PSRAM inside; no flash chip or crystal needed). It's the same chip as the AtomS3R, so the firmware carries over.
- [ ] On the board: USB-C straight to GPIO19/20; a BOOT pad or button; a lithium charger chip (about 1A for the 16650) with protection; a 3.3V regulator good for 500mA+; a battery divider on an ADC1 pin; a BMI270 IMU close to the spin axis; 6 LED pins under 32; SD NAND for patterns and animations.
- [ ] Follow Espressif's hardware design guidelines for the antenna. Keep the antenna area clear and away from carbon, or use a U.FL socket and an external antenna.
- [ ] If they are ever sold: a board using the bare chip needs its own radio certification. A pre-certified module (for example ESP32-S3-WROOM-1-N16R8) avoids most of that.
- [ ] 8MB of flash is enough for the 120-pattern limit (about 5.7MB of storage after the 576K updater and the 1792K firmware). Use SD NAND for long animations rather than a bigger flash chip.

### Community and location

- [ ] Spinners nearby on a map: opt-in "I'm out spinning" check-in sent to a small server (for example on ledhoop.co.uk). Show only a rough area, expire check-ins after about an hour, one tap to hide. Tap a dot to ask to join.
- [ ] Think about more people joining, user groups, community etc.
- [ ] Community pattern gallery: share and download patterns through the same website.
- [ ] Find my prop: the app saves where the phone was when it last saw each prop, and shows Bluetooth signal strength to help find it.

### Fitness

- [ ] Use the motion sensor (MPU9250 code already reads it) to count spins, spin speed, active time, turns, stalls, drops (jolt then still) and throws (free fall), and how much you have run the prop. The app collects them after each session and shows charts and streaks. Calories only as a rough estimate.
- [ ] Heart rate colours: props change colour with heart rate from a smartwatch or chest strap (read by the phone, sent over Bluetooth).

### Sound and lighting

- [ ] Sound reactive: start with the phone's microphone (the app finds the beat and sends pulse / change-pattern commands). Later, a small I2S microphone on the ESP32-S3 board.
- [ ] DMX: Art-Net/sACN on the prop itself is tight for RAM with Bluetooth on. Instead, the phone or a small ESP32 bridge box receives DMX and passes it on to the props.
- [ ] Choreography timeline: line patterns up against a music track in the app; all props play the show in time.

### Multi-prop and games

- [ ] ESP-NOW sync: direct ESP32-to-ESP32 radio (no router), lower delay than the Bluetooth master/slave link. Also helps keep both dragon ends on the same frame.
- [ ] Colour jump game: point or flick your prop at another spinner's prop and your colour jumps across to theirs. Ways to do it:
  - Simple: a "throw" flick (from the motion sensor) sends the colour to the nearest prop (strongest radio signal over ESP-NOW or Bluetooth).
  - Compass: use the magnetometer heading to pick which prop you're pointing at (needs to know where each prop is; rough).
  - Real pointing: an infrared LED in the tip and an IR receiver on each prop, like laser tag. Most accurate, needs new hardware.
  - Game modes: tag (whoever has the colour is "it"), pass the colour round a circle, team colours.
- [ ] Flow battle: two spinners' props score each other's tricks from the motion data.
- [ ] Crowd mode: the audience picks the pattern from their phones (a vote sent to the performer's app).
- [ ] Tutorial mode: the prop lights up to show the next move or where to catch.

### Prop behaviour

- [ ] Gesture control: shake to change pattern, hold still to dim (ties in with "switch LEDs off when not moving").
- [ ] POV that keeps its shape: use the gyro to match line timing to spin speed, so images don't stretch or squash. **Part done:** the dragon does this and stays upright. Still to do for the poi and hoop.
- [ ] Long-exposure camera mode in the app for light-trail photos.

### More ideas

- [ ] Throw sync: the motion sensor spots when a prop is in the air (free fall) and tells the other props, so they all switch pattern together at the moment of the throw. ESP-NOW would be quicker than Bluetooth.
- [ ] Move shortcuts: set moves (quick flick, double tap on the handle, full stop) each switch to a chosen pattern. Later, a "record a move" button in the app so you teach the prop your own move and pick its pattern.
- [ ] Gravity patterns: colours act like liquid or sand, pooling at the bottom when you slow down and flung to the ends when you spin fast. Or long trails at speed that break into sparkles as you slow.
- [ ] Still hoop pattern: the pattern stays fixed in the air while the hoop turns, so it looks like it isn't moving. The prop tracks its own rotation (gyro) and shifts the pattern the other way; use the magnetometer to stop it drifting.
- [ ] Blend when close: props that are near each other (radio signal strength) blend colours as they pass. (Fairly easy.)
- [ ] Breathing mode: a slow glow that follows slow, gentle flow, for meditative spinning. (Fairly easy.)
- [ ] Trick counter: the prop flashes gold when you land a move cleanly. (Medium: needs move recognition.)
- [ ] Paint mode: wave the prop and it leaves a pattern hanging in the air. (Hard: needs precise position tracking, which cheap sensors struggle with.)
- [ ] Selfie sync: the phone camera triggers a strobe pattern so photos come out sharp.
- [ ] Kids' mode: big, gentle, slower patterns.
- [ ] Busking mode: a tap on the prop plays a rainbow "thank you" burst when someone tips.
- [ ] Crowd noise: the phone's microphone hears applause or cheering and makes the props flare up.
- [ ] Voice control: say "fire" or "rainbow" and the phone tells the prop to switch; it could also spell your words across the prop as text. A Bluetooth earbud mic hears you better than a phone in your pocket. Phones can use an earbud and the props (Bluetooth Low Energy) at the same time, but test the delay with several props connected. **Part done:** the app has voice commands, e.g. "change pattern to cloud 5", "brightness 3".
- [ ] Low battery warning: a gentle flash before the battery runs out mid-show.
- [ ] Follow the leader: everyone's props copy the spinner in the middle.
- [ ] Time and weather patterns: warm colours at sunset, cool at night, or patterns that follow the weather (from the phone).
- [ ] Left-behind alarm: the prop notices it has lost the phone's Bluetooth signal and starts flashing, so the phone doesn't need to do anything. Bluetooth Low Energy can stay connected all day with little battery use.
- [ ] Poi plane colours: the head changes colour with spin direction (forwards or backwards), so the trails show your planes.
- [ ] Poi pairs: two poi sync so colours mirror, clash or swap when they cross.
- [ ] Hoop speed colours: colour shifts with spin speed, or one bright spot stays facing the audience as the hoop turns.
- [ ] Fire mode: copies real fire poi: flickering orange that dims as you slow down. Good for practising safely before going onto real fire.
- [ ] Duet mode: two spinners' props take turns leading, swapping who sets the pattern.
- [ ] Practice timer: the prop changes colour every few minutes to remind you to switch hands or try a new move.
- [ ] Colour tag by getting close: pass the colour by bringing your prop close to someone else's (radio signal strength, no extra hardware). Or a jam mode where a whole group passes one colour round the circle like a ball of light.

### Dragon staff

- [ ] Tilt colours: each end changes colour or pattern depending on whether it is tilted up or down (or level). One end goes up as the other goes down, so the two ends naturally show different colours, e.g. fire red going up and ice blue going down, or a different pattern for each.
  - How: use the accelerometer axis that points **along the staff** on each end, so it reads gravity as the staff tilts (about +1 g pointing up, -1 g down, 0 level). The spinning doesn't affect it. With the sensor as fitted now the staff spins about **y**, so that is the axis to use (it was planned as z).
  - Ideas: blend smoothly between two colours with the tilt; switch pattern past a set angle; each end has its own setting (ties in with the left / right end settings).
- [ ] Animations that change colour with spinning speed, or maybe throws.
These four are made as animated GIFs in `images/dragon`. They don't react to the spin yet:
- [ ] Counter-spin spiral: looks as if it is turning backwards against the staff.
- [ ] Hypno spiral: a two-colour spiral that seems to pull inwards.
- [ ] Portal / vortex: swirling purple and blue that seems to suck inward.
- [ ] Star warp: dots streaming outward from the centre, like hyperspace.

### Hoop

- [ ]  spinw ith the prop so it shows a still hoop
- [ ]  add gravity features.

## Next projects

### 1. Orbit mode on the poi (type `1`)

A full single picture, swept like the dragon.

- [ ] Option B (chosen): the prop loads a **square** picture (128x128 now, 200x200 later) into RAM.
  - For each column, work out the angle from a fixed speed (later the gyro). LED `i` is at radius hand gap + `i` x 3.1 mm. Pick that pixel (reuse the `dragonDraw` maths with 1 spoke).
  - Settings: `*ft rps`, `*ft gap` (default 15 cm, ask for the real value).
  - Trigger: filename prefix `o_` (quickest).
- [ ] Option A (no firmware change): convert the full picture to a polar strip first, 1 turn = N columns. Best at about 1,000 columns (`*ft col=1000`), about 129 KB. The app limit that blocked this has been fixed. RLE8 could shrink mostly black designs about 3x (decoded in the firmware, later).
- [ ] The gyro will be added to the poi later: swap the fixed speed for the measured angle (the dragon already has `dragon_gyro_rps` and angle tracking).

### 2. SPI + DMA LED driver for the poi (type `1`)

Use a git worktree, branch `dma-spi-driver`.

- [ ] First get a baseline from a prop: `LED speed: N columns/s, show() N us`.
- [ ] Write the new driver alongside the old one, off by default, switched on by a setting. Report it in the LED speed line.

| Speed | Time per 128-LED column | Faster by |
|---|---|---|
| Now (bit-bang, about 160 ns/bit) | about 0.7 ms | |
| 10 MHz | about 0.42 ms | 1.7x |
| 13.3 MHz | about 0.32 ms | 2.2x |
| 20 MHz | about 0.21 ms | 3.3x |

- The APA102-2020 datasheet gives a maximum of 15 MHz. The ESP32's GPIO-matrix SPI output goes up to 40 MHz (80/n steps).
- Flash room is now about 71 KB. More savings if needed: `HOOP_DEBUG` off (about 10-30 KB), Wi-Fi Enterprise off (about 15-30 KB), `ESP_ERR_TO_NAME_LOOKUP` off (about 5-10 KB), NimBLE (about 100-150 KB, risky).


## Done

- [x] 2.7.026: the dragon's standby rainbow runs smoothly, with no jerk when the picture changes.
- [x] 2.7.022: no dark gap between the start-up rainbow and the first picture.
- [x] 2.7.021: the picture angle adjustment (`*dtrim`, and the slider in the app).
- [x] A Wi-Fi update still works on the latest firmware.
- [ ] 
### Dragon (15 December 2026)

- [x] Pictures stay upright while spinning: gravity calibration (`*dup`), with the angle shown in the app.
- [x] Choose the gyro's spin axis (`*dx`, `*dy`, `*dz`), with y as the default.
- [x] Swap spokes 2 and 3 if they are wired the wrong way round (`*dpins`).
- [x] Faulty motion sensor found and replaced.
- [x] Standby dragon pauses: fixed in 2.7.026 (see Test next).

### Animations

- [x] Send an animated GIF to the dragon.
- [x] The app turns a GIF into one tall 8-bit BMP of 71x71 frames, and the prop plays one frame at a time on a timer.
- [x] The app reads the GIF's frames and timing, resizes to 71x71, crops to the circle and uses one palette for all frames.
- [x] Longer animations: uploads go straight to flash, and the prop reads one frame at a time from there. The app allows up to 50 frames. (Done with the tall BMP, so every frame has the same delay, not its own.)

### Memory and Bluetooth

- [x] Colour table cut from 3000 to 256 entries in `Bitmap.h`. Saves 8,232 bytes of RAM.
- [x] Big files are written straight to flash instead of making `pattern_to_save` (30K) bigger.
- [x] Looked at Bluetooth transmit power: already set to the maximum, +9 dBm.

### App

- [x] Share a sequence with people.
- [x] Ask to save the sequence when leaving, if you haven't.
- [x] Zoom in and out in the image editor.
- [x] Image picker: move and resize the circle in small steps, with the view following it.
- [x] Stretch an image to fit the pixel display.
- [x] Show the size of an image in KB.
