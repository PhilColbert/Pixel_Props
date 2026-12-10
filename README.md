<p align="center">
  <img src="flutter/assets/icon/icon.png" alt="Pixel Props logo" width="160">
</p>

# Pixel Props – LED hoop, poi and flow prop firmware and phone app

**Pixel Props** is ESP32 firmware and an Android / iPhone app for programmable **LED flow props**: LED hula hoops, LED poi, contact poi, pixel swords, grenades, handles, dragon staffs and fans. The props use **APA102 / DotStar** addressable LEDs driven by [FastLED](https://github.com/FastLED/FastLED), show **persistence-of-vision (POV) images** and pattern sequences, and are controlled from the **Pixel Props app over Bluetooth Low Energy (BLE)**. They **update over Wi-Fi (OTA)**, so a prop never needs a USB cable after the first flash.

The firmware is built with **ESP-IDF** and uses **Arduino-ESP32 as an ESP-IDF component**. The app is built with **Flutter**.

**Website:** [pixelprops.co.uk](https://pixelprops.co.uk/) – props, videos, the app, firmware and hardware notes.

More photos and project history: [ledhoop.co.uk](http://www.ledhoop.co.uk/)

<p align="center">
  <img src="http://www.ledhoop.co.uk/led-hoop-images/led-hoop-hula-hoop.jpg" alt="Pixel Props LED hula hoop spinning, showing a rainbow POV pattern" width="500">
</p>

> Keywords: ESP32 LED hoop firmware, smart LED hoop, pixel hoop, LED poi, POV poi, pixel poi, contact poi, LED dragon staff, LED fans, flow toys, flow arts, APA102, DotStar, FastLED, BLE LED controller app, Flutter BLE app, ESP32 OTA update, ESP-IDF Arduino component.

---

## Gallery

Photos from [ledhoop.co.uk](http://www.ledhoop.co.uk/).

<p align="center">
  <img src="http://www.ledhoop.co.uk/smart-hoop-s/smart-hoops-led-3.jpg" alt="LED hoop showing a colourful pattern" height="220">
  <img src="http://www.ledhoop.co.uk/smart-hoop-s/smart-hoops-led-13.jpg" alt="LED hoop showing a patterned ring" height="220">
  <img src="http://www.ledhoop.co.uk/smart-hoop-s/smart-hoops-led-2.jpg" alt="LED hoop long exposure" height="220">
  <img src="http://www.ledhoop.co.uk/smart-hoop-s/smart-hoops-led-18.jpg" alt="LED hoop spinning in green" height="220">
</p>
<p align="center">
  <img src="http://www.ledhoop.co.uk/led-hoop-images/small/led-hoop-8.jpg" alt="LED hoop performance at night" height="160">
  <img src="http://www.ledhoop.co.uk/led-hoop-images/small/led-hoop-9.jpg" alt="LED hoop performance light trails" height="160">
  <img src="http://www.ledhoop.co.uk/smart-hoop-s/smart-hoops-led-19.jpg" alt="LED hoop showing a purple zig-zag pattern" height="160">
  <img src="http://www.ledhoop.co.uk/smart-hoop-s/grenade.jpg" alt="LED poi spinning spirals" height="160">
</p>
<p align="center">
  <img src="http://www.ledhoop.co.uk/smart-hoop-s/dragon.jpg" alt="Pixel dragon staff prototype" height="150">
  <img src="http://www.ledhoop.co.uk/smart-hoop-s/fans.jpg" alt="Pixel fans prototype" height="150">
  <img src="http://www.ledhoop.co.uk/smart-hoop-s/contactpixel.jpg" alt="Contact poi prototype" height="150">
  <img src="http://www.ledhoop.co.uk/smart-hoop-s/pixelgrenade.jpg" alt="Pixel grenades prototype" height="150">
</p>

---

## The Pixel Props app

The Pixel Props app (`flutter/`) runs on **Android and iPhone** and talks to the props over Bluetooth Low Energy. More on the website: [Pixel Props app](https://pixelprops.co.uk/app.html).

- **Find your prop** – scans for nearby props and shows each one with an icon for its type. You can also run the app without a prop connected.
- **Patterns** – browse pattern folders (Rainbows, Psychedelics, Fabrics, Specials and My Patterns) and send any pattern to the prop. Change speed and brightness, and save the brightness for each pattern.
- **Sequences** – build play lists of patterns, each with its own time, brightness and speed. Drag to reorder, set all times at once, and save the sequence to the prop. The player shows what is playing now; tap any pattern to jump to it.
- **Colours and effects** – solid colours from a colour picker, rainbow, rotating rainbow, sparkles and random colours.
- **Image editor** – draw your own images, or turn a photo from the camera or gallery into a pattern. Crop or use the whole photo, resize it to the prop's LED count, add text in a choice of fonts, and sharpen colours (reduce to a few bold colours). Save to My Patterns, send to the prop, or share.
- **Multi-prop** – link several props over Bluetooth so they play together.
- **Prop settings** – name, LED count and prop type, battery level and voltage, storage, information and reset.
- **Install new prop software** – sends the Wi-Fi details and starts a Wi-Fi update, showing percent, speed and time left.
- **Custom command** – send a command directly to the prop.

### App screens

<table>
  <tr>
    <td align="center" width="50%" valign="top">
      <img src="docs/images/app-find-prop.png" alt="Pixel Props nearby screen, finding props over Bluetooth" width="240"><br>
      <b>Pixel Props nearby</b><br>
      <sub>The app scans all the time and lists every prop in range, with an icon for its type and a plain signal reading (Strong, Good, Weak). Tap Connect, or use the app without a prop.</sub>
    </td>
    <td align="center" width="50%" valign="top">
      <img src="docs/images/app-patterns.png" alt="Patterns screen showing a folder of patterns with previews" width="240"><br>
      <b>Patterns</b><br>
      <sub>Browse pattern folders with a preview of each pattern. Switch patterns on or off for the prop, add them to a sequence, or delete them. The top bar shows the prop's name, signal and battery.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%" valign="top">
      <img src="docs/images/app-sequences.png" alt="Sequence editor with pattern rows showing time, brightness and speed" width="240"><br>
      <b>Sequences</b><br>
      <sub>Build a play list with its own time, brightness and speed for each pattern. Add patterns, change them all at once from the ⋮ menu, load and save sequences, and run them on the prop.</sub>
    </td>
    <td align="center" width="50%" valign="top">
      <img src="docs/images/app-image-editor.png" alt="Image editor showing a Pixel Dragon animation with four frames" width="240"><br>
      <b>Image editor</b><br>
      <sub>Draw your own patterns or make them from a photo. For the Pixel Dragon, make animations: edit each frame, set the frame time, press play to preview, then save or send to the prop.</sub>
    </td>
  </tr>
</table>

## Supported props

Photos and details of each prop: [Pixel Props LED props](https://pixelprops.co.uk/props.html).

| Prop | Type letter |
|---|---|
| Hoop | `h` |
| Poi 36 / Poi 72 / Poi 128HD | `3` / `7` / `1` |
| Contact poi | `c` |
| Pixel grenades | `g` |
| Pixel handles | `a` |
| Pixel sword | `s` |
| Pixel dragon (three spokes) | `d` |
| Pixel fans (three spokes) | `f` |

## Firmware features

- **One firmware for every prop** – the prop type and LED count are set from the app and remembered across power cycles.
- **APA102 / DotStar LEDs** via FastLED (BGR order), with up to three separate LED outputs for three-spoke props.
- **POV image patterns** – 21 built-in images (spirals, rainbows, flames, snowfall, sacred geometry and more) plus patterns uploaded from the app and stored on the prop.
- **Pattern sequences** – play, pause, stop, skip forward/back and restart a playlist of patterns, each with its own speed, brightness and duration.
- **Built-in effects** – rainbow, rotating rainbow, solid colours, colour flashes, fade in/out, random and hue change.
- **Bluetooth Low Energy control** using the Nordic UART service (`6E400001-B5A3-F393-E0A9-E50E24DCCA9E`), with a simple text command protocol.
- **Wi-Fi (OTA) firmware updates** through a small updater program that stays on the prop (see below). Progress is reported back to the app over BLE.
- **On-board file storage** (LittleFS) for uploaded patterns and sequences.
- **Battery monitoring** of LiPo cells through the ESP32 ADC, reported to the app with free storage space.
- **Motion sensors** – MPU9250 and Adafruit 9-DOF (LSM303 + L3GD20) support for motion-reactive props.
- **Settings saved in NVS** – prop name, Wi-Fi name and password, LED count, brightness, prop type and start-up behaviour.

## Hardware

More hardware notes and PCB photos: [Pixel Props hardware](https://pixelprops.co.uk/hardware.html).

| Item | Details |
|---|---|
| Microcontroller | ESP32 (4 MB, 8 MB or 16 MB flash) |
| LEDs | APA102 / DotStar / SK9822-style clocked LEDs |
| LED output 1 | Data GPIO 4, clock GPIO 12 |
| LED outputs 2 and 3 (three-spoke props) | Data GPIO 25 / clock GPIO 27, data GPIO 21 / clock GPIO 23 |
| Motion sensor (MPU9250) | I2C on SDA GPIO 5, SCL GPIO 18 |
| Battery sense | ADC on GPIO 34 and GPIO 35 |

## Project layout

```
Pixel_Props/
├── esp32/                    Main prop firmware (ESP-IDF project)
│   ├── sdkconfig.defaults    Project settings
│   ├── components/FastLED/   Git submodule
│   └── main/
│       ├── main.cpp          LED engine, BLE commands, patterns and sequences
│       ├── pixel_props_ota.* Wi-Fi update
│       ├── WiFiHelper.*      Wi-Fi connection
│       ├── file_commands.*   Pattern file storage
│       ├── Bitmap.*          Image pattern handling
│       ├── images/           Built-in POV images
│       └── ...               Sensor, OLED and JSON libraries
├── updateoldprop/            Wi-Fi updater that stays on the prop (ESP-IDF project)
│   └── layouts/              Partition tables for 4 MB, 8 MB and 16 MB flash
├── flutter/                  Pixel Props phone app (Android and iPhone)
│   ├── lib/                  App code
│   └── assets/               Built-in patterns, fonts and icon
└── TODO.md                   To-do list
```

## Building the firmware

### Requirements

- [ESP-IDF](https://docs.espressif.com/projects/esp-idf/) **6.1.1** (the version this project is configured with)
- Arduino-ESP32 **4.x** – fetched automatically by the ESP-IDF Component Manager (see `esp32/main/idf_component.yml`)
- FastLED – included as a Git submodule

### Clone and build

```bash
git clone --recursive https://github.com/PhilColbert/Pixel_Props.git
cd Pixel_Props/esp32
idf.py set-target esp32
idf.py build
```

If you cloned without `--recursive`, run `git submodule update --init` first.

### Flash a prop by USB

Props use a layout with a permanent Wi-Fi updater, so flash the updater first, then the main firmware. Full details are in [`updateoldprop/README.md`](updateoldprop/README.md).

```bash
# 1. Bootloader, partition table and updater (replace COM5 with your port)
cd updateoldprop
idf.py -p COM5 flash

# 2. Main firmware into its slot
cd ../esp32
idf.py build
python -m esptool --port COM5 write-flash 0xA0000 build/pixel_props.bin
```

> **Don't use `idf.py flash` in the `esp32` folder on a prop that has the updater.** It writes the old two-slot partition table, and the next update then converts the prop again, which clears its saved patterns.

## Wi-Fi (OTA) updates

1. In the app, open **Install new prop software** and enter the Wi-Fi details.
2. The firmware checks Wi-Fi, tells the app, and restarts into the updater.
3. The updater downloads the new firmware, checks it and starts it. The LEDs show progress (green bar while downloading).
4. If the download keeps failing, the prop goes back to the firmware it already had.

How the updater works, its LED signals and the partition layouts are described in [`updateoldprop/README.md`](updateoldprop/README.md).

## Building the app

Requires the [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart 3.3 or later).

```bash
cd flutter
flutter pub get
flutter run
```

## Bluetooth command reference (short)

Commands are sent as text over the BLE UART service. A few examples:

| Command | Action |
|---|---|
| `0`–`99` | Play stored pattern number |
| `ra` / `rr` | Rainbow / rotating rainbow |
| `r`, `g`, `b` | Red, green, blue |
| `o` / `_` | LEDs off / on |
| `b1`–`b5` | Brightness level |
| `y{1-20}` | Pattern speed |
| `n{10-600}` | Number of LEDs |
| `~{type}` | Prop type (see [Supported props](#supported-props)) |
| `h{name}` | Prop name (also the BLE device name) |
| `w{ssid}` / `p{password}` | Wi-Fi name / password for updates |
| `u` | Start Wi-Fi firmware update |
| `sa`, `sp`, `ss`, `sf`, `sc`, `sr` | Sequence play, pause, stop, forward, back, restart |
| `qp` | Ask the prop for its data |

The full list of commands, and the replies the prop sends back (name, version, LED count, battery and storage), is in the comment block at the top of [`esp32/main/main.cpp`](esp32/main/main.cpp).

## Built with

- [ESP-IDF](https://github.com/espressif/esp-idf)
- [Arduino-ESP32](https://github.com/espressif/arduino-esp32)
- [FastLED](https://github.com/FastLED/FastLED)
- [ArduinoJson](https://github.com/bblanchon/ArduinoJson)
- Adafruit Unified Sensor, LSM303, L3GD20, 9-DOF, GFX and SSD1306 libraries
- [MPU9250_asukiaaa](https://github.com/asukiaaa/MPU9250_asukiaaa)
- [Flutter](https://flutter.dev/) with [flutter_blue_plus](https://pub.dev/packages/flutter_blue_plus) and other packages listed in `flutter/pubspec.yaml`

Each bundled library and font keeps its own licence in its folder.

## Contributing

Issues and pull requests are welcome – bug reports, new prop types, new patterns and hardware notes all help.

To see what's being worked on, read [Now & next](https://pixelprops.co.uk/now-and-next.html) on the website.

## Licence

Pixel Props is free to use, copy and modify for **non-commercial** purposes, such as personal and hobby use, learning and research.

**Want to sell it, use it commercially, or perform with it for payment?** Please ask first by opening an issue on this repository. Commercial use needs written permission.

See [LICENSE](LICENSE) for the full terms. Bundled libraries keep their own licences.
