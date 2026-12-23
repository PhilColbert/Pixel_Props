# Pixel Props: user manual

How to use and look after your Pixel Props. Written for the people who own and spin the props.

> **Keeping this manual up to date:** whenever a firmware or app change affects what someone needs to know or do, add it here in the right section, and note the firmware version it needs (for example *firmware 2.7.039 or later*). To see a prop's version, open the app's diagnostics screen: the first line shows it, for example `version 2.7.039`.

## Contents

- [All props](#all-props)
  - [Switching on](#switching-on)
  - [Updating the prop over Wi-Fi](#updating-the-prop-over-wi-fi)
  - [Adding a pattern](#adding-a-pattern)
  - [Brightness](#brightness)
  - [Pattern times in a sequence](#pattern-times-in-a-sequence)
  - [Stop, pause and play](#stop-pause-and-play)
  - [Playing one pattern forever](#playing-one-pattern-forever)
  - [Linked props](#linked-props)
  - [Connection password](#connection-password)
- [Pixel dragon staff](#pixel-dragon-staff)
  - [The motion sensor and switching on](#the-motion-sensor-and-switching-on)
  - [Rest mode](#rest-mode)
  - [Keeping pictures upright](#keeping-pictures-upright)
  - [3 or 4 spokes](#3-or-4-spokes)
  - [LED count and size](#led-count-and-size)
  - [If the picture looks scrambled: spoke wiring](#if-the-picture-looks-scrambled-spoke-wiring)
- [Hoop](#hoop)
- [Poi (36, 72 and 128 HD)](#poi-36-72-and-128-hd)
- [Contact poi](#contact-poi)
- [Pixel grenades](#pixel-grenades)
- [Pixel handles](#pixel-handles)
- [Pixel sword](#pixel-sword)
- [Pixel fans](#pixel-fans)

---

## All props

### Switching on

*Firmware 2.7.052 or later.*

When you switch on, a rainbow runs out along the LEDs and fades away. The first 5 LEDs show the battery and stay lit until your first pattern starts. On props with spokes, this shows on spoke 1 only.

| Battery LEDs | Meaning |
|---|---|
| 3 to 5 green | Fine (5 is full) |
| 2 amber | Getting low |
| 1 red | Low: charge it soon |

If you've switched off the lights at start-up in the app, none of this shows.

### Updating the prop over Wi-Fi

You never need a USB cable to update a prop.

1. In the app, open **Install new prop software** and enter your Wi-Fi name and password. Use a normal home Wi-Fi network (WPA or WPA2).
2. The prop checks the Wi-Fi, tells the app, and restarts into its updater.
3. The updater downloads the new software, checks it and starts it. The app shows the percentage, speed and time left.
4. If the download keeps failing, the prop goes back to the software it already had.

Keep the prop switched on until it has finished.

What the LEDs show during an update (the first few LEDs of the first strip only):

| LEDs | Meaning |
|---|---|
| LED 5 flashing purple | Getting ready: checking your Wi-Fi details and connecting |
| LED 8 pulsing purple | The update is running. *Firmware 2.7.050 or later, with the updater that goes with it.* |
| LEDs 1 and 7 purple, green between them | Replacing the updater |
| LEDs 1 and 7 red | Updater running |
| Green filling LEDs 2 to 6, the next one blinking | Downloading: **don't switch off** |

If LED 8 stops pulsing for a few seconds, the prop is waiting for the Wi-Fi or the server. If a download fails, it tries again by itself.

### Adding a pattern

*Firmware 2.7.048 or later.*

While the app sends a pattern to the prop, the 1st and 10th LEDs are purple, and a rainbow fills the space between them as the pattern arrives. The pattern starts playing when it's all there. On props with spokes, this shows on spoke 1 only.

If the rainbow stops moving for about 10 seconds, or the phone disconnects, the prop gives up and goes back to what it was playing. Nothing is saved, so send the pattern again.

### Brightness

*Firmware 2.7.040 or later.*

Brightness goes from 1 to 7, and 7 is full brightness. The prop starts at the number you last saved. A new or reset prop starts at 6.

Before 2.7.040, brightness went from 1 to 5, and 5 was full brightness. After updating:

- 1 to 4 look the same as before.
- **5 is dimmer than it was.** If your prop, patterns or sequences were set to 5, change them to 7 to get the old brightness back.
- Update the app too. Older versions of the app only go up to 5, so they can't reach full brightness.

### Pattern times in a sequence

*Firmware 2.7.041 or later.*

Each pattern in a sequence can play for a fraction of a second, for example 0.25 or 1.5 seconds. Older firmware only uses whole seconds.

### Stop, pause and play

*Firmware 2.7.054 or later.*

- **Stop** ends the sequence and turns the LEDs off. Play then starts again from the first pattern.
- **Pause** holds the sequence where it is. Play then carries on with the same pattern, for its full time.

If you press Pause while the sequence is stopped, it stays stopped.

### Playing one pattern forever

*Firmware 2.7.042 or later.*

Set a pattern's time to infinity (∞) in the app and the sequence stays on that pattern. Use next, back or stop in the app to leave it.

The prop always starts with the sequence saved on it. If that sequence has just one pattern set to ∞, that is what plays every time you switch on.

### Linked props

*Firmware 2.7.055 or later on every linked prop.*

A linked prop follows the lead prop and changes pattern at the same moment. It takes a few seconds after linking to get in step.

- **Stop** on the lead turns the linked prop's LEDs off. **Pause** holds its LEDs as they are.
- When you press next, back or play, the lead waits a moment (about 0.15 seconds) so that the props can change together.
- Each prop needs the same pictures stored on it.
- A linked prop with older firmware still follows the lead, but changes slightly later.

### Connection password

*Firmware 2.7.047 or later.*

You can set a password in the app's **Prop settings**, so that other people can't control your prop from their phone. It's off until you set one.

- The password is 4 to 16 letters, numbers or symbols. Capitals matter.
- The app needs the right password each time it connects. Older versions of the app can connect, but nothing they send will work.
- If you change the password, every other phone needs the new one.

**Forgotten it?** Switch the prop on three times in a row:

1. Switch it on, wait for the LEDs to light, then switch it off within 5 seconds.
2. Leave it off for a couple of seconds, then do the same again.
3. Leave it off for a couple of seconds, then switch it on and leave it on. The LEDs flash green three times and the password is gone.

Your patterns, sequence, Wi-Fi details and other settings stay. If it doesn't flash green, leave the prop on for 10 seconds and start again.

Anyone holding the prop can do this too. The password keeps other phones out, but it doesn't protect a lost or stolen prop.

---

## Pixel dragon staff

### The motion sensor and switching on

*Firmware 2.7.039 or later.*

The dragon has a motion sensor (a gyro) that measures how fast the staff is spinning, so the picture stays still in the air whatever speed you spin at. The gyro needs to know its "zero", which is what it reads when the staff isn't moving.

- **You don't need to hold the staff still when you switch it on.** The prop remembers the zero from last time.
- **The prop keeps its zero up to date by itself.** Whenever you put the staff down and leave it still for about 5 seconds (when the rest rainbow starts), it measures the zero again and remembers it. This keeps the picture steady as the prop warms up or the weather changes.
- For the best result, **put the staff down on a still surface for a few seconds now and then**, for example between sets. Holding it in your hand isn't still enough to measure.
- **The first time a new or newly updated prop is switched on**, it has no zero yet. Keep it still for a second at switch-on that one time. If you forget, it corrects itself the first time you put it down for 5 seconds.

If the picture slowly creeps round while you spin, put the staff down and leave it still for 5 seconds or more, then try again.

> Older firmware (before 2.7.039): the zero is measured every time the prop is switched on, so hold the staff still while switching on.

### Rest mode

If the staff is still for about 5 seconds, it plays a rainbow that runs up and down the spokes in turn, instead of the picture. Pick it up and spin, and the sequence carries on.

*Firmware 2.7.045 or later:* you can change this in the app.

- **On or off:** when it's off, the picture or sequence just carries on.
- **Time:** how long the staff must be still before the rainbow starts, from 1 to 60 seconds. It starts out as 5.
- **Sensitivity:** 1 to 9, starting out as 5. Higher means a smaller movement brings the picture back.

The motion sensor still sets its zero after 5 seconds of being still, whatever you choose here.

### Keeping pictures upright

The dragon can use gravity to keep pictures the right way up while you spin.

1. Start playing a picture.
2. In the app's diagnostics screen, type `*dup`. Spoke 1 lights green.
3. Within about 8 seconds, turn the staff so the **green spoke points straight up**, and hold it still.
4. When it has measured (about 1.5 seconds), spoke 1 flashes white twice. This is remembered, so you only do it once.

- To turn the picture a little, type `*dtrim=5` or `*dtrim=-5` (degrees, from -180 to 180), or use the slider in the app.
- To switch upright off, type `*dup0`.
- If the sensor axis is changed (`*dx`, `*dy`, `*dz`), upright is switched off and `*dup` needs doing again.

### 3 or 4 spokes

The dragon can run with 3 spokes (120° apart) or 4 spokes (90° apart). Set it in the app's **Prop settings**. The change is used from the next start-up.

### LED count and size

*Firmware 2.7.051 or later.*

Dragons can have different numbers of LEDs and different sized centres. Set these in the app's **Prop settings** so that pictures keep their shape. The changes are used from the next start-up.

- **LED count:** the number of LEDs on one spoke.
- **Centre with no LEDs:** the distance across the middle of the staff, from the inner edge of the first LED on one side to the same point on the opposite side.
- **Full diameter:** the distance across the whole staff, between the outer edges of the last LEDs.

If you don't set a size, the prop uses the standard 30-LED staff: 37.2 mm across the centre and 450 mm across the whole staff.

### If the picture looks scrambled: spoke wiring

If the rest rainbow runs round the spokes the wrong way, or pictures look scrambled while the rest rainbow looks fine, the spokes may be wired in the opposite direction to the one the picture expects. Type one of these in the app's diagnostics screen. The prop remembers it and restarts.

| Spokes | Type | What it does |
|---|---|---|
| 3 | `*dpins` | Swaps spokes 2 and 3. Type it again to swap back. |
| 4 | `*dpins4` | Swaps spokes 2 and 4. Type it again to swap back. *Firmware 2.7.038 or later.* |

On a 4-spoke staff, use `*dpins4`, not `*dpins`. When the diagnostics screen opens, it shows `pins: 2-3 swapped` or `pins: 2-4 swapped` if a swap is on.

---

## Hoop

*To be written.*

## Poi (36, 72 and 128 HD)

*To be written.*

## Contact poi

*To be written.*

## Pixel grenades

*To be written.*

## Pixel handles

*To be written.*

## Pixel sword

*To be written.*

## Pixel fans

*To be written.*
