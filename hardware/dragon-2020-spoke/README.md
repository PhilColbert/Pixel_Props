# Pixel Dragon 2020 spoke board (rev 1)

One spoke of the Pixel Dragon: **72 × APA102-2020 LEDs at 2.5 mm spacing** (about 400 LEDs/m) on a single-sided aluminium board, **188.5 × 8.0 mm**.

More Pixel Props hardware: [pixelprops.co.uk/hardware](https://pixelprops.co.uk/hardware.html).

## The board

- **LED:** Led-Color **APA102-2020 SuperLED** (LCSC **C22439302**). The footprint is the LCSC/EasyEDA one, checked against the maker's datasheet drawing. Inputs (data in, clock in, GND) are on the hub side of each LED and outputs (data out, clock out, 5 V) are on the tip side.
  - **The board only fits this pin layout.** Other "APA102-2020" parts (for example iPixel/Adafruit) use a different layout. Check the seller's datasheet before buying a reel.
- **Hub end:** four hand-solder wire pads.
  - **GND:** big pad, top.
  - **+5V:** big pad, bottom.
  - **D (data in) and C (clock in):** small pads in the middle.
- **Single copper layer:**
  - GND runs along one long edge and +5 V along the other (2.3 mm wide each).
  - Each LED's GND pad reaches the GND rail through a 0.25 mm track that runs under the LED, between its two rows of pads.
- **Gaps:** 0.4 mm between neighbouring LEDs' pads (JLCPCB's small-part spacing). The smallest copper gap between different nets is 0.25 mm. Copper stays at least 0.4 mm from the board edge (JLCPCB aluminium rule).
- **No capacitors** (as asked).
- **The far end** has no pads: the last LED's outputs aren't used.

## Files

| File | What |
|---|---|
| `dragon-2020-spoke.kicad_pro`, `.kicad_pcb` | KiCad project (board only, no schematic) |
| `PixelDragon.pretty/`, `fp-lib-table` | LED footprint library for KiCad |
| `dragon-2020-spoke-gerbers-JLCPCB.zip` | Gerbers to upload to JLCPCB (also unzipped in `gerbers/`) |
| `dragon-2020-spoke-BOM-JLCPCB.csv` | Parts list for JLCPCB assembly |
| `dragon-2020-spoke-CPL-JLCPCB.csv` | Placement file (LED centres, rotation 0) |
| `check-report.txt` | Clearance and connection check |
| `preview-*.png` | Pictures drawn from the Gerber files |
| `tools/spoke.py` | Makes every file above. Change `N_LEDS` / `PITCH` at the top and rerun: `python spoke.py <output folder>` |
| `tools/render.py` | Draws the Gerbers to check them |

## JLCPCB order settings (suggested; check each one before paying)

- **Base material:** Aluminum. **Layers:** 1. **Copper:** 1 oz. **Surface finish:** HASL lead-free. **Mask:** white (reflects light, keeps it cool) or black.
- **Thickness:** 1.0 or 1.6 mm. 1.6 mm is stiffer for a spinning spoke.
- **Panelisation:** the board is only 8 mm wide. Assembly needs at least 70 × 70 mm with 5 mm edge rails, so choose **"Panel by JLCPCB"** with edge rails (for example 8 or more spokes side by side, V-cut). JLCPCB adds fiducials and tooling holes on the rails.
- **Assembly:** single-layer aluminium goes through **Standard PCBA** (Economic only covers 2-, 4- and 6-layer boards).
- **LEDs:** JLCPCB and LCSC showed **0 in stock** on 1 Dec 2026, so buy a reel and **consign** it to JLCPCB. If the part you consign isn't C22439302, change the BOM to its part number.
- **Rotation:** after uploading, check JLCPCB's placement preview shows each LED's pin 1 (data in) at the **top-left, hub side**. Correct the rotation in their tool if needed.

## Not tested / still to check

- **Not opened in KiCad yet.** The files were written by script. Open the project, run **Inspect → Design Rules Checker**, and compare its Gerbers with the ones here.
- Gerbers checked only by my own reader and renderer, not a third-party Gerber viewer. Upload to JLCPCB and check their preview too.
- **Centre pads:** the datasheet photo shows two small pads in the middle underneath the LED that the LCSC footprint leaves out. The GND track runs under there, covered by solder mask. Ask the seller what those pads are connected to.
- **Flicker rate (PWM)** of the SuperLED isn't stated in its datasheet. Some APA102-2020 versions (and SK9822 copies) flicker at 1–5 kHz, which can show as dotted lines on a spinning prop. Confirm about 20 kHz with the seller.
- **Logic level:** the datasheet asks for data/clock high ≥ 0.7 × VDD (3.5 V at 5 V); the ESP32 gives 3.3 V. This is the same as your current dragon, so it probably works as now, but it's outside the datasheet.
- **Power:** about 74 mA per LED at full white, so about 5.3 A per spoke. Use thick wires on the GND/+5V pads and cap brightness in the firmware.
- **Firmware/app:** not changed. A 72-LED spoke needs a new `DRAGON_HUB_GAP` and app image size (proposed separately).
