byfree# Pixel Props: to-do list



PROJECT: Pixel Props POV firmware (ESP32, ESP-IDF 6.1.1 + Arduino core 4.x, FastLED) Repo: C:\esp\pixelprops-repo (GitHub PhilColbert/Pixel_Props, public; "Claude outputs/" is gitignored) pixelprops\ = firmware, flutter\ = app (separate app chat), updateoldprop\ = Wi-Fi updater MY RULES: only change what I ask; ask before changing behaviour/settings/libraries/partitions; Wi-Fi (OTA) updating must keep working; every changed line ends with // 2.7; +1 versionBuild per firmware change; after edits list every file/change and what is untested. Only one chat edits main.cpp at a time; re-read it before editing.

FIRMWARE NOW: 2.7.009 (built 10 Dec: 1,754,576 bytes, ~78.5 KB free in 1792K app slot; committed

pushed as 01b299a; NOT yet flashed/tested on a prop)
2.7.007: built-ins reduced to !00fabricbl + no-pattern logo (images.h, BUILTIN_PICTURES=1, PATTERN_FILE_NO=1). Old "!NNname" (01-19) plays file "/name", else the logo. New start sequence = fabricbl only (only when a prop has no sequence). Saved ~71 KB.
2.7.008: dragon's 3 spokes sent in parallel (DragonSpokeLeds group 0..2, SPOKE_GROUP 3); ~2.2x faster send. Poi (single strip) unchanged. PC-tested bit-for-bit vs old driver.
2.7.009: tick is uint32_t (main.cpp + Bitmap.h/.cpp displayRow); any picture length plays in full; pwr scan covers whole picture; "! len N: jumps/cut 256" warning removed. CHECK AFTER FLASHING: version 2.7.009; fresh prop shows fabricbl; old !05 entry -> logo then picture after upload; dragon 3 spokes all modes + DRAGON_DEBUG frames/s ~doubles; t04len100 no jump; poi OK; Wi-Fi update OK.

APP CHAT HAS BEEN / NEEDS TO BE TOLD (Claude outputs\APP CHAT - firmware 2.7.007 samples.md, sample_sequence.json): first-connection prompt to upload 19 sample pictures (assets, names without .bmp) + sample sequence; manual button; only !00 built in from 2.7.007; editor grid lines washed out (_GridPainter, use black / hide zoomed out); keep exact pixels for 128-wide imports; FIND THE "over 30 KB" IMPORT CHECK and use Constants.propUploadLimit ({-u} = free storage - 8 KB). Firmware already streams >30 KB uploads to flash.

FINDINGS:

Photos look bad mainly from no gamma (lab gam=0). Try *ft gam=22, blk=8 on 2.7.006+.
App speed 100% = pattern_delay 250 us -> ~0.7 ms/column (~11 repeats/turn at 1 turn/s); mid speeds (~55%) only ~2 repeats/turn (why t22mandala looked smeared).
Bit-bang ~160 ns/bit -> ~0.7 ms per 128-LED column; at 1 turn/s pixels ~square at tip.
Storage after reflash: ~1,600 KB on 4 MB props; 16 MB props plenty.
Existing bug, not fixed: Bitmap.cpp 4-bit path writes px twice (px2 unused).
Test images in Claude outputs\poi128 tests: t16bloom, t17-19 neon, t20sunmoon, t21hexstar, t22mandala (+v2, v3; 12-fold polar, needs speed 100%), t23feather4/8 (polar 4/8-fold, *ft col=700, 1 turn/s, hand gap assumed 15 cm; feather4 is 47 KB -> needs app limit fix).

NEXT SESSION 1: "ORBIT MODE" (full single picture swept like the dragon) on type '1'

Option B chosen: prop loads a SQUARE picture (128x128 now, 200x200 later) into RAM; per column, angle from fixed speed (later gyro); LED i at radius (hand gap + i*3.1 mm); pick pixel (reuse dragonDraw maths, 1 spoke). Settings *ft rps, *ft gap (default 15 cm, ask real value). Trigger: filename prefix "o_" (quickest). Build 2.7.010.
Alternative A (no firmware): pre-convert full picture to polar strip, 1 turn = N columns; sweet spot ~1,000 columns (*ft col=1000) = ~129 KB; needs app limit fix. RLE8 could shrink mostly-black designs ~3x (firmware decode, later).
Gyro will be added to the poi later: swap fixed speed for measured angle (dragon already has dragon_gyro_rps / angle tracking).

NEXT SESSION 2: SPI + DMA LED driver for type '1' (use a git worktree, branch dma-spi-driver)

APA102-2020 datasheet max 15 MHz; ESP32 GPIO-matrix SPI out up to 40 MHz (80/n steps). Expect 10 MHz ~0.42 ms, 13.3 MHz ~0.32 ms, 20 MHz ~0.21 ms per 128-LED column.
New driver alongside, off by default, switch via setting; report in LED speed line.
First get baseline "LED speed: N columns/s, show() N us" from a prop.
Flash room now ~78.5 KB. Further savings if needed: HOOP_DEBUG off (~10-30 KB), Wi-Fi Enterprise off (~15-30 KB), ESP_ERR_TO_NAME_LOOKUP off (~5-10 KB), NimBLE (~100-150 KB, risky).

Last updated: 1 December 2026. Tick a box by changing `[ ]` to `[x]`.

## 1. Housekeeping
- [ ] Commit and push the latest app changes (`flutter/lib/pages.dart` differed from GitHub on 28 Nov). Run `git status` first.
- [ ] Work only in `pixelprops-repo`. Treat the older project folders as backups, and delete them only when you're sure.
- [ ] Keep any flash backups private, as they may contain passwords.
- [ ] Check the public repo for anything private. `flutter_native_integration.env` is on GitHub; it is a generated file that held local folder paths when last checked.
- [ ] Check whether the old public repo `PhilColbert/pixelprops` should stay public (its contents haven't been checked).

## Next tests on the prop (changes from 1 December)
- [ ] Commit and push `flutter/lib/preview_cache.dart` (the animated thumbnail fix).
- [ ] A normal pattern upload to any prop still works (uploads up to 30,000 bytes still go through the RAM buffer).
- [ ] Send an animated GIF to the dragon. On the serial monitor look for `streamed straight to flash` (if it's over 30K), then `OK (animation, N frames ...)`, then `Dragon: animation ...` when it plays.
- [ ] Colour table now 256 entries: check an 8-bit pattern (e.g. a dragon upload or the cat) and a 4-bit one (e.g. the atom) still look right.
- [ ] Animated thumbnails in My Patterns no longer jump about.

## 2. To decide (don't change without a clear yes)
- [ ] Reduce the colour table: `CRGB palette[3000]` to `[256]` in `Bitmap.h`. Saves 8,232 bytes of RAM.
- [ ] After an update the app shows "Done" and says to restart the app. Decide whether you still want a "Restart app" pop-up.
- [ ] Speed up Wi-Fi updates (Bluetooth stays on).
- [ ] Secure the updates. They use plain HTTP, and no check that the file is genuine was found.
- [ ] More image space: try an 8MB or 16MB board.
- [ ] More image space: line compression for BMPs.
- [ ] Smaller update-only program: build a test one and measure it.

## 3. Known code issues (not fixed)
- [ ] Line counter `tick` stops at 255: lines after 256 aren't reached in continuous playback, and some shorter images can jump when it wraps.
- [ ] Number of LEDs: the text from the app has no end marker before it is converted to a number.
- [ ] Wi-Fi name and password buffers on the prop are 32 characters. The update form limits entry to 31, but the prop itself doesn't check.
- [ ] If an update stops early, the prop can keep retrying.
- [ ] A changed Wi-Fi name is only loaded when the prop starts.

## 4. Dragon staff: animated GIFs

The app turns the GIF into frames and the prop plays one frame at a time, so the animation runs while the IMU keeps the picture still.

- [ ] Try first (quick): the app turns the GIF into one tall 8-bit BMP, with 71x71 frames stacked top to bottom. The prop sees a dragon image that is a whole number of 71-pixel frames tall and draws one frame at a time on a timer. Uses the existing upload, storage and BMP reader. Limited by the 30K upload buffer: about 5 frames at 8-bit, or 11 at 4-bit.
- [ ] Then (longer animations): use a proper animation file: a small header (size, frame count, one shared palette, the delay for each frame), then the frames. The prop writes it to flash as it arrives instead of collecting it in RAM, so it is only limited by storage: about 300 8-bit frames on a 4MB prop. Play by reading one frame (about 5K, about 1.3 ms) into a second buffer while the current frame is drawn.
- [ ] In the app, convert GIF to frames with the Dart `image` package: read the frames and delays, resize to 71x71, crop to the circle, and make one palette for all frames so colours don't flicker.
- [ ] Only change frame at the top of a turn, so you never see half of one frame and half of the next.
- [ ] Keep both ends of the staff on the same frame: share the start time over Bluetooth and work out the frame from the clock.
- [ ] On the ESP32-PICO-V3-02 (2MB PSRAM), a whole animation could be kept in memory.

## 5. Free up RAM (measure first, don't change without a clear yes)

More flash storage doesn't give more RAM. Only about 34K is spare in normal use (64K free during an update, after the 30K pattern buffer is released).

- [ ] Measure first: at start-up, print the free heap, the largest single free block, and each task's unused stack, so the real numbers are known.
- [ ] Bluetooth task stacks: `CONFIG_BT_BTC_TASK_STACK_SIZE` and `CONFIG_BT_BTU_TASK_STACK_SIZE` are 16384 each. Try 6-8K each. Saves about 16-20K. Check the stacks don't overflow.
- [ ] Fewer Bluetooth connections: `CONFIG_BTDM_CTRL_BLE_MAX_CONN=9` and `CONFIG_BT_ACL_CONNECTIONS=7`. Try 3-4 (phone, the other end of the staff, multi-prop). Saves about 5-10K. Check multi-prop still connects.
- [ ] Colour table CRGB palette[3000] to [256] in Bitmap.h. Saves 8.2K. (Same as the item in section 2.)
- [ ] `sequence_to_save[7000]` is always in RAM. Borrow it only while a sequence is being received. Saves 7K. Careful: it also holds the default sequence.
- [ ] Move the default start-up sequence out of RAM. At the moment it is typed into `sequence_to_save[7000]` (main.cpp line 251), so the whole 7K sits in RAM from power-on. Keep the default as a `const` string, which stays in flash, and copy it only when it's needed (writing `/sequence.seq` the first time). Then `sequence_to_save` can be borrowed only while a sequence is loaded or received (item above). Saves about 7K. Check the first-run write and sequence uploads still work.
- [ ] `CONFIG_BTDM_SCAN_DUPL_CACHE_SIZE=200`: reduce. Saves about 1-2K.
- [ ] Bigger job: switch from Bluedroid to NimBLE Bluetooth. Saves about 50K or more, but all the prop's Bluetooth code changes.
- [ ] Don't enlarge pattern_to_save (30K) on the current ESP32. It would leave almost no RAM free. For big files, write uploads straight to flash instead (section 4).
- [ ] To think about: starter patterns held by the app instead of the firmware.
  - Idea: the firmware keeps only the no-pattern logo (`nopattern`, 6,736 bytes) and the first built-in pattern (`fabricbl`, 7,477 bytes), with a default sequence of just that one pattern. The app holds the starter sequence and starter patterns and offers to send them.
  - Saves about 73K of firmware flash (all 21 built-ins are 88,558 bytes; the other 19 are 74,345 bytes). The built-ins use no RAM; the RAM saving (about 7K) comes from the start-up sequence buffer.
  - Why it may matter: `pixel_props.bin` was 1,791,344 bytes, and the firmware slot is 1,835,008, so only about 43K is free. Check with `idf.py size`.
  - App: offer "Would you like a starter sequence and starter patterns?" when the prop's real pattern list is empty (`{-l0`), not by checking for "my Prop" or 288 LEDs. Also add an "Install starter patterns" button in Settings (for use after Reset prop).
  - One starter pack per prop type. The current built-ins are strips for hoops and poi; the dragon needs its own 64x64 starter image.
  - Props already in use: their stored sequences name built-ins (e.g. `"!00fabricbl"`). After an update that removes them, the firmware should skip those entries, and the app should offer the starter pack, using the same names so old sequences work again.
  - Sending 20 patterns (about 100K) over Bluetooth takes about 10-30 seconds; show a progress bar.
  - Plan agreed (1 Dec): covers every case.
    - After a Wi-Fi update: the new firmware downloads the starter patterns and sequence itself (it has just used Wi-Fi, so the details work). It knows it has just updated by keeping the last firmware version it ran in its settings; a different version means "just updated", done once. Only files missing from the prop are fetched, so the user's own patterns are never overwritten. If it fails, it tries again at the next few start-ups. Done by the main firmware, not the updater (the updater has about 23K spare and no file-system code).
    - After Reset prop from the app: the app sends them over Bluetooth.
    - Brand-new prop flashed over USB (may have no Wi-Fi details): the app offers them when the prop's pattern list is empty (`{-l0`).
    - The firmware always keeps one built-in pattern (`fabricbl`), the no-pattern logo and a one-pattern default sequence. So if storage is ever empty or can't be read (format, file system fault), the prop still plays something and doesn't look dead. A crash or restart on its own doesn't erase the stored patterns.
    - Packs are chosen by prop type (e.g. `starter_h`, `starter_d` for the dragon).

## 6. New hardware (ESP32-S3)

Moving from the ESP32 to the ESP32-S3: built-in USB, 8MB PSRAM, more flash. The firmware needs porting (S3 build, new pin numbers, PSRAM on, check the bit-bang LED driver on the S3).

- [ ] Buy to test: M5Stack AtomS3R Proto Kit without Screen (AtomS3R Ext, C126-EXT), about £15.80 at The Pi Hut. ESP32-S3-PICO-1-N8R8 (8MB flash + 8MB PSRAM), BMI270 + BMM150 motion sensor built in, 14 usable pins (G3/G4/G9/G10/G11/G12/G13/G14/G17/G21/G40/G42/G46/G48), USB-C straight to the S3. Get 2-3: one per dragon end plus one for the bench. Top pick for electronics in the hub.
- [ ] Other options: Seeed XIAO ESP32-S3 Plus (16MB/8MB, 21x17.8mm, fits inside the 20mm tube, but only 100mA charging, U.FL antenna); Unexpected Maker OMGS3 (25x10mm, charger and fuel gauge, 8MB/2MB, no IMU).
- [ ] Power for the AtomS3R: no battery charger and it runs from 5V, so add a lithium charger + 5V boost board for the 16650 (Wi-Fi peaks at 350mA, plus the LEDs).
- [ ] Pins the current firmware uses (for the port): LEDs 4/12, 25/27, 21/23; IMU SDA 5 / SCL 18; battery 34 and 35 (reads both, uses the higher); random seed reads 14 (use esp_random() on the S3).
- [ ] On the S3: LED pins numbered under 32 (the bit-bang driver uses one 32-bit register); battery on ADC1 (GPIO1-10), as ADC2 doesn't work while Wi-Fi is on; keep GPIO19/20 for USB; avoid the strapping pins 0, 3, 45, 46; GPIO26 and 33-37 are used by the PSRAM.
- [ ] Battery divider: the S3 reads up to about 3.1V, but the current 183/150 divider gives about 3.4V at 4.2V. Change it (for example two equal resistors) and the number in getBattery().
- [ ] Antenna must be outside the carbon tube (carbon blocks radio): put it in the hub or end cap.
- [ ] Replaces the ESP32-PICO-V3-02 / ItsyBitsy idea (the S3 has built-in USB and more PSRAM).

## 7. USB on the props (no more taking them apart)
- [ ] Future props: wire the USB socket's data lines to the board, not just charging. On the S3, D- goes to GPIO19 and D+ to GPIO20 (no extra chip). On a classic ESP32 you need a USB-serial chip plus the auto-reset transistors.
- [ ] USB-C socket with 5.1k resistors on CC1/CC2; keep a known data cable with the props.
- [ ] Make BOOT (GPIO0) reachable (a tiny button or a pad) to recover a prop if the firmware stops USB working.

## 8. Big storage for animations: SD NAND

An "SD NAND" chip is a soldered-on chip that works exactly like an SD card: no socket to shake loose, built-in wear levelling and ECC.

- [ ] Buy to test: Adafruit SPI Flash SD Card - XTSD (ADA4899), £9.20 for 512MB at The Pi Hut (also 2GB and 4GB). Wire 3V, GND, SCK, MOSI, MISO, CS to the AtomS3R and use the normal ESP32 Arduino SD library. 1-bit SPI only, a few MB/s, enough for dragon frames.
- [ ] Measure read speed and the time to load one dragon frame (71x71, about 5KB).
- [ ] For our own board later: bare chips such as CS Semiconductor CSNP4GCR01 (4Gb, about 480MB usable, under £3 at LCSC, 6x8mm LGA-8), wired in 4-bit SD mode for about 15MB/s reads.
- [ ] 480MB holds about 95,000 dragon frames (about an hour at 30 frames a second).

## 9. Our own circuit board (later)
- [ ] Based on the ESP32-S3-PICO-1-N8R8 (7x7mm; 8MB flash and 8MB PSRAM inside; no flash chip or crystal needed). It's the same chip as the AtomS3R, so the firmware carries over.
- [ ] On the board: USB-C straight to GPIO19/20; a BOOT pad or button; a lithium charger chip (about 1A for the 16650) with protection; a 3.3V regulator good for 500mA+; a battery divider on an ADC1 pin; a BMI270 IMU close to the spin axis; 6 LED pins under 32; SD NAND for patterns and animations.
- [ ] Follow Espressif's hardware design guidelines for the antenna. Keep the antenna area clear and away from carbon, or use a U.FL socket and an external antenna.
- [ ] If they are ever sold: a board using the bare chip needs its own radio certification. A pre-certified module (for example ESP32-S3-WROOM-1-N16R8) avoids most of that.
- [ ] 8MB of flash is enough for the 120-pattern limit (about 5.7MB of storage after the 576K updater and the 1792K firmware). Use SD NAND for long animations rather than a bigger flash chip.

## 10. Image editor: "Start from" ideas
- [ ] Search the web for pictures (option 1): type keywords, see a grid of pictures, tap one and it goes through the Photo size page (frame or dragon circle, then "How it will look").
  - Use Pixabay with the illustration and vector filters, as bold, simple pictures look far better on LEDs than photos. (Unsplash and Pexels are mostly photos.)
  - Pixabay pictures are free to use. Searching needs a key: don't put it in the app, but route searches through the website (ledhoop.co.uk), which also allows changing providers without an app update.
  - Only works when the phone is online.
- [ ] AI-made pictures (option 3): type what you want and an AI image service draws it in an LED-friendly style (bold, simple, bright colours on black), then it goes through the Photo size page.
  - Gives any subject and the best-looking results, but costs money for every picture.
  - Needs an account with an AI image service, and the key kept on the website (ledhoop.co.uk), not in the app.
  - Only works when the phone is online. Decide on a limit per user to control the cost.

## 11. New feature ideas (1 December 2026, not started)

Keep RAM in mind (about 34K spare), and every feature must keep Wi-Fi updates working.

### Community and location

- [ ] Spinners nearby on a map: opt-in "I'm out spinning" check-in sent to a small server (for example on ledhoop.co.uk). Show only a rough area, expire check-ins after about an hour, one tap to hide. Tap a dot to ask to join.
- [ ] Community pattern gallery: share and download patterns through the same website.
- [ ] Find my prop: the app saves where the phone was when it last saw each prop, and shows Bluetooth signal strength to help find it.

### Fitness

- [ ] Use the motion sensor (MPU9250 code already reads it, but only prints to serial) to count spins, spin speed, active time, drops (jolt then still) and throws (free fall). The app collects them after each session and shows charts and streaks. Calories only as a rough estimate.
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
- [ ] POV that keeps its shape: use the gyro to match line timing to spin speed, so images don't stretch or squash.
- [ ] Long-exposure camera mode in the app for light-trail photos.

### More ideas (added later on 1 December 2026)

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
- [ ] Voice control: say "fire" or "rainbow" and the phone tells the prop to switch; it could also spell your words across the prop as text. A Bluetooth earbud mic hears you better than a phone in your pocket. Phones can use an earbud and the props (Bluetooth Low Energy) at the same time, but test the delay with several props connected.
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

### Dragon staff (added 2 December 2026)

- [ ] Tilt colours: each end changes colour or pattern depending on whether it is tilted up or down (or level). One end goes up as the other goes down, so the two ends naturally show different colours, e.g. fire red going up and ice blue going down, or a different pattern for each.
  - How: use the accelerometer's **z** axis on each end. With the board flat (x along the spin, y along the spoke), z points along the staff, so it reads gravity as the staff tilts (about +1 g pointing up, -1 g down, 0 level). The spinning doesn't affect z, because the outward pull is in the x-y plane.
  - The current sensor's x axis looks faulty (stuck at 16 g), but z read sensibly (-0.2 g lying flat), so this may still work. Check z changes from about -1 to +1 as an end is tilted.
  - Ideas: blend smoothly between two colours with the tilt; switch pattern past a set angle; each end has its own setting (ties in with the left / right end settings).

## My stuff



- run another thread that if it deosnt get to a certain point by a certain time, it reflashes the updaterprop

- Look into latch circuit - order parts
- create wiring diagram for all props and build instructions
- add acceleromoter code into poi and hoop
- side by side apa102 2020s to give super high res.
- multiple prop upload - show on start screen that one is connected and then work out best way to sycn them all
- add pattern delay for master when slaves are connted to they match
- be abble to run different patterns on connnected props - 2 seqs or something
- look at tx ble poower
- when prop is not moving switch all leds off apart a seq saving power playing
- add fitness, how much you have run the prop, tracker, tasining time, turns stalls, throws, drops, ccals
- find other pixel prop users locally , show gps if anyone is about - ask to join
- think about more people joining and user groupos and community etc
- different colour themes
- test for smaller phones and for landcape mode


How to delete pattern from seq
I think remove custom command

Share seq to ppl

Share pattern to ppl

Read whats on prop and upload back to app

Check if need to save seq when closing app if haven't 

Check before reset to save seq and my patterns


Runtime from new 


Couple more cuatom patterns in custom list

Image editor, add banner, so text that fills the space and length and colour and font , scroll bar on bottom of pixels to move

Zoom in and out

Shows size in KB of image

Add fans to dragon selector

Add startup asking what size of dragon or fans    , hownmant pixels and size of black circle

Angle of spokes - later


Test battery voltage against adac thingy and confirm , think we need two resistors.cant remember 


Sort Https and make a website 

Upload all designs so far

check on other phones

create a howto when you open app for first time showing how to work it plus a video and manual

Just thought of a cool idea, you could just load your favourite ai and just say, create me a star image with rainbow or whatever and upload to.my prop, and it would appear also if it can hear you or if you had a Bluetooth mic on. You could change patterns with voice

ai to restructure code into readable sections 

spinning fire that changed colour with speed 

animations that change colour with spinning speed or maybe throws 

Effects that use the spin

Counter-spin spiral: looks as if it is turning backwards against the staff.
Hypno spiral: a two-colour spiral that seems to pull inwards.
Portal / vortex: swirling purple and blue that seems to suck inward.
Star warp: dots streaming outward from the centre, like hyperspace.....

. Fallback if the thread (items 520-540) fails testing: snap-fit instead. A blob/bump on the
   outside of the cap engages a matching blob/recess inside the tube; the TPU hub flexes outward
   to let the blob pass, then snaps back to hold the cap. Not designed yet - sizes TBD.

any picture on the staff, choose an effect such as pulse, colour cycle, flicker, glitch or neon start-up,shatter, melt and burn  - add as filter in app

need to remove all hardcoded patterns, replace by one programatticaly done pattern and one simple sequence, the updator should install the sample patterns amd seq at boot or the main app or something ?

- add acceleromter code to poi/hoop etc





DONE 10 Dec (no firmware/app changes):
- Test images added to Claude outputs\poi128 tests\ (128x128 8-bit, 17,462 B):
  t16bloom (flat flowers), t17swirl, t18flame, t19lace (neon), t20sunmoon (detailed,
  shaded). Each has a _preview.png; t20 also _spun.png (simulated spin).
- Finding: flat saturated art looks great, photos awful -> most likely no gamma
  (lab gam=0 default). Ignis 300 HD shows shaded art works when gamma is right.
  First test on 2.7.006: *ft gam=22, blk=8, pwr; compare t16bloom vs t12flower.
- Existing bug (not fixed): Bitmap.cpp 4-bit path writes px twice, px2 unused.
- App idea: "Poster" converter button (k-means 6-9 colours, boldify, background->black
  option). Prototype worked well on t11/t13, OK on t12. Not given to app chat yet.

NEXT PROJECT: SPI+DMA driver (branch dma-spi-driver, use a git worktree).
- Bit-bang now ~160 ns/bit -> ~0.7 ms per 128-LED column (= current column time).
- APA102-2020 datasheet max 15 MHz; ESP32 GPIO-matrix SPI out up to 40 MHz.
  Expect 10 MHz ~0.42 ms (1.7x), 13.3 MHz ~0.32 ms (2.2x), 20 MHz ~0.21 ms (3.3x).
- Plan: new driver alongside, off by default, switch via setting; LED speed line.
- First: get "LED speed ... show() N us" baseline; check flash room (~17K free).






Dragon
Image picker needs zoom, 
Way of stretching image to fit in pixel display



App

Share seq to ppl
Share pattern to ppl
Read whats on prop and upload back to app
Check if need to save seq when closing app if haven't 
Check before reset to save seq and my patterns
mage editor, add banner, so text that fills the space and length and colour and font , scroll bar on bottom of pixels to move
Zoom in and out
Add fans to dragon selector
Add startup asking what size of dragon or fans    , hownmant pixels and size of black circle
Shows size in KB of image
When you press save on a pattern it loads the last one
upload pattern for dragon greyed out ?

esp32
Runtime from new 
last session stats, speeds , accelerometer info?  - on other cpu, maybe save as we go and then on next connection open and transfer to app, app stores dates, times used, all info.
Angle of spokes - later
Test battery voltage against adac thingy and confirm , think we need two resistors.cant remember 
Standby dragon pauses 
Flashing on and off?
look into gpio wake with current usb dev board


Web

Https plus we need to make autoupdate on teh server or my pc

Look at seo website
build a web flasher
Add flutter to website, stalls on second page? - it pairs the prop ? so can we not work with that to make web version working then i can just install on iphone pwa - or go to wifi ?
add downloads page for APK and firmware.

Misc
Upload all designs so far



Hardware

Battery cap so wire is bent from wire entrance back on itself and then uncoils as we take the lid off, knotted both at botton of hub and inside the cap, ask ai for more ideas ?






