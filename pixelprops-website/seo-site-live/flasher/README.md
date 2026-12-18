# Pixel Props web flasher

`../web-flasher.html` installs the firmware on an ESP32 over USB from Chrome or Edge.
It uses esptool-js 0.7.1 (Espressif, Apache-2.0, `esptool-js-0.7.1.js`, licence in `esptool-js-LICENSE.txt`).
Nothing is loaded from other sites.

## What it writes (same as the two USB steps in updateoldprop/README.md)

| Address | File | From |
|---|---|---|
| 0x1000 | `firmware/bootloader.bin` | `updateoldprop\build\bootloader\bootloader.bin` |
| 0x8000 | `firmware/partitions-4mb.bin`, `-8mb`, `-16mb` (picked by the board's flash size, biggest that fits, like the updater) | `updateoldprop\layouts\partitions_*.csv` |
| 0xD000 | `firmware/ota_data_initial.bin` (blank: bootloader starts the updater) | `updateoldprop\build\ota_data_initial.bin` |
| 0x10000 | `firmware/updater.bin` | `updateoldprop\build\hoopfx.bin` |
| 0xA0000 | `firmware/pixel_props.bin` | `pixelprops\build\pixel_props.bin` |

Flash mode dio, 20 MHz, and the detected flash size written into the bootloader header
(same as `idf.py flash` with `--flash-size detect`).

- NVS (Wi-Fi details, settings) is not touched.
- If the board's partition table is already the one being written, nothing else is touched, so saved patterns stay.
- Otherwise the storage (patterns) partition is cleared, as the Wi-Fi updater does when it converts a prop.
- "Erase everything first" erases the whole chip (off by default).
- Every write is checked with MD5. The board is reset at the end.

## Updating the files after a new build

Run `update-firmware-files.bat` (copies the 3 build outputs above into `firmware\`), then upload the
`flasher` folder and `web-flasher.html`. The page shows the version read from `pixel_props.bin` itself.

The partition table files only change if `updateoldprop\layouts\*.csv` change. To make them again,
from an ESP-IDF prompt in this folder:

    python %IDF_PATH%\components\partition_table\gen_esp32part.py --flash-size 4MB ..\..\..\updateoldprop\layouts\partitions_4mb.csv firmware\partitions-4mb.bin

(and the same for 8MB and 16MB). The 4MB file is byte-for-byte the same as `updateoldprop\build\partition_table\partition-table.bin`.
