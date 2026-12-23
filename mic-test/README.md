# Microphone test for Pixel Props

Checks an INMP441 microphone on an ESP32, and shows the sound split into 16 frequency bands. It is the first step towards a sound equaliser on the dragon. It is a separate program from the prop firmware, and needs only ESP-IDF 6.1.1.

**Use a spare ESP32 board, not a finished prop.** Flashing this replaces the program and the partition table on the board, including the Wi-Fi updater. To make it a prop again, it has to be flashed over USB.

## Wiring

| Microphone | ESP32 | Pin number on a bare WROOM-32 module |
|---|---|---|
| VDD | 3.3 V (not 5 V or the battery) | 2 |
| GND | GND | 1 |
| L/R | GND | 1 |
| SD | GPIO 32 | 8 |
| WS | GPIO 33 | 9 |
| SCK | GPIO 26 | 11 |

On a bare module, pin 10 (GPIO 25) is between WS and SCK. On a prop it is the data wire for spoke 2, so don't join it to either. To use other pins, change the three `#define MIC_` lines at the top of `main/main.cpp`.

## Build and run

In an ESP-IDF terminal, with your board's port in place of COM5:

    cd C:\esp\pixelprops-repo\mic-test
    idf.py build
    idf.py -p COM5 flash monitor

Ctrl+] leaves the monitor.

## What it shows

Ten lines a second. Each line has 16 numbers, one for each band, from 0 (empty bar) to 9 (full bar), with bass on the left. The heading shows the middle of each band in Hz. The bars adjust to quiet and loud music by themselves. At the end of each line is a rough loudness in dB, and **TOO LOUD** if the microphone is at its limit.

## Try this

1. Clap or talk near the microphone. The numbers should jump.
2. Play a tone from a phone (search for "tone generator") at 100, 1000 and 5000 Hz. The highest number should move from left to right. A phone speaker may be too weak at 100 Hz, so use a proper speaker for bass.
3. Play music, near and far from the speaker.
4. Blow gently across the microphone, with and without foam. This shows how much wind gets into the bass.

## If it says "No microphone"

- **Only zeros:** check VDD, GND and the SD wire.
- **Stuck at another number:** check the SCK and WS wires, and look for shorts.
