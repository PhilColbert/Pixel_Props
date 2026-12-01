# Pixel Props – ESP32 firmware for LED hoops, poi and flow props

**Pixel Props** is open-source ESP32 firmware for programmable **LED flow props**: LED hula hoops, LED poi, swords and three-spoke props. It drives **APA102 / DotStar** addressable LED strips with [FastLED](https://github.com/FastLED/FastLED), plays **persistence-of-vision (POV) image patterns** and pattern sequences, is controlled from a phone app over **Bluetooth Low Energy (BLE)**, and can **update itself over Wi-Fi (OTA)** so the prop never needs a USB cable after the first flash.

It is built with **ESP-IDF** and uses **Arduino-ESP32 as an ESP-IDF component**.

> Keywords: ESP32 LED hoop firmware, smart LED hoop, LED poi firmware, POV poi, pixel poi, flow toys, flow arts, APA102, DotStar, FastLED, BLE LED controller, ESP32 OTA update, ESP-IDF Arduino component.

---

## Features

- **Many prop types from one firmware** – LED hoop, 36-, 72- and 128-pixel poi, sword, and three-spoke props. The prop type and LED count are set from the app and remembered across power cycles.
- **APA102 / DotStar LEDs** via FastLED (BGR order), with up to three separate LED outputs for three-spoke props.
- **POV image patterns** – 21 built-in images (spirals, rainbows, flames, snowfall, sacred geometry and more) plus patterns uploaded from the app and stored on the prop.
- **Pattern sequences** – play, pause, stop, skip forward/back and restart a playlist of patterns, each with its own speed, brightness and duration.
- **Built-in effects** – rainbow, rotating rainbow, solid colours, colour flashes, fade in/out, random, and hue change.
- **Bluetooth Low Energy control** using the Nordic UART service (`6E400001-B5A3-F393-E0A9-E50E24DCCA9E`), with a simple one-character command protocol.
- **Wi-Fi over-the-air (OTA) firmware update** – two app slots, so a new build is downloaded into the spare slot while the old one stays safe. Progress (percent, speed, time left) is reported back to the app over BLE.
- **On-board file storage** (LittleFS) for uploaded patterns and sequences.
- **Battery monitoring** of LiPo cells through the ESP32 ADC, reported to the app with free storage space.
- **Motion sensors** – support for MPU9250 and Adafruit 9-DOF (LSM303 + L3GD20) for motion-reactive props.
- **Settings saved in NVS** – prop name, Wi-Fi name and password, LED count, brightness, prop type and start-up behaviour.

## Phone app

The **Pixel Props app** (Flutter, Android) is how you control the prop. It finds nearby props over Bluetooth, plays patterns and sequences, lets you design your own patterns, and updates the prop over Wi-Fi.

- **Find your props:** live Bluetooth scan, with each prop's type icon and signal strength.
- **Patterns:** browse pattern folders with previews, play them on the prop, upload your own.
- **Sequences:** build playlists of patterns with their own time, brightness and speed; save, load and share them; control playback from the sequence player.
- **Image editor:** draw patterns pixel by pixel, add text, start from a photo (with a round crop for the dragon), copy an existing pattern, or pick from made-up ideas.
- **Custom:** pick a colour, or run rainbow, sparkle and flash effects.
- **Settings:** brightness and speed, prop setup (name, type, LED count), multi-prop linking, battery and storage, and Wi-Fi updates with a live progress bar.

| | | | |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/01-nearby.png" width="200"><br>Props nearby | <img src="docs/screenshots/02-patterns.png" width="200"><br>Patterns | <img src="docs/screenshots/03-sequences.png" width="200"><br>Sequence editor | <img src="docs/screenshots/04-player.png" width="200"><br>Sequence player |
| <img src="docs/screenshots/05-image-editor.png" width="200"><br>Image editor | <img src="docs/screenshots/06-ideas.png" width="200"><br>Ideas | <img src="docs/screenshots/07-custom.png" width="200"><br>Custom | <img src="docs/screenshots/08-settings.png" width="200"><br>Settings |

## Hardware

| Item | Details |
|---|---|
| Microcontroller | ESP32 (built for 16 MB flash) |
| LEDs | APA102 / DotStar / SK9822-style clocked LEDs |
| LED output 1 | Data GPIO 4, clock GPIO 12 |
| LED outputs 2 and 3 (three-spoke props) | Data GPIO 25 / clock GPIO 27, data GPIO 21 / clock GPIO 23 |
| Motion sensor (MPU9250) | I2C on SDA GPIO 5, SCL GPIO 18 |
| Battery sense | ADC on GPIO 34 and GPIO 35 |

## Project layout

```
Pixel_Props/
├── flutter/                  Phone app (Flutter)
├── docs/screenshots/         App screenshots for this README
└── esp32/                    ESP-IDF project
    ├── CMakeLists.txt
    ├── sdkconfig.defaults    Project settings
    ├── default.csv           Partition table in use (2 OTA app slots + storage)
    ├── default4.csv          Alternative partition table (4 MB layout)
    ├── default16.csv         Alternative partition table (16 MB layout)
    ├── components/
    │   └── FastLED/          Git submodule
    └── main/
        ├── main.cpp          LED engine, BLE commands, patterns and sequences
        ├── pixel_props_ota.* Wi-Fi firmware update
        ├── WiFiHelper.*      Wi-Fi connection
        ├── file_commands.*   Pattern file storage
        ├── Bitmap.*          Image pattern handling
        ├── images/           Built-in POV images
        └── ...               Sensor, OLED and JSON libraries
```

## Building and flashing

### Requirements

- [ESP-IDF](https://docs.espressif.com/projects/esp-idf/) **6.1.1** (the version this project is configured with)
- Arduino-ESP32 **4.x** – fetched automatically by the ESP-IDF Component Manager (see `esp32/main/idf_component.yml`)
- FastLED – included as a Git submodule

### Steps

```bash
# Clone with the FastLED submodule
git clone --recursive https://github.com/PhilColbert/Pixel_Props.git
cd Pixel_Props/esp32

# Build
idf.py set-target esp32
idf.py build

# First flash over USB (replace COM3 with your port)
idf.py -p COM3 flash monitor
```

If you cloned without `--recursive`, run `git submodule update --init` first.

After the first USB flash, later updates can be installed over Wi-Fi.

## Over-the-air (Wi-Fi) updates

1. In the app, send the Wi-Fi name and password to the prop.
2. Send the update command.
3. The prop connects to Wi-Fi, downloads the new firmware into the spare app slot, checks it, switches to it and restarts.
4. The app is kept informed over BLE: download started, progress, finished or failed.

Because the partition table keeps two app slots (`ota_0` and `ota_1`), a failed download does not stop the prop from starting the current firmware.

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
| `~{type}` | Prop type (`h` hoop, `3` 36-pixel poi, `7` 72-pixel poi, `1` 128-pixel HD poi, `s` sword) |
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

Each bundled library keeps its own licence in its folder.

## Contributing

Issues and pull requests are welcome – bug reports, new prop types, new patterns and hardware notes all help.

## Licence

Pixel Props is free to use, copy and modify for **non-commercial** purposes, such as personal and hobby use, learning and research.

**Want to sell it, use it commercially, or perform with it for payment?** Please ask first by opening an issue on this repository. Commercial use needs written permission.

See [LICENSE](LICENSE) for the full terms. Bundled libraries keep their own licences.
