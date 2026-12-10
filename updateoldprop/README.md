# updateoldprop: the Pixel Props updater

Part of [Pixel Props](https://pixelprops.co.uk/), firmware and an app for LED flow props. Firmware overview: [Pixel Props firmware](https://pixelprops.co.uk/firmware.html).

A small Wi-Fi updater (about 553K) that lives permanently in its own slot. **Every firmware update goes through it.** The main firmware restarts into the updater, which downloads `/downloads/pixel_props.bin` into the firmware slot and starts it.

## Layout

| Partition | Address | 4MB | 8MB | 16MB |
|---|---|---|---|---|
| nvs / otadata / phy | 0x9000-0xFFFF | same | same | same |
| factory (this updater) | 0x10000 | 576K | 576K | 576K |
| ota_0 (main firmware) | 0xA0000 | 1792K | 1792K | 1792K |
| storage (patterns) | 0x260000 | **1664K** | 5760K | 13952K |

The layout is chosen from the real flash size and the size in the bootloader header, whichever is smaller. `layouts/` has all three.

## On the server

| File | What it is | Who fetches it |
|---|---|---|
| `/downloads/pixel_props.bin` | main firmware | the updater |
| `/downloads/hoopfx.bin` | this updater (`build\hoopfx.bin`, made by every build) | props that haven't been converted (old hoopfx firmware, or the two-slot layout) | <!-- // 2.7 -->

## Build

```
cd C:\esp\pixelprops-repo\updateoldprop
del sdkconfig
idf.py build
```

`del sdkconfig` is only needed after `sdkconfig.defaults` changes.

Every build also saves a copy of the updater as `build\hoopfx.bin`. Upload that file to the server as `/downloads/hoopfx.bin`, no renaming needed. (`build\updateoldprop.bin` is the same file.) <!-- // 2.7 -->

## Flash a prop by USB

1. Flash the bootloader, the partition table and the updater:

   ```
   cd C:\esp\pixelprops-repo\updateoldprop
   idf.py -p COM5 flash
   ```

2. Flash the main firmware into its slot:

   ```
   cd C:\esp\pixelprops-repo\esp32
   idf.py build
   python -m esptool --port COM5 write-flash 0xA0000 build\pixel_props.bin
   ```

3. Press reset or power-cycle. After a power-on with a good firmware in ota_0, the updater starts it straight away.

If you skip step 2, the updater downloads the firmware itself, if the prop has saved Wi-Fi details.

**Don't use `idf.py flash` in the `esp32` folder on a converted prop.** It writes the old two-slot table and puts the firmware at 0x10000. The next update then converts the prop again, which clears the patterns.

## What happens

**Normal update (prop already has the updater slot):**
1. The app sends the Wi-Fi details and "update". The firmware checks Wi-Fi, tells the app (`{-ouS`, `{-ouD`), selects the updater and restarts.
2. The updater downloads `pixel_props.bin` into ota_0 (green LED bar), checks it, and starts it (white flash).
3. If the download keeps failing (10 tries, 5 s apart) and nothing has been written yet, it goes back to the firmware already there (red flash x3).

**First time on any other layout:**
1. Before changing anything, it checks:
   - the flash size;
   - the bootloader header;
   - no flash encryption;
   - Wi-Fi;
   - the server has `pixel_props.bin`, it fits and it isn't this updater.

   If a check fails, it goes back to the old firmware.
2. It copies itself to 0x10000, moving out of the way first if needed.
3. It **writes the new partition table**. A power cut during this (under a second) needs USB.
4. It clears storage (**saved patterns are lost once**), clears the boot slot so the updater starts, and restarts.
5. Then it carries on as a normal update.

## LEDs (same pins as the main firmware)

Only the first 10 LEDs of the first strip are used, at half brightness, to save power. On fans and the dragon, spokes 2 and 3 stay off. <!-- // 2.7 -->

| LEDs | Meaning |
|---|---|
| first LED blue | updater running |
| first 10 orange | changing flash, don't switch off | <!-- // 2.7 -->
| green bar, fills 10 LEDs | downloading | <!-- // 2.7 -->
| first 10 white, flash x2 | done, starting the firmware | <!-- // 2.7 -->
| first 3 red | problem, will try again |
| first 10 red, flash x3 | going back to the old firmware | <!-- // 2.7 -->

## Tests (on a PC)

```
cd test
python3 gen.py && gcc -I../main -Istub t.c ../main/table.c -lcrypto && ./a.out
gcc -I../main th.c ../main/httpget.c && ./a.out
```
