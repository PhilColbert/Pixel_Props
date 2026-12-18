// Pixel Props web flasher.
// Installs the Pixel Props firmware on an ESP32 over USB from Chrome or Edge,
// using esptool-js (Espressif, Apache-2.0, bundled as esptool-js-0.7.1.js).
//
// It writes exactly what the README's two USB steps write:
//   0x1000   bootloader.bin         (updateoldprop build)
//   0x8000   partitions-<N>mb.bin   (updateoldprop/layouts, picked by flash size)
//   0xD000   ota_data_initial.bin   (blank, so the bootloader starts the updater)
//   0x10000  updater.bin            (updateoldprop = hoopfx.bin)
//   0xA0000  pixel_props.bin        (main firmware)
// Flash mode dio, 20 MHz, and the real flash size written into the bootloader
// header (same as idf.py: --flash-size detect).
//
// NVS (Wi-Fi details and settings) is never touched unless "erase everything"
// is ticked. If the prop's partition table is not already the one being
// written, the storage (patterns) partition is cleared, as the Wi-Fi updater
// does when it converts a prop.

import { ESPLoader, Transport } from "./esptool-js-0.7.1.js";

const FW = new URL("./firmware/", import.meta.url).href;
const ADDR = { bootloader: 0x1000, table: 0x8000, otadata: 0xd000 };
const LAYOUTS = [ // biggest first, as the updater picks them
  { mb: 16, file: "partitions-16mb.bin" },
  { mb: 8, file: "partitions-8mb.bin" },
  { mb: 4, file: "partitions-4mb.bin" },
];
const FLASH_MODE = "dio";
const FLASH_FREQ = "20m";
const BAUD = 460800;

// ---------- small helpers ----------

const $ = (id) => document.getElementById(id);

function log(msg) {
  const el = $("ppf-log");
  if (!el) return;
  el.textContent += msg + "\n";
  el.scrollTop = el.scrollHeight;
}

function setStatus(text, kind) {
  const el = $("ppf-status");
  el.textContent = text;
  el.className = "ppf-status" + (kind ? " " + kind : "");
}

function setProgress(frac, label) {
  const pct = Math.max(0, Math.min(100, Math.round(frac * 100)));
  $("ppf-bar").style.width = pct + "%";
  $("ppf-bar-wrap").setAttribute("aria-valuenow", String(pct));
  $("ppf-progress-text").textContent = label || pct + "%";
}

async function fetchBin(name) {
  const r = await fetch(FW + name, { cache: "no-cache" });
  if (!r.ok) throw new Error("Could not download " + name + " (" + r.status + ")");
  return new Uint8Array(await r.arrayBuffer());
}

function cstr(bytes) {
  let s = "";
  for (const b of bytes) { if (b === 0) break; s += String.fromCharCode(b); }
  return s;
}

// Partition table: 32-byte entries, magic AA 50, ends at the MD5 entry (EB EB) or FF FF.
function parseTable(buf) {
  const out = [];
  for (let o = 0; o + 32 <= buf.length; o += 32) {
    if (buf[o] === 0xaa && buf[o + 1] === 0x50) {
      const dv = new DataView(buf.buffer, buf.byteOffset + o, 32);
      out.push({
        type: buf[o + 2], subtype: buf[o + 3],
        offset: dv.getUint32(4, true), size: dv.getUint32(8, true),
        label: cstr(buf.subarray(o + 12, o + 28)), flags: dv.getUint32(28, true),
      });
    } else break;
  }
  return out;
}

function sameTable(a, b) {
  if (a.length === 0 || a.length !== b.length) return false;
  return a.every((p, i) => p.type === b[i].type && p.subtype === b[i].subtype &&
    p.offset === b[i].offset && p.size === b[i].size && p.flags === b[i].flags && p.label === b[i].label);
}

function isAppImage(bin) { return bin.length > 0 && bin[0] === 0xe9; }

// esp_app_desc_t sits after the 24-byte image header and the 8-byte segment header.
function appInfo(bin) {
  const o = 32;
  if (bin.length < o + 112) return null;
  const magic = new DataView(bin.buffer, bin.byteOffset + o, 4).getUint32(0, true);
  if (magic !== 0xabcd5432) return null;
  return {
    version: cstr(bin.subarray(o + 16, o + 48)),
    project: cstr(bin.subarray(o + 48, o + 80)),
    time: cstr(bin.subarray(o + 80, o + 96)),
    date: cstr(bin.subarray(o + 96, o + 112)),
  };
}

function mbOf(sizeStr) { const m = /^(\d+)MB$/.exec(sizeStr || ""); return m ? Number(m[1]) : 0; }

// ---------- MD5 (used by esptool-js to verify each write) ----------

function md5Hex(data) {
  const K = new Uint32Array(64), S = [7, 12, 17, 22, 5, 9, 14, 20, 4, 11, 16, 23, 6, 10, 15, 21];
  for (let i = 0; i < 64; i++) K[i] = Math.floor(Math.abs(Math.sin(i + 1)) * 4294967296) >>> 0;
  const len = data.length, nblk = ((len + 8) >>> 6) + 1;
  const buf = new Uint8Array(nblk * 64);
  buf.set(data); buf[len] = 0x80;
  const dv = new DataView(buf.buffer);
  dv.setUint32(nblk * 64 - 8, (len * 8) >>> 0, true);
  dv.setUint32(nblk * 64 - 4, Math.floor(len / 0x20000000), true);
  let a0 = 0x67452301, b0 = 0xefcdab89, c0 = 0x98badcfe, d0 = 0x10325476;
  const M = new Uint32Array(16);
  for (let blk = 0; blk < nblk; blk++) {
    for (let j = 0; j < 16; j++) M[j] = dv.getUint32(blk * 64 + j * 4, true);
    let A = a0, B = b0, C = c0, D = d0;
    for (let i = 0; i < 64; i++) {
      let F, g;
      if (i < 16) { F = (B & C) | (~B & D); g = i; }
      else if (i < 32) { F = (D & B) | (~D & C); g = (5 * i + 1) & 15; }
      else if (i < 48) { F = B ^ C ^ D; g = (3 * i + 5) & 15; }
      else { F = C ^ (B | ~D); g = (7 * i) & 15; }
      F = (F + A + K[i] + M[g]) >>> 0;
      A = D; D = C; C = B;
      const s = S[(i >>> 4) * 4 + (i & 3)];
      B = (B + ((F << s) | (F >>> (32 - s)))) >>> 0;
    }
    a0 = (a0 + A) >>> 0; b0 = (b0 + B) >>> 0; c0 = (c0 + C) >>> 0; d0 = (d0 + D) >>> 0;
  }
  let hex = "";
  for (const w of [a0, b0, c0, d0]) for (let k = 0; k < 4; k++) hex += ((w >>> (8 * k)) & 0xff).toString(16).padStart(2, "0");
  return hex;
}

// ---------- state ----------

let port = null, transport = null, loader = null;
let plan = null; // what Install will write, worked out after Connect
let busy = false;

const terminal = {
  clean() {},
  writeLine(d) { log(d); },
  write(d) { log(d); },
};

function show(id, on) { $(id).hidden = !on; }

function setBusy(b) {
  busy = b;
  $("ppf-connect").disabled = b || !!loader;
  $("ppf-install").disabled = b || !plan;
  $("ppf-disconnect").disabled = b || !loader;
  $("ppf-erase").disabled = b;
}

async function disconnect() {
  try { if (transport) await transport.disconnect(); } catch (e) { /* already closed */ }
  port = null; transport = null; loader = null; plan = null;
  show("ppf-info", false);
  setBusy(false);
}

// ---------- connect ----------

async function connect() {
  if (busy) return;
  setBusy(true);
  $("ppf-log").textContent = "";
  setProgress(0, "");
  try {
    setStatus("Choose your board's USB port in the box that opens.");
    port = await navigator.serial.requestPort();
  } catch (e) {
    setStatus("No port chosen. Press Connect to try again.", "warn");
    port = null; setBusy(false); return;
  }

  try {
    setStatus("Connecting to the board...");
    transport = new Transport(port, false);
    loader = new ESPLoader({ transport, baudrate: BAUD, romBaudrate: 115200, terminal, debugLogging: false });
    const chipDesc = await loader.main();
    if (loader.chip.CHIP_NAME !== "ESP32") {
      throw new Error("This board is an " + loader.chip.CHIP_NAME + ". Pixel Props firmware is for the original ESP32 only.");
    }

    const flashSize = await loader.detectFlashSize();
    const mb = mbOf(flashSize);
    if (!mb) throw new Error("Could not read the flash size of this board.");
    const layout = LAYOUTS.find((l) => mb >= l.mb);
    if (!layout) throw new Error("This board has " + flashSize + " of flash. Pixel Props needs at least 4MB.");

    log("Reading the partition table already on the board...");
    const oldTableBin = await loader.readFlash(ADDR.table, 0xc00);
    const oldTable = parseTable(oldTableBin);

    setStatus("Downloading the firmware files...");
    const [bootloader, tableBin, otadata, updater, firmware] = await Promise.all([
      fetchBin("bootloader.bin"), fetchBin(layout.file), fetchBin("ota_data_initial.bin"),
      fetchBin("updater.bin"), fetchBin("pixel_props.bin"),
    ]);
    const table = parseTable(tableBin);
    const factory = table.find((p) => p.type === 0 && p.subtype === 0x00);
    const ota0 = table.find((p) => p.type === 0 && p.subtype === 0x10);
    const storage = table.find((p) => p.type === 1 && p.label === "storage");
    if (!factory || !ota0 || !storage) throw new Error("The partition file " + layout.file + " is not a Pixel Props layout.");
    if (!isAppImage(bootloader) || !isAppImage(updater) || !isAppImage(firmware)) throw new Error("A firmware file on the website is damaged. Please tell us.");
    if (updater.length > factory.size) throw new Error("updater.bin is too big for its slot.");
    if (firmware.length > ota0.size) throw new Error("pixel_props.bin is too big for its slot.");
    if (otadata.length !== 0x2000) throw new Error("ota_data_initial.bin has the wrong size.");

    const fw = appInfo(firmware);
    const sameLayout = sameTable(oldTable, table);
    const blank = oldTable.length === 0;
    plan = { flashSize, layout, bootloader, tableBin, otadata, updater, firmware, factory, ota0, storage, sameLayout, blank, fw };

    $("ppf-chip").textContent = chipDesc + ", " + flashSize + " flash";
    $("ppf-fw").textContent = fw ? fw.version + " (built " + fw.date + ")" : "unknown";
    $("ppf-board").textContent = sameLayout
      ? "Already has Pixel Props. Your saved patterns, Wi-Fi details and settings are kept."
      : blank
        ? "New or empty board."
        : "Has older or other firmware. Wi-Fi details and settings are kept, but saved patterns will be cleared once (the same as the Wi-Fi updater does).";
    show("ppf-info", true);
    setStatus("Connected. Press Install.", "ok");
  } catch (e) {
    log("Error: " + (e && e.message ? e.message : e));
    setStatus(friendly(e), "err");
    await disconnect();
    return;
  }
  setBusy(false);
}

function friendly(e) {
  const m = String(e && e.message ? e.message : e);
  if (/Failed to open serial port|already open/i.test(m)) return "The port is in use. Close any other program using it (Arduino, a serial monitor, another tab) and try again.";
  if (/Failed to connect|Timeout|timed out|no serial data/i.test(m)) return "Couldn't talk to the board. Hold the BOOT button, press Connect again, and let go once it starts writing.";
  return m;
}

// ---------- install ----------

async function install() {
  if (busy || !plan || !loader) return;
  const eraseAll = $("ppf-erase").checked;
  if (eraseAll && !confirm("Erase everything? This also clears the Wi-Fi details, settings and saved patterns on the prop.")) return;
  setBusy(true);

  const p = plan;
  const files = [
    { name: "bootloader", data: p.bootloader, address: ADDR.bootloader },
    { name: "partition table", data: p.tableBin, address: ADDR.table },
    { name: "boot slot", data: p.otadata, address: ADDR.otadata },
    { name: "Wi-Fi updater", data: p.updater, address: p.factory.offset },
    { name: "Pixel Props firmware", data: p.firmware, address: p.ota0.offset },
  ];
  // New layout on this board: clear the patterns area (0xFF = erased), as the updater does.
  if (!eraseAll && !p.sameLayout) {
    files.push({ name: "clear saved patterns", data: new Uint8Array(p.storage.size).fill(0xff), address: p.storage.offset });
  }

  // Progress: weight each file by its size (cleared storage counts lightly, it compresses to almost nothing).
  const weight = files.map((f) => (f.name.startsWith("clear") ? Math.min(f.data.length, 512 * 1024) : f.data.length));
  const total = weight.reduce((a, b) => a + b, 0);
  const before = weight.map((_, i) => weight.slice(0, i).reduce((a, b) => a + b, 0));

  try {
    setStatus("Installing. Don't unplug the board.", "busy");
    setProgress(0, eraseAll ? "Erasing the whole flash..." : "Starting...");
    await loader.writeFlash({
      fileArray: files.map((f) => ({ data: f.data, address: f.address })),
      flashMode: FLASH_MODE,
      flashFreq: FLASH_FREQ,
      flashSize: p.flashSize,
      eraseAll,
      compress: true,
      reportProgress: (i, written, tot) => {
        const frac = (before[i] + (tot ? written / tot : 0) * weight[i]) / total;
        setProgress(frac, "Writing " + files[i].name + "... " + Math.round(frac * 100) + "%");
      },
      calculateMD5Hash: (image) => md5Hex(image),
    });
    setProgress(1, "Done");
    log("Restarting the board...");
    await loader.after("hard_reset");
    setStatus("Finished. The prop restarts by itself. If it doesn't light up, press its reset button or unplug it and plug it back in.", "ok");
  } catch (e) {
    log("Error: " + (e && e.message ? e.message : e));
    setStatus("Install stopped: " + friendly(e) + " Nothing is lost: press Connect and Install again.", "err");
  }
  await disconnect();
}

// ---------- start ----------

function init() {
  if (!$("ppf-connect")) return;
  if (!("serial" in navigator)) {
    show("ppf-unsupported", true);
    $("ppf-connect").disabled = true;
    setStatus("This browser can't talk to USB boards. Open this page in Chrome or Edge on a computer.", "err");
    return;
  }
  $("ppf-connect").addEventListener("click", connect);
  $("ppf-install").addEventListener("click", install);
  $("ppf-disconnect").addEventListener("click", disconnect);
  navigator.serial.addEventListener("disconnect", (e) => {
    if (port && e.target === port && !busy) { disconnect(); setStatus("The board was unplugged.", "warn"); }
  });
  setBusy(false);
  setStatus("Plug the board in by USB, then press Connect.");
}

init();
