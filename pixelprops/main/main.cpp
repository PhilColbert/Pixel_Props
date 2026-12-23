/* Pixel Props */
// FOR ANYONE (OR ANY AI) CHANGING THIS FIRMWARE:                                   // 2.7
// Every time you change the code, add 1 to versionBuild (search for               // 2.7
// "int versionBuild"), so the version shown at start-up and in the app's           // 2.7
// diagnostics screen (e.g. 2.7.002) proves which build is on the prop.             // 2.7
// Tell the owner the new number. Every changed line ends with // 2.7.              // 2.7

#include "hidef.h"
#include "pixel_props_ota.h"
#include "WiFiHelper.h"
#include "esp_wifi.h"
#include "esp_err.h"
#include "esp_wifi_types.h"
#include "WiFi.h"
#include <esp_wifi.h>
#include <Arduino.h>
#include "esp_log.h"
#include "esp_err.h"
#include <BLE.h>
#include <FastLED.h>
#include <Preferences.h>
#include "file_commands.h"
#include "soc/timer_group_struct.h"
#include "soc/timer_group_reg.h"
#include <rom/rtc.h>
#include <esp_bt.h>
#include <string>
#include <ArduinoJson.h>
#include <esp_task_wdt.h>
#include "hal/wdt_hal.h"
#include "esp_timer.h" // 2.7 2.7.047
static void feed_hardware_watchdog();


#include <Wire.h>
#include <Adafruit_Sensor.h>
#include <Adafruit_LSM303_U.h>
#include <Adafruit_L3GD20_U.h>
#include <Adafruit_9DOF.h>

#define USE_LittleFS

#include <FS.h>
#ifdef USE_LittleFS
  #include <LittleFS.h>
  #define SPIFFS LittleFS
#else
  #include <SPIFFS.h>
#endif 

//List of commands from app
/*
command

'@' - 'display pattern'
'z' - 'dont do anything'
's' - run sequence
'f' - flash green
'+' - display colour
'c' - remove pattern
'[' - remove leds on start
']' - add leds on start
'u' - update
'd' - dust
'i' - format file system
'#' - hue change
'?{file name}' -  pattern file name.
'>{file size}' -  pattern file size.
'='{sequence size} - sequence file size
'r' - red
'b' - blue
'g' - green
'o' - leds off
'_' - leds on
'a' - 'all colours'
't1' - 'command 1'
't2' - 'command 2'
't3' - 'command 3'
'p' - leds power
't4' - 'command 4'
't5' - 'command 5'  
'q' -
'e' - 
'l' - increase flash value
'k' - decrease flash value
'qp' - request prop data
'ra' - rainbow
'rr' - rainbow rotate
'00' - play pattern no
'b1-7' - brightness 1-7 (1-5 before 2.7.040) // 2.7
'n10-600' - no leds
'sb1-7' - brightness save (1-5 before 2.7.040) // 2.7
'h{name}' - hoop name
'w{wifiname}' - wifi name
'p{wifipw}' - wifi pw
'y{1-20}' - pattern speed ( speed change switched over in app , 500us is fastest, 999 is slowest.)
';{name}' - ? connect to ble prop name
':{name} - dont connect to ble prop 
'0-9 10-99' - play stored pattern
'-' - play stored pattern ( save number into stored_pattern)
'm' - blue flash
'v' - red flash
'x' - jump to sequence no
'~{proptype}' - prop type
  'h' - hoop
  '3' - poi 36 pixel
  '7' - poi 72 pixel
  '1' - poi 128 HD pixel
  's' - sword


'sc' - seq back
'sr' - seq restart
'sp' - seq pause
'ss' - seq stop
'sa' - seq play
'sf' - seq forward

 


***List of commands to app***

'{-h' - hoopname
'{-n' - no leds
'{-v' - version major
'{-m' - version minor
'{-s' - space left
'{-d' - total space on prop
'{-f' - number of patterns stored // 2.7
'{-x' - prop full: pattern not saved, followed by the limit (120) // 2.7
'{-i' - prop id
'{-l' - pattern list starts, followed by how many // 2.7
'{-w' - pattern names, each starting with / // 2.7
'{-e' - pattern list ends, followed by how many were sent // 2.7
'{-u' - largest upload the prop can take now, in bytes // 2.7
'{-ps' - power and space left
'{-t' - prop type
'{-a' - ble connect to name


*/

Preferences osHoop_preferences;

// 2.7 Number of patterns stored on the prop, for the app's storage card.
// Same rule as listDir() in file_commands.cpp: every file in the top folder
// except the sequence file. (Counted separately so the list random play
// uses is not rebuilt while it may be in use.)
static int count_pattern_files() // 2.7
{ // 2.7
  int n = 0; // 2.7
  File root = SPIFFS.open("/"); // 2.7
  if (!root || !root.isDirectory()) return 0; // 2.7
  File f = root.openNextFile(); // 2.7
  while (f) { // 2.7
    if (!f.isDirectory()) { // 2.7
      String p = String(f.path()); // 2.7
      if (!p.startsWith("/se")) n++; // 2.7 same test as listDir (first 3 chars of "/sequence")
#ifdef HOOP_DEBUG // 2.7
      Serial.print("count_pattern_files: "); // 2.7
      Serial.println(p); // 2.7
#endif // 2.7
    } // 2.7
    f = root.openNextFile(); // 2.7
  } // 2.7
  return n; // 2.7
} // 2.7

IPAddress pixel_props_web_ip(37, 128, 187, 9);

char hoopSsid[32] = "";
char hoopPassword[32] = "";

char command = 's';
char command1 = '\0';
char last_command;

int versionMain = 2;
int versionDot = 7; // 2.7 was 6
int versionBuild = 56; // 2.7 build number, shown as 2.7.027 (three digits): add 1 every time the code is changed

#define clockPin 12   // GPIO-PIN

#define dataPin 4 // GPIO-PIN
#define BRIGHTEST 31

#define DATA_PIN_1 4
#define CLOCK_PIN_1 12

#define DATA_PIN_2 25
#define CLOCK_PIN_2 27

#define DATA_PIN_3 21
#define CLOCK_PIN_3 23

#define DATA_PIN_4 19   // 2.7 2.7.037 dragon spoke 4 (only used when the dragon is set to 4 spokes)
#define CLOCK_PIN_4 22  // 2.7

// Which pin pair the first LED strip uses, chosen by typing *pins1 / *pins2 / *pins3    // 2.7
// in the app's diagnostics screen. Saved as "led_pins" and used from the next start-up. // 2.7
// 1 = data 4 / clock 12 (as before), 2 = data 25 / clock 27, 3 = data 21 / clock 23.    // 2.7
// Not used on three-spoke props (dragon 'd', fans 'f'), which need all three pairs.    // 2.7
int led_pins = 1;                    // 2.7
uint8_t led_data_pin = DATA_PIN_1;   // 2.7 also used by writeByte() (tracer patterns t4 and t5)
uint8_t led_clock_pin = CLOCK_PIN_1; // 2.7
// Dragon only: typing *dpins in the diagnostics screen swaps the pins of spokes 2 and 3 // 2.7
// (for a staff wired the wrong way round); typing it again swaps them back. Saved as // 2.7
// "dragon_swap23" and used from the next start-up.                                  // 2.7
bool dragon_swap23 = false;                                                          // 2.7 false = spoke 2 on 25/27, spoke 3 on 21/23, as before
// 2.7.038 4-spoke dragon only: typing *dpins4 swaps the pins of spokes 2 and 4 (for a staff // 2.7
// wired round the other way); typing it again swaps them back. Saved as "dragon_swap24" and // 2.7
// used from the next start-up. Does nothing with 3 spokes. *dpins (2 and 3) is unchanged.  // 2.7
bool dragon_swap24 = false;                                                          // 2.7 false = spoke 2 and spoke 4 on their own pins, as before
// 2.7.037 Dragon with 3 or 4 spokes: *dspokes=3 / *dspokes=4 (the app's Prop settings). Saved as // 2.7
// "dragon_spokes" and used from the next start-up. Every other prop type always runs as 3. // 2.7
int dragon_spokes = 3;                // 2.7 spokes in use, set once at start-up (also read by Bitmap.cpp)
volatile int dragon_spokes_saved = 3; // 2.7 saved value, reported by j?
uint8_t led_global5 = 31;            // 2.7 APA102 5-bit brightness sent by the fast driver (31 = full, as before); only the LED test changes it
bool led_poi128 = false;             // 2.7 true when prop type '1' uses the fast driver (set in setup)
volatile bool led_test_seq = false;     // 2.7 true after *cpatt: test each sequence pattern in turn
volatile bool led_test_change = false;  // 2.7 set by *test / *cpatt: start again with the new choice

CRGB *leds;
CRGB *leds_spoke_2;
CRGB *leds_spoke_3;
CRGB *leds_spoke_4 = nullptr; // 2.7 2.7.037 only for a 4-spoke dragon

int pattern_delay=500;
#define ARDUINO_RUNNING_CORE0 0
#define ARDUINO_RUNNING_CORE1 1

int number_leds=0;
int brightness=6; // 2.7 2.7.040 was 5: a prop with nothing saved starts at 6
String hoopname="";
String wifiname="";
String wifipasswd="";
String power_at_start="";
bool connect_to_prop=false;
String ble_connect_prop_name="";

#define BRIGHTNESS1 1
#define BRIGHTNESS2 12
#define BRIGHTNESS3 24
#define BRIGHTNESS4 45
#define BRIGHTNESS5 80   // 2.7 2.7.040 was 255: 5 and 6 are new steps, 7 is full
#define BRIGHTNESS6 143  // 2.7 2.7.040
#define BRIGHTNESS7 255  // 2.7 2.7.040 what 5 used to be
// 2.7.040 Where a fade starts or ends for each brightness. 1 to 4 are as before (51 a step), 7 is full. // 2.7
static double fade_level(long level)                                                  // 2.7
{                                                                                     // 2.7
  if (level <= 4) return 255*(((double)level)/5);                                     // 2.7 as before
  if (level >= 7) return 255;                                                         // 2.7
  return level == 5 ? 221 : 238;                                                      // 2.7 even steps from 204 (4) to 255 (7)
}                                                                                     // 2.7

#define PATTERN_FILE_NO 1 // 2.7 was 20: the no-pattern logo is now images[1] (built-in pictures removed)

String pattern_name="";
String display_image="";
String current_display_image_parameters="";
String display_image_parameters="";
String display_colour="";

#include "oled/ssd1306.h"
//SSD1306  display(0x3c, 4, 15);

DynamicJsonDocument jsonPatternParameters(512);

int pattern_size=0;
bool incoming_pattern=false;
bool incoming_sequence=false;
int incoming_pattern_time=0;
static volatile int upload_bar_last = -1; // 2.7 2.7.048 how much of the upload bar is drawn; -1 = a new upload, draw it from the start
int number_bytes;
int number_bytes_seq;
int current_byte=0;
int stored_pattern=0;

bool new_colour=false;
// Image receive buffer. Taken from the heap so an update can borrow the memory.
#define PATTERN_BUFFER_SIZE 30000
unsigned char *pattern_to_save = nullptr;
bool pattern_data_lost = false;   // true if image data arrived while there was no buffer
// 2.7 Uploads bigger than PATTERN_BUFFER_SIZE (e.g. dragon animations) are written
// 2.7 straight to flash as they arrive, into UPLOAD_TMP, then renamed when complete.
#define UPLOAD_TMP "/upload.tmp" // 2.7
#define BLE_SERVER_MTU 517 // 2.7 trial: bigger Bluetooth pieces for faster uploads; comment out to go back (measure free memory first)
bool stream_upload = false;       // 2.7 this upload goes straight to flash
File stream_file;                 // 2.7 the temporary file it is written to
uint32_t upload_start_ms = 0;     // 2.7 when the current upload started, for the timing line
static void stream_upload_abort() // 2.7 close and delete the temporary file
{ // 2.7
  if (stream_file) stream_file.close(); // 2.7
  if (SPIFFS.exists(UPLOAD_TMP)) SPIFFS.remove(UPLOAD_TMP); // 2.7
  stream_upload = false; // 2.7
} // 2.7
// 2.7.031 An upload that stops part way (phone gone, or nothing received for UPLOAD_QUIET_MS) is
// dropped, and what was playing before it is put back. Before, the prop went on waiting for the// 2.7
// rest: the LEDs stayed stopped and everything the app sent next was taken as picture data.// 2.7
#define UPLOAD_QUIET_MS 10000                                                         // 2.7
static SemaphoreHandle_t upload_lock = nullptr; // one of the Bluetooth task and loop() at a time// 2.7
static int rx_conn = -1;                        // connection the message being handled came from// 2.7
static bool upload_wait = false;                // a name or size has arrived and the upload isn't finished// 2.7
static bool upload_sized = false;               // the size has arrived too, so data is expected// 2.7
static int upload_conn = -1;                    // connection that is sending it      // 2.7
static char upload_back = 's';                  // command that was running before it // 2.7
static uint32_t upload_data_ms = 0;             // when something last arrived from that connection// 2.7
static int upload_piece = 0;                    // bytes in its first piece; all but the last are this long// 2.7
static int upload_skip = 0;                     // after giving up with the phone still connected: bytes it may yet send// 2.7
static bool upload_skip_seq = false;            // those bytes are a sequence, not a picture// 2.7
static void upload_begin(bool sized)            // call before command is changed     // 2.7
{                                                                                     // 2.7
  if (!upload_wait || (command != 'z' && command != 'f')) upload_back = command; // the name sets 'z' and the size 'f': keep what was there before// 2.7
  upload_wait = true; upload_sized = sized;                                           // 2.7
  upload_conn = rx_conn; upload_data_ms = millis();                                   // 2.7
  upload_piece = 0; upload_skip = 0;                                                  // 2.7
}                                                                                     // 2.7
static void upload_drop(bool connected)         // with upload_lock held. Saves nothing// 2.7
{                                                                                     // 2.7
  Serial.printf("Upload: stopped part way (%s), %d bytes received - nothing saved\n", connected ? "nothing more arrived" : "phone disconnected", (incoming_pattern || incoming_sequence) ? current_byte : 0);// 2.7
  int left = incoming_pattern ? number_bytes - current_byte : (incoming_sequence ? number_bytes_seq - current_byte : 0);// 2.7
  upload_skip = connected ? left : 0; upload_skip_seq = incoming_sequence;            // 2.7
  if (stream_upload) stream_upload_abort();                                           // 2.7
  incoming_pattern = false; incoming_sequence = false;                                // 2.7
  current_byte = 0; pattern_data_lost = false;                                        // 2.7
  upload_wait = false;                                                                // 2.7
  if (command == 'z' || command == 'f')         // still stopped by the upload        // 2.7
  {                                                                                   // 2.7
    char back = (upload_back == 0 || strchr("fmvu_", upload_back)) ? 's' : upload_back; // a flash or an update isn't something to go back to: play the sequence// 2.7
    last_command = back;                        // first: the green flash ends with command = last_command// 2.7
    command = back;                                                                   // 2.7
  }                                                                                   // 2.7
}                                                                                     // 2.7
// If the phone carries on sending after the prop gave up, its pieces must not be taken as       // 2.7
// commands (a piece starting with 'i' would reset the prop's settings). true = ignore this one. // 2.7
static bool upload_late_piece(int conn, const uint8_t *d, int len)                               // 2.7
{                                                                                                // 2.7
  static std::string held;                      // an ignored message that could have been a name as long as a piece // 2.7
  if (upload_skip <= 0 || conn != upload_conn) { held.clear(); return false; }                   // 2.7
  if ((d[0] == '>' || d[0] == '=') && len >= 2 && len <= 8) // a new upload's size: only digits  // 2.7
  {                                                                                              // 2.7
    bool digits = true;                                                                          // 2.7
    for (int i = 1; i < len; i++) if (d[i] < '0' || d[i] > '9') digits = false;                  // 2.7
    if (digits)                                                                                  // 2.7
    {                                                                                            // 2.7
      if (d[0] == '>' && !held.empty()) pattern_name = held.c_str(); // so that one was its name // 2.7
      held.clear(); upload_skip = 0;                                                             // 2.7
      return false;                                                                              // 2.7
    }                                                                                            // 2.7
  }                                                                                              // 2.7
  bool piece = upload_piece ? (len == upload_piece || len == upload_skip) // the same length as the others, or exactly the end // 2.7
                            : (upload_skip_seq ? d[0] == '[' : (len >= 2 && d[0] == 'B' && d[1] == 'M')); // none had arrived yet: how the file starts // 2.7
  if (!piece || len > upload_skip) return false; // an ordinary command                          // 2.7
  if (d[0] == '?') held.assign((const char *)d + 1, len - 1); else held.clear();                 // 2.7
  if (!upload_piece) upload_piece = len;                                                         // 2.7
  upload_skip -= len;                                                                            // 2.7
  return true;                                                                                   // 2.7
}                                                                                                // 2.7
// 2.7.007: the start sequence (written only when a prop has no sequence yet) just shows the // 2.7
// built-in fabricbl. The app offers to upload the sample sequence and pictures on first connection. // 2.7
// Was the 28-entry sample sequence using the removed built-in pictures !01-!19. // 2.7
unsigned char sequence_to_save[7000]="[[\"!00fabricbl\",\"Rainbows/fabricbl.bmp\",\"10\",\"6\",\"100%\"]]"; // 2.7 2.7.040 brightness was 5; buffer size unchanged (also used to receive sequences)


#define max_incoming_time 30000
#define SEQUENCE_FILENAME "/sequence.seq"
#define SEQUENCE_FILE "sequence.seq"
bool hue_change=false;
String patternlist[MAX_PATTERNS]; // 2.7 was [120]
int patterns_on_hoop=0;

String ssid;
uint64_t chipid; // The chip ID is essentially its MAC address(length: 6 bytes).
uint16_t chip; 

 //Images
#include "Bitmap.h"
Bitmap currentBitmap;
void dragon_diag_missing(const String &name);                                       // 2.7 defined near dragon_startup_animation
#ifdef PATTERN_DIAG                                                                 // 2.7
// Reads a pattern file's BMP header (not the whole file) and prints one line:     // 2.7
// name, size, width x height, colour depth and whether it should play. On the     // 2.7
// dragon it also applies the dragon's limits. Returns true if it looks OK.        // 2.7
static bool pattern_diag_file(File &f)                                              // 2.7
{                                                                                   // 2.7
  String name = String(f.name());                                                   // 2.7
  uint32_t len = f.size();                                                          // 2.7
  uint8_t h[54] = {0};                                                              // 2.7
  f.seek(0);                                                                        // 2.7
  int got = f.read(h, sizeof(h));                                                   // 2.7
  auto u16 = [&](int o) { return (uint32_t)h[o] | ((uint32_t)h[o + 1] << 8); };     // 2.7
  auto u32 = [&](int o) { return u16(o) | (u16(o + 2) << 16); };                    // 2.7
  String verdict = "OK";                                                            // 2.7
  bool ok = true;                                                                   // 2.7
  int32_t w = 0, ht = 0; uint32_t bpp = 0, comp = 0, offs = 0, need = 0;            // 2.7
  if (len == 0) { verdict = "EMPTY FILE (upload failed?)"; ok = false; }            // 2.7
  else if (got < 26 || h[0] != 'B' || h[1] != 'M') { verdict = "NOT A BMP"; ok = false; } // 2.7
  else {                                                                            // 2.7
    offs = u32(10);                                                                 // 2.7
    uint32_t dib = u32(14), planes;                                                 // 2.7
    if (dib == 12) { w = u16(18); ht = u16(20); planes = u16(22); bpp = u16(24); comp = 0; } // 2.7 old v2 header
    else { w = (int32_t)u32(18); ht = (int32_t)u32(22); planes = u16(26); bpp = u16(28); comp = u32(30); } // 2.7
    uint32_t rows = ht < 0 ? -ht : ht;                                              // 2.7
    need = offs + ((w * bpp + 31) / 32) * 4 * rows;                                 // 2.7 bytes the pixels need
    if (planes != 1)                                   { verdict = "UNUSUAL HEADER, not supported"; ok = false; } // 2.7
    else if (bpp > 24)                                 { verdict = "32-BIT COLOUR, not supported"; ok = false; } // 2.7
    else if (bpp != 1 && bpp != 4 && bpp != 8 && bpp != 16 && bpp != 24) { verdict = "UNSUPPORTED COLOUR DEPTH"; ok = false; } // 2.7
    else if (comp != 0 && !(comp == 3 && bpp == 16))   { verdict = "COMPRESSED BMP, not supported"; ok = false; } // 2.7
    else if (ht < 0)                                   { verdict = "TOP-DOWN BMP, not supported"; ok = false; } // 2.7
    else if (len < need)                               { verdict = "SHORT by " + String(need - len) + " bytes (upload incomplete?)"; ok = false; } // 2.7
    else if (currentBitmap.dragon && w > 0 && ht >= 2 * w && ht % w == 0 && u16(8) == (uint32_t)(ht / w)) // 2.7 dragon animation
      verdict = "OK (animation, " + String(ht / w) + " frames, " + String(u16(6) >= 20 ? u16(6) : DRAGON_ANIM_MS_DEFAULT) + " ms each)"; // 2.7
    else if (currentBitmap.dragon && len > DRAGON_MAX_FILE) { verdict = "DRAGON BLACK: over " + String(DRAGON_MAX_FILE) + " bytes"; ok = false; } // 2.7
    else if (currentBitmap.dragon && bpp == 16)        { verdict = "DRAGON BLACK: 16-bit not supported"; ok = false; } // 2.7
    else if (currentBitmap.dragon && w != ht)          verdict = "OK, but not square (centre square used)"; // 2.7
    else if (currentBitmap.dragon && w == 64)          verdict = "OK (dragon size)"; // 2.7
  }                                                                                 // 2.7
  Serial.printf("Pattern diag: %-24s %6u B  %4dx%-4d %2u-bit  %s\n",               // 2.7
                name.c_str(), (unsigned)len, (int)w, (int)ht, (unsigned)bpp, verdict.c_str()); // 2.7
  return ok;                                                                        // 2.7
}                                                                                   // 2.7
// Checks every pattern file on the prop (not sequence files) and prints a summary. // 2.7
static void pattern_diag_all()                                                      // 2.7
{                                                                                   // 2.7
  Serial.println("Pattern diag: ======== checking all pattern files ========");     // 2.7
  Serial.printf("Pattern diag: storage used %u of %u bytes, %s rules\n",            // 2.7
                (unsigned)SPIFFS.usedBytes(), (unsigned)SPIFFS.totalBytes(), currentBitmap.dragon ? "dragon" : "normal"); // 2.7
  int all = 0, bad = 0;                                                             // 2.7
  File root = SPIFFS.open("/");                                                     // 2.7
  if (!root || !root.isDirectory()) { Serial.println("Pattern diag: could not open the file list"); return; } // 2.7
  File f = root.openNextFile();                                                     // 2.7
  while (f) {                                                                       // 2.7
    if (!f.isDirectory() && !String(f.path()).startsWith("/se")) {                  // 2.7 same files as count_pattern_files
      all++;                                                                        // 2.7
      if (!pattern_diag_file(f)) bad++;                                             // 2.7
    }                                                                               // 2.7
    f = root.openNextFile();                                                        // 2.7
  }                                                                                 // 2.7
  Serial.printf("Pattern diag: %d files, %d OK, %d with problems\n", all, all - bad, bad); // 2.7
  Serial.println("Pattern diag: ==========================================");       // 2.7
}                                                                                   // 2.7
#endif                                                                              // 2.7

int imageNumber = 0;
#include "images.h"

uint32_t tick = 0; // 2.7 was uint8_t: wrapped at 256 columns, so longer pictures were cut and lengths not dividing 256 jumped. 32-bit wraps after ~35 days

#define BLE_SCAN_TIME_SECONDS 2
#define BLE_SCAN_NEXT_INTERVAL_MILLIS 20000

BLEServer pServer;
BLECharacteristic pTxCharacteristic;
BLEAdvertising pAdvertising;
static BLERemoteCharacteristic pRemoteCharacteristic;
static BLEAdvertisedDevice myDevice;
static BLEClient pClient;  // global so the connection stays alive
unsigned long ble_scan_start;
// Sends the app the real list of pattern files, so it shows what is on the prop    // 2.7
// rather than its own record. Same files as count_pattern_files() (not /se...).    // 2.7
// "{-l<count>" first, then "{-w/name1/name2..." (several names per message),      // 2.7
// then "{-e<count>" so the app can check nothing was lost.                         // 2.7
#define PATTERN_LIST_CHUNK 60 // 2.7 most name characters in one message
static void send_pattern_list(int n) // 2.7 2.7.032 n: how many patterns, already counted by the caller
{ // 2.7
  String msg = "{-l" + String(n); // 2.7 start, with how many to expect
  pTxCharacteristic.setValue(msg); // 2.7
  pTxCharacteristic.notify(); // 2.7
  delay(50); // 2.7 same gap as the other replies
  int sent = 0; // 2.7
  String chunk = ""; // 2.7
  File root = SPIFFS.open("/"); // 2.7
  if (root && root.isDirectory()) { // 2.7
    File f = root.openNextFile(); // 2.7
    while (f) { // 2.7
      if (!f.isDirectory()) { // 2.7
        String p = String(f.path()); // 2.7 starts with '/', which also separates the names
        if (!p.startsWith("/se")) { // 2.7 same test as count_pattern_files
          if (chunk.length() > 0 && chunk.length() + p.length() > PATTERN_LIST_CHUNK) { // 2.7 full: send it
            pTxCharacteristic.setValue(String("{-w" + chunk)); // 2.7 2.7.024 String(): without it raw memory was sent, not the names
            pTxCharacteristic.notify(); // 2.7
            delay(50); // 2.7
            chunk = ""; // 2.7
          } // 2.7
          chunk += p; // 2.7
          sent++; // 2.7
        } // 2.7
      } // 2.7
      f = root.openNextFile(); // 2.7
    } // 2.7
  } // 2.7
  if (chunk.length() > 0) { // 2.7 the last part
    pTxCharacteristic.setValue(String("{-w" + chunk)); // 2.7 2.7.024 String(): without it raw memory was sent, not the names
    pTxCharacteristic.notify(); // 2.7
    delay(50); // 2.7
  } // 2.7
  msg = "{-e" + String(sent); // 2.7 end, with how many were sent
  pTxCharacteristic.setValue(msg); // 2.7
  pTxCharacteristic.notify(); // 2.7
  delay(50); // 2.7
#ifdef HOOP_DEBUG // 2.7
  Serial.printf("send_pattern_list: %d patterns sent\n", sent); // 2.7
#endif // 2.7
} // 2.7
unsigned long ble_scan_next;
unsigned long ble_readvertise_time;


static bool doConnectRemote = false;
static bool doScanRemote = true;
static bool connectedRemote = false;
bool deviceConnected = false;
int number_devices_connected=0;
bool ble_restart_required=false;
bool oldDeviceConnected = false;
bool ble_do_restart=false;

uint8_t txValue = 0;
int ble_command_length=0;

int flash = 5;

int SQUARE_SIZE;

static BLEUUID serviceUUID("6E400001-B5A3-F393-E0A9-E50E24DCCA9E");
// The characteristic of the remote service we are interested in.
static BLEUUID    charUUID("6E400003-B5A3-F393-E0A9-E50E24DCCA9E");

#define SERVICE_UUID "6E400001-B5A3-F393-E0A9-E50E24DCCA9E" // UART service UUID
#define CHARACTERISTIC_UUID_RX "6E400002-B5A3-F393-E0A9-E50E24DCCA9E"
#define CHARACTERISTIC_UUID_TX "6E400003-B5A3-F393-E0A9-E50E24DCCA9E"


#define HOOP_DEBUG 1;
char  FADEOUT[10]= "!Fade Out";
char  FADEIN[9]= "!Fade In";
char HUECHANGE[14]= "!Hue Change";
char NOLIGHT[10]=  "!No Light";
char RANDOM[8]= "!Random";
char SEQUENCERANDOM[17]= "!Sequence Random";

char RAINBOW[9]="!Rainbow";
char RRAINBOW[11]="!R Rotate";
char FLASHRGB[11]="!Flash RGB";
char SPARKLES[10]="!Sparkles";

char sequence_player_command='a';
char sequence_player_last_command='a';

int sequence_jump=0;
String prop_type="h";
char sensor_type='m';


/*
'c' - seq back
'r' - seq restart
'p' - seq pause
's' - seq stop
'a' - seq play
'f' - seq forward
'j' - seq jump
*/

/* Assign a unique ID to the sensors */
Adafruit_9DOF                dof   = Adafruit_9DOF();
Adafruit_LSM303_Accel_Unified accel = Adafruit_LSM303_Accel_Unified(30301);
Adafruit_LSM303_Mag_Unified   mag   = Adafruit_LSM303_Mag_Unified(30302);

/* Update this with the correct SLP for accurate altitude measurements */
float seaLevelPressure = SENSORS_PRESSURE_SEALEVELHPA;

#include <MPU9250_asukiaaa.h>

// MPU9250
#define MPU9250_SDA_PIN 5
#define MPU9250_SCL_PIN 18
#define SENSOR_DIAG // 2.7 at start-up: looks for the motion sensor and prints a few readings; comment out to turn off

MPU9250_asukiaaa mySensor;
float gyro_bias[3] = {0, 0, 0}; // 2.7 gyro reading when still (deg/s), taken off (moved out of SENSOR_DIAG: the dragon uses it)
// 2.7.039 The gyro zero is saved as "gyro_zero" (3 floats). At start-up the saved zero is used, // 2.7
// so the prop no longer has to be held still at switch-on; it is only measured at start-up // 2.7
// if none has been saved yet. A dragon re-measures it each time it comes to rest (see     // 2.7
// dragon_rest_tick) and saves it if it has changed, so it follows the gyro as it warms up. // 2.7
bool gyro_zero_from_saved = false;                                                  // 2.7 2.7.039 true: the start-up zero came from the saved value
#define GYRO_ZERO_SPREAD_DPS 3.0f  // 2.7 2.7.039 rest re-zero: each gyro axis must stay within this (deg/s, highest - lowest reading)
#define GYRO_ZERO_ACCEL_G    0.05f // 2.7 2.7.039 rest re-zero: each accelerometer axis must stay within this (g)
#define GYRO_ZERO_MIN_READS  100   // 2.7 2.7.039 rest re-zero: readings needed (about 2 s at one every 20 ms)
#define GYRO_ZERO_SAVE_DPS   0.2f  // 2.7 2.7.039 only write the saved zero if an axis has moved by more than this (saves flash writes)
static void gyro_zero_save()                                                        // 2.7 2.7.039
{                                                                                   // 2.7
  osHoop_preferences.putBytes("gyro_zero", gyro_bias, sizeof(gyro_bias));          // 2.7
}                                                                                   // 2.7
bool dragon_gyro_dead = false;                                                      // 2.7 no gyro: stop trying (avoids i2c error spam)
bool sensor_found = false;                                                          // 2.7 true if the motion sensor answered at start-up; if not, no sensor code runs (no i2c errors)
bool dragon_use_gyro = true;                                                        // 2.7 switch: true = spin from the gyro, false = speed slider as before; saved as "dragon_gyro"
float aX, aY, aZ, aSqrt, gX, gY, gZ, mDirection, mX, mY, mZ;

static void diag_say(const char *m);                                                 // 2.7 defined further down
// 2.7.046 Connection password, optional. While one is saved ("conn_pass"), every new connection starts // 2.7
// locked: nothing it writes is acted on until it sends *pw=TEXT with the right password. *npw=TEXT sets // 2.7
// a new one and *npw= removes it. Replies go only to the phone that asked: a linked prop acts on what it // 2.7
// is sent, and would save a message starting with 'p' as its Wi-Fi password.         // 2.7
#define PASS_MIN 4                                                                   // 2.7
#define PASS_MAX 16                                                                  // 2.7
#define PASS_CONNS 10                                                                // 2.7 connections remembered; one that doesn't fit stays locked
static char conn_pass[PASS_MAX + 1] = "";                                            // 2.7 "" = no password: everything works as before 2.7.046
static int pass_open[PASS_CONNS] = {-1, -1, -1, -1, -1, -1, -1, -1, -1, -1};         // 2.7 connections that have sent the right one
static void pass_load()                                                              // 2.7 at start-up
{                                                                                    // 2.7
  String p = osHoop_preferences.getString("conn_pass", "");                          // 2.7
  strlcpy(conn_pass, p.c_str(), sizeof(conn_pass));                                  // 2.7
}                                                                                    // 2.7
// 2.7.047 Forgotten password: switch the prop on three times in a row, each time off again within // 2.7
// PASS_START_MS, and the third switch-on removes the password and nothing else. Only a power-on counts, not // 2.7
// a restart by the software, a crash or an update. Nothing is counted or saved while no password is set. // 2.7
#define PASS_STARTS 3                                                                // 2.7
#define PASS_START_MS 5000                                                           // 2.7 on for longer than this: the count goes back to 0
static bool pass_removed = false;                                                    // 2.7 this start removed it: flash green once the LEDs are ready
static void pass_starts_clear()                                                      // 2.7
{                                                                                    // 2.7
  if (osHoop_preferences.getInt("pass_starts", 0)) osHoop_preferences.putInt("pass_starts", 0); // 2.7
}                                                                                    // 2.7
static void pass_starts_timer(void *) { pass_starts_clear(); }                       // 2.7 the prop has stayed on
static void pass_starts_check()                                                      // 2.7 first thing at start-up, before the LEDs light
{                                                                                    // 2.7
  if (conn_pass[0] == 0) return;                                                     // 2.7 no password: start-up as before
  int n = osHoop_preferences.getInt("pass_starts", 0);                               // 2.7
  if (rtc_get_reset_reason(0) == 1)                                                  // 2.7 1 = power-on
  {                                                                                  // 2.7
    n++;                                                                             // 2.7
    if (n >= PASS_STARTS && osHoop_preferences.remove("conn_pass"))                  // 2.7
    {                                                                                // 2.7
      conn_pass[0] = 0;                                                              // 2.7
      pass_removed = true;                                                           // 2.7
      pass_starts_clear();                                                           // 2.7
      Serial.println("Connection password removed: switched on three times");        // 2.7
      return;                                                                        // 2.7
    }                                                                                // 2.7
    osHoop_preferences.putInt("pass_starts", n);                                     // 2.7
  }                                                                                  // 2.7
  if (n == 0) return;                                                                // 2.7
  esp_timer_create_args_t args = {};                                                 // 2.7
  args.callback = pass_starts_timer;                                                 // 2.7
  args.name = "pass_starts";                                                         // 2.7
  esp_timer_handle_t timer = NULL;                                                   // 2.7
  if (esp_timer_create(&args, &timer) != ESP_OK || esp_timer_start_once(timer, PASS_START_MS * 1000ULL) != ESP_OK) // 2.7
    pass_starts_clear();                                                             // 2.7 can't time it: don't count, or ordinary starts would add up
}                                                                                    // 2.7
static void pass_removed_flash()                                                     // 2.7 three green flashes, on the LEDs the battery level uses
{                                                                                    // 2.7
  if (!pass_removed) return;                                                         // 2.7
  for (int f = 0; f < 6; f++)                                                        // 2.7
  {                                                                                  // 2.7
    for (int i = 0; i < number_leds; i++) leds[i] = (f % 2 == 0 && i < 23) ? CRGB(0, 255, 0) : CRGB(0, 0, 0); // 2.7
    FastLED.show();                                                                  // 2.7
    delay(300);                                                                      // 2.7
  }                                                                                  // 2.7
}                                                                                    // 2.7
static void pass_forget(int conn)                                                    // 2.7 this connection is new, or has ended
{                                                                                    // 2.7
  for (int i = 0; i < PASS_CONNS; i++) if (pass_open[i] == conn) pass_open[i] = -1;  // 2.7
}                                                                                    // 2.7
static void pass_unlock(int conn)                                                    // 2.7
{                                                                                    // 2.7
  pass_forget(conn);                                                                 // 2.7
  for (int i = 0; i < PASS_CONNS; i++) if (pass_open[i] == -1) { pass_open[i] = conn; return; } // 2.7
}                                                                                    // 2.7
static bool pass_locked(int conn)                                                    // 2.7
{                                                                                    // 2.7
  if (conn_pass[0] == 0) return false;                                               // 2.7
  for (int i = 0; i < PASS_CONNS; i++) if (pass_open[i] == conn) return false;       // 2.7
  return true;                                                                       // 2.7
}                                                                                    // 2.7
static void pass_say(int conn, const char *m)                                        // 2.7 to that phone only
{                                                                                    // 2.7
  if (conn >= 0) pTxCharacteristic.notify((uint16_t)conn, (const uint8_t *)m, strlen(m)); // 2.7
}                                                                                    // 2.7
static void pass_say_set(int conn) { pass_say(conn, conn_pass[0] ? "pass set 1" : "pass set 0"); } // 2.7
// Sees every message from a phone first. true = dealt with here, or refused.         // 2.7
static bool pass_gate(int conn, const uint8_t *d, size_t len, bool uploading)        // 2.7
{                                                                                    // 2.7
  bool locked = pass_locked(conn);                                                   // 2.7
  if (!locked && uploading) return false;                                            // 2.7 part of a picture or sequence, whatever it looks like
  if (len >= 4 && !memcmp(d, "*pw=", 4))                                             // 2.7
  {                                                                                  // 2.7
    if (locked && (len - 4 != strlen(conn_pass) || memcmp(d + 4, conn_pass, len - 4))) pass_say(conn, "pass wrong"); // 2.7
    else { if (locked) pass_unlock(conn); pass_say(conn, "pass ok"); }               // 2.7
    return true;                                                                     // 2.7
  }                                                                                  // 2.7
  if (locked) { pass_say(conn, "pass needed"); return true; }                        // 2.7
  if (len < 5 || memcmp(d, "*npw=", 5)) return false;                                // 2.7 an ordinary message
  size_t n = len - 5;                                                                // 2.7
  bool good = n == 0 || (n >= PASS_MIN && n <= PASS_MAX);                            // 2.7
  for (size_t i = 0; i < n; i++) if (d[5 + i] < 0x20 || d[5 + i] > 0x7E) good = false; // 2.7
  if (!good) { pass_say(conn, "pass err"); return true; }                            // 2.7
  char p[PASS_MAX + 1];                                                              // 2.7
  memcpy(p, d + 5, n); p[n] = 0;                                                     // 2.7
  bool saved = true;                                                                 // 2.7
  if (n) saved = osHoop_preferences.putString("conn_pass", p) == n;                  // 2.7
  else if (conn_pass[0]) saved = osHoop_preferences.remove("conn_pass");             // 2.7
  if (!saved) { pass_say(conn, "pass err"); return true; }                           // 2.7 not written: keep the one there was
  memcpy(conn_pass, p, n + 1);                                                       // 2.7
  pass_starts_clear();                                                               // 2.7 2.7.047 a new password starts from 0
  for (int i = 0; i < PASS_CONNS; i++) pass_open[i] = -1;                            // 2.7 any other phone needs the new one
  pass_unlock(conn);                                                                 // 2.7
  pass_say_set(conn);                                                                // 2.7
  return true;                                                                       // 2.7
}                                                                                    // 2.7
// 2.7.045 Standby (the rest rainbow) settings, from the app: *drest=ON,SECS,SENS. Saved as "dragon_rest". // 2.7
static volatile int rest_play = 1;                                                   // 2.7 1 = standby plays, 0 = never
static volatile int rest_secs = DRAGON_REST_MS / 1000;                               // 2.7 still for this many seconds first, 1 to 60
static volatile int rest_sens = 5;                                                   // 2.7 1 to 9: higher = a smaller movement ends it; 5 = DRAGON_REST_GYRO_DPS and DRAGON_REST_ACCEL_G
#define REST_ACCEL_MIN_G 0.08f                                                       // 2.7 never less than this, or the sensor's own noise would count as moving
static void rest_say()                                                               // 2.7 "rest 1,5,5": the app looks for exactly this text
{                                                                                    // 2.7
  char m[24];                                                                        // 2.7
  snprintf(m, sizeof(m), "rest %d,%d,%d", (int)rest_play, (int)rest_secs, (int)rest_sens); // 2.7
  diag_say(m);                                                                  // 2.7
}                                                                                    // 2.7
static void rest_load()                                                              // 2.7 at start-up; as before 2.7.045 if never saved
{                                                                                    // 2.7
  int v = osHoop_preferences.getInt("dragon_rest", -1);                              // 2.7 on * 10000 + seconds * 100 + sensitivity
  if (v < 0) return;                                                                 // 2.7
  rest_play = v / 10000 ? 1 : 0; rest_secs = constrain(v / 100 % 100, 1, 60); rest_sens = constrain(v % 100, 1, 9); // 2.7
}                                                                                    // 2.7
// 2.7.051 Dragon size, from the app's Prop settings: *dsize=UNLIT,FULL in tenths of a mm. UNLIT is across // 2.7
// the centre with no LEDs (inner edge of LED 0 to the one opposite), FULL is across the outer edges of the // 2.7
// last LEDs. Saved as "dragon_size", used from the next start-up. Never set: DRAGON_HUB_GAP, as before. // 2.7
#define DSIZE_UNLIT 372                                                              // 2.7 the 30-LED staff
#define DSIZE_FULL  4500                                                             // 2.7
float dragon_hub_gap = DRAGON_HUB_GAP;                                               // 2.7 also read by Bitmap.cpp
static volatile int dsize_unlit = DSIZE_UNLIT, dsize_full = DSIZE_FULL;              // 2.7 saved values, reported by j?
static bool dsize_ok(int unlit, int full) { return unlit >= 0 && unlit <= 3000 && full >= 500 && full <= 20000 && unlit < full; } // 2.7
static float dsize_gap(int unlit, int full, int n)                                   // 2.7 staff centre to the middle of LED 0, in LED spacings
{                                                                                    // 2.7
  float spacing = (full - unlit) / 2.0f / (n - 1 + 2 * DRAGON_LED_HALF);             // 2.7 tenths of a mm from one LED to the next
  return unlit / 2.0f / spacing + DRAGON_LED_HALF;                                   // 2.7
}                                                                                    // 2.7
static void dsize_say()                                                              // 2.7 "size 372,4500": the app looks for exactly this text
{                                                                                    // 2.7
  char m[24];                                                                        // 2.7
  snprintf(m, sizeof(m), "size %d,%d", (int)dsize_unlit, (int)dsize_full);           // 2.7
  diag_say(m);                                                                       // 2.7
}                                                                                    // 2.7
static void dsize_load()                                                             // 2.7 at start-up, once number_leds is known
{                                                                                    // 2.7
  int v = osHoop_preferences.getInt("dragon_size", -1);                              // 2.7 unlit * 100000 + full
  if (v < 0 || number_leds < 1 || !dsize_ok(v / 100000, v % 100000)) return;         // 2.7
  dsize_unlit = v / 100000; dsize_full = v % 100000;                                 // 2.7
  dragon_hub_gap = dsize_gap(dsize_unlit, dsize_full, number_leds);                  // 2.7
}                                                                                    // 2.7
static void dsize_command(const char *a)                                             // 2.7 the text after "*dsize="
{                                                                                    // 2.7
  int unlit = 0, full = 0, end = 0;                                                  // 2.7
  if (sscanf(a, "%d,%d%n", &unlit, &full, &end) != 2 || a[end] != 0 || !dsize_ok(unlit, full)) { diag_say("size err"); return; } // 2.7 nothing changed
  osHoop_preferences.putInt("dragon_size", unlit * 100000 + full);                   // 2.7 used from the next start-up; the app restarts the prop
  dsize_unlit = unlit; dsize_full = full;                                            // 2.7
  dsize_say();                                                                       // 2.7
}                                                                                    // 2.7
static void rest_command(const char *a)                                              // 2.7 the text after "*drest="
{                                                                                    // 2.7
  int on = 0, secs = 0, sens = 0, end = 0;                                           // 2.7
  if (prop_type != "d") { diag_say("rest: dragon only"); return; }              // 2.7
  if (sscanf(a, "%d,%d,%d%n", &on, &secs, &sens, &end) != 3 || a[end] != 0 || on < 0 || on > 1 || secs < 1 || secs > 60 || sens < 1 || sens > 9) // 2.7
  { diag_say("rest err"); return; }                                             // 2.7 nothing changed
  if (on != rest_play || secs != rest_secs || sens != rest_sens) osHoop_preferences.putInt("dragon_rest", on * 10000 + secs * 100 + sens); // 2.7 kept for the next start-up
  rest_play = on; rest_secs = secs; rest_sens = sens;                                // 2.7 used at once by dragon_rest_tick()
  rest_say();                                                                        // 2.7
}                                                                                    // 2.7
#ifdef SENSOR_DIAG                                                                  // 2.7
// Start-up check of the motion sensor on SDA MPU9250_SDA_PIN / SCL MPU9250_SCL_PIN. // 2.7
// Looks for a device at the usual sensor addresses, reads the chip ID and prints   // 2.7
// 5 readings. Lying still, the accel total should be about 1.00 g and the gyro    // 2.7
// close to 0 deg/s. Addresses with nothing there may print an i2c error line.     // 2.7
static void sensor_diag()                                                           // 2.7
{                                                                                   // 2.7
  Serial.println("Sensor diag: ======== motion sensor check ========");           // 2.7
  Serial.printf("Sensor diag: I2C on SDA GPIO %d, SCL GPIO %d\n", MPU9250_SDA_PIN, MPU9250_SCL_PIN); // 2.7
  struct { uint8_t a; const char *what; } probe[] = {                              // 2.7
    {0x68, "MPU-9250 / MPU-6050 / MPU-6500 / ICM / BMI160 family"}, {0x69, "same family, AD0 pin high"}, // 2.7
    {0x0C, "MPU-9250 compass (AK8963)"}, {0x6A, "LSM6DS3 / LSM6DSO"}, {0x6B, "LSM6DS3 or L3GD20 gyro"}, // 2.7
    {0x19, "LSM303 accel / LIS3DH"}, {0x1E, "LSM303 compass"}, {0x53, "ADXL345"} }; // 2.7
  int found = 0;                                                                    // 2.7
  for (auto &p : probe) {                                                           // 2.7
    Wire.beginTransmission(p.a);                                                    // 2.7
    if (Wire.endTransmission() == 0) { Serial.printf("Sensor diag: found 0x%02X - %s\n", p.a, p.what); found++; } // 2.7
  }                                                                                 // 2.7
  if (found == 0) {                                                                 // 2.7
    Serial.println("Sensor diag: RESULT NOTHING FOUND - check 3.3V, GND, and SDA/SCL not swapped"); // 2.7
    Serial.println("Sensor diag: ==========================================");      // 2.7
    return;                                                                         // 2.7
  }                                                                                 // 2.7
  uint8_t id = 0;                                                                   // 2.7
  if (mySensor.readId(&id) == 0)                                                    // 2.7
    Serial.printf("Sensor diag: chip ID 0x%02X %s\n", id,                           // 2.7
                  id == 0x71 ? "(MPU-9250, supported)" : id == 0x73 ? "(MPU-9255, should work)" : // 2.7
                  id == 0x70 ? "(MPU-6500: accel and gyro, no compass)" : id == 0x68 ? "(MPU-6050 or similar: accel and gyro, no compass)" : // 2.7
                  "(not an MPU-9250: readings may be wrong)");                     // 2.7
  else                                                                              // 2.7
    Serial.println("Sensor diag: could not read the chip ID at 0x68");              // 2.7
  int good = 0;                                                                     // 2.7
  float gsum[3] = {0, 0, 0};                                                        // 2.7
  for (int i = 0; i < 5; i++) {                                                     // 2.7
    if (mySensor.accelUpdate() == 0 && mySensor.gyroUpdate() == 0) {                // 2.7
      gsum[0] += mySensor.gyroX(); gsum[1] += mySensor.gyroY(); gsum[2] += mySensor.gyroZ(); // 2.7
      Serial.printf("Sensor diag: accel x %6.2f y %6.2f z %6.2f g (total %.2f)  gyro x %7.1f y %7.1f z %7.1f deg/s\n", // 2.7
                    mySensor.accelX(), mySensor.accelY(), mySensor.accelZ(), mySensor.accelSqrt(), // 2.7
                    mySensor.gyroX(), mySensor.gyroY(), mySensor.gyroZ());          // 2.7
      good++;                                                                       // 2.7
    } else Serial.println("Sensor diag: reading failed");                           // 2.7
    delay(100);                                                                     // 2.7
  }                                                                                 // 2.7
  if (good > 0 && gyro_zero_from_saved)                                             // 2.7 2.7.039 saved zero in use: only print what was read (the staff may be moving)
    Serial.printf("Sensor diag: gyro now x %.1f y %.1f z %.1f deg/s (saved zero kept)\n", gsum[0] / good, gsum[1] / good, gsum[2] / good); // 2.7
  else if (good > 0) {                                                              // 2.7 still at start-up: this is the gyro's zero (2.7.039: only when none was saved)
    for (int k = 0; k < 3; k++) gyro_bias[k] = gsum[k] / good;                      // 2.7
    Serial.printf("Sensor diag: gyro zero x %.1f y %.1f z %.1f deg/s (taken off the Bluetooth readings)\n", gyro_bias[0], gyro_bias[1], gyro_bias[2]); // 2.7
  }                                                                                 // 2.7
  if (mySensor.magUpdate() == 0)                                                    // 2.7
    Serial.printf("Sensor diag: compass x %.1f y %.1f z %.1f\n", mySensor.magX(), mySensor.magY(), mySensor.magZ()); // 2.7
  else                                                                              // 2.7
    Serial.println("Sensor diag: compass not answering (normal if the chip has none)"); // 2.7
  Serial.printf("Sensor diag: RESULT %s\n", good == 5 ? "READINGS OK - still: total about 1.00 g, gyro near 0; spin it and the gyro should change" // 2.7
                                                      : good > 0 ? "SOME READINGS FAILED - loose wire?" : "NO READINGS - wrong chip or wiring"); // 2.7
  Serial.println("Sensor diag: ==========================================");        // 2.7
}                                                                                   // 2.7
#endif                                                                              // 2.7
#ifdef SENSOR_DIAG                                                                  // 2.7
// Gyro readings over Bluetooth, for testing while spinning (no USB lead).         // 2.7
// Connect with a Bluetooth terminal app (e.g. nRF Connect: turn on notifications  // 2.7
// on the prop's TX characteristic). Every half second it sends, in deg/s with the // 2.7
// start-up zero taken off:                                                         // 2.7
//   "G    x    y     z"  gyro now                                                   // 2.7
//   "P    x    y     z"  biggest reading on each axis since start / "jr"            // 2.7
//   "T 3.00 t/s z"       turns a second on the busiest axis now (max 5.5: 2000/360) // 2.7
//   "A  x.x  y.y  z.z"   accelerometer in g                                         // 2.7
// Commands (write as text): j0 stop, j1 start, jr reset the peaks, jz re-zero     // 2.7
// jg dragon spin from the gyro, js from the speed slider (both saved), j? which.   // 2.7
// (hold it still first). Each message is 20 characters or less.                    // 2.7
// 2.7.032 These lines are sent by the loop that draws the LEDs. The Bluetooth queue has no // 2.7
// time limit, so if it ever fills (the prop busy answering the app) the LEDs stop for good. // 2.7
// So: off until the diagnostics screen asks (j1), and none while a message is being handled. // 2.7
bool gyro_ble_on = false;                                                           // 2.7 2.7.032 was true: they started as soon as a phone connected
static bool image_ble_on = true;                                                    // 2.7 2.7.032 the once-per-picture lines ("img ..."): as before
static volatile bool ble_answering = false;                                         // 2.7 2.7.032 true while a message from the app is being handled
float gyro_peak[3] = {0, 0, 0};                                                     // 2.7
uint32_t gyro_sample_ms = 0, gyro_send_ms = 0;                                      // 2.7
static void gyro_ble_send(const char *m)                                            // 2.7
{                                                                                   // 2.7
  pTxCharacteristic.setValue(String(m));                                            // 2.7
  pTxCharacteristic.notify();                                                       // 2.7
}                                                                                   // 2.7
static void gyro_ble_tick()                                                         // 2.7 called often; does work at most every 20 ms
{                                                                                   // 2.7
  if (sensor_type != 'm' || !gyro_ble_on || !sensor_found) return;                 // 2.7 no sensor: nothing to read
  uint32_t now = millis();                                                          // 2.7
  if (now - gyro_sample_ms < 20) return;                                            // 2.7 50 samples a second for the peaks
  gyro_sample_ms = now;                                                             // 2.7
  if (mySensor.gyroUpdate() != 0) return;                                           // 2.7
  float g[3] = { mySensor.gyroX() - gyro_bias[0], mySensor.gyroY() - gyro_bias[1], mySensor.gyroZ() - gyro_bias[2] }; // 2.7
  for (int k = 0; k < 3; k++) if (fabsf(g[k]) > fabsf(gyro_peak[k])) gyro_peak[k] = g[k]; // 2.7
  if (!deviceConnected || ble_answering || now - gyro_send_ms < 500) return;                        // 2.7 send twice a second
  gyro_send_ms = now;                                                               // 2.7
  char m[24];                                                                       // 2.7
  snprintf(m, sizeof(m), "G%5d%5d%6d", (int)g[0], (int)g[1], (int)g[2]);            // 2.7
  gyro_ble_send(m);                                                                 // 2.7
  snprintf(m, sizeof(m), "P%5d%5d%6d", (int)gyro_peak[0], (int)gyro_peak[1], (int)gyro_peak[2]); // 2.7
  gyro_ble_send(m);                                                                 // 2.7
  int a = 0;                                                                        // 2.7 busiest axis now
  for (int k = 1; k < 3; k++) if (fabsf(g[k]) > fabsf(g[a])) a = k;                // 2.7
  snprintf(m, sizeof(m), "T%5.2f t/s %c", fabsf(g[a]) / 360.0f, "xyz"[a]);          // 2.7
  gyro_ble_send(m);                                                                 // 2.7
  if (mySensor.accelUpdate() == 0) {                                                // 2.7
    snprintf(m, sizeof(m), "A%5.1f%5.1f%5.1f", mySensor.accelX(), mySensor.accelY(), mySensor.accelZ()); // 2.7
    gyro_ble_send(m);                                                               // 2.7
  }                                                                                 // 2.7
}                                                                                   // 2.7
static void dragon_up_say();                                                         // 2.7 2.7.017 defined further down, with *dup
static void gyro_ble_command(char c)                                                // 2.7 'j' commands
{                                                                                   // 2.7
  if (c == 'g' || c == 's') {                                                      // 2.7 jg: dragon spin from the gyro, js: from the speed slider (saved)
    dragon_use_gyro = (c == 'g');                                                   // 2.7
    osHoop_preferences.putBool("dragon_gyro", dragon_use_gyro);                    // 2.7 read again at start-up
    gyro_ble_send(dragon_use_gyro ? "using gyro" : "using slider");                 // 2.7
    Serial.println(dragon_use_gyro ? "Dragon: spin from the gyro (saved)" : "Dragon: spin from the speed slider (saved)"); // 2.7
  }                                                                                 // 2.7
  else if (c == '?') {                                                              // 2.7 j? (sent when the diagnostics screen opens)
    char m[40];                                                                     // 2.7 the lines sent are 20 characters at most
    snprintf(m, sizeof(m), "version %d.%d.%03d", versionMain, versionDot, versionBuild); // 2.7 first: the firmware version and build number
    gyro_ble_send(m);                                                               // 2.7
    snprintf(m, sizeof(m), "type %s, %d LEDs", prop_type.c_str(), number_leds);     // 2.7 prop type and LED count as at start-up
    gyro_ble_send(m);                                                               // 2.7
    if (prop_type == "d" || prop_type == "f") snprintf(m, sizeof(m), dragon_swap23 ? "pins: 2-3 swapped" : (dragon_spokes == 4 ? "pins: 4 spokes" : "pins: 3 spokes")); // 2.7 2.7.011: says if *dpins has swapped them
    else snprintf(m, sizeof(m), "pins%d data%d clk%d", led_pins, led_data_pin, led_clock_pin); // 2.7 which pins the strip is on
    gyro_ble_send(m);                                                               // 2.7
    if (prop_type == "d" && osHoop_preferences.getBool("dragon_swap24", false)) gyro_ble_send(dragon_spokes == 4 ? "pins: 2-4 swapped" : "2-4 swap (4 spk)"); // 2.7 2.7.038 *dpins4 saved (with 3 spokes it waits for 4-spoke mode)
    if (prop_type == "1") gyro_ble_send(led_poi128 ? "fast driver on" : "fast driver off");  // 2.7
    gyro_ble_send(dragon_use_gyro ? (dragon_gyro_dead ? "gyro on, no reply" : "using gyro") : "using slider"); // 2.7 was the only reply: which spin source
    if (prop_type == "d") dragon_up_say();                                           // 2.7 2.7.017 also for the app's About prop page
    if (prop_type == "d") rest_say();                                                // 2.7 2.7.045 standby settings, for the app
    pass_say_set(rx_conn);                                                           // 2.7 2.7.046 is there a connection password? every prop type
    dsize_say();                                                                     // 2.7 2.7.051 every prop type, as the spokes
    gyro_ble_send(dragon_spokes_saved == 4 ? "spokes 4" : "spokes 3");               // 2.7 2.7.037 every prop type: the app looks for exactly this text
  }                                                                                 // 2.7
  else if (c == '0') gyro_ble_on = image_ble_on = false;                                           // 2.7 was: if (c == '0')
  else if (c == '1') gyro_ble_on = image_ble_on = true;                                            // 2.7
  else if (c == 'r') { for (int k = 0; k < 3; k++) gyro_peak[k] = 0; gyro_ble_send("peaks reset"); } // 2.7
  else if (c == 'z' && !sensor_found) gyro_ble_send("no sensor");                  // 2.7
  else if (c == 'z') {                                                              // 2.7 new zero: average of 25 readings over half a second
    float s[3] = {0, 0, 0}; int n = 0;                                              // 2.7
    for (int i = 0; i < 25; i++) {                                                  // 2.7
      if (mySensor.gyroUpdate() == 0) { s[0] += mySensor.gyroX(); s[1] += mySensor.gyroY(); s[2] += mySensor.gyroZ(); n++; } // 2.7
      delay(20);                                                                    // 2.7
    }                                                                               // 2.7
    if (n > 0) { for (int k = 0; k < 3; k++) { gyro_bias[k] = s[k] / n; gyro_peak[k] = 0; } gyro_ble_send("zeroed"); } // 2.7
    else gyro_ble_send("zero failed");                                              // 2.7
  }                                                                                 // 2.7
}                                                                                   // 2.7
#endif                                                                              // 2.7
// Dragon spin from the gyro. gyro_zero() measures the gyro's still reading at      // 2.7
// start-up (keep the staff still while it powers on). dragon_gyro_tick() reads the  // 2.7
// spin axis every DRAGON_GYRO_MS and hands the turns a second to the dragon        // 2.7
// drawing (Bitmap.cpp), so the image stays still whatever the speed or direction.  // 2.7
// If the gyro stops answering, the dragon goes back to the speed slider.            // 2.7
uint32_t dragon_gyro_ms = 0, dragon_gyro_good_ms = 0;                               // 2.7
static float dragon_up_trim = 1;                                                     // 2.7 2.7.016 the gyro's speed error (a few percent), learned from gravity while spinning
static volatile int dragon_spin_axis = DRAGON_GYRO_AXIS;                             // 2.7 2.7.014 gyro axis the dragon spins about: 0 x, 1 y, 2 z; chosen by *dx / *dy / *dz, saved as "dragon_axis"
static float gyro_axis_now()                                                         // 2.7 2.7.014 the chosen axis, zero taken off
{                                                                                    // 2.7
  int a = dragon_spin_axis;                                                          // 2.7 read once: a command can change it at any time
  return a == 0 ? mySensor.gyroX() - gyro_bias[0] : a == 1 ? mySensor.gyroY() - gyro_bias[1] : mySensor.gyroZ() - gyro_bias[2]; // 2.7
}                                                                                    // 2.7
static void gyro_zero()                                                             // 2.7 average of 50 readings (a quarter of a second)
{                                                                                   // 2.7
  if (osHoop_preferences.getBytesLength("gyro_zero") == sizeof(gyro_bias))          // 2.7 2.7.039 a zero was saved: use it, no need to keep still
  {                                                                                 // 2.7
    int ok = 0;                                                                     // 2.7
    for (int i = 0; i < 3 && ok == 0; i++) { if (mySensor.gyroUpdate() == 0) ok++; else delay(5); } // 2.7 is the gyro answering? (as below, up to 3 tries)
    if (ok == 0) {                                                                  // 2.7
      dragon_gyro_dead = true;                                                      // 2.7
      Serial.println("Dragon gyro: no readings, using the speed slider");           // 2.7
      return;                                                                       // 2.7
    }                                                                               // 2.7
    osHoop_preferences.getBytes("gyro_zero", gyro_bias, sizeof(gyro_bias));         // 2.7
    gyro_zero_from_saved = true;                                                    // 2.7
    Serial.printf("Dragon gyro: saved zero x %.1f y %.1f z %.1f deg/s, spin axis %c\n", gyro_bias[0], gyro_bias[1], gyro_bias[2], "xyz"[dragon_spin_axis]); // 2.7
    return;                                                                         // 2.7
  }                                                                                 // 2.7
  float s[3] = {0, 0, 0}; int n = 0;                                                // 2.7
  for (int i = 0; i < 50; i++) {                                                    // 2.7
    if (mySensor.gyroUpdate() == 0) { s[0] += mySensor.gyroX(); s[1] += mySensor.gyroY(); s[2] += mySensor.gyroZ(); n++; } // 2.7
    else if (i >= 2 && n == 0) break;                                               // 2.7 nothing answering
    delay(5);                                                                       // 2.7
  }                                                                                 // 2.7
  if (n > 0) {                                                                      // 2.7
    for (int k = 0; k < 3; k++) gyro_bias[k] = s[k] / n;                            // 2.7
    gyro_zero_save();                                                               // 2.7 2.7.039 first time: keep it for the next start-ups
    Serial.printf("Dragon gyro: zero x %.1f y %.1f z %.1f deg/s, spin axis %c (saved)\n", gyro_bias[0], gyro_bias[1], gyro_bias[2], "xyz"[dragon_spin_axis]); // 2.7
  } else {                                                                          // 2.7
    dragon_gyro_dead = true;                                                        // 2.7
    Serial.println("Dragon gyro: no readings, using the speed slider");             // 2.7
  }                                                                                 // 2.7
}                                                                                   // 2.7
// 2.7.056 Live Motion: the staff's angle for the app's 3D page. "*live=1" starts it, "*live=0" stops it. // 2.7
// Dragon only, off until asked for, and it ends when that phone disconnects or a Wi-Fi update starts.  // 2.7
// About 25 times a second: "Q", then w x y z of the angle (4 hex digits each, value x 32767, two's       // 2.7
// complement), then the turning speed in deg/s (3 hex digits). The angle takes a direction on the sensor // 2.7
// to the same direction in the room, z up. Which way it faces starts anywhere and drifts slowly.         // 2.7
#define LIVE_READ_US 8000      // 2.7 reads the gyro itself only if nothing else has for this long
#define LIVE_SEND_MS 40        // 2.7
static volatile bool live_on = false, live_task_on = false, live_fresh = false;     // 2.7
static volatile int live_conn = -1;                                                 // 2.7 the phone that asked
static portMUX_TYPE live_mux = portMUX_INITIALIZER_UNLOCKED;                        // 2.7
static float live_q[4] = {1, 0, 0, 0}, live_dps = 0;                                // 2.7 w x y z, only changed by the playing loop
static float live_out[5];                                                           // 2.7 copy for the sending task
static float live_w[3];                                                             // 2.7 last gyro reading, rad/s
static uint32_t live_gyro_us = 0, live_accel_us = 0;                                // 2.7
static volatile bool live_start = true;                                             // 2.7 the next accelerometer reading sets the tilt
static void live_mul(const float *a, const float *b, float *r)                      // 2.7 r = a * b, made exactly 1 long
{                                                                                   // 2.7
  float q[4] = { a[0]*b[0] - a[1]*b[1] - a[2]*b[2] - a[3]*b[3], a[0]*b[1] + a[1]*b[0] + a[2]*b[3] - a[3]*b[2], // 2.7
                 a[0]*b[2] - a[1]*b[3] + a[2]*b[0] + a[3]*b[1], a[0]*b[3] + a[1]*b[2] - a[2]*b[1] + a[3]*b[0] }; // 2.7
  float n = sqrtf(q[0]*q[0] + q[1]*q[1] + q[2]*q[2] + q[3]*q[3]);                   // 2.7
  if (!(n > 0.5f)) return;                                                          // 2.7
  for (int k = 0; k < 4; k++) r[k] = q[k] / n;                                      // 2.7
}                                                                                   // 2.7
static void live_turn(float x, float y, float z, float *r)                          // 2.7 a turn of |x y z| radians about x y z
{                                                                                   // 2.7
  float a = sqrtf(x*x + y*y + z*z), s = a > 1e-6f ? sinf(a / 2) / a : 0.5f;         // 2.7
  r[0] = cosf(a / 2); r[1] = x * s; r[2] = y * s; r[3] = z * s;                     // 2.7
}                                                                                   // 2.7
static void live_gyro()                                                             // 2.7 straight after a good gyroUpdate()
{                                                                                   // 2.7
  if (!live_on) return;                                                             // 2.7
  uint32_t t = micros(), dt = t - live_gyro_us;                                     // 2.7
  live_gyro_us = t;                                                                 // 2.7
  float d[3] = { gyro_bias[0] - mySensor.gyroX(), gyro_bias[1] - mySensor.gyroY(), gyro_bias[2] - mySensor.gyroZ() }, w[3]; // 2.7 the library gives every reading with its sign reversed
  live_dps = sqrtf(d[0]*d[0] + d[1]*d[1] + d[2]*d[2]);                              // 2.7
  for (int k = 0; k < 3; k++) w[k] = d[k] * (float)PI / 180.0f;                     // 2.7
  if (!live_start && dt < 500000)                                                   // 2.7
  {                                                                                 // 2.7
    float s = dt / 2000000.0f, q[4];                                                // 2.7 the average of this reading and the last, for the time between them
    live_turn((w[0] + live_w[0]) * s, (w[1] + live_w[1]) * s, (w[2] + live_w[2]) * s, q); // 2.7
    live_mul(live_q, q, live_q);                                                    // 2.7
  }                                                                                 // 2.7
  else live_start = true;                                                           // 2.7 a long gap: set the tilt again
  for (int k = 0; k < 3; k++) live_w[k] = w[k];                                     // 2.7
  if (live_start) return;                                                           // 2.7
  portENTER_CRITICAL(&live_mux);                                                    // 2.7
  for (int k = 0; k < 4; k++) live_out[k] = live_q[k];                              // 2.7
  live_out[4] = live_dps;                                                           // 2.7
  live_fresh = true;                                                                // 2.7
  portEXIT_CRITICAL(&live_mux);                                                     // 2.7
}                                                                                   // 2.7
static void live_accel()                                                            // 2.7 straight after a good accelUpdate(): keeps the tilt right
{                                                                                   // 2.7
  if (!live_on) return;                                                             // 2.7
  uint32_t t = micros(); float dt = (t - live_accel_us) / 1000000.0f;               // 2.7
  live_accel_us = t;                                                                // 2.7
  float a[3] = { -mySensor.accelX(), -mySensor.accelY(), -mySensor.accelZ() };      // 2.7 signs put right, as above
  float g = sqrtf(a[0]*a[0] + a[1]*a[1] + a[2]*a[2]);                               // 2.7
  if (g < 0.1f || (!live_start && (g < 0.9f || g > 1.1f))) return;                  // 2.7 being swung or thrown: that isn't gravity
  float x = a[0] / g, y = a[1] / g, z = a[2] / g, q[4];                             // 2.7 up, as the sensor feels it
  if (live_start)                                                                   // 2.7
  {                                                                                 // 2.7
    if (z > -0.999f) { q[0] = 1 + z; q[1] = y; q[2] = -x; q[3] = 0; }               // 2.7 the shortest turn that takes up to z
    else { q[0] = 0; q[1] = 1; q[2] = 0; q[3] = 0; }                                // 2.7 upside down
    const float none[4] = {1, 0, 0, 0};                                             // 2.7
    float n = sqrtf(q[0]*q[0] + q[1]*q[1] + q[2]*q[2]);                             // 2.7
    for (int k = 0; k < 3; k++) q[k] /= n;                                          // 2.7
    live_mul(q, none, live_q);                                                      // 2.7
    live_gyro_us = t; live_w[0] = live_w[1] = live_w[2] = 0;                        // 2.7
    live_start = false;                                                             // 2.7
    return;                                                                         // 2.7
  }                                                                                 // 2.7
  const float *p = live_q;                                                          // 2.7 the same direction in the room: should be 0 0 1
  float rx = (1 - 2*(p[2]*p[2] + p[3]*p[3])) * x + 2*(p[1]*p[2] - p[0]*p[3]) * y + 2*(p[1]*p[3] + p[0]*p[2]) * z; // 2.7
  float ry = 2*(p[1]*p[2] + p[0]*p[3]) * x + (1 - 2*(p[1]*p[1] + p[3]*p[3])) * y + 2*(p[2]*p[3] - p[0]*p[1]) * z; // 2.7
  float part = fminf(dt, 0.1f) / (live_dps < 10 ? 0.5f : 2.0f);                     // 2.7 slowly, and slower still while it moves
  live_turn(ry * part, -rx * part, 0, q);                                           // 2.7 towards z
  live_mul(q, live_q, live_q);                                                      // 2.7
}                                                                                   // 2.7
static void live_tick()                                                             // 2.7 called often; only reads what the picture code hasn't just read
{                                                                                   // 2.7
  if (!live_on) return;                                                             // 2.7
  uint32_t t = micros();                                                            // 2.7
  static uint32_t tried = 0;                                                        // 2.7
  if (t - tried < LIVE_READ_US) return;                                             // 2.7
  bool gyro = t - live_gyro_us >= LIVE_READ_US, accel = live_start || t - live_accel_us >= 5 * LIVE_READ_US; // 2.7
  if (!gyro && !accel) return;                                                      // 2.7
  tried = t;                                                                        // 2.7
  if (accel && mySensor.accelUpdate() == 0) live_accel();                           // 2.7
  if (gyro && mySensor.gyroUpdate() == 0) live_gyro();                              // 2.7
}                                                                                   // 2.7
static void live_idle(uint32_t ms)                                                  // 2.7 nothing is playing: a wait that keeps reading, ended early by a command
{                                                                                   // 2.7
  char was = command, was_seq = sequence_player_command;                            // 2.7
  for (uint32_t t = millis(); live_on && millis() - t < ms && command == was && sequence_player_command == was_seq; ) { live_tick(); delay(2); } // 2.7
}                                                                                   // 2.7
static void live_task(void *)                                                       // 2.7 sends, so that a busy Bluetooth queue can't hold the LEDs up
{                                                                                   // 2.7
 again:;                                                                            // 2.7
  while (live_on)                                                                   // 2.7
  {                                                                                 // 2.7
    delay(LIVE_SEND_MS);                                                            // 2.7
    int conn = live_conn;                                                           // 2.7
    if (!live_fresh || conn < 0 || ble_answering || pass_locked(conn) || incoming_pattern || incoming_sequence) continue; // 2.7
    float v[5];                                                                     // 2.7
    portENTER_CRITICAL(&live_mux);                                                  // 2.7
    for (int k = 0; k < 5; k++) v[k] = live_out[k];                                 // 2.7
    live_fresh = false;                                                             // 2.7
    portEXIT_CRITICAL(&live_mux);                                                   // 2.7
    char m[24];                                                                     // 2.7
    snprintf(m, sizeof(m), "Q%04X%04X%04X%04X%03X", (unsigned)(uint16_t)(int16_t)lroundf(v[0] * 32767), (unsigned)(uint16_t)(int16_t)lroundf(v[1] * 32767), // 2.7
             (unsigned)(uint16_t)(int16_t)lroundf(v[2] * 32767), (unsigned)(uint16_t)(int16_t)lroundf(v[3] * 32767), (unsigned)fminf(v[4], 4095)); // 2.7
    if (live_on) pass_say(conn, m);                                                 // 2.7
  }                                                                                 // 2.7
  live_task_on = false;                                                             // 2.7
  if (live_on) { live_task_on = true; goto again; }                                 // 2.7 started again just as this was ending
  vTaskDelete(NULL);                                                                // 2.7
}                                                                                   // 2.7
static void live_forget(int conn) { if (conn == live_conn) { live_on = false; live_conn = -1; } } // 2.7 that phone has gone
static void live_command(const char *a, int conn)                                   // 2.7 the text after "*live="
{                                                                                   // 2.7
  if (strcmp(a, "1")) { live_on = false; live_conn = -1; pass_say(conn, "live off"); return; } // 2.7
  if (prop_type != "d") { pass_say(conn, "live dragon only"); return; }             // 2.7
  if (sensor_type != 'm' || !sensor_found || dragon_gyro_dead) { pass_say(conn, "live no sensor"); return; } // 2.7
  live_conn = conn;                                                                 // 2.7
  live_fresh = false;                                                               // 2.7
  if (!live_on) live_start = true;                                                  // 2.7
  live_on = true;                                                                   // 2.7
  if (!live_task_on)                                                                // 2.7
  {                                                                                 // 2.7
    live_task_on = true;                                                            // 2.7
    if (xTaskCreatePinnedToCore(live_task, "live", 3072, NULL, 1, NULL, 0) != pdPASS) { live_task_on = live_on = false; pass_say(conn, "live no memory"); return; } // 2.7
  }                                                                                 // 2.7
  char m[12] = "live on ?";                                                         // 2.7
  m[8] = "xyz"[dragon_spin_axis];                                                   // 2.7
  pass_say(conn, m);                                                                // 2.7
}                                                                                   // 2.7
static void dragon_gyro_tick()                                                      // 2.7 called often; reads at most every DRAGON_GYRO_MS
{                                                                                   // 2.7
  live_tick();                                                                      // 2.7 2.7.056
  if (!currentBitmap.dragon || sensor_type != 'm' || dragon_gyro_dead || !dragon_use_gyro) { dragon_gyro_ok = false; return; } // 2.7 switched off: speed slider
  uint32_t now = millis();                                                          // 2.7
  if (now - dragon_gyro_ms < DRAGON_GYRO_MS) return;                                // 2.7
  dragon_gyro_ms = now;                                                             // 2.7
  if (mySensor.gyroUpdate() == 0) {                                                 // 2.7
    dragon_gyro_rps = DRAGON_GYRO_SIGN * gyro_axis_now() / 360.0f * (dragon_up_set ? dragon_up_trim : 1.0f); // 2.7 2.7.016 speed error learned from gravity; 2.7.013 zero already taken off; deg/s -> turns/s
    dragon_gyro_ok = true;                                                          // 2.7
    dragon_gyro_good_ms = now;                                                      // 2.7
    live_gyro();                                                                    // 2.7 2.7.056
  } else if (now - dragon_gyro_good_ms > 200) {                                     // 2.7 no good reading for 0.2 s
    dragon_gyro_ok = false;                                                         // 2.7 back to the slider
    if (now - dragon_gyro_good_ms > 2000) {                                         // 2.7 2 s of failures: give up
      dragon_gyro_dead = true;                                                      // 2.7
      Serial.println("Dragon gyro: stopped answering, using the speed slider");     // 2.7
    }                                                                               // 2.7
  }                                                                                 // 2.7
}                                                                                   // 2.7
static void diag_say(const char *m);                                                 // 2.7 2.7.016 defined further down
// 2.7.016 Upright pictures (gyro mode, disc held upright like a wheel). *dup lights spoke 1 // 2.7
// green: point it straight up and hold still, and the direction of gravity is saved as // 2.7
// "dragon_up". After that gravity is averaged over whole turns, so the pull of the spin // 2.7
// cancels out, and the picture is steered to vertical. Nothing happens until *dup has been // 2.7
// done, with the speed slider, or with the disc lying nearly flat (no up or down to feel). // 2.7
static volatile uint32_t dragon_up_cal_ms = 0;                                       // 2.7 when *dup was typed, 0 = not measuring
static volatile int dragon_trim = 0;                                                 // 2.7 2.7.021 fine adjustment of upright, degrees, + = picture clockwise seen from the side it reads correctly; *dtrim=N, saved as "dragon_trim"
static float dragon_up_off = 0;                                                      // 2.7 saved: picture angle less gravity angle, radians
static void dragon_up_say()                                                          // 2.7 2.7.017 "upright 137 deg" (how the sensor sits compared with spoke 1) or "upright not set"
{                                                                                    // 2.7
  char m[32];                                                                        // 2.7
  int deg = !dragon_up_set ? 0 : (int)lroundf(DRAGON_GYRO_SIGN * (dragon_up_off - PI / 2) * 180.0f / PI); // 2.7 the gravity angle measured with spoke 1 straight up
  if (dragon_up_set) snprintf(m, sizeof(m), "upright %d deg", ((deg % 360) + 360) % 360); // 2.7 0 to 359
  else snprintf(m, sizeof(m), "upright not set");                                    // 2.7
  diag_say(m);                                                                       // 2.7
  snprintf(m, sizeof(m), "trim %d deg", (int)dragon_trim);                           // 2.7 2.7.021
  diag_say(m);                                                                       // 2.7 2.7.021
}                                                                                    // 2.7
static volatile uint32_t dragon_up_done_ms = 0;                                      // 2.7 2.7.018 when *dup finished well: spoke 1 flashes white twice
static float dragon_up_ex = 0, dragon_up_ey = 0;                                     // 2.7 2.7.018 gravity as the picture sees it, long average in g: ey = 0 and ex = 1 when upright
static uint32_t dragon_up_gap_us = 0, dragon_up_reads = 0;                           // 2.7 2.7.019 longest pause between readings and how many, for the diagnostics line
static bool dragon_up_bad = false;                                                   // 2.7 2.7.020 true while an accelerometer axis is at its limit (16 g): stuck or overloaded
static void dragon_up_tick(const float *a, const float *g, uint32_t t_us)            // 2.7 called from dragon_rest_tick() with its readings, about 50 times a second
{                                                                                    // 2.7
  static float sx = 0, sy = 0, secs = 0, turns = 0, went = 0;                        // 2.7 this measurement so far
  static float ux = 0, uy = 0, sc = 0, ss = 0, u4 = 0, n = 0;                        // 2.7 2.7.019 also needed to tell gravity from the pull of the spin
  static float p00 = 0.5f, p01 = 0, p11 = 0.01f;                                     // 2.7 how unsure the angle and the gyro speed error are
  static float seen = 0;                                                             // 2.7 seconds in the long average
  static uint32_t last_us = 0;                                                       // 2.7
  static bool was_slow = false;                                                      // 2.7
  static int cal_n = 0; static bool cal_moved = false;                               // 2.7
  static float cal_g = 0;                                                            // 2.7 2.7.020 total pull while measuring: about 1 g when the sensor is healthy
  dragon_up_bad = fabsf(a[0]) > 15.9f || fabsf(a[1]) > 15.9f || fabsf(a[2]) > 15.9f; // 2.7 2.7.020
  static int trim_now = 0;                                                           // 2.7 2.7.021 the adjustment the picture has now
  int trim = dragon_trim;                                                            // 2.7 read once: a command can change it at any time
  if (trim != trim_now)                                                              // 2.7 2.7.021 changed: turn the picture straight away
  {                                                                                  // 2.7
    if (dragon_up_set && dragon_gyro_ok) currentBitmap.dragonTurn((trim - trim_now) * PI / 180.0f); // 2.7
    trim_now = trim;                                                                 // 2.7
  }                                                                                  // 2.7
  int k = dragon_spin_axis;                                                          // 2.7
  float cx = a[(k + 2) % 3], cy = a[(k + 1) % 3];                                    // 2.7 the two directions across the spin axis
  if (dragon_up_cal_ms != 0)                                                         // 2.7
  {                                                                                  // 2.7
    uint32_t t = millis() - dragon_up_cal_ms;                                        // 2.7
    secs = 0; last_us = 0; seen = 0; dragon_up_ex = dragon_up_ey = 0; p00 = 0.5f; p01 = 0; dragon_up_done_ms = 0;                                              // 2.7
    if (t < DRAGON_UP_WAIT_MS) { sx = sy = 0; cal_n = 0; cal_g = 0; cal_moved = false; return; } // 2.7
    sx += cx; sy += cy; cal_n++;                                                     // 2.7
    cal_g += sqrtf(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]);                         // 2.7 2.7.020
    for (int i = 0; i < 3; i++) if (fabsf(g[i]) > 20) cal_moved = true;              // 2.7
    if (t < DRAGON_UP_WAIT_MS + DRAGON_UP_READ_MS) return;                           // 2.7
    dragon_up_cal_ms = 0;                                                            // 2.7
    float pull = sqrtf(sx * sx + sy * sy) / cal_n;                                   // 2.7
    if (cal_moved) diag_say("up: keep it still");                                    // 2.7
    else if (cal_g / cal_n < 0.7f || cal_g / cal_n > 1.4f) diag_say("up: sensor fault"); // 2.7 2.7.020 held still it must feel 1 g, or the accelerometer is wrong: nothing is saved
    else if (pull < 0.7f) diag_say("up: stand disc up");                             // 2.7 lying too flat, or the wrong axis
    else                                                                             // 2.7
    {                                                                                // 2.7
      dragon_up_off = PI / 2 + DRAGON_GYRO_SIGN * atan2f(sy, sx);                    // 2.7 spoke 1 straight up is 90 degrees in the picture
      dragon_trim = 0;                                                               // 2.7 2.7.021 a new calibration starts with no adjustment
      osHoop_preferences.putInt("dragon_trim", 0);                                   // 2.7 2.7.021
      dragon_up_set = true;                                                          // 2.7
      osHoop_preferences.putFloat("dragon_up", dragon_up_off);                       // 2.7
      diag_say("upright saved");                                                     // 2.7
      dragon_up_done_ms = millis();                                                  // 2.7 2.7.018 white flashes
      dragon_up_say();                                                               // 2.7 2.7.017 and the angle
    }                                                                                // 2.7
    sx = sy = 0;                                                                     // 2.7
    return;                                                                          // 2.7
  }                                                                                  // 2.7
  if (dragon_up_bad) { last_us = 0; seen = 0; dragon_up_ex = dragon_up_ey = 0; return; } // 2.7 2.7.020 never steer the picture by a stuck sensor: the gyro carries on alone
  float rps = dragon_gyro_rps;                                                       // 2.7
  bool slow = fabsf(rps) < 0.25f;                                                    // 2.7
  float dt = (t_us - last_us) / 1000000.0f;                                          // 2.7
  if (last_us != 0 && t_us - last_us > dragon_up_gap_us) dragon_up_gap_us = t_us - last_us; // 2.7
  dragon_up_reads++;                                                                 // 2.7
  bool restart = (last_us == 0 || dt > 0.6f || slow != was_slow);                    // 2.7 2.7.019 was 0.1 s: shorter pauses in the play loop stopped every measurement from finishing
  last_us = t_us; was_slow = slow;                                                   // 2.7
  if (!dragon_up_set || !dragon_gyro_ok) { last_us = 0; return; }                    // 2.7
  if (restart) { sx = sy = secs = turns = went = ux = uy = sc = ss = u4 = n = 0; return; } // 2.7
  float est = -DRAGON_GYRO_SIGN * (currentBitmap.dragonAngleAt(t_us) - dragon_up_off - trim * PI / 180.0f); // 2.7 where gravity should be
  float c = cosf(est), s = sinf(est);                                                // 2.7
  float u = rps * rps;                                                               // 2.7 the pull of the spin grows with the speed squared
  sx += cx * c + cy * s; sy += cy * c - cx * s;                                      // 2.7 gravity as seen by the picture: sy = 0 when upright
  ux += cx * u; uy += cy * u; sc += u * c; ss += u * s; u4 += u * u; n++;            // 2.7
  secs += dt; turns += fabsf(rps) * dt; went += rps * dt;                            // 2.7
  if (n < 6 || secs < (slow ? 0.3f : 0.5f) || (!slow && turns < 1)) return;          // 2.7 at least one whole turn when spinning
  // 2.7.019 least squares: finds gravity (turns with the picture) and the pull of the spin // 2.7
  // (fixed to the board) together, so missed readings and part turns do no harm     // 2.7
  float mx = sx / n, my = sy / n;                                                    // 2.7
  if (!slow)                                                                         // 2.7
  {                                                                                  // 2.7
    float det = n * u4 - (sc * sc + ss * ss);                                        // 2.7
    if (det > 0.2f * n * u4)                                                         // 2.7
    {                                                                                // 2.7
      mx = (u4 * sx - (sc * ux + ss * uy)) / det;                                    // 2.7
      my = (u4 * sy - (sc * uy - ss * ux)) / det;                                    // 2.7
    }                                                                                // 2.7
  }                                                                                  // 2.7
  float took = secs, turn = went * 2 * PI * -DRAGON_GYRO_SIGN;                       // 2.7 how far the gyro says it turned
  sx = sy = secs = turns = went = ux = uy = sc = ss = u4 = n = 0;                    // 2.7
  // long average: only used to notice the picture is badly out, and for the diagnostics line // 2.7
  float most = slow ? 0.6f : 3.0f, part;                                             // 2.7
  seen = (seen + took > most) ? most : seen + took;                                  // 2.7
  part = took / seen;                                                                // 2.7
  dragon_up_ex += (mx - dragon_up_ex) * part; dragon_up_ey += (my - dragon_up_ey) * part; // 2.7
  float fix = 0;                                                                     // 2.7
  if (seen >= 0.6f && dragon_up_ex < 0.5f * fabsf(dragon_up_ey) && hypotf(dragon_up_ex, dragon_up_ey) > 0.4f) // 2.7 more than 60 degrees out: straight to vertical
  {                                                                                  // 2.7
    fix = atan2f(dragon_up_ey, dragon_up_ex);                                        // 2.7
    p00 = 0.3f; p01 = 0;                                                             // 2.7
  }                                                                                  // 2.7
  else                                                                               // 2.7
  {                                                                                  // 2.7
    // Kalman filter: corrects the angle and learns the gyro's speed error, trusting each // 2.7
    // measurement less the more the hand is moving, and itself more as it settles   // 2.7
    float steady = fabsf(hypotf(mx, my) - 1.0f);                                     // 2.7
    float noise = (slow && steady < 0.1f) ? 0.01f : 0.10f * 0.5f / took;             // 2.7
    p00 += 2 * turn * p01 + turn * turn * p11 + 0.0007f * took;                      // 2.7 unsure grows with time and turns
    p01 += turn * p11;                                                               // 2.7
    p11 += 0.000004f * took;                                                         // 2.7
    if (p11 > 0.01f) p11 = 0.01f;                                                    // 2.7
    float h = -turn / 2;                                                             // 2.7 the measurement is the middle of the turns, the angle is now
    float q0 = p00 + h * p01, q1 = p01 + h * p11, total = q0 + h * q1 + noise;       // 2.7
    float g0 = q0 / total, g1 = q1 / total, miss = constrain(my, -1.0f, 1.0f);       // 2.7
    p00 -= g0 * q0; p01 -= g0 * q1; p11 -= g1 * q1;                                  // 2.7
    fix = g0 * miss;                                                                 // 2.7
    dragon_up_trim = constrain(dragon_up_trim * (1 + g1 * miss), 0.80f, 1.25f);      // 2.7 a board fitted at an angle reads slow
  }                                                                                  // 2.7
  currentBitmap.dragonTurn(-DRAGON_GYRO_SIGN * fix);                                 // 2.7
  c = cosf(fix); s = sinf(fix); float ex = dragon_up_ex;                                   // 2.7 the long average as the corrected picture sees it
  dragon_up_ex = ex * c + dragon_up_ey * s; dragon_up_ey = dragon_up_ey * c - ex * s; // 2.7
}                                                                                    // 2.7
static void dragon_up_frame()                                                        // 2.7 *dup: spoke 1 green, counting down to one LED, then two white flashes when it has saved (2.7.018)
{                                                                                    // 2.7
  uint32_t start = dragon_up_cal_ms, flash = dragon_up_done_ms, now = millis();      // 2.7
  if (start == 0 && flash == 0) return;                                              // 2.7
  int lit = number_leds; CRGB col = CRGB::Green;                                     // 2.7
  if (start != 0)                                                                    // 2.7
  {                                                                                  // 2.7
    const uint32_t all = DRAGON_UP_WAIT_MS + DRAGON_UP_READ_MS;                      // 2.7
    uint32_t t = now - start;                                                        // 2.7
    lit = (t >= all) ? 1 : 1 + (int)((uint64_t)number_leds * (all - 1 - t) / all);   // 2.7 full spoke at the start, only LED 1 (the hub end) at the end
    if (lit > number_leds) lit = number_leds;                                        // 2.7
  }                                                                                  // 2.7
  else                                                                               // 2.7
  {                                                                                  // 2.7
    uint32_t t = now - flash;                                                        // 2.7
    if (t >= 1000) { dragon_up_done_ms = 0; return; }                                // 2.7 0.25 s on, 0.25 s off, twice; then the picture again
    col = CRGB::White;                                                               // 2.7
    if ((t / 250) % 2 == 1) lit = 0;                                                 // 2.7
  }                                                                                  // 2.7
  fill_solid(leds, number_leds, CRGB::Black);                                        // 2.7
  fill_solid(leds_spoke_2, number_leds, CRGB::Black);                                // 2.7
  fill_solid(leds_spoke_3, number_leds, CRGB::Black);                                // 2.7
  if (dragon_spokes == 4) fill_solid(leds_spoke_4, number_leds, CRGB::Black);        // 2.7 2.7.037
  for (int i = 0; i < lit; i++) leds[i] = col;                                       // 2.7
}                                                                                    // 2.7
// Dragon rest mode. dragon_rest_tick() reads the accelerometer and all three gyro    // 2.7
// axes every DRAGON_REST_READ_MS. Turning on any axis, or any accelerometer axis      // 2.7
// changing, counts as movement. It looks at changes, not values, so a stuck axis      // 2.7
// just never reports movement. Still for DRAGON_REST_MS = at rest. No sensor, or a    // 2.7
// failed read, counts as moving, so the sequence plays as before.                     // 2.7
bool dragon_resting = false;                                                        // 2.7
static uint32_t dragon_rest_read_ms = 0, dragon_still_since_ms = 0;                 // 2.7
static float dragon_rest_ref[3] = {0, 0, 0};                                        // 2.7 accelerometer reading when it last moved
static bool dragon_rest_have_ref = false;                                           // 2.7
// 2.7.045 Standby has its own still clock, using the app's settings. The one above is now only for the // 2.7
// gyro re-zero, which keeps its fixed time and limits whatever standby is set to.    // 2.7
static uint32_t standby_since_ms = 0;                                               // 2.7
static float standby_ref[3] = {0, 0, 0};                                            // 2.7
// 2.7.039 Rest re-zero: raw gyro readings (zero not taken off) added up while the staff is still. // 2.7
static float rz_sum[3], rz_gmin[3], rz_gmax[3], rz_amin[3], rz_amax[3];             // 2.7
static int rz_n = 0;                                                                // 2.7
static bool rz_done = false;                                                        // 2.7 already re-zeroed during this rest
static void rest_rezero_reset() { rz_n = 0; rz_done = false; }                      // 2.7 moved: start again
static void rest_rezero_add(const float *a, const float *raw)                       // 2.7
{                                                                                   // 2.7
  for (int k = 0; k < 3; k++) {                                                     // 2.7
    if (rz_n == 0) { rz_sum[k] = 0; rz_gmin[k] = rz_gmax[k] = raw[k]; rz_amin[k] = rz_amax[k] = a[k]; } // 2.7
    rz_sum[k] += raw[k];                                                            // 2.7
    rz_gmin[k] = fminf(rz_gmin[k], raw[k]); rz_gmax[k] = fmaxf(rz_gmax[k], raw[k]); // 2.7
    rz_amin[k] = fminf(rz_amin[k], a[k]);   rz_amax[k] = fmaxf(rz_amax[k], a[k]);   // 2.7
  }                                                                                 // 2.7
  rz_n++;                                                                           // 2.7
}                                                                                   // 2.7
static void rest_rezero_finish()                                                    // 2.7 called once when the staff has been at rest DRAGON_REST_MS
{                                                                                   // 2.7
  rz_done = true;                                                                   // 2.7 once per rest, whatever happens
  if (rz_n < GYRO_ZERO_MIN_READS) return;                                           // 2.7
  for (int k = 0; k < 3; k++)                                                       // 2.7 truly still? (a slow steady turn or a hand holding it fails this)
    if (rz_gmax[k] - rz_gmin[k] > GYRO_ZERO_SPREAD_DPS || rz_amax[k] - rz_amin[k] > GYRO_ZERO_ACCEL_G) { // 2.7
#ifdef DRAGON_DEBUG                                                                 // 2.7
      Serial.println("Dragon gyro: at rest but not still enough, zero not changed");  // 2.7
#endif                                                                              // 2.7
      return;                                                                       // 2.7
    }                                                                               // 2.7
  bool changed = false;                                                             // 2.7
  for (int k = 0; k < 3; k++) {                                                     // 2.7
    float z = rz_sum[k] / rz_n;                                                     // 2.7
    if (fabsf(z - gyro_bias[k]) > GYRO_ZERO_SAVE_DPS) changed = true;               // 2.7
    gyro_bias[k] = z;                                                               // 2.7
  }                                                                                 // 2.7
  if (changed) gyro_zero_save();                                                    // 2.7 only write when it has really moved
  Serial.printf("Dragon gyro: re-zeroed at rest x %.1f y %.1f z %.1f deg/s%s\n", gyro_bias[0], gyro_bias[1], gyro_bias[2], changed ? " (saved)" : ""); // 2.7
}                                                                                   // 2.7
static void dragon_rest_tick()                                                      // 2.7 called once per frame while a dragon pattern plays
{                                                                                   // 2.7
  uint32_t now = millis();                                                          // 2.7
  if (sensor_type != 'm' || !sensor_found) { dragon_resting = false; return; }      // 2.7 no sensor: never rest
  if (now - dragon_rest_read_ms < DRAGON_REST_READ_MS) return;                      // 2.7
  dragon_rest_read_ms = now;                                                        // 2.7
  bool moving = true;                                                               // 2.7 a failed read counts as moving
  bool stirred = true;                                                              // 2.7 2.7.045 the same, for standby
  uint32_t up_us = micros();                                                         // 2.7 2.7.016 when the accelerometer is read
  if (mySensor.accelUpdate() == 0 && mySensor.gyroUpdate() == 0) {                  // 2.7
    float a[3] = { mySensor.accelX(), mySensor.accelY(), mySensor.accelZ() };       // 2.7
    float g[3] = { mySensor.gyroX() - gyro_bias[0], mySensor.gyroY() - gyro_bias[1], mySensor.gyroZ() - gyro_bias[2] }; // 2.7
    float raw[3] = { mySensor.gyroX(), mySensor.gyroY(), mySensor.gyroZ() };       // 2.7 2.7.039 for the rest re-zero
    stirred = !dragon_rest_have_ref;                                                // 2.7 2.7.045
    float limit = powf(2.0f, (5 - rest_sens) / 2.0f);                               // 2.7 1 at the middle setting: the same limits as the re-zero
    float limit_g = fmaxf(DRAGON_REST_ACCEL_G * limit, REST_ACCEL_MIN_G);           // 2.7
    moving = !dragon_rest_have_ref;                                                 // 2.7 first reading: start the clock
    dragon_up_tick(a, g, up_us);                                                     // 2.7 2.7.016 upright pictures, from the same readings
    live_accel(); live_gyro();                                                       // 2.7 2.7.056 and the same readings again
    for (int k = 0; k < 3; k++) {                                                   // 2.7
      if (fabsf(g[k]) > DRAGON_REST_GYRO_DPS) moving = true;                        // 2.7 turning
      if (fabsf(a[k] - dragon_rest_ref[k]) > DRAGON_REST_ACCEL_G) moving = true;    // 2.7 tilted, pushed or shaken
      if (fabsf(g[k]) > DRAGON_REST_GYRO_DPS * limit) stirred = true;               // 2.7 2.7.045
      if (fabsf(a[k] - standby_ref[k]) > limit_g) stirred = true;                   // 2.7
    }                                                                               // 2.7
    if (stirred) for (int k = 0; k < 3; k++) standby_ref[k] = a[k];                 // 2.7 2.7.045
    if (moving) { for (int k = 0; k < 3; k++) dragon_rest_ref[k] = a[k]; dragon_rest_have_ref = true; } // 2.7
    else if (!rz_done) rest_rezero_add(a, raw);                                     // 2.7 2.7.039 still: add to the rest re-zero
  }                                                                                 // 2.7
  if (stirred) standby_since_ms = now;                                              // 2.7 2.7.045
  if (moving) { dragon_still_since_ms = now; rest_rezero_reset(); }                 // 2.7 2.7.039 also starts the re-zero again
  bool resting = (now - dragon_still_since_ms >= DRAGON_REST_MS);                   // 2.7
  if (resting && !rz_done) rest_rezero_finish();                                    // 2.7 2.7.039 once each time it comes to rest
  resting = rest_play && now - standby_since_ms >= (uint32_t)rest_secs * 1000;       // 2.7 2.7.045 from here on it means standby
#ifdef DRAGON_DEBUG                                                                 // 2.7
  if (resting != dragon_resting)                                                    // 2.7
    Serial.println(resting ? "Dragon: at rest, playing the rainbow run" : "Dragon: moving, back to the sequence"); // 2.7
#endif                                                                              // 2.7
  dragon_resting = resting;                                                         // 2.7
}                                                                                   // 2.7
#ifdef SENSOR_DIAG                                                                   // 2.7
// 2.7.012: what the dragon is really drawing with, sent to the diagnostics screen once a // 2.7
// second while a picture plays (j0 stops it and j1 starts it, like the gyro lines): // 2.7
//   "D gyro z 1.23 t/s"    spin used, from the gyro, and the gyro axis it is taken from // 2.7
//   "D slider 2.12 t/s"    spin used, from the speed slider                         // 2.7
//   "D gyro fail: slider"  gyro chosen but not answering, so the slider is used     // 2.7
//   "D ang 123 1210 fps"   spoke 1 angle and pictures drawn a second                // 2.7
//   "D at rest: rainbow"   in place of the angle line while the rest rainbow hides the picture // 2.7
static void dragon_ble_tick()                                                        // 2.7
{                                                                                    // 2.7
  static uint32_t last_ms = 0, last_draws = 0;                                       // 2.7
  if (!gyro_ble_on || !deviceConnected || ble_answering) return;                                     // 2.7
  uint32_t now = millis(), gap = now - last_ms;                                      // 2.7
  if (gap < 1000) return;                                                            // 2.7
  uint32_t fps = (uint32_t)((uint64_t)(dragon_draws - last_draws) * 1000 / gap);     // 2.7
  last_ms = now; last_draws = dragon_draws;                                          // 2.7
  char m[32];                                                                        // 2.7
  if (dragon_gyro_ok) snprintf(m, sizeof(m), "D gyro %c %.2f t/s", "xyz"[dragon_spin_axis], dragon_used_rps); // 2.7 2.7.013 the axis in use now
  else if (dragon_use_gyro) snprintf(m, sizeof(m), "D gyro fail: slider");           // 2.7
  else snprintf(m, sizeof(m), "D slider %.2f t/s", dragon_used_rps);                 // 2.7
  gyro_ble_send(m);                                                                  // 2.7
  if (dragon_resting) snprintf(m, sizeof(m), "D at rest: rainbow");                  // 2.7
  else snprintf(m, sizeof(m), "D ang %d %u fps", (int)dragon_used_deg, (unsigned)fps); // 2.7
  gyro_ble_send(m);                                                                  // 2.7
  if (dragon_up_set && dragon_gyro_ok)                                               // 2.7 2.7.018 "U 5d 0.98g x1.021": degrees off vertical, gravity felt (1 = clear, 0 = none), gyro speed correction
  {                                                                                  // 2.7
    if (dragon_up_bad) snprintf(m, sizeof(m), "U sensor fault"); // 2.7 2.7.020
    else snprintf(m, sizeof(m), "U %dd %.2fg x%.3f", (int)lroundf(atan2f(dragon_up_ey, dragon_up_ex) * 180.0f / PI), hypotf(dragon_up_ex, dragon_up_ey), dragon_up_trim); // 2.7
    gyro_ble_send(m);                                                                // 2.7
    snprintf(m, sizeof(m), "U gap %ums %u/s", (unsigned)(dragon_up_gap_us / 1000), (unsigned)(dragon_up_reads * 1000 / gap)); // 2.7 2.7.019 longest pause in the play loop, and readings a second (about 50 is normal)
    dragon_up_gap_us = 0; dragon_up_reads = 0;                                       // 2.7
    gyro_ble_send(m);                                                                // 2.7
  }                                                                                  // 2.7
}                                                                                    // 2.7
#endif                                                                               // 2.7
// The rest rainbow: a short rainbow line that runs up spoke 1, down spoke 2, up spoke 3, // 2.7
// down 1, up 2, down 3 and round again (1.5 s), drawn from the clock. No white end LEDs. // 2.7
// 2.7.025: one unbroken path, so the tail is still leaving one spoke while the head starts // 2.7
// on the next, and the line moves smoothly between LEDs (it used to run right off each spoke // 2.7
// first, and to move a whole LED at a time).                                        // 2.7
static void dragon_rest_frame()                                                      // 2.7
{                                                                                    // 2.7
  const uint32_t leg_ms = 250;    // time to run the length of one spoke (same as start-up) // 2.7
  const float tail = 6;           // length of the line in LEDs (same as start-up)   // 2.7
  CRGB *spokes[4] = { leds, leds_spoke_2, leds_spoke_3, leds_spoke_4 };                            // 2.7
  const int runs = (dragon_spokes == 4) ? 4 : 6;                                     // 2.7 2.7.037 4 spokes: up 1, down 2, up 3, down 4, then it is back where it began
  const int n = number_leds, path = runs * n;                                        // 2.7 3 spokes: 6 runs, then it is back where it began
  float head = (float)(millis() % (runs * leg_ms)) * n / leg_ms;                        // 2.7 where the front of the line is, 0 to path
  for (int k = 0; k < dragon_spokes; k++) fill_solid(spokes[k], n, CRGB::Black);                 // 2.7
  int first = (int)head + 1;                                                         // 2.7 the LED the front is moving on to
  for (int k = 0; k < (int)tail + 2; k++)                                            // 2.7
  {                                                                                  // 2.7
    int at = first - k;                                                              // 2.7
    float behind = head - at;                                                        // 2.7 LEDs behind the front; just under 0 = fading in
    float b = behind < 0 ? 1 + behind : 1 - behind / tail;                           // 2.7 fades in at the front and out towards the tail
    if (b <= 0) continue;                                                            // 2.7
    at = (at + path) % path;                                                         // 2.7 joins the end to the start
    int leg = at / n, i = at % n;                                                    // 2.7
    int led = (leg % 2 == 0) ? i : (n - 1 - i);                                      // 2.7 up = hub to tip
    CRGB c = CHSV((uint8_t)(led * 255 / n), 255, 255);                               // 2.7 rainbow along the spoke
    c.nscale8((uint8_t)(b * 255));                                                   // 2.7
    spokes[leg % dragon_spokes][led] = c;                                                        // 2.7
  }                                                                                  // 2.7
}                                                                                    // 2.7
static volatile bool dragon_startup_on = false;                                      // 2.7 2.7.022 the rainbow task is running
static volatile bool dragon_startup_quit = false;                                    // 2.7 2.7.022 asks it to stop
static TaskHandle_t dragon_startup_task = nullptr;                                   // 2.7 2.7.022
static void dragon_startup_stop()                                                    // 2.7 2.7.022 returns when the rainbow has finished its last frame
{                                                                                    // 2.7
  if (!dragon_startup_on || xTaskGetCurrentTaskHandle() == dragon_startup_task) return; // 2.7
  dragon_startup_quit = true;                                                        // 2.7
  while (dragon_startup_on) delay(1);                                                // 2.7
}                                                                                    // 2.7
// 2.7.025 While the staff rests, the rainbow runs in its own task on the other core, so a // 2.7
// picture change (which holds the play loop up for about 0.3 s) cannot make it stop and // 2.7
// jump. The sequence keeps running underneath, drawing into spare memory.           // 2.7
static CRGB *dragon_spare = nullptr;                                                 // 2.7
static int dragon_spare_leds = 0;                                                    // 2.7
static volatile bool dragon_rest_on = false;                                         // 2.7 the task running is the rest rainbow, not the start-up one
static volatile uint32_t dragon_rest_alive_ms = 0;                                   // 2.7 when the play loop last asked for it
static void dragon_rest_task(void *)                                                 // 2.7
{                                                                                    // 2.7
  while (!dragon_startup_quit && millis() - dragon_rest_alive_ms < 1500)             // 2.7 stops by itself if the play loop has gone on to something else
  {                                                                                  // 2.7
    dragon_rest_frame();                                                             // 2.7
    FastLED.show();                                                                  // 2.7
    feed_hardware_watchdog();                                                        // 2.7
    delay(2);                                                                        // 2.7
  }                                                                                  // 2.7
  currentBitmap.setDragon(leds, leds_spoke_2, leds_spoke_3, leds_spoke_4, number_leds);            // 2.7 pictures go to the LEDs again
  dragon_rest_on = false;                                                            // 2.7
  dragon_startup_on = false;                                                         // 2.7
  vTaskDelete(NULL);                                                                 // 2.7
}                                                                                    // 2.7
static bool dragon_rest_run(bool dark)                                               // 2.7 once per frame; true = the task is showing the LEDs, so the play loop must not
{                                                                                    // 2.7
  bool want = dragon_resting && !dark && dragon_up_cal_ms == 0 && dragon_up_done_ms == 0; // 2.7
  dragon_rest_alive_ms = millis();                                                   // 2.7
  if (want && dragon_startup_on && dragon_rest_on) return true;                      // 2.7
  if (dragon_startup_on) dragon_startup_stop();                                      // 2.7 moving again, *dup, or still the start-up rainbow
  if (!want)                                                                         // 2.7
  {                                                                                  // 2.7
    if (dragon_resting && !dark) dragon_rest_frame();                                // 2.7 *dup draws over this, as before
    return false;                                                                    // 2.7
  }                                                                                  // 2.7
  if (dragon_spare == nullptr || dragon_spare_leds < number_leds)                    // 2.7
  {                                                                                  // 2.7
    ::free((void *)dragon_spare);                                                    // 2.7 2.7.026 the standard free(): FastLED has one of its own
    dragon_spare = (CRGB *)malloc(number_leds * dragon_spokes * sizeof(CRGB));                   // 2.7
    dragon_spare_leds = dragon_spare ? number_leds : 0;                              // 2.7
  }                                                                                  // 2.7
  if (dragon_spare != nullptr)                                                       // 2.7
  {                                                                                  // 2.7
    currentBitmap.setDragon(dragon_spare, dragon_spare + number_leds, dragon_spare + 2 * number_leds, dragon_spokes == 4 ? dragon_spare + 3 * number_leds : nullptr, number_leds); // 2.7
    dragon_startup_quit = false;                                                     // 2.7
    dragon_rest_on = true;                                                           // 2.7
    dragon_startup_on = true;                                                        // 2.7
    if (xTaskCreatePinnedToCore(dragon_rest_task, "dragon_rest", 4096, NULL, 1, &dragon_startup_task, 0) == pdPASS) return true; // 2.7
    dragon_startup_on = false;                                                       // 2.7
    dragon_rest_on = false;                                                          // 2.7
    currentBitmap.setDragon(leds, leds_spoke_2, leds_spoke_3, leds_spoke_4, number_leds);          // 2.7
  }                                                                                  // 2.7
  dragon_rest_frame();                                                               // 2.7 not enough memory: drawn by the play loop, as before
  return false;                                                                      // 2.7
}                                                                                    // 2.7
void initSensors()
{
  if(!accel.begin())
  {
    /* There was a problem detecting the LSM303 ... check your connections */
    Serial.println(F("Ooops, no LSM303 detected ... Check your wiring!"));
    while(1);
  }
  if(!mag.begin())
  {
    /* There was a problem detecting the LSM303 ... check your connections */
    Serial.println("Ooops, no LSM303 detected ... Check your wiring!");
    while(1);
  }
}

void print_reset_reason(RESET_REASON reason)
{
  switch ( reason)
  {
    case 1 : Serial.println ("POWERON_RESET");break;          /**<1,  Vbat power on reset*/
    case 3 : Serial.println ("SW_RESET");break;               /**<3,  Software reset digital core*/
    case 4 : Serial.println ("OWDT_RESET");break;             /**<4,  Legacy watch dog reset digital core*/
    case 5 : Serial.println ("DEEPSLEEP_RESET");break;        /**<5,  Deep Sleep reset digital core*/
    case 6 : Serial.println ("SDIO_RESET");break;             /**<6,  Reset by SLC module, reset digital core*/
    case 7 : Serial.println ("TG0WDT_SYS_RESET");break;       /**<7,  Timer Group0 Watch dog reset digital core*/
    case 8 : Serial.println ("TG1WDT_SYS_RESET");break;       /**<8,  Timer Group1 Watch dog reset digital core*/
    case 9 : Serial.println ("RTCWDT_SYS_RESET");break;       /**<9,  RTC Watch dog Reset digital core*/
    case 10 : Serial.println ("INTRUSION_RESET");break;       /**<10, Instrusion tested to reset CPU*/
    case 11 : Serial.println ("TGWDT_CPU_RESET");break;       /**<11, Time Group reset CPU*/
    case 12 : Serial.println ("SW_CPU_RESET");break;          /**<12, Software reset CPU*/
    case 13 : Serial.println ("RTCWDT_CPU_RESET");break;      /**<13, RTC Watch dog Reset CPU*/
    case 14 : Serial.println ("EXT_CPU_RESET");break;         /**<14, for APP CPU, reseted by PRO CPU*/
    case 15 : Serial.println ("RTCWDT_BROWN_OUT_RESET");break;/**<15, Reset when the vdd voltage is not stable*/
    case 16 : Serial.println ("RTCWDT_RTC_RESET");break;      /**<16, RTC Watch dog reset digital core and rtc module*/
    default : Serial.println ("NO_MEAN");
  }
}

void verbose_print_reset_reason(RESET_REASON reason)
{
  switch ( reason)
  {
    case 1  : Serial.println ("Vbat power on reset");break;
    case 3  : Serial.println ("Software reset digital core");break;
    case 4  : Serial.println ("Legacy watch dog reset digital core");break;
    case 5  : Serial.println ("Deep Sleep reset digital core");break;
    case 6  : Serial.println ("Reset by SLC module, reset digital core");break;
    case 7  : Serial.println ("Timer Group0 Watch dog reset digital core");break;
    case 8  : Serial.println ("Timer Group1 Watch dog reset digital core");break;
    case 9  : Serial.println ("RTC Watch dog Reset digital core");break;
    case 10 : Serial.println ("Instrusion tested to reset CPU");break;
    case 11 : Serial.println ("Time Group reset CPU");break;
    case 12 : Serial.println ("Software reset CPU");break;
    case 13 : Serial.println ("RTC Watch dog Reset CPU");break;
    case 14 : Serial.println ("for APP CPU, reseted by PRO CPU");break;
    case 15 : Serial.println ("Reset when the vdd voltage is not stable");break;
    case 16 : Serial.println ("RTC Watch dog reset digital core and rtc module");break;
    default : Serial.println ("NO_MEAN");
  }
}


bool isDigit (char digit)
{
  switch (digit)
  {
    case '0': return true;break;
    case '1': return true;break;
    case '2': return true;break;
    case '3': return true;break;
    case '4': return true;break;
    case '5': return true;break;
    case '6': return true;break;
    case '7': return true;break;
    case '8': return true;break;
    case '9': return true;break;
  }
  return false;
}


int  pattern_speed_from_percentage( const char* ps)
{

  if (strcmp(ps, "1%") == 0){Serial.println("PATTERN_DELAY 1%");return PATTERN_DELAY_1;}
  if (strcmp(ps, "5%") == 0){Serial.println("PATTERN_DELAY 5%");return PATTERN_DELAY_5;}
  if (strcmp(ps, "10%") == 0){Serial.println("PATTERN_DELAY 10%");return PATTERN_DELAY_10;}
  if (strcmp(ps, "15%") == 0){Serial.println("PATTERN_DELAY 15%");return PATTERN_DELAY_15;}
  if (strcmp(ps, "20%") == 0){Serial.println("PATTERN_DELAY 20%");return PATTERN_DELAY_20;}
  if (strcmp(ps, "25%") == 0){Serial.println("PATTERN_DELAY 25%");return PATTERN_DELAY_25;}
  if (strcmp(ps, "30%") == 0){Serial.println("PATTERN_DELAY 30%");return PATTERN_DELAY_30;}
  if (strcmp(ps, "35%") == 0){Serial.println("PATTERN_DELAY 35%");return PATTERN_DELAY_35;}
  if (strcmp(ps, "40%") == 0){Serial.println("PATTERN_DELAY 40%");return PATTERN_DELAY_40;}
  if (strcmp(ps, "45%") == 0){Serial.println("PATTERN_DELAY 45%");return PATTERN_DELAY_45;}
  if (strcmp(ps, "50%") == 0){Serial.println("PATTERN_DELAY 50%");return PATTERN_DELAY_50;}
  if (strcmp(ps, "55%") == 0){Serial.println("PATTERN_DELAY 55%");return PATTERN_DELAY_55;}
  if (strcmp(ps, "60%") == 0){Serial.println("PATTERN_DELAY 60%");return PATTERN_DELAY_60;}
  if (strcmp(ps, "65%") == 0){Serial.println("PATTERN_DELAY 65%");return PATTERN_DELAY_65;} 
  if (strcmp(ps, "70%") == 0){Serial.println("PATTERN_DELAY 70%");return PATTERN_DELAY_70;}
  if (strcmp(ps, "75%") == 0){Serial.println("PATTERN_DELAY 75%");return PATTERN_DELAY_75;}
  if (strcmp(ps, "80%") == 0){Serial.println("PATTERN_DELAY 80%");return PATTERN_DELAY_80;}
  if (strcmp(ps, "85%") == 0){Serial.println("PATTERN_DELAY 85%");return PATTERN_DELAY_85;}
  if (strcmp(ps, "90%") == 0){Serial.println("PATTERN_DELAY 90%");return PATTERN_DELAY_90;}
  if (strcmp(ps, "95%") == 0){Serial.println("PATTERN_DELAY 95%");return PATTERN_DELAY_95;}         
  if (strcmp(ps, "100%") == 0){Serial.println("PATTERN_DELAY 100%");return PATTERN_DELAY_100;}  

  return 250;

}

String  percentage_from_pattern_speed( int p_delay)
{

  if (p_delay==PATTERN_DELAY_1){Serial.println("PATTERN_DELAY 1%");return PATTERN_PERCENT_1;}
  if (p_delay==PATTERN_DELAY_5){Serial.println("PATTERN_DELAY 5%");return PATTERN_PERCENT_5;}
  if (p_delay==PATTERN_DELAY_10){Serial.println("PATTERN_DELAY 10%");return PATTERN_PERCENT_10;}
  if (p_delay==PATTERN_DELAY_15){Serial.println("PATTERN_DELAY 15%");return PATTERN_PERCENT_15;}
  if (p_delay==PATTERN_DELAY_20){Serial.println("PATTERN_DELAY 20%");return PATTERN_PERCENT_20;}
  if (p_delay==PATTERN_DELAY_25){Serial.println("PATTERN_DELAY 25%");return PATTERN_PERCENT_25;}
  if (p_delay==PATTERN_DELAY_30){Serial.println("PATTERN_DELAY 30%");return PATTERN_PERCENT_30;}
  if (p_delay==PATTERN_DELAY_35){Serial.println("PATTERN_DELAY 35%");return PATTERN_PERCENT_35;}
  if (p_delay==PATTERN_DELAY_40){Serial.println("PATTERN_DELAY 40%");return PATTERN_PERCENT_40;}
  if (p_delay==PATTERN_DELAY_45){Serial.println("PATTERN_DELAY 45%");return PATTERN_PERCENT_45;}
  if (p_delay==PATTERN_DELAY_50){Serial.println("PATTERN_DELAY 50%");return PATTERN_PERCENT_50;}
  if (p_delay==PATTERN_DELAY_55){Serial.println("PATTERN_DELAY 55%");return PATTERN_PERCENT_55;}
  if (p_delay==PATTERN_DELAY_60){Serial.println("PATTERN_DELAY 60%");return PATTERN_PERCENT_60;}
  if (p_delay==PATTERN_DELAY_65){Serial.println("PATTERN_DELAY 65%");return PATTERN_PERCENT_65;} 
  if (p_delay==PATTERN_DELAY_70){Serial.println("PATTERN_DELAY 70%");return PATTERN_PERCENT_70;}
  if (p_delay==PATTERN_DELAY_75){Serial.println("PATTERN_DELAY 75%");return PATTERN_PERCENT_75;}
  if (p_delay==PATTERN_DELAY_80){Serial.println("PATTERN_DELAY 80%");return PATTERN_PERCENT_80;}
  if (p_delay==PATTERN_DELAY_85){Serial.println("PATTERN_DELAY 85%");return PATTERN_PERCENT_85;}
  if (p_delay==PATTERN_DELAY_90){Serial.println("PATTERN_DELAY 90%");return PATTERN_PERCENT_90;}
  if (p_delay==PATTERN_DELAY_95){Serial.println("PATTERN_DELAY 95%");return PATTERN_PERCENT_95;}         
  if (p_delay==PATTERN_DELAY_100){Serial.println("PATTERN_DELAY 100%");return PATTERN_PERCENT_100;}  

  return "100%";

}

void do_accel()
{
  if (sensor_type=='m' && !sensor_found) return; // 2.7 no sensor found at start-up: nothing to read

  if (sensor_type=='m')
  {
  uint8_t sensorId;
    if (mySensor.readId(&sensorId) == 0) {
      Serial.println("sensorId: " + String(sensorId));
    } else {
      Serial.println("Cannot read sensorId");
    }

    if (mySensor.accelUpdate() == 0) {
      aX = mySensor.accelX();
      aY = mySensor.accelY();
      aZ = mySensor.accelZ();
      aSqrt = mySensor.accelSqrt();
      Serial.println("accelX: " + String(aX));
      Serial.println("accelY: " + String(aY));
      Serial.println("accelZ: " + String(aZ));
      Serial.println("accelSqrt: " + String(aSqrt));
    } else {
      Serial.println("Cannod read accel values");
    }

    if (mySensor.gyroUpdate() == 0) {
      gX = mySensor.gyroX();
      gY = mySensor.gyroY();
      gZ = mySensor.gyroZ();
      Serial.println("gyroX: " + String(gX));
      Serial.println("gyroY: " + String(gY));
      Serial.println("gyroZ: " + String(gZ));
    } else {
      Serial.println("Cannot read gyro values");
    }

    if (mySensor.magUpdate() == 0) {
      mX = mySensor.magX();
      mY = mySensor.magY();
      mZ = mySensor.magZ();
      mDirection = mySensor.magHorizDirection();
      Serial.println("magX: " + String(mX));
      Serial.println("maxY: " + String(mY));
      Serial.println("magZ: " + String(mZ));
      Serial.println("horizontal direction: " + String(mDirection));
    } else {
      Serial.println("Cannot read mag values");
    }

    Serial.println("at " + String(millis()) + "ms");
    Serial.println(""); // Add an empty line

  }
  else
  {
  
  sensors_event_t accel_event;
    sensors_event_t mag_event;
    sensors_vec_t   orientation;

    /* Calculate pitch and roll from the raw accelerometer data */
    accel.getEvent(&accel_event);
    if (dof.accelGetOrientation(&accel_event, &orientation))
    {
      /* 'orientation' should have valid .roll and .pitch fields */
      Serial.print(F("Roll: "));
      Serial.print(orientation.roll);
      Serial.print(F("; "));
      Serial.print(F("Pitch: "));
      Serial.print(orientation.pitch);
      Serial.print(F("; "));
    }
    
    /* Calculate the heading using the magnetometer */
    mag.getEvent(&mag_event);
    if (dof.magGetOrientation(SENSOR_AXIS_Z, &mag_event, &orientation))
    {
      /* 'orientation' should have valid .heading data now */
      Serial.print(F("Heading: "));
      Serial.print(orientation.heading);
      Serial.print(F("; "));
    }

    Serial.println(F(""));

    /* code */
  }

}



void hard_restart() {
  // Same as the original: 1 second watchdog, panic on timeout, then wait
  esp_task_wdt_config_t config = {};
  config.timeout_ms = 1000;
  config.idle_core_mask = (1 << 0) | (1 << 1);  // both idle tasks, as in sdkconfig
  config.trigger_panic = true;
  esp_task_wdt_reconfigure(&config);
  esp_task_wdt_add(NULL);
  while(true);
}

// Same job as the original direct TIMERG0 register writes
static void feed_hardware_watchdog() {
  wdt_hal_context_t wdt = {};
  wdt.inst = WDT_MWDT0;
  wdt.mwdt_dev = &TIMERG0;
  wdt_hal_write_protect_disable(&wdt);
  wdt_hal_feed(&wdt);
  wdt_hal_write_protect_enable(&wdt);
}

static void diag_say(const char *m)                                     // 2.7 one line to the app's diagnostics screen (20 characters at most)
{                                                                       // 2.7
  if (!deviceConnected) return;                                         // 2.7
  pTxCharacteristic.setValue(String(m));                                // 2.7
  pTxCharacteristic.notify();                                           // 2.7
}                                                                       // 2.7

// ===== Image Lab: fine-tune how images look, set live from the app =====         // 2.7
// Commands (the app's Image Lab page sends these; they can also be typed in diagnostics): // 2.7
//   *ft ?          reply with every value ("ft key=value" lines, then "ft end")      // 2.7
//   *ft key=value  set one value now, not saved (reply "ft key=value")              // 2.7
//   *ft save       keep the current values on this prop; used at every start-up     // 2.7
//   *ft undo       go back to this prop's saved values                              // 2.7
//   *ft reset      go back to the defaults for this prop type (not saved)          // 2.7
// Power limit (pwr): the prop measures each picture's heaviest column while it plays // 2.7
// and dims the whole picture evenly so that column stays under the limit.           // 2.7
// Each prop keeps its own values. One-strip props, and since 2.7.028 the dragon 'd' with // 2.7
// the settings that suit it (gam r g b sat blk dith eo flip pwr). Not fans 'f'.     // 2.7
// With every value at its neutral setting, playback is exactly as before.          // 2.7
struct ImageLab {                                                                       // 2.7
  uint8_t  magic;      // LAB_MAGIC: saved data from another layout is ignored          // 2.7
  uint16_t col;        // column time in us; 0 = the speed slider, as before            // 2.7
  uint8_t  on;         // % of the column the LEDs are lit (then black)                 // 2.7
  uint8_t  gam;        // gamma x 10: 0 = off, e.g. 18, 22, 26                          // 2.7
  uint8_t  r, g, b;    // colour balance, 255 = full                                    // 2.7
  uint8_t  sat;        // saturation %, 100 = unchanged                                 // 2.7
  uint8_t  blk;        // black level: colours darker than this are turned off          // 2.7
  uint8_t  dbl, b5, dith, eo, flip, fit; // switches, 0 / 1                             // 2.7
  uint16_t pwr;        // power limit in mA for the whole strip, 0 = off (added last: older saved values still load) // 2.7
};                                                                                      // 2.7
#define LAB_MA_R 16    // estimated mA per LED at full red / green / blue, and when off   // 2.7
#define LAB_MA_G 11    // (FastLED's usual figures; only an estimate for APA102-2020,    // 2.7
#define LAB_MA_B 15    //  so treat the pwr slider as relative and set it by eye)        // 2.7
#define LAB_MA_IDLE 1                                                                   // 2.7
#define LAB_MAGIC 0xA7                                                                  // 2.7
ImageLab lab;                                                                           // 2.7 the live values
bool lab_saved = false;        // true: the values came from this prop's saved baseline   // 2.7
bool lab_idle = true;          // true: nothing to do (neutral values), playback as before // 2.7
bool lab_one_strip = false;    // set at start-up: Image Lab works on this prop type      // 2.7
bool lab_dragon = false;       // 2.7 2.7.028 set at start-up: this is a dragon staff, which has some of the settings
static volatile uint32_t lab_dragon_new = 0;                                          // 2.7 2.7.028 goes up after each change; the drawing task then takes the values over
static ImageLab lab_d;                                                                // 2.7 2.7.028 dragon: the values being drawn with (the drawing task's own copy)
static bool lab_d_dith = false;                                                       // 2.7 2.7.028 dragon: dithering to be set before the next frame is sent
static uint32_t lab_d_ms = 0, lab_d_seen = 0;                                         // 2.7 2.7.028 dragon power limit: time of the last frame measured, ms measured so far
static uint8_t lab_gamma[256];                                                          // 2.7
static uint32_t lab_next_us = 0, lab_start_us = 0, lab_last_show_us = 0;                // 2.7
static uint8_t lab_rep = 0;                                                             // 2.7 columns doubled: 0 / 1
static CRGB *lab_tmp = nullptr;                                                         // 2.7 stretch: copy of one image row
static uint32_t lab_pwr_max = 0;   // heaviest column of this picture so far, mA of colour at full brightness // 2.7
static uint16_t lab_pwr_cols = 0;  // columns measured since the picture started        // 2.7
static bool lab_pwr_told = false;  // result sent to diagnostics for this picture          // 2.7
                                                                                        // 2.7
static void lab_type_defaults(ImageLab &L)                                              // 2.7 defaults for this prop type
{                                                                                       // 2.7
  L.magic = LAB_MAGIC; L.col = 0; L.on = 100; L.gam = 0;                                // 2.7 every type: as before, for now
  L.r = 255; L.g = 255; L.b = 255; L.sat = 100; L.blk = 0;                              // 2.7
  L.dbl = 0; L.b5 = 0; L.dith = 1; L.eo = 0; L.flip = 0; L.fit = 0;                     // 2.7
  L.pwr = 0;                                                                            // 2.7 off
  // tuned defaults per prop type go here later, e.g. if (prop_type == "1") { ... }     // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
static void lab_make_gamma(int gam)                                                     // 2.7 2.7.028 moved out of lab_changed(), same sums
{                                                                                       // 2.7
  for (int i = 0; i < 256; i++) lab_gamma[i] = (uint8_t)(powf(i / 255.0f, gam / 10.0f) * 255.0f + 0.5f); // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
static void lab_changed()                                                               // 2.7 after any change
{                                                                                       // 2.7
  lab_idle = (lab.col == 0 && lab.on == 100 && lab.gam == 0 && lab.r == 255 && lab.g == 255 && lab.b == 255 && // 2.7
              lab.sat == 100 && lab.blk == 0 && !lab.dbl && !lab.b5 && !lab.eo && !lab.flip && !lab.fit && lab.pwr == 0); // 2.7
  if (lab_dragon)                                                                       // 2.7 2.7.028 this may be the Bluetooth task: only say that something changed, see lab_dragon_tick()
  {                                                                                     // 2.7
    __sync_synchronize();                                                               // 2.7 the values are written before the count
    lab_dragon_new = lab_dragon_new + 1;                                                // 2.7
    return;                                                                             // 2.7
  }                                                                                     // 2.7
  if (lab.gam) lab_make_gamma(lab.gam);                                                 // 2.7 2.7.028 was written out here
  if (lab_one_strip) FastLED.setDither(lab.dith ? BINARY_DITHER : DISABLE_DITHER);      // 2.7 dith 1 = FastLED's default, as before
  lab_rep = 0;                                                                          // 2.7
  lab_next_us = micros();                                                               // 2.7
  lab_pwr_max = 0; lab_pwr_cols = 0; lab_pwr_told = false;                              // 2.7 measure the picture again
}                                                                                       // 2.7
                                                                                        // 2.7
static void lab_load()                                                                  // 2.7 at start-up and for *ft undo
{                                                                                       // 2.7
  lab_one_strip = !(prop_type == "d" || prop_type == "f");                              // 2.7
  lab_dragon = (prop_type == "d");                                                      // 2.7 2.7.028
  lab_type_defaults(lab);                                                               // 2.7
  lab_saved = false;                                                                    // 2.7
  ImageLab s;                                                                           // 2.7
  lab_type_defaults(s);                                                                 // 2.7 fields missing from older saved values keep their defaults
  size_t len = osHoop_preferences.getBytesLength("imglab");                             // 2.7
  if ((len == sizeof(s) || len == offsetof(ImageLab, pwr)) &&                           // 2.7 this build's size, or 2.7.004/005 (before pwr)
      osHoop_preferences.getBytes("imglab", &s, len) == len && s.magic == LAB_MAGIC)    // 2.7
  {                                                                                     // 2.7
    lab = s;                                                                            // 2.7 this prop's saved baseline
    lab_saved = true;                                                                   // 2.7
  }                                                                                     // 2.7
  lab_changed();                                                                        // 2.7
  Serial.printf("Image Lab: %s, %s\n", lab_saved ? "saved values" : "type defaults", lab_idle ? "no changes" : "active"); // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
static bool lab_set(const char *k, int v)                                               // 2.7 one value; false if the key or value is wrong
{                                                                                       // 2.7
  bool sw = (v == 0 || v == 1);                                                         // 2.7
  if (!strcmp(k, "col"))  { if (v != 0 && (v < 300 || v > 2000)) return false; lab.col = v; } // 2.7
  else if (!strcmp(k, "on"))   { if (v < 10 || v > 100) return false; lab.on = v; }     // 2.7
  else if (!strcmp(k, "gam"))  { if (v != 0 && (v < 10 || v > 30)) return false; lab.gam = v; } // 2.7
  else if (!strcmp(k, "r"))    { if (v < 0 || v > 255) return false; lab.r = v; }       // 2.7
  else if (!strcmp(k, "g"))    { if (v < 0 || v > 255) return false; lab.g = v; }       // 2.7
  else if (!strcmp(k, "b"))    { if (v < 0 || v > 255) return false; lab.b = v; }       // 2.7
  else if (!strcmp(k, "sat"))  { if (v < 0 || v > 200) return false; lab.sat = v; }     // 2.7
  else if (!strcmp(k, "blk"))  { if (v < 0 || v > 64) return false; lab.blk = v; }      // 2.7
  else if (!strcmp(k, "dbl"))  { if (!sw) return false; lab.dbl = v; }                  // 2.7
  else if (!strcmp(k, "b5"))   { if (!sw) return false; lab.b5 = v; }                   // 2.7
  else if (!strcmp(k, "dith")) { if (!sw) return false; lab.dith = v; }                 // 2.7
  else if (!strcmp(k, "eo"))   { if (!sw) return false; lab.eo = v; }                   // 2.7
  else if (!strcmp(k, "flip")) { if (!sw) return false; lab.flip = v; }                 // 2.7
  else if (!strcmp(k, "fit"))  { if (!sw) return false; lab.fit = v; }                  // 2.7
  else if (!strcmp(k, "pwr"))  { if (v != 0 && (v < 300 || v > 8000)) return false; lab.pwr = v; } // 2.7 mA, 0 = off
  else return false;                                                                    // 2.7
  return true;                                                                          // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
static void lab_say(const char *m) { diag_say(m); delay(8); }                           // 2.7 short gap so no line is lost
                                                                                        // 2.7
static bool lab_has(const char *k)                                                      // 2.7 2.7.028 does this prop type have the setting?
{                                                                                       // 2.7
  if (!lab_dragon) return true;                                                         // 2.7 one-strip props: all of them, as before
  static const char *const no[] = { "col", "on", "dbl", "b5", "fit" };                  // 2.7 the dragon has no columns, and its pictures are already scaled to the spokes
  for (const char *n : no) if (!strcmp(k, n)) return false;                             // 2.7
  return true;                                                                          // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
static void lab_send_all()                                                              // 2.7 reply to *ft ?
{                                                                                       // 2.7
  const char *k[] = { "col", "on", "gam", "r", "g", "b", "sat", "blk", "dbl", "b5", "dith", "eo", "flip", "fit", "pwr" }; // 2.7
  int v[] = { lab.col, lab.on, lab.gam, lab.r, lab.g, lab.b, lab.sat, lab.blk, lab.dbl, lab.b5, lab.dith, lab.eo, lab.flip, lab.fit, lab.pwr }; // 2.7
  char m[40];                                                                           // 2.7
  for (int i = 0; i < 15; i++) { if (!lab_has(k[i])) continue; snprintf(m, sizeof(m), "ft %s=%d", k[i], v[i]); lab_say(m); } // 2.7 2.7.028 only the settings this prop has
  lab_say(lab_saved ? "ft src=saved" : "ft src=type");                                  // 2.7
  lab_say("ft end");                                                                    // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
// 2.7.027 Fire Dragon settings (*fd), for the app's Fire Dragon page. The colours are used by // 2.7
// fire_step() in Bitmap.cpp. Changes show at once; *fd save keeps them for the next start-up. // 2.7
static void fire_load()                                                              // 2.7 at start-up; the defaults in Bitmap.cpp if never saved
{                                                                                    // 2.7
  fire_n = constrain(osHoop_preferences.getInt("fd_n", fire_n), 1, 4);               // 2.7
  fire_spin = osHoop_preferences.getBool("fd_spin", fire_spin);                      // 2.7
  fire_rate = constrain(osHoop_preferences.getInt("fd_rate", 100), 25, 300);         // 2.7 2.7.030 animation speed in %
  for (int i = 0; i < 4; i++)                                                        // 2.7
  {                                                                                  // 2.7
    char k[8];                                                                       // 2.7
    snprintf(k, sizeof(k), "fd_c%d", i + 1);                                         // 2.7
    int v = osHoop_preferences.getInt(k, -1);                                        // 2.7 hue * 65536 + strength * 256 + start speed
    if (v < 0) continue;                                                             // 2.7
    fire_col[i].hue = constrain(v >> 16, 0, 359);                                    // 2.7
    fire_col[i].sat = constrain((v >> 8) & 255, 0, 100);                             // 2.7
    fire_col[i].from = (i == 0) ? 0 : constrain(v & 255, 0, 40);                     // 2.7
  }                                                                                  // 2.7
}                                                                                    // 2.7
static void fire_say_colour(int i)                                                   // 2.7
{                                                                                    // 2.7
  char m[40];                                                                        // 2.7
  snprintf(m, sizeof(m), "fd c%d=%d,%d,%d", i + 1, fire_col[i].hue, fire_col[i].sat, fire_col[i].from); // 2.7
  lab_say(m);                                                                        // 2.7
}                                                                                    // 2.7
static void fire_command(const char *a)                                              // 2.7 the text after "*fd"
{                                                                                    // 2.7
  char m[40], k[8] = "";                                                             // 2.7
  int v = 0, c = 0, hue = 0, sat = 0, from = 0, end = 0;                             // 2.7
  while (*a == ' ') a++;                                                             // 2.7
  if (prop_type != "d") { lab_say("fd dragon only"); return; }                       // 2.7
  if (!strcmp(a, "?"))                                                               // 2.7
  {                                                                                  // 2.7
    snprintf(m, sizeof(m), "fd n=%d", fire_n); lab_say(m);                           // 2.7
    lab_say(fire_spin ? "fd spin=1" : "fd spin=0");                                  // 2.7
    for (int i = 0; i < 4; i++) fire_say_colour(i);                                  // 2.7
    snprintf(m, sizeof(m), "fd rate=%d", fire_rate); lab_say(m);                     // 2.7 2.7.030
    lab_say("fd end");                                                               // 2.7
    return;                                                                          // 2.7
  }                                                                                  // 2.7
  if (!strcmp(a, "save"))                                                            // 2.7
  {                                                                                  // 2.7
    osHoop_preferences.putInt("fd_n", fire_n);                                       // 2.7
    osHoop_preferences.putBool("fd_spin", fire_spin);                                // 2.7
    osHoop_preferences.putInt("fd_rate", fire_rate);                                 // 2.7 2.7.030
    for (int i = 0; i < 4; i++)                                                      // 2.7
    {                                                                                // 2.7
      snprintf(k, sizeof(k), "fd_c%d", i + 1);                                       // 2.7
      osHoop_preferences.putInt(k, (fire_col[i].hue << 16) | (fire_col[i].sat << 8) | fire_col[i].from); // 2.7
    }                                                                                // 2.7
    lab_say("fd saved");                                                             // 2.7
    return;                                                                          // 2.7
  }                                                                                  // 2.7
  if (sscanf(a, "n=%d%n", &v, &end) == 1 && a[end] == 0 && v >= 1 && v <= 4)         // 2.7
  {                                                                                  // 2.7
    fire_n = v;                                                                      // 2.7
    snprintf(m, sizeof(m), "fd n=%d", fire_n); lab_say(m);                           // 2.7
    return;                                                                          // 2.7
  }                                                                                  // 2.7
  if (sscanf(a, "rate=%d%n", &v, &end) == 1 && a[end] == 0 && v >= 25 && v <= 300)   // 2.7 2.7.030 animation speed in %, shows at once
  {                                                                                  // 2.7
    fire_rate = v;                                                                   // 2.7
    snprintf(m, sizeof(m), "fd rate=%d", fire_rate); lab_say(m);                     // 2.7
    return;                                                                          // 2.7
  }                                                                                  // 2.7
  if (sscanf(a, "spin=%d%n", &v, &end) == 1 && a[end] == 0 && (v == 0 || v == 1))    // 2.7
  {                                                                                  // 2.7
    fire_spin = (v == 1);                                                            // 2.7
    lab_say(fire_spin ? "fd spin=1" : "fd spin=0");                                  // 2.7
    return;                                                                          // 2.7
  }                                                                                  // 2.7
  if (sscanf(a, "c%d=%d,%d,%d%n", &c, &hue, &sat, &from, &end) == 4 && a[end] == 0 && c >= 1 && c <= 4 // 2.7
      && hue >= 0 && hue <= 359 && sat >= 0 && sat <= 100 && from >= 0 && from <= 40) // 2.7
  {                                                                                  // 2.7
    fire_col[c - 1].hue = hue;                                                       // 2.7
    fire_col[c - 1].sat = sat;                                                       // 2.7
    fire_col[c - 1].from = (c == 1) ? 0 : from;                                      // 2.7 colour 1 always starts from a standstill
    fire_say_colour(c - 1);                                                          // 2.7
    return;                                                                          // 2.7
  }                                                                                  // 2.7
  lab_say("fd err");                                                                 // 2.7
}                                                                                    // 2.7
                                                                                     // 2.7
static void lab_command(const char *a)                                                  // 2.7 the text after "*ft"
{                                                                                       // 2.7
  while (*a == ' ') a++;                                                                // 2.7
  char m[40];                                                                           // 2.7
  if (!lab_one_strip && !lab_dragon) { lab_say("ft err type"); lab_say("ft end"); return; } // 2.7 fans (2.7.028: the dragon is let in)
  if (!strcmp(a, "?")) { lab_send_all(); return; }                                      // 2.7
  if (!strcmp(a, "save"))                                                               // 2.7
  {                                                                                     // 2.7
    lab.magic = LAB_MAGIC;                                                              // 2.7
    osHoop_preferences.putBytes("imglab", &lab, sizeof(lab));                           // 2.7 kept on this prop
    lab_saved = true;                                                                   // 2.7
    Serial.println("Image Lab: saved");                                                 // 2.7
    lab_say("ft saved");                                                                // 2.7
    return;                                                                             // 2.7
  }                                                                                     // 2.7
  if (!strcmp(a, "undo")) { lab_load(); lab_say("ft undone"); return; }                 // 2.7
  if (!strcmp(a, "reset")) { lab_type_defaults(lab); lab_saved = false; lab_changed(); lab_say("ft reset"); return; } // 2.7
  char key[8]; int val;                                                                 // 2.7
  if (sscanf(a, "%7[a-z0-9]=%d", key, &val) == 2 && lab_has(key) && lab_set(key, val))                  // 2.7
  {                                                                                     // 2.7
    lab_changed();                                                                      // 2.7
    snprintf(m, sizeof(m), "ft %s=%d", key, val);                                       // 2.7 echo, so the app knows it arrived
    lab_say(m);                                                                         // 2.7
    return;                                                                             // 2.7
  }                                                                                     // 2.7
  snprintf(m, sizeof(m), "ft err %.12s", a);                                            // 2.7
  lab_say(m);                                                                           // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
static uint8_t lab_power_brightness(uint8_t b8)                                         // 2.7 brightness to use so the heaviest column stays under lab.pwr
{                                                                                       // 2.7
  uint32_t limit = lab_dragon ? lab_d.pwr : lab.pwr;                                    // 2.7 2.7.028 the dragon draws with its own copy
  if (!limit || lab_pwr_max == 0 || b8 == 0) return b8;                                 // 2.7 was lab.pwr
  uint32_t idle = LAB_MA_IDLE * number_leds * (lab_dragon ? dragon_spokes : 1);                     // 2.7 drawn even when the LEDs are off (2.7.028: all three spokes)
  uint32_t colour = lab_pwr_max * b8 / 255;                                             // 2.7 heaviest column at this brightness
  if (colour + idle <= limit) return b8;                                                // 2.7 under the limit: no change
  if (limit <= idle) return 1;                                                          // 2.7
  uint32_t use = (uint32_t)b8 * (limit - idle) / colour;                                // 2.7 dim evenly
  return use < 1 ? 1 : (uint8_t)use;                                                    // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
static inline CRGB lab_colour(const ImageLab &L, bool bal, CRGB c)                      // 2.7 2.7.028 one colour: black level, saturation, balance, gamma (moved here from lab_after_draw(), same sums)
{                                                                                       // 2.7
  if (L.blk && c.r < L.blk && c.g < L.blk && c.b < L.blk) return CRGB::Black;           // 2.7
  if (L.sat != 100)                                                                     // 2.7
  {                                                                                     // 2.7
    int l = (c.r * 77 + c.g * 150 + c.b * 29) >> 8;                                     // 2.7 brightness of this colour
    c.r = constrain(l + (c.r - l) * L.sat / 100, 0, 255);                               // 2.7
    c.g = constrain(l + (c.g - l) * L.sat / 100, 0, 255);                               // 2.7
    c.b = constrain(l + (c.b - l) * L.sat / 100, 0, 255);                               // 2.7
  }                                                                                     // 2.7
  if (bal) { c.r = scale8(c.r, L.r); c.g = scale8(c.g, L.g); c.b = scale8(c.b, L.b); }  // 2.7
  if (L.gam) { c.r = lab_gamma[c.r]; c.g = lab_gamma[c.g]; c.b = lab_gamma[c.b]; }      // 2.7
  return c;                                                                             // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
// 2.7.028 Image Lab on the dragon. The colours are changed in the picture's colour table // 2.7
// (Bitmap.cpp), flip and every-other-LED while the spokes are drawn, and the power limit // 2.7
// counts all three spokes. The *dup spoke and the rest rainbow are left alone.         // 2.7
bool dragon_tint = false, dragon_flip = false, dragon_eo = false;                       // 2.7 see Bitmap.h
uint32_t dragon_lab_count = 0;                                                          // 2.7
CRGB lab_dragon_colour(CRGB c)                                                          // 2.7
{                                                                                       // 2.7
  return lab_colour(lab_d, lab_d.r != 255 || lab_d.g != 255 || lab_d.b != 255, c);      // 2.7
}                                                                                       // 2.7
static void lab_dragon_measure_again()                                                  // 2.7
{                                                                                       // 2.7
  lab_pwr_max = 0; lab_pwr_told = false; lab_d_seen = 0; lab_d_ms = millis();           // 2.7
}                                                                                       // 2.7
void lab_dragon_tick()                                                                  // 2.7 from dragonDraw(), so always the drawing task
{                                                                                       // 2.7
  uint32_t n = lab_dragon_new;                                                          // 2.7 read first: a change during the copy is picked up next time
  if (n == dragon_lab_count) return;                                                    // 2.7
  __sync_synchronize();                                                                 // 2.7
  uint8_t gam = lab_d.gam;                                                              // 2.7
  lab_d = lab;                                                                          // 2.7
  if (lab_d.gam && lab_d.gam != gam) lab_make_gamma(lab_d.gam);                         // 2.7
  dragon_tint = (lab_d.gam || lab_d.r != 255 || lab_d.g != 255 || lab_d.b != 255 || lab_d.sat != 100 || lab_d.blk); // 2.7
  dragon_flip = lab_d.flip; dragon_eo = lab_d.eo;                                       // 2.7
  lab_d_dith = true;                                                                    // 2.7
  lab_dragon_measure_again();                                                           // 2.7
  dragon_lab_count = n;                                                                 // 2.7
}                                                                                       // 2.7
static bool lab_dragon_busy()                                                           // 2.7 the spokes show the *dup spoke or the rainbow, not the picture
{                                                                                       // 2.7
  return dragon_resting || dragon_up_cal_ms != 0 || dragon_up_done_ms != 0;             // 2.7
}                                                                                       // 2.7
// 2.7.034 When a picture ends: LEDs to black, so its last frame isn't seen standing still while the // 2.7
// next one loads. Not while the dragon shows the rest or start-up rainbow or the *dup spoke.  // 2.7
static void picture_end_black(bool same)                                                // 2.7 2.7.035 same: the next step shows the same picture, so no blink
{                                                                                       // 2.7
  if (same) return;                                                                     // 2.7
  if (currentBitmap.dragon && (lab_dragon_busy() || dragon_startup_on)) return;         // 2.7
  FastLED.clearData();                                                                  // 2.7 every strip
  FastLED.show();                                                                       // 2.7
}                                                                                       // 2.7
static void lab_dragon_power()                                                          // 2.7 heaviest frame of this picture so far, all three spokes
{                                                                                       // 2.7
  static uint32_t pic = 0;                                                              // 2.7
  if (pic != currentBitmap.dragon_pic) { pic = currentBitmap.dragon_pic; lab_dragon_measure_again(); } // 2.7 new picture
  uint32_t now = millis(), gone = now - lab_d_ms;                                       // 2.7
  lab_d_ms = now;                                                                       // 2.7
  if (!lab_d.pwr || lab_dragon_busy()) return;                                          // 2.7
  const CRGB *spokes[4] = { leds, leds_spoke_2, leds_spoke_3, leds_spoke_4 };                         // 2.7
  uint32_t sum = 0;                                                                     // 2.7
  for (int k = 0; k < dragon_spokes; k++)                                                         // 2.7
    for (int i = 0; i < number_leds; i++) sum += spokes[k][i].r * LAB_MA_R + spokes[k][i].g * LAB_MA_G + spokes[k][i].b * LAB_MA_B; // 2.7
  sum /= 255;                                                                           // 2.7 mA of colour at full brightness
  if (sum > lab_pwr_max) lab_pwr_max = sum;                                             // 2.7 only goes up, so the dimming settles and stays even
  if (lab_pwr_told) return;                                                             // 2.7
  lab_d_seen += gone < 100 ? gone : 100;                                                // 2.7 a pause doesn't count as time measured
  uint32_t full = (uint32_t)currentBitmap.animFrames() * currentBitmap.animMs();        // 2.7 one loop of an animation
  if (lab_d_seen < (full ? full : 1000)) return;                                        // 2.7 or one second of a still picture
  lab_pwr_told = true;                                                                  // 2.7
  uint8_t b8 = FastLED.getBrightness();                                                 // 2.7
  uint32_t need = LAB_MA_IDLE * number_leds * dragon_spokes + lab_pwr_max * b8 / 255;               // 2.7 heaviest frame at this brightness
  uint32_t pct = b8 ? (uint32_t)lab_power_brightness(b8) * 100 / b8 : 100;              // 2.7
  char m[40];                                                                           // 2.7 same lines as the other props
  if (pct >= 100) snprintf(m, sizeof(m), "pwr %lumA ok", (unsigned long)need);          // 2.7
  else snprintf(m, sizeof(m), "pwr %lumA->%lu%%", (unsigned long)need, (unsigned long)pct); // 2.7
  Serial.printf("Image Lab power: heaviest frame about %lu mA, limit %u mA, shown at %lu%%\n", (unsigned long)need, lab_d.pwr, (unsigned long)(pct > 100 ? 100 : pct)); // 2.7
  diag_say(m);                                                                          // 2.7
}                                                                                       // 2.7
static void lab_dragon_show()                                                           // 2.7 FastLED.show() with the dithering and power limit settings
{                                                                                       // 2.7
  if (lab_d_dith) { lab_d_dith = false; FastLED.setDither(lab_d.dith ? BINARY_DITHER : DISABLE_DITHER); } // 2.7
  uint8_t b8 = FastLED.getBrightness(), use = lab_dragon_busy() ? b8 : lab_power_brightness(b8); // 2.7
  if (use == b8) { FastLED.show(); return; }                                            // 2.7 no limit needed: as before
  FastLED.setBrightness(use);                                                           // 2.7
  FastLED.show();                                                                       // 2.7
  FastLED.setBrightness(b8);                                                            // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
static void lab_after_draw()                                                            // 2.7 change leds[] after displayRow, before show
{                                                                                       // 2.7
  if (currentBitmap.dragon) { lab_dragon_power(); return; }                             // 2.7 2.7.028
  if (lab_idle || !lab_one_strip || currentBitmap.dragon) return;                       // 2.7 as before
  int n = number_leds;                                                                  // 2.7
  if (currentBitmap.just_loaded) { lab_pwr_max = 0; lab_pwr_cols = 0; lab_pwr_told = false; } // 2.7 new picture: measure it again
  if (lab.fit)                                                                          // 2.7 stretch a narrow image instead of repeating it
  {                                                                                     // 2.7
    int w = currentBitmap.getWidth();                                                   // 2.7 leds[0..w-1] hold one whole image row
    if (w > 0 && w < n)                                                                 // 2.7
    {                                                                                   // 2.7
      if (!lab_tmp) lab_tmp = (CRGB *)malloc(n * sizeof(CRGB));                         // 2.7
      if (lab_tmp)                                                                      // 2.7
      {                                                                                 // 2.7
        for (int j = 0; j < w; j++) lab_tmp[j] = leds[j];                               // 2.7 copy the row (memcpy is ambiguous with FastLED's own)
        for (int j = 0; j < n; j++) leds[j] = lab_tmp[(uint32_t)j * w / n];             // 2.7
      }                                                                                 // 2.7
    }                                                                                   // 2.7
  }                                                                                     // 2.7
  if (lab.flip)                                                                         // 2.7 tip <-> handle
    for (int i = 0; i < n / 2; i++) { CRGB t = leds[i]; leds[i] = leds[n - 1 - i]; leds[n - 1 - i] = t; } // 2.7
  bool bal = (lab.r != 255 || lab.g != 255 || lab.b != 255);                            // 2.7
  if (lab.blk || lab.sat != 100 || bal || lab.gam)                                      // 2.7
    for (int i = 0; i < n; i++) leds[i] = lab_colour(lab, bal, leds[i]);                // 2.7 2.7.028 the sums are now in lab_colour(), shared with the dragon
  if (lab.eo) for (int i = 1; i < n; i += 2) leds[i] = CRGB::Black;                     // 2.7 every other LED off
  if (lab.pwr)                                                                          // 2.7 power limit: measure this column
  {                                                                                     // 2.7
    uint32_t sum = 0;                                                                   // 2.7
    for (int i = 0; i < n; i++) sum += leds[i].r * LAB_MA_R + leds[i].g * LAB_MA_G + leds[i].b * LAB_MA_B; // 2.7
    sum /= 255;                                                                         // 2.7 mA of colour at full brightness
    if (sum > lab_pwr_max) lab_pwr_max = sum;                                           // 2.7 only goes up, so the dimming settles and stays even
    uint16_t h = currentBitmap.getHeight();                                             // 2.7
    uint16_t full = (h > 0) ? h : 256;                                                  // 2.7 columns in one pass: the whole picture (was at most 256, 8-bit tick)
    if (!lab_pwr_told && ++lab_pwr_cols >= full)                                        // 2.7 the whole picture has been seen once
    {                                                                                   // 2.7
      lab_pwr_told = true;                                                              // 2.7
      uint8_t b8 = FastLED.getBrightness();                                             // 2.7
      uint32_t need = LAB_MA_IDLE * n + lab_pwr_max * b8 / 255;                         // 2.7 heaviest column at this brightness
      uint32_t pct = b8 ? (uint32_t)lab_power_brightness(b8) * 100 / b8 : 100;          // 2.7
      char m[40];                                                                       // 2.7
      if (pct >= 100) snprintf(m, sizeof(m), "pwr %lumA ok", (unsigned long)need);      // 2.7
      else snprintf(m, sizeof(m), "pwr %lumA->%lu%%", (unsigned long)need, (unsigned long)pct); // 2.7
      Serial.printf("Image Lab power: heaviest column about %lu mA, limit %u mA, shown at %lu%%\n", (unsigned long)need, lab.pwr, (unsigned long)(pct > 100 ? 100 : pct)); // 2.7
      diag_say(m);                                                                      // 2.7
    }                                                                                   // 2.7
  }                                                                                     // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
static uint32_t lab_show(uint32_t slider_us)                                            // 2.7 replaces FastLED.show(); returns the send time
{                                                                                       // 2.7
  if (lab_idle || !lab_one_strip || currentBitmap.dragon)                               // 2.7 as before
  {                                                                                     // 2.7
    uint32_t t = micros();                                                              // 2.7
    if (currentBitmap.dragon) lab_dragon_show(); else                                   // 2.7 2.7.028
    FastLED.show();                                                                     // 2.7
    return micros() - t;                                                                // 2.7
  }                                                                                     // 2.7
  if (lab.col)                                                                          // 2.7 fixed column time
  {                                                                                     // 2.7
    if ((int32_t)(micros() - lab_next_us) > (int32_t)lab.col * 4) lab_next_us = micros(); // 2.7 after a pause: start from now
    while ((int32_t)(micros() - lab_next_us) < 0) { }                                   // 2.7 wait for this column's start
    lab_next_us += lab.col;                                                             // 2.7
  }                                                                                     // 2.7
  lab_start_us = micros();                                                              // 2.7
  uint8_t b8 = FastLED.getBrightness();                                                 // 2.7 the app's brightness (or the fade)
  uint8_t use = lab_power_brightness(b8);                                               // 2.7 lower if the power limit needs it
  if (lab.b5 && led_poi128)                                                             // 2.7 brightness by the APA102 5-bit value (fast driver only)
  {                                                                                     // 2.7
    led_global5 = (use * 31 + 254) / 255;                                               // 2.7
    FastLED.setBrightness(255);                                                         // 2.7 colours sent at full depth
    FastLED.show();                                                                     // 2.7
    FastLED.setBrightness(b8);                                                          // 2.7
    led_global5 = 31;                                                                   // 2.7
  }                                                                                     // 2.7
  else if (use != b8)                                                                   // 2.7 power limit
  {                                                                                     // 2.7
    FastLED.setBrightness(use);                                                         // 2.7
    FastLED.show();                                                                     // 2.7
    FastLED.setBrightness(b8);                                                          // 2.7
  }                                                                                     // 2.7
  else FastLED.show();                                                                  // 2.7
  lab_last_show_us = micros() - lab_start_us;                                           // 2.7
  if (lab.on < 100)                                                                     // 2.7 on-time: black for the rest of the column
  {                                                                                     // 2.7
    uint32_t period = lab.col ? lab.col : lab_last_show_us + slider_us;                 // 2.7
    uint32_t on_us = period * lab.on / 100;                                             // 2.7
    while (micros() - lab_start_us < on_us) { }                                         // 2.7
    FastLED.showColor(CRGB::Black);                                                     // 2.7 leds[] is left as it is
  }                                                                                     // 2.7
  return lab_last_show_us;                                                              // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
static bool lab_advance()                                                               // 2.7 replaces tick++: false = show this column again
{                                                                                       // 2.7
  if (lab_idle || !lab.dbl || !lab_one_strip || currentBitmap.dragon) return true;      // 2.7 as before
  lab_rep ^= 1;                                                                         // 2.7
  return lab_rep == 0;                                                                  // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
static void lab_wait(uint32_t us)                                                       // 2.7 replaces delayMicroseconds() after a column
{                                                                                       // 2.7
  if (lab_idle || !lab_one_strip || currentBitmap.dragon) { delayMicroseconds(us); return; } // 2.7 as before
  if (lab.col) return;                                                                  // 2.7 the column timer in lab_show() sets the pace
  uint32_t target = lab_last_show_us + us;                                              // 2.7 same column time as before
  uint32_t done = micros() - lab_start_us;                                              // 2.7
  if (done < target) delayMicroseconds(target - done);                                  // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
void process_characteristic(std::string rxValue )
{
  


    const char *chr = rxValue.c_str();

#ifdef HOOP_DEBUG
if (!incoming_pattern && !incoming_sequence) { // 2.7 not for every piece of a pattern or sequence upload (about 20 ms of printing per piece slowed uploads)
Serial.print("Incoming BLE >");
Serial.print(mask_message(rxValue).c_str());
Serial.print("< ");
Serial.print("Incoming BLE length>");
Serial.print(rxValue.length());
Serial.println("<");
} // 2.7
#endif
    // the app's reply to "update finished" - only taken while the update is waiting for it
    if (update_handle_app_reply(rxValue.data(), rxValue.length())) return;
//bool is_malloced=false;

//uint8_t *pattern_to_save;

    if (incoming_pattern)
    {
      File pattern_file;

    #ifdef HOOP_DEBUG
      // Serial.println("Processing Pattern."); // 2.7 2.7.044 removed: printed for every piece of an upload
    #endif


     if (stream_upload) // 2.7 big upload: write this piece straight to flash
     { // 2.7
       int len = rxValue.length(); // 2.7
       if (current_byte + len > number_bytes) len = number_bytes - current_byte; // 2.7 never more than the size given
       if (pattern_to_save == nullptr || !stream_file) pattern_data_lost = true; // 2.7 update running, or no file
       else if (len > 0 && stream_file.write((const uint8_t *)chr, len) != (size_t)len) pattern_data_lost = true; // 2.7 write failed (storage full?)
       current_byte += rxValue.length(); // 2.7
     } // 2.7
     else // 2.7 small upload: into the RAM buffer as before
     for (int f =0;f<rxValue.length();f++)
     {
       //pattern_to_save[current_byte]=chr[f];
       if (pattern_to_save != nullptr)
       {
         pattern_to_save[current_byte]=chr[f];
       }
       else
       {
         pattern_data_lost = true;
       }
       current_byte++;

     } 
    // current_byte=current_byte+rxValue.length();
    // 2.7 per-piece current_byte / number_bytes prints removed (they slowed uploads); one line at the start and end instead
    //#ifdef HOOP_DEBUG // 2.7
    // Serial.println("current_byte"); // 2.7
    // Serial.println(current_byte); // 2.7
    // Serial.println("number_bytes"); // 2.7
    // Serial.println(number_bytes); // 2.7
    //#endif // 2.7

     if (current_byte>=number_bytes && pattern_data_lost)
     {
       // part of this image arrived during an update: throw it away, save nothing
       Serial.println("Update: image ignored, it was sent during an update. Send it again.");
       #ifdef HOOP_DEBUG // 2.7
       Serial.printf("Upload: failed, %d bytes after %u ms\n", current_byte, (unsigned)(millis() - upload_start_ms)); // 2.7
       #endif // 2.7
       if (stream_upload) { Serial.println("Upload: big upload failed (update running, or storage full?) - nothing saved"); stream_upload_abort(); } // 2.7
       current_byte=0;
       incoming_pattern=false;
       pattern_data_lost=false;
     }
     else if (current_byte>=number_bytes)
     {
       #ifdef HOOP_DEBUG
       { uint32_t ums = millis() - upload_start_ms; // 2.7 one line for the whole upload
         Serial.printf("Upload: finished, %d bytes in %u ms (%.1f KB/s), free memory %u, largest block %u\n", current_byte, (unsigned)ums, // 2.7
                       ums ? current_byte / (float)ums : 0.0f, (unsigned)ESP.getFreeHeap(), (unsigned)ESP.getMaxAllocHeap()); } // 2.7
       Serial.println("Pattern Received - Writing File.");
 #endif
       // 2.7 Prop full: don't save a new pattern once MAX_PATTERNS are stored
       // (replacing one that is already there is fine). Tell the app.
       if (!SPIFFS.exists("/"+pattern_name) && count_pattern_files() - (stream_upload ? 1 : 0) >= MAX_PATTERNS) // 2.7 the temporary file isn't a pattern
       { // 2.7
         if (stream_upload) stream_upload_abort(); // 2.7
         Serial.println("Pattern not saved: prop is full (" + String(MAX_PATTERNS) + " patterns)"); // 2.7
         std::string full = "{-x" + std::string(String(MAX_PATTERNS).c_str()); // 2.7
         pTxCharacteristic.setValue(String(full.c_str())); // 2.7
         pTxCharacteristic.notify(); // 2.7
         current_byte=0; // 2.7
         incoming_pattern=false; // 2.7
         return; // 2.7
       } // 2.7
       display_image=pattern_name;
       pattern_name="/"+pattern_name;

       if (stream_upload) // 2.7 already in flash: replace any old pattern with it
       { // 2.7
         stream_file.close(); // 2.7
         if (SPIFFS.exists(pattern_name)) SPIFFS.remove(pattern_name); // 2.7
         if (SPIFFS.rename(UPLOAD_TMP, pattern_name)) Serial.println("Upload: big upload saved, " + String(number_bytes) + " bytes"); // 2.7
         else { Serial.println("Upload: could not rename the big upload"); SPIFFS.remove(UPLOAD_TMP); } // 2.7
         stream_upload = false; // 2.7
       } // 2.7
       else { // 2.7 small upload: written from the RAM buffer as before
       pattern_file=SPIFFS.open(pattern_name, "w");
      


  if (pattern_file.write(pattern_to_save,number_bytes)) {
       #ifdef HOOP_DEBUG

        Serial.println("File was written");
        #endif
  } else {
      #ifdef HOOP_DEBUG

    Serial.println("File write failed");
    #endif
  }
       pattern_file.close(); // 2.7 moved up from below (inside the small-upload part)
       } // 2.7
       current_byte=0;
       incoming_pattern=false;
     //  is_malloced=false;       
#ifdef PATTERN_DIAG // 2.7
       { // 2.7 check the file just saved
         File chk = SPIFFS.open(pattern_name, "r"); // 2.7
         if (chk) { Serial.print("Pattern diag: uploaded -> "); pattern_diag_file(chk); chk.close(); } // 2.7
         else Serial.println("Pattern diag: uploaded file could not be opened: " + pattern_name); // 2.7
       } // 2.7
#endif // 2.7

      #ifdef HOOP_DEBUG

       Serial.println("File added");
       Serial.println("command is now");
       
       Serial.println(command);
      #endif       
      
      const size_t CAPACITY = JSON_ARRAY_SIZE(7);

     StaticJsonDocument<CAPACITY> doc;

     JsonArray array = doc.to<JsonArray>();
   //  JsonArray array1 = doc.to<JsonArray>();
   //  array.set(array1);
     
      array.add (display_image);
      array.add ("filepat");
      array.add(10);
      array.add(brightness);
      array.add(percentage_from_pattern_speed(pattern_delay));
  
      display_image_parameters="";
      serializeJson(doc, display_image_parameters);

       serializeJson(doc, Serial);
Serial.println("in upload of pattern  ");
Serial.println("display_image_parameters  are ");
Serial.println(display_image_parameters);


      command='@';
       }
     }
     else
     {
      if (incoming_sequence)
      {
        command='z';
        File sequence_file;

          #ifdef HOOP_DEBUG
            Serial.println("Processing Sequence.");
          #endif

          for (int f =0;f<rxValue.length();f++)
          {
                  //pattern_to_save[current_byte]=chr[f];
               sequence_to_save[current_byte]=chr[f];
              current_byte++;
          } 
                // current_byte=current_byte+rxValue.length();
                // 2.7 per-piece current_byte / number_bytes prints removed (they slowed uploads); one line at the start and end instead
                //#ifdef HOOP_DEBUG // 2.7
                //Serial.println("current_byte"); // 2.7
                //Serial.println(current_byte); // 2.7
                //Serial.println("number_bytes"); // 2.7
                //Serial.println(number_bytes_seq); // 2.7
                //#endif // 2.7

                if (current_byte>=number_bytes_seq)
                {
                  #ifdef HOOP_DEBUG
                  Serial.printf("Upload: sequence finished, %d bytes in %u ms\n", current_byte, (unsigned)(millis() - upload_start_ms)); // 2.7
                  Serial.println("Sequence Received - Writing File.");
                  #endif
                 // display_image=pattern_name;
                //  pattern_name="/"+pattern_name;

                  sequence_file=SPIFFS.open(SEQUENCE_FILENAME, "w");
                  
                  for (int f =0;f<number_bytes_seq;f++)
                {
                //  int i=int(chr[pattern_to_save[current_byte]]);
              /*Serial.print("Character in File at ");
              Serial.print(f);
            int i=int(pattern_to_save[f]);
              Serial.print(" is ");
              Serial.print(i);    
              Serial.print(" is ");
              Serial.println(pattern_to_save[f]);
              */
                //   pattern_to_save[current_byte]=chr[f];
                  
                } 

              if (sequence_file.write(sequence_to_save,number_bytes_seq)) {
                #ifdef HOOP_DEBUG

                    Serial.println("File was written");
                    #endif
              } else {
                #ifdef HOOP_DEBUG
                Serial.println("File write failed");
                #endif
              }

          //    Serial.println(sequence_to_save);

                  current_byte=0;
                  incoming_sequence=false;
                //  is_malloced=false;       
                  sequence_file.close();
#ifdef HOOP_DEBUG
                  Serial.println("Sequence File added");
                  Serial.println("command is now");
                  Serial.println(command);
#endif
                  delay(1000);
                  command='s';
 

          }
      }
      else
      {
         #ifdef HOOP_DEBUG
         Serial.println("not pattern or seq:");
         #endif

        if (rxValue == "*pins1" || rxValue == "*pins2" || rxValue == "*pins3") // 2.7 diagnostics screen: choose the LED strip pins ('*' starts no other command)
        {                                                                    // 2.7
          if (prop_type == "d" || prop_type == "f")                          // 2.7
          {                                                                  // 2.7
            Serial.println("Pins: not changed, three-spoke props use all three pin pairs"); // 2.7
            diag_say("pins: not on d / f");                                  // 2.7
          }                                                                  // 2.7
          else                                                               // 2.7
          {                                                                  // 2.7
            int p = chr[5] - '0';                                            // 2.7 1, 2 or 3
            osHoop_preferences.putInt("led_pins", p);                        // 2.7 kept for the next start-up
            Serial.printf("Pins: LED strip set to pins%d, restarting to use them\n", p); // 2.7
            diag_say(p == 1 ? "pins1 saved, restart" : (p == 2 ? "pins2 saved, restart" : "pins3 saved, restart")); // 2.7
            delay(500);                                                      // 2.7 same as the prop type change
            esp_restart();                                                   // 2.7 the strip pins are only set at start-up
          }                                                                  // 2.7
          return;                                                            // 2.7 nothing else to do with this message
        }                                                                    // 2.7

        if (rxValue == "*dx" || rxValue == "*dy" || rxValue == "*dz")                // 2.7 2.7.014 diagnostics screen: dragon, choose the gyro axis it spins about
        {                                                                            // 2.7
          if (prop_type != "d")                                                      // 2.7
          {                                                                          // 2.7
            Serial.println("Dragon axis: not changed, only for the dragon staff (type d)"); // 2.7
            diag_say("axis: dragon only");                                           // 2.7
          }                                                                          // 2.7
          else                                                                       // 2.7
          {                                                                          // 2.7
            if (dragon_spin_axis != chr[2] - 'x') { dragon_up_set = false; osHoop_preferences.remove("dragon_up"); } // 2.7 2.7.016 upright was measured on the old axis: do *dup again
            dragon_spin_axis = chr[2] - 'x';                                         // 2.7 0 x, 1 y, 2 z; used straight away, no restart
            osHoop_preferences.putInt("dragon_axis", dragon_spin_axis);              // 2.7 kept for the next start-up
            Serial.printf("Dragon axis: gyro %c (saved)\n", chr[2]);                 // 2.7
            diag_say(chr[2] == 'x' ? "axis x saved" : (chr[2] == 'y' ? "axis y saved" : "axis z saved")); // 2.7
          }                                                                          // 2.7
          return;                                                                    // 2.7 nothing else to do with this message
        }                                                                            // 2.7
                                                                                     // 2.7
        if (rxValue == "*dup" || rxValue == "*dup0")                                 // 2.7 2.7.016 diagnostics screen: dragon, keep pictures upright (*dup0: off)
        {                                                                            // 2.7
          if (prop_type != "d") diag_say("up: dragon only");                         // 2.7
          else if (rxValue == "*dup0")                                               // 2.7
          {                                                                          // 2.7
            dragon_up_cal_ms = 0; dragon_up_set = false;                             // 2.7
            osHoop_preferences.remove("dragon_up");                                  // 2.7
            diag_say("upright off");                                                 // 2.7
          }                                                                          // 2.7
          else if (!sensor_found) diag_say("up: no sensor");                         // 2.7
          else                                                                       // 2.7
          {                                                                          // 2.7
            uint32_t t = millis();                                                   // 2.7
            dragon_up_cal_ms = t ? t : 1;                                            // 2.7 dragon_up_tick() does the rest while a picture plays
            diag_say("green spoke up, hold");                                        // 2.7
          }                                                                          // 2.7
          return;                                                                    // 2.7 nothing else to do with this message
        }                                                                            // 2.7
                                                                                     // 2.7
        if (rxValue.compare(0, 6, "*live=") == 0)                                    // 2.7 2.7.056 dragon: the staff's angle for the app's Live Motion page
        {                                                                            // 2.7
          live_command(rxValue.c_str() + 6, rx_conn);                                // 2.7
          return;                                                                    // 2.7 nothing else to do with this message
        }                                                                            // 2.7
                                                                                     // 2.7
        if (rxValue.compare(0, 7, "*drest=") == 0)                                   // 2.7 2.7.045 dragon: standby on/off, seconds, sensitivity
        {                                                                            // 2.7
          rest_command(rxValue.c_str() + 7);                                         // 2.7
          return;                                                                    // 2.7 nothing else to do with this message
        }                                                                            // 2.7
                                                                                     // 2.7
        if (rxValue.compare(0, 7, "*dtrim=") == 0)                                   // 2.7 2.7.021 dragon: turn the upright picture a little, e.g. *dtrim=5 or *dtrim=-5 (the app's slider)
        {                                                                            // 2.7
          const char *v = chr + 7;                                                   // 2.7
          if (prop_type != "d") diag_say("trim: dragon only");                       // 2.7
          else if (!dragon_up_set) diag_say("trim: do *dup first");                  // 2.7
          else if (!isDigit(v[0]) && !(v[0] == '-' && isDigit(v[1]))) diag_say("trim: not a number"); // 2.7
          else                                                                       // 2.7
          {                                                                          // 2.7
            dragon_trim = constrain(atoi(v), -180, 180);                             // 2.7 dragon_up_tick() turns the picture
            osHoop_preferences.putInt("dragon_trim", dragon_trim);                   // 2.7 kept for the next start-up
            char m[24];                                                              // 2.7
            snprintf(m, sizeof(m), "trim %d deg", (int)dragon_trim);                 // 2.7
            diag_say(m);                                                             // 2.7
          }                                                                          // 2.7
          return;                                                                    // 2.7 nothing else to do with this message
        }                                                                            // 2.7
                                                                                     // 2.7
        if (rxValue.compare(0, 7, "*dsize=") == 0)                                   // 2.7 2.7.051 dragon: centre and full diameter. Any prop type, as *dspokes
        {                                                                            // 2.7
          dsize_command(rxValue.c_str() + 7);                                        // 2.7
          return;                                                                    // 2.7 nothing else to do with this message
        }                                                                            // 2.7
                                                                                     // 2.7
        if (rxValue.compare(0, 9, "*dspokes=") == 0)                                 // 2.7 2.7.037 dragon: 3 or 4 spokes. Any prop type: a new prop is still type h when the app sends this
        {                                                                            // 2.7
          if (rxValue == "*dspokes=3" || rxValue == "*dspokes=4")                    // 2.7
          {                                                                          // 2.7
            dragon_spokes_saved = chr[9] - '0';                                      // 2.7 used from the next start-up; no restart here, the app sends ~ next
            osHoop_preferences.putInt("dragon_spokes", dragon_spokes_saved);         // 2.7
            Serial.printf("Dragon spokes: %d saved, used from the next start-up\n", (int)dragon_spokes_saved);// 2.7
            diag_say(dragon_spokes_saved == 4 ? "spokes 4" : "spokes 3");            // 2.7
          }                                                                          // 2.7
          else diag_say("spokes: 3 or 4");                                           // 2.7
          return;                                                                    // 2.7 nothing else to do with this message
        }                                                                            // 2.7
                                                                                     // 2.7
        if (rxValue == "*dpins4")                                                    // 2.7 2.7.038 diagnostics screen: 4-spoke dragon, swap the spoke 2 and spoke 4 pins
        {                                                                            // 2.7
          if (prop_type != "d")                                                      // 2.7
          {                                                                          // 2.7
            Serial.println("Dragon pins: not changed, only for the dragon staff (type d)"); // 2.7
            diag_say("dpins4: dragon only");                                         // 2.7
          }                                                                          // 2.7
          else                                                                       // 2.7
          {                                                                          // 2.7
            bool swap = !osHoop_preferences.getBool("dragon_swap24", false);         // 2.7 each *dpins4 changes it over
            osHoop_preferences.putBool("dragon_swap24", swap);                       // 2.7 kept for the next start-up
            Serial.printf("Dragon pins: spokes 2 and 4 %s (used with 4 spokes), restarting\n", swap ? "swapped" : "normal"); // 2.7
            diag_say(swap ? "2-4 swapped, restart" : "2-4 normal, restart");         // 2.7 20 characters at most
            delay(500);                                                              // 2.7 same as *dpins
            esp_restart();                                                           // 2.7 the pins are only set at start-up
          }                                                                          // 2.7
          return;                                                                    // 2.7 nothing else to do with this message
        }                                                                            // 2.7
                                                                                     // 2.7
        if (rxValue == "*dpins")                                                     // 2.7 2.7.011 diagnostics screen: dragon, swap the spoke 2 and spoke 3 pins
        {                                                                            // 2.7
          if (prop_type != "d")                                                      // 2.7
          {                                                                          // 2.7
            Serial.println("Dragon pins: not changed, only for the dragon staff (type d)"); // 2.7
            diag_say("dpins: dragon only");                                          // 2.7
          }                                                                          // 2.7
          else                                                                       // 2.7
          {                                                                          // 2.7
            bool swap = !dragon_swap23;                                              // 2.7 each *dpins changes it over
            osHoop_preferences.putBool("dragon_swap23", swap);                       // 2.7 kept for the next start-up
            Serial.printf("Dragon pins: spokes 2 and 3 %s, restarting\n", swap ? "swapped" : "normal"); // 2.7
            diag_say(swap ? "2-3 swapped, restart" : "2-3 normal, restart");         // 2.7 20 characters at most
            delay(500);                                                              // 2.7 same as *pins
            esp_restart();                                                           // 2.7 the pins are only set at start-up
          }                                                                          // 2.7
          return;                                                                    // 2.7 nothing else to do with this message
        }                                                                            // 2.7
                                                                                     // 2.7
        if (rxValue == "*test" || rxValue == "*cpatt")                       // 2.7 diagnostics screen: start the poi 128 LED test loop (*cpatt: on each sequence pattern)
        {                                                                    // 2.7
          if (!led_poi128)                                                   // 2.7
          {                                                                  // 2.7
            Serial.println("LED test: only on prop type '1' (poi 128 HD)");  // 2.7
            diag_say("test: needs type 1");                                  // 2.7 the type is set at start-up
          }                                                                  // 2.7
          else                                                               // 2.7
          {                                                                  // 2.7
            led_test_seq = (rxValue == "*cpatt");                            // 2.7
            led_test_change = true;                                          // 2.7 a running test starts again with this choice
            if (command != '*') last_command = command;                      // 2.7 what to go back to on *stop
            command = '*';                                                   // 2.7 run_command() runs run_led_test()
          }                                                                  // 2.7
          return;                                                            // 2.7
        }                                                                    // 2.7
        if (rxValue.compare(0, 3, "*fd") == 0)                                       // 2.7 2.7.027 Fire Dragon (the app's Fire Dragon page)
        {                                                                            // 2.7
          fire_command(rxValue.c_str() + 3);                                         // 2.7
          return;                                                                    // 2.7 nothing else to do with this message
        }                                                                            // 2.7
                                                                                     // 2.7
        if (rxValue.compare(0, 3, "*ft") == 0)                               // 2.7 Image Lab (the app's Image Lab page)
        {                                                                    // 2.7
          lab_command(rxValue.c_str() + 3);                                  // 2.7
          return;                                                            // 2.7
        }                                                                    // 2.7
        if (rxValue == "*stop")                                              // 2.7 end the LED test (any other command also ends it)
        {                                                                    // 2.7
          if (command == '*') command = last_command;                        // 2.7
          return;                                                            // 2.7
        }                                                                    // 2.7

        if (chr[0] == '?' && rxValue.length()>1)      {
          #ifdef HOOP_DEBUG
              Serial.println("received filename");
              #endif
              ble_command_length=rxValue.length();
            
              std::string rx = rxValue.substr(1,rxValue.length()-1);
              pattern_name = rx.c_str();
              current_byte=0;
              #ifdef HOOP_DEBUG
              Serial.println(pattern_name);
              #endif

              upload_begin(false); // 2.7 2.7.031
              last_command=command;
              command='z';
            }

            //SEQUENCES **************

            if (chr[0] == '=' && rxValue.length()>1)   
            {
              upload_begin(true); // 2.7 2.7.031
              command='z';
              #ifdef HOOP_DEBUG
              Serial.println("received sequence filesize");
              #endif
              ble_command_length=rxValue.length();
            
              std::string rx = rxValue.substr(1,rxValue.length()-1);
              //pattern_size = rx.c_str();
              
              char *number_bytes_c;

              number_bytes_c = (char *)malloc(sizeof(char)*rxValue.length()); // 2.7 was length()-1: room for the digits and the end marker

              #ifdef HOOP_DEBUG
              Serial.println("sizeof");
              Serial.println(sizeof(number_bytes_c));
              #endif

              for (int i=0;i<rxValue.length()-1;i++)
              {
                number_bytes_c[i]=rx[i];
                #ifdef HOOP_DEBUG
                Serial.print("number_bytes_c[i]");
                Serial.print(number_bytes_c[i]);
                #endif
              }

              number_bytes_c[rxValue.length()-1]='\0'; // 2.7 end marker (was ' ', written one past the end)
              #ifdef HOOP_DEBUG
              Serial.println("number_bytes_c");
              Serial.println(number_bytes_c);
              Serial.print("Incoming Bytes ");
              #endif
              
            // printf("it is %s", *number_bytes_c);
              number_bytes_seq=atoi(number_bytes_c);
              //printf("it is %d\n", number_bytes);
              #ifdef HOOP_DEBUG
              Serial.println("freeing number_bytes_c");
              #endif

              free ( number_bytes_c);

              #ifdef HOOP_DEBUG  
              Serial.println(number_bytes_seq);
              Serial.println("wtf!!!!!f");
              #endif
              incoming_sequence=true;
              current_byte=0;
              upload_start_ms = millis(); // 2.7
              #ifdef HOOP_DEBUG // 2.7
              Serial.printf("Upload: sequence started, %d bytes\n", number_bytes_seq); // 2.7
              #endif // 2.7
              last_command=command;
              command='f';

              //delay(500); // 2.7 removed: it ran inside the Bluetooth write, holding every sequence upload up by half a second
              yield();
      //printf("current free heap: %d, minimum ever free heap: %d\n", xPortGetFreeHeapSize(), xPortGetMinimumEverFreeHeapSize());
            }


      // PATTERNS ***************************

            if (chr[0] == '>' && rxValue.length()>1)   
            {
              #ifdef HOOP_DEBUG
              Serial.println("received filesize");
              ble_command_length=rxValue.length();
              #endif
              std::string rx = rxValue.substr(1,rxValue.length()-1);
              //pattern_size = rx.c_str();
              
              char *number_bytes_c;

              number_bytes_c = (char *)malloc(sizeof(char)*rxValue.length()-1);
              #ifdef HOOP_DEBUG
              Serial.println("sizeof");
              Serial.println(sizeof(number_bytes_c));
              #endif
              for (int i=0;i<rxValue.length()-1;i++)
              {
                number_bytes_c[i]=rx[i];
                #ifdef HOOP_DEBUG
                Serial.print("number_bytes_c[i]");
                Serial.print(number_bytes_c[i]);
                #endif
              }

              number_bytes_c[rxValue.length()-1]=' ';
              #ifdef HOOP_DEBUG
              Serial.println("number_bytes_c");
              Serial.println(number_bytes_c);
              Serial.print("Incoming Bytes ");
              #endif   
            // printf("it is %s", *number_bytes_c);
              number_bytes=atoi(number_bytes_c);
              //printf("it is %d\n", number_bytes);
              #ifdef HOOP_DEBUG
              Serial.println("freeing number_bytes_c");
              #endif
              free ( number_bytes_c);

              #ifdef HOOP_DEBUG  
              Serial.println(number_bytes);
              #endif  
              if (stream_upload) stream_upload_abort(); // 2.7 an earlier big upload never finished
              if (number_bytes > PATTERN_BUFFER_SIZE) { // 2.7 too big for the RAM buffer: write it straight to flash
                if (SPIFFS.exists(UPLOAD_TMP)) SPIFFS.remove(UPLOAD_TMP); // 2.7
                stream_file = SPIFFS.open(UPLOAD_TMP, "w"); // 2.7
                stream_upload = true; // 2.7 if the file didn't open, the data is marked lost as it arrives
              } // 2.7
#ifdef PATTERN_DIAG // 2.7
              Serial.printf("Pattern diag: upload starting, %d bytes, %s\n", number_bytes, // 2.7
                            stream_upload ? (stream_file ? "streamed straight to flash" : "streamed, but the temporary file could not be created") : "into the RAM buffer"); // 2.7
#endif // 2.7
              upload_start_ms = millis(); // 2.7
              #ifdef HOOP_DEBUG // 2.7
              Serial.printf("Upload: started, %d bytes\n", number_bytes); // 2.7
              #endif // 2.7
              incoming_pattern=true;
              pattern_data_lost=false;
              current_byte=0;
              upload_bar_last = -1; // 2.7 2.7.048
              upload_begin(true); // 2.7 2.7.031
              last_command=command;
              command='z'; // 2.7 2.7.048 was 'f', the green flash: the upload bar shows instead


            }
           
        if (chr[0] == '@' && rxValue.length()>1)      {
              #ifdef HOOP_DEBUG
              Serial.print("displaying image with parameters");
              #endif
              ble_command_length=rxValue.length();
            
              std::string rx = rxValue.substr(1,rxValue.length()-1);
              display_image_parameters = rx.c_str();
              current_byte=0;
              command='@';
              #ifdef HOOP_DEBUG
              Serial.println(display_image_parameters);
              #endif
            }

          
        if (chr[0] == '+' && rxValue.length()>1)      {
              #ifdef HOOP_DEBUG

              Serial.println("displaying colour ");
              #endif
              ble_command_length=rxValue.length();
            
              std::string rx = rxValue.substr(1,rxValue.length()-1);
              display_colour = rx.c_str();
              command='+';
              #ifdef HOOP_DEBUG
              Serial.println(display_colour);
              Serial.println('+');
              #endif
              new_colour=false;
            }            

           if (chr[0] == 'c'  && rxValue.length()>1)
            {
              listDir(SPIFFS, "/", 0);
              #ifdef HOOP_DEBUG
              Serial.print("Deleting ");
              #endif
              ble_command_length=rxValue.length();
              std::string rx = rxValue.substr(1,rxValue.length()-1);

              char delete_i[rx.size()+1];
              strcpy(delete_i,rx.c_str());
              deleteFile(SPIFFS,delete_i);
              listDir(SPIFFS, "/", 0);
            }
          
          if (rxValue.length() == 1)
          {
            command1='\0';


            if (chr[0] == '['){
              #ifdef HOOP_DEBUG
              Serial.println("LED on at start");
          //    Serial.println("Parameters sent - restarting ESP.");
              #endif
              osHoop_preferences.putString("power_at_start","y");
            //  delay(500);
          //    esp_restart();
            }
            
           if (chr[0] == ']'){
              #ifdef HOOP_DEBUG
              Serial.println("LED off at start");
            //  Serial.println("Parameters sent - restarting ESP.");
              #endif
              osHoop_preferences.putString("power_at_start","n");
     
            }


            if (chr[0] == 'U' || chr[0] == 'u'){
              #ifdef HOOP_DEBUG
              Serial.println("UPDATING!!!!");
              command = 'u';
              #endif
            }
            if (chr[0] == 'D' || chr[0] == 'd')
            {
              Serial.println("d!!!!");
              #ifdef HOOP_DEBUG
              command = 'd';
              #endif
            }
            if (chr[0] == 'i' || chr[0] == 'I')
            {

              delay(100);
              #ifdef HOOP_DEBUG
              Serial.println("Formatting File System.");
              Serial.println("Hoop Reset sent - restarting ESP.");
              #endif
              command = 'z';
              delay(250);
              // Reset all saved settings back to their defaults, except the Wi-Fi details // 2.7
              // and the prop's ID.                                                  // 2.7
              osHoop_preferences.remove("hoopname");         // back to "my Prop" // 2.7
              osHoop_preferences.remove("prop_type");        // back to "h" (Hoop) // 2.7
              osHoop_preferences.remove("number_leds");      // back to 288 // 2.7
              osHoop_preferences.remove("brightness");       // back to 6 // 2.7
              osHoop_preferences.remove("power_at_start");   // back to "y" // 2.7
              osHoop_preferences.remove("c_prop_name");      // no linked multi-prop // 2.7
              osHoop_preferences.remove("connect_to_prop");  // back to "n" // 2.7
              osHoop_preferences.remove("dragon_gyro");      // back to gyro on // 2.7
              SPIFFS.format();
              delay(250);
           //   command = 's';
              delay(500);
           //   esp_restart();
hard_restart();
            }

            if (chr[0] == '#')
            {
              #ifdef HOOP_DEBUG
              Serial.println("#");
              #endif
              
              hue_change=true;
              //command = 'd';
            }      
            if (chr[0] == 'R' || chr[0] == 'r')
            {
              #ifdef HOOP_DEBUG
              Serial.println("r!!!!");
              #endif
              
              command = 'r';
            }
            if (chr[0] == 'G' || chr[0] == 'g')
            {
              #ifdef HOOP_DEBUG
              Serial.println("g!!!!");
              #endif
              command = 'g';
            }
            if (chr[0] == 'B' || chr[0] == 'b')
            {
              #ifdef HOOP_DEBUG
              Serial.println("b!!!!");
              #endif
              command = 'b';
            }
            if (chr[0] == 'S' || chr[0] == 's')
            {
              #ifdef HOOP_DEBUG
              Serial.println("b!!!!");
              #endif
              command = 's';
            
            
            }

            if (chr[0] == 'O' || chr[0] == 'o')
            {
              #ifdef HOOP_DEBUG
              Serial.println("o!!!!");
              Serial.println("LEDS OFF!");
              #endif
              upload_wait=false; // 2.7 2.7.031 LEDs switched off after a name was sent: don't put the picture back later
              last_command=command;
              command = 'o';

              Serial.println("last_command");
              Serial.println(last_command);
              Serial.println("command");
              Serial.println(last_command);

            }
            
           if (chr[0] == '_' )
            {

                            Serial.println("last_command");
              Serial.println(last_command);
              Serial.println("command");
              Serial.println(last_command);


              #ifdef HOOP_DEBUG

              Serial.println("LEDS On!");
              #endif
              command = last_command;
            }



            if (chr[0] == 'A' || chr[0] == 'a')
            {
              #ifdef HOOP_DEBUG
              Serial.println("a!!!!");
              #endif
              command = 'a';
            }

            if (chr[0] == '1' || chr[0] == '1')
            {
              #ifdef HOOP_DEBUG
              Serial.println("1!!!!");
              #endif
              command = '1';
            }

            if (chr[0] == '2' || chr[0] == '2')
            {
              #ifdef HOOP_DEBUG
              Serial.println("2!!!!");
              #endif
              command = '2';
            }
            if (chr[0] == '3' || chr[0] == '3')
            {
              #ifdef HOOP_DEBUG
              Serial.println("3!!!!");
              #endif
              command = '3';
            }
            if (chr[0] == 'P' || chr[0] == 'p')
            {
              #ifdef HOOP_DEBUG
              Serial.println("p!!!!");
              #endif
              command = 'p';
            }

            if (chr[0] == '4' || chr[0] == '4')
            {
              #ifdef HOOP_DEBUG
              Serial.println("4!!!!");
              #endif
              command = '4';
            }

            if (chr[0] == '5' || chr[0] == '5')
            {
              #ifdef HOOP_DEBUG
              Serial.println("5!!!!");
              #endif
              command = '5';
            }

            if (chr[0] == 'q' || chr[0] == 'q')      {
              #ifdef HOOP_DEBUG
              Serial.println("q!!!!");
              #endif
              command = 'q';
            }



            if (chr[0] == 'e' || chr[0] == 'E')      {
              #ifdef HOOP_DEBUG
              Serial.println("e!!!!");
              #endif
              command = 'e';
            }

            if (chr[0] == 'K' || chr[0] == 'k')
            {
              #ifdef HOOP_DEBUG
              Serial.println("K!!!!");
              #endif
              flash = flash - 1;
              if (flash < 0)
                flash = 0;
                #ifdef HOOP_DEBUG
              Serial.print("\nCurrent flash value is ");
              Serial.println(flash);
              #endif
            }
            if (chr[0] == 'L' || chr[0] == 'l')
            {
              #ifdef HOOP_DEBUG
              Serial.println("l!!!!");
              #endif

              flash = flash + 1;
              #ifdef HOOP_DEBUG
              Serial.print("\nCurrent flash value is ");
              Serial.println(flash);
              #endif
            }
            #ifdef HOOP_DEBUG
            //	  if (rxValue[i]
            Serial.println("*********");
            Serial.print("Received Value: ");
            const std::string shown = mask_message(rxValue);
            #endif

            for (int i = 0; i < rxValue.length(); i++)
            #ifdef HOOP_DEBUG
              Serial.print(shown[i]);

            Serial.println();
            Serial.println("*********");
            #endif
            if (isDigit(chr[0])   )
            {
              #ifdef HOOP_DEBUG
              Serial.print("Play One char digit pattern ");
              Serial.println(chr[0]);
              char dig[1];
              dig[0]=chr[0];
              stored_pattern=atoi(dig);
            
              #endif
              command = '-';
            }

          }
          if (rxValue.length() == 2)
          {

/*
'c' - seq back
'r' - seq restart
'p' - seq pause
's' - seq stop
'a' - seq play
'f' - seq forward
'j' - jump

*/
 
          if (chr[0] == 's' && ( chr[1] == 'c' || chr[1] == 'r' ||chr[1] == 'p' ||chr[1] == 's' ||chr[1] == 'a' || chr[1] == 'f'))
          {
            #ifdef HOOP_DEBUG
            Serial.print("Player seq : ");
            Serial.println( chr[1] );
            #endif
            if (sequence_player_command=='s' && chr[1]=='p') {} // 2.7 2.7.054 already stopped: stays stopped, so play starts from the beginning
            else // 2.7
            { // 2.7
            if (sequence_player_command=='p' || sequence_player_command=='s' || (sequence_player_command=='a' && chr[1]!='a') ) // 2.7 2.7.054 a second play doesn't hide the stop or pause before it
            {
              
              sequence_player_last_command=sequence_player_command;
            }

            sequence_player_command=chr[1];
            } // 2.7
          }

          if (chr[0] == 'q' && chr[1] == 'p'  )
          {
            #ifdef HOOP_DEBUG
            Serial.println("Sending Hoop Params.");
            #endif
            delay(500);

            std::string send,sendparam,senddata;


      //std::string rx = rxValue.substr(1,rxValue.length()-1);
        //      String rxS = rx.c_str();


            sendparam = "{-h";
            senddata = hoopname.c_str();
            send=sendparam+senddata;

            pTxCharacteristic.setValue(String(send.c_str()));
            pTxCharacteristic.notify();
            delay(50);

            sendparam = "{-b";
            senddata = String(brightness).c_str();
            send=sendparam+senddata;

            pTxCharacteristic.setValue(String(send.c_str()));
            pTxCharacteristic.notify();
            delay(50); 

            sendparam = "{-n";
            senddata = String(number_leds).c_str();
            send=sendparam+senddata;

            pTxCharacteristic.setValue(String(send.c_str()));
            pTxCharacteristic.notify();
            delay(50);  

            sendparam = "{-v";
            senddata = String(versionMain).c_str();
            send=sendparam+senddata;

            pTxCharacteristic.setValue(String(send.c_str()));
            pTxCharacteristic.notify();
            delay(50);     

            sendparam = "{-m";
            senddata = String(versionDot).c_str();
            send=sendparam+senddata;

            pTxCharacteristic.setValue(String(send.c_str()));
            pTxCharacteristic.notify();
            delay(50);            

            sendparam = "{-s";
            int space_total=SPIFFS.totalBytes(), space_left=space_total-SPIFFS.usedBytes(); // 2.7 2.7.032 read once for all the replies: each read goes through the whole storage and holds the LEDs up
            int patterns_stored=count_pattern_files(); // 2.7 2.7.032
            senddata = String(space_left).c_str();
            send=sendparam+senddata;

            pTxCharacteristic.setValue(String(send.c_str()));
            pTxCharacteristic.notify();
            delay(50);  
            #ifdef HOOP_DEBUG
            Serial.print("space_left");
            Serial.println(space_left);
            #endif
            sendparam = "{-d";
            senddata = String(space_total).c_str(); // 2.7 2.7.032
            send=sendparam+senddata;

            pTxCharacteristic.setValue(String(send.c_str()));
            pTxCharacteristic.notify();
            delay(50);  

            sendparam = "{-f"; // 2.7 number of patterns stored
            senddata = String(patterns_stored).c_str(); // 2.7 2.7.032
            send=sendparam+senddata; // 2.7
            pTxCharacteristic.setValue(String(send.c_str())); // 2.7
            pTxCharacteristic.notify(); // 2.7
            delay(50); // 2.7
            
            sendparam = "{-i";
            senddata = String(ssid).c_str();
            send=sendparam+senddata;

            pTxCharacteristic.setValue(String(send.c_str()));
            pTxCharacteristic.notify();
            delay(50);  
            send_pattern_list(patterns_stored); // 2.7 the real list, after the prop id so the app knows which prop it is
            { // 2.7 largest upload this prop can take now (uploads stream to flash, so free storage less a margin)
              int32_t fr = (int32_t)space_left - 8192; // 2.7
              pTxCharacteristic.setValue(String("{-u" + String(fr > 0 ? fr : 0))); // 2.7 2.7.024 String(): without it junk followed the number
              pTxCharacteristic.notify(); // 2.7
              delay(50); // 2.7
            } // 2.7
            
            sendparam = "{-t";
            senddata = String(prop_type).c_str();
            send=sendparam+senddata;

            pTxCharacteristic.setValue(String(send.c_str()));
            pTxCharacteristic.notify();              
            delay(50);  
            
            sendparam = "{-a";
            senddata = String(ble_connect_prop_name).c_str();
            send=sendparam+senddata;

            pTxCharacteristic.setValue(String(send.c_str()));
            pTxCharacteristic.notify(); 
            delay(50);  
            
            if (connect_to_prop)
            {
              sendparam = "{->";

              send=sendparam;

              pTxCharacteristic.setValue(String(send.c_str()));

              pTxCharacteristic.notify();  



            }
            else
            {     
              
              sendparam = "{-<";

              send=sendparam;

              pTxCharacteristic.setValue(String(send.c_str()));
              pTxCharacteristic.notify();  
              
            }
            


            send_power_space();

          }

            if ((chr[0] == 'r' || chr[0] == 'R') &&  (chr[1] == 'a' || chr[1] == 'A'))  
            {
              #ifdef HOOP_DEBUG
              Serial.println("RA!!!!");
              #endif

              command = 'r';
              command1 = 'a';
            }

             if (chr[0] == '~' )  
            {
              #ifdef HOOP_DEBUG
              Serial.println("Setting PropType");
              #endif

              prop_type = chr[1];
              std::string rx = rxValue.substr(1,rxValue.length()-1);
              String rxS = rx.c_str();
              #ifdef HOOP_DEBUG
              Serial.print("Prop Type =");
              Serial.println(rxS);
               Serial.println("Parameters sent - restarting ESP.");
              #endif

              osHoop_preferences.putString("prop_type",rxS);
              delay(500);
              esp_restart();

            }



            if (chr[0] == 's'  &&  (chr[1] == 'c' || chr[1] == 'r' || chr[1] == 'p' || chr[1] == 't' || chr[1] == 'a'|| chr[1] == 'f'))  
            {
              #ifdef HOOP_DEBUG
              Serial.println("Sequence player");
              Serial.println(chr);
              #endif

              command = 's';
              command1 = chr[1];
            }






            if ((chr[0] == 'r' || chr[0] == 'R') &&  (chr[1] == 'r' || chr[1] == 'R'))  
            {
              #ifdef HOOP_DEBUG
              Serial.println("RR!!!!");
              #endif

              command = 'r';
              command1 = 'r';
          
            }
            if (isDigit(chr[0]) && isDigit(chr[1])  )
            {
              #ifdef HOOP_DEBUG
              Serial.print("Two char digit - play pattern ");

              Serial.println(chr[0]);
              Serial.println(chr[1]);
              #endif
              char digs[2]={};
              digs[0]=chr[0];
              digs[1]=chr[1];
              stored_pattern=atoi(digs);
              command = '-';
              command1 = '-';

            }

            if (chr[0] == 's' && chr[1] == 's'  )
            {
              #ifdef HOOP_DEBUG
              Serial.print("Sequence stop"); // 2.7 2.7.054 was "Random seq"

              Serial.println(chr[0]);
              Serial.println(chr[1]);
              #endif
              command = chr[0];
              command1 = '\0'; // 2.7 2.7.054 was chr[1], which started a random pattern when no sequence was playing. "ss" is the app's stop button
            }




            if ((chr[0] == 'B' || chr[0] == 'b') &&  isDigit(chr[1]))  
            {
              
              if (chr[1]=='1')
              {
                #ifdef HOOP_DEBUG
                Serial.println("Setting Brightness 1!");
                #endif
                FastLED.setBrightness(BRIGHTNESS1); 
              }
              if (chr[1]=='2')
              {
                #ifdef HOOP_DEBUG
                Serial.println("Setting Brightness 2!");
                #endif
                FastLED.setBrightness(BRIGHTNESS2); 
              }
              if (chr[1]=='3')
              {
                #ifdef HOOP_DEBUG
                Serial.println("Setting Brightness 3!");
                #endif
                FastLED.setBrightness(BRIGHTNESS3); 
              }  
              if (chr[1]=='4')
              {
                #ifdef HOOP_DEBUG
                Serial.println("Setting Brightness 9!");
                #endif
                FastLED.setBrightness(BRIGHTNESS4); 
              } 
              if (chr[1]=='5')
              {
                #ifdef HOOP_DEBUG
                Serial.println("Setting Brightness 5!"); // 2.7 was 255
                #endif
                FastLED.setBrightness(BRIGHTNESS5); 
              }
              if (chr[1]=='6') FastLED.setBrightness(BRIGHTNESS6); // 2.7 2.7.040
              if (chr[1]=='7') FastLED.setBrightness(BRIGHTNESS7); // 2.7 2.7.040                   
            
              
            }


          }

          if (rxValue.length() == 3 && chr[0] == 'n'  && isDigit(chr[1]) && isDigit(chr[2])) 
          {
            
            char number_to_store[3]; // 2.7 was [2]: room for the end marker

            number_to_store[0]=chr[1];
            number_to_store[1]=chr[2];
            number_to_store[2]='\0'; // 2.7 end marker, so atoi and the print stop after 2 digits
            

            #ifdef HOOP_DEBUG
            Serial.print("Saving number of leds = ");
            Serial.println(number_to_store);
            #endif

            osHoop_preferences.putInt("number_leds",atoi(number_to_store));
               

          }

          if (rxValue.length() == 4 && chr[0] == 'n'  && isDigit(chr[1]) && isDigit(chr[2]) && isDigit(chr[3])  )
          {
            
            char number_to_store[4]; // 2.7 was [3]: room for the end marker

            number_to_store[0]=chr[1];
            number_to_store[1]=chr[2];
            number_to_store[2]=chr[3];
            number_to_store[3]='\0'; // 2.7 end marker, so atoi and the print stop after 3 digits

            #ifdef HOOP_DEBUG
            Serial.print("Saving number of leds = ");
            Serial.println(number_to_store);
            #endif

            osHoop_preferences.putInt("number_leds",atoi(number_to_store));
               

          }
          
            if (rxValue.length() == 3 && chr[0] == 's' && chr[1] == 'b'  )
            {
              #ifdef HOOP_DEBUG
              Serial.print("Save brightness");
              #endif

              char number_to_store[2]; // 2.7 was [1]: room for the end marker
              number_to_store[0]=chr[2];
              number_to_store[1]='\0'; // 2.7 end marker, so atoi stops after the digit

              #ifdef HOOP_DEBUG
              Serial.println(chr[0]);
              Serial.println(chr[1]);
              Serial.println(chr[2]);
              #endif
              osHoop_preferences.putInt("brightness",atoi(number_to_store));

            }

            if (chr[0]=='y' &&  isDigit(chr[1]) && isDigit(chr[2])  )
            {
              #ifdef HOOP_DEBUG
              Serial.print("Change Pattern Speed");
              #endif

              char number_to_store[3]; // 2.7 was [2]: room for the end marker

              number_to_store[0]=chr[1];
              number_to_store[1]=chr[2];
              number_to_store[2]='\0'; // 2.7 end marker, so atoi stops after 2 digits

              #ifdef HOOP_DEBUG
              Serial.println(chr[0]);
              Serial.println(chr[1]);
              Serial.println(chr[2]);
              #endif
              //osHoop_preferences.putInt("brightness",atoi(number_to_store));
              int pattern_speed=atoi(number_to_store);
              
              switch (pattern_speed)
              {
                case 20: {pattern_delay=PATTERN_DELAY_100;break;}
                case 19: {pattern_delay=PATTERN_DELAY_95;break;}
                case 18: {pattern_delay=PATTERN_DELAY_90;break;}
                case 17: {pattern_delay=PATTERN_DELAY_85;break;}
                case 16: {pattern_delay=PATTERN_DELAY_80;break;}
                case 15: {pattern_delay=PATTERN_DELAY_75;break;}
                case 14: {pattern_delay=PATTERN_DELAY_70;break;}
                case 13: {pattern_delay=PATTERN_DELAY_65;break;}
                case 12: {pattern_delay=PATTERN_DELAY_60;break;}
                case 11: {pattern_delay=PATTERN_DELAY_55;break;}
                case 10: {pattern_delay=PATTERN_DELAY_50;break;}
                case 9: {pattern_delay=PATTERN_DELAY_45;break;}
                case 8: {pattern_delay=PATTERN_DELAY_40;break;}
                case 7: {pattern_delay=PATTERN_DELAY_35;break;}
                case 6: {pattern_delay=PATTERN_DELAY_30;break;}
                case 5: {pattern_delay=PATTERN_DELAY_25;break;}
                case 4: {pattern_delay=PATTERN_DELAY_20;break;}
                case 3: {pattern_delay=PATTERN_DELAY_15;break;}
                case 2: {pattern_delay=PATTERN_DELAY_10;break;}
                case 1: {pattern_delay=PATTERN_DELAY_5;break;}
                case 0: {pattern_delay=PATTERN_DELAY_1;break;}            
                default:
                {

                }
              }

            }

            if ((chr[0]=='x' &&  isDigit(chr[1])) || (chr[0]=='x' &&  isDigit(chr[1]) && isDigit(chr[2])))
            {
              #ifdef HOOP_DEBUG
              Serial.print("Sequence Pattern number");
              #endif

                char digs[2];
                digs[0]=chr[1];
                digs[1]=chr[2];
                sequence_jump=atoi(digs);
                 if (sequence_player_command=='p' || sequence_player_command=='s' || sequence_player_command=='a' )
                {
              
                  sequence_player_last_command=sequence_player_command;
                }
                sequence_player_command='j';
            }

          if (chr[0] == 'h')      {
            #ifdef HOOP_DEBUG
              Serial.println("h!!!!");
              Serial.print("Saving Hoopname=");
              #endif
              ble_command_length=rxValue.length();
              

              std::string rx = rxValue.substr(1,rxValue.length()-1);
              String rxS = rx.c_str();
              #ifdef HOOP_DEBUG
              Serial.print("Hoop name =");
              Serial.println(rxS);
              #endif
              
              osHoop_preferences.putString("hoopname",rxS);
            }
          
#ifdef SENSOR_DIAG // 2.7
            if (chr[0] == 'j' && rxValue.length()>1) gyro_ble_command(chr[1]); // 2.7 gyro readings over Bluetooth: j0 stop, j1 start, jr reset peaks, jz re-zero
#endif // 2.7
            if (chr[0] == 'w' && rxValue.length()>1)      {
              #ifdef HOOP_DEBUG
              Serial.println("w > 1!!!!");
              ble_command_length=rxValue.length();
              #endif
              #ifdef HOOP_DEBUG
              Serial.print("Saving WifiName=");
              #endif
              std::string rx = rxValue.substr(1,rxValue.length()-1);
              String rxS = rx.c_str();
              #ifdef HOOP_DEBUG
              Serial.println(rxS);
              #endif
              if (rxS.length() > 31) // 2.7 hoopSsid holds 31 characters (bytes) plus the end marker
                Serial.println("Wi-Fi name refused: " + String(rxS.length()) + " characters, the most is 31. Not saved."); // 2.7
              else // 2.7
              osHoop_preferences.putString("wifiname",rxS);
            }

            if (chr[0] == 'p' && rxValue.length()>1)      {
              #ifdef HOOP_DEBUG
              Serial.println("p > 1!!!!");
              ble_command_length=rxValue.length();
              #endif
              #ifdef HOOP_DEBUG
              Serial.print("Saving Wifipasswd=");
              #endif
              std::string rx = rxValue.substr(1,rxValue.length()-1);
              String rxS = rx.c_str();
              #ifdef HOOP_DEBUG
              Serial.println(mask_password(rxS.c_str()).c_str());
              #endif
              if (rxS.length() > 31) // 2.7 hoopPassword holds 31 characters (bytes) plus the end marker
                Serial.println("Wi-Fi password refused: " + String(rxS.length()) + " characters, the most is 31. Not saved."); // 2.7
              else // 2.7
              osHoop_preferences.putString("wifipasswd",rxS);
            }

            if (chr[0] == ';' && rxValue.length()>1)      {
              #ifdef HOOP_DEBUG
              Serial.println("; > 1!!!!");
              ble_command_length=rxValue.length();
              #endif
              #ifdef HOOP_DEBUG
              Serial.println("Connect to BLE Prop on");              
              Serial.print("Saving BLE connect to prop name=");
              #endif
              connect_to_prop=true;
              osHoop_preferences.putString("connect_to_prop","y");
              std::string rx = rxValue.substr(1,rxValue.length()-1);
              String rxS = rx.c_str();
              #ifdef HOOP_DEBUG
              Serial.println(rxS);
              #endif
              osHoop_preferences.putString("c_prop_name",rxS);
              ble_connect_prop_name=rxS;
              connect_to_prop=true;

            }
            
            if (chr[0] == ':' && rxValue.length()>1)      {
              #ifdef HOOP_DEBUG
              Serial.println("; > 1!!!!");
              ble_command_length=rxValue.length();
              #endif
              #ifdef HOOP_DEBUG
              Serial.println("Connect to BLE Prop off");
              Serial.print("Saving BLE connect to prop name=");
              #endif
              connect_to_prop=false;
              osHoop_preferences.putString("connect_to_prop","n");              
              std::string rx = rxValue.substr(1,rxValue.length()-1);
              String rxS = rx.c_str();
              #ifdef HOOP_DEBUG
              Serial.println(rxS);
              #endif
              osHoop_preferences.putString("c_prop_name",rxS);
            }
          }
          #ifdef HOOP_DEBUG
          Serial.println("out of callback");
            printf("current free heap: %d, minimum ever free heap: %d\n", xPortGetFreeHeapSize(), xPortGetMinimumEverFreeHeapSize());
          #endif
        }
  }

// 2.7.049 A linked prop hears everything the lead prop sends, including replies meant for the phone, and // 2.7
// used to run all of it as commands ("pins: 3 spokes" was saved as its Wi-Fi password). Only these are for // 2.7
// it: '@' and a sequence step (pictures, fades, no light, random), "st" (stop) and "sp" (pause). // 2.7
static bool lead_command(const uint8_t *d, size_t len)                               // 2.7
{                                                                                    // 2.7
  if (len > 1 && d[0] == '@') return true;                                           // 2.7 send_pattern_ble()
  return len == 2 && d[0] == 's' && (d[1] == 't' || d[1] == 'p');                    // 2.7 send_string_s()
}                                                                                    // 2.7
// ---- 2.7.055 Linked props in step ---- // 2.7
// A linked prop tells the lead "^link1". Only then does the lead send it, and only it, two short messages: // 2.7
//   "{-y<ms>"                the lead's millis() now, about once a second. The linked prop keeps the smallest // 2.7
//                            difference from its own millis(): that message had the least Bluetooth delay.    // 2.7
//   "{-n<end>,<start>;<json>" the next step, sent early: this one ends at <end>, the next is shown from <start>, // 2.7
//                            both in the lead's millis().                                                   // 2.7
// "@<json>" is still sent when a step starts, as before: props with older firmware follow that alone.      // 2.7
#define LINK_AHEAD_MS 500      // 2.7 how early the next step is sent
#define LINK_PRESS_MS 150      // 2.7 after a button (next, play...): the lead waits this long so both can start together
#define LINK_JSON 256          // 2.7
#define LINK_CONNS 4           // 2.7
static bool wait_ms_left(uint32_t t) { return (int32_t)(t - millis()) > 0; }          // 2.7 t is still to come
// -- the lead prop -- // 2.7
bool fade_out(const char *); bool fade_in(const char *); bool no_light(const char *); // 2.7 further down
bool hue__change(const char *); bool randomPattern(const char *); bool randomAll(const char *); // 2.7
static int link_conns[LINK_CONNS] = {-1, -1, -1, -1};                                // 2.7 connections that sent "^link1"
static volatile int link_n = 0;                                                      // 2.7 how many
static volatile bool link_task_on = false;                                           // 2.7
static void link_count() { int n = 0; for (int c : link_conns) if (c >= 0) n++; link_n = n; } // 2.7
static void link_forget(int conn)                                                    // 2.7 this connection is new, or has ended
{                                                                                    // 2.7
  for (int &c : link_conns) if (c == conn) c = -1;                                   // 2.7
  link_count();                                                                      // 2.7
}                                                                                    // 2.7
static void link_send(const char *m)                                                 // 2.7 to the linked props only, not the phone
{                                                                                    // 2.7
  for (int i = 0; i < LINK_CONNS; i++)                                               // 2.7
  {                                                                                  // 2.7
    int c = link_conns[i];                                                           // 2.7
    if (c >= 0) pTxCharacteristic.notify((uint16_t)c, (const uint8_t *)m, strlen(m)); // 2.7
  }                                                                                  // 2.7
}                                                                                    // 2.7
static void link_clock_task(void *)                                                  // 2.7 only runs while a prop is linked
{                                                                                    // 2.7
 again:;                                                                             // 2.7
  int quick = 24;                                                                    // 2.7 a few quick ones first
  int known = link_n;                                                                // 2.7
  while (link_n > 0)                                                                 // 2.7
  {                                                                                  // 2.7
    if (link_n > known) quick = 24;                                                  // 2.7 another prop has linked
    known = link_n;                                                                  // 2.7
    char m[16];                                                                      // 2.7
    snprintf(m, sizeof(m), "{-y%lu", (unsigned long)millis());                       // 2.7
    link_send(m);                                                                    // 2.7
    delay(quick > 0 ? 90 + random(0, 40) : 1000 + random(0, 100));                   // 2.7 uneven, so some fall just before a Bluetooth slot
    if (quick > 0) quick--;                                                          // 2.7
  }                                                                                  // 2.7
  link_task_on = false;                                                              // 2.7
  if (link_n > 0) { link_task_on = true; goto again; }                               // 2.7 one linked just as this was ending
  vTaskDelete(NULL);                                                                 // 2.7
}                                                                                    // 2.7
static void link_add(int conn)                                                       // 2.7 "^link1" arrived
{                                                                                    // 2.7
  link_forget(conn);                                                                 // 2.7
  for (int &c : link_conns) if (c < 0) { c = conn; break; }                          // 2.7
  link_count();                                                                      // 2.7
  if (link_n > 0 && !link_task_on)                                                   // 2.7
  {                                                                                  // 2.7
    link_task_on = true;                                                             // 2.7
    if (xTaskCreatePinnedToCore(link_clock_task, "link_clock", 3072, NULL, 1, NULL, 0) != pdPASS) link_task_on = false; // 2.7 no memory: the linked prop follows "@" as before
  }                                                                                  // 2.7
}                                                                                    // 2.7
static JsonDocument *link_doc = nullptr;                                             // 2.7 the sequence being played
static int link_cs = 0, link_file = 0;                                               // 2.7 its step, and the step its picture is from
static bool link_timed = false, link_sent = false, link_wait = false;                // 2.7 has an end / the next one has been sent / wait for link_start
static uint32_t link_end = 0, link_start = 0, link_gap = 60;                         // 2.7 link_gap: time between two steps, as last measured
static String link_msg;                                                              // 2.7 the next step as sent
static bool link_send_next(uint32_t end, uint32_t start, const String &json)         // 2.7
{                                                                                    // 2.7
  char m[LINK_JSON + 32];                                                            // 2.7
  int n = snprintf(m, sizeof(m), "{-n%lu,%lu;%s", (unsigned long)end, (unsigned long)start, json.c_str()); // 2.7
  if (n <= 0 || n >= (int)sizeof(m)) return false;                                   // 2.7
  for (int c : link_conns) if (c >= 0 && n > (int)pServer.getPeerMTU((uint16_t)c) - 3) return false; // 2.7 would be cut short: "@" alone, as before
  link_send(m);                                                                      // 2.7
  return true;                                                                       // 2.7
}                                                                                    // 2.7
// From the playing loops: near the end of a step, sends the next one. It is worked out as runsesh() will. // 2.7
static void link_tick()                                                              // 2.7
{                                                                                    // 2.7
  if (!link_timed || link_sent || link_n <= 0 || (int32_t)(link_end - millis()) > LINK_AHEAD_MS) return; // 2.7
  link_sent = true;                                                                  // 2.7
  link_msg = "";                                                                     // 2.7
  JsonDocument &doc = *link_doc;                                                     // 2.7
  int last = (int)doc.size() - 1, n = link_cs >= last ? 0 : link_cs + 1;             // 2.7
  const char *step = doc[n][0];                                                      // 2.7
  if (step == nullptr) return;                                                       // 2.7
  int from = n;                                                                      // 2.7
  if (fade_out(step)) from = n == 0 ? last - 1 : n - 1;                              // 2.7
  else if (fade_in(step)) from = n == 0 ? 1 : n == last ? 0 : n + 1;                 // 2.7
  else if (no_light(step)) from = n;                                                 // 2.7
  else if (hue__change(step)) from = n == 0 ? last - 1 : n - 1;                      // 2.7
  else if (randomPattern(step) || randomAll(step)) from = link_file;                 // 2.7
  if (from < 0 || from > last) return;                                               // 2.7
  const char *file = doc[from][0];                                                   // 2.7
  if (file == nullptr) return;                                                       // 2.7
  doc[n][1] = file;                                                                  // 2.7 as runsesh() does before it sends "@"
  String next;                                                                       // 2.7
  serializeJson(doc[n], next);                                                       // 2.7
  if (link_send_next(link_end, link_end + link_gap, next)) link_msg = next;          // 2.7
}                                                                                    // 2.7
static void link_begin(const String &json)                                           // 2.7 a step is about to start, just before its "@"
{                                                                                    // 2.7
  link_timed = false;                                                                // 2.7
  link_wait = false;                                                                 // 2.7
  if (link_n <= 0 || connectedRemote) return;                                        // 2.7
  uint32_t now = millis();                                                           // 2.7
  if (link_sent && link_msg.length() > 0 && link_msg == json && (int32_t)(now - link_end) >= 0 && now - link_end < 1000) // 2.7 as sent earlier
  {                                                                                  // 2.7
    link_start = link_end + link_gap;                                                // 2.7
    link_wait = true;                                                                // 2.7
    return;                                                                          // 2.7
  }                                                                                  // 2.7
  link_sent = false;                                                                 // 2.7
  link_start = now + LINK_PRESS_MS;                                                  // 2.7 a button, or the first step
  link_wait = link_send_next(now, link_start, json);                                 // 2.7
}                                                                                    // 2.7
// The picture is ready: waits for the moment agreed. true = it was agreed (fades then count from here). // 2.7
static bool link_go(JsonDocument *doc, int cs, int file, uint32_t play_ms, bool forever) // 2.7
{                                                                                    // 2.7
  bool agreed = link_wait;                                                           // 2.7
  if (agreed && link_sent) link_gap = constrain((int32_t)(millis() - link_end) + 5, 10, 400); // 2.7 for next time
  while (link_wait && wait_ms_left(link_start) && command == 's' && sequence_player_command == 'a') { feed_hardware_watchdog(); delay(1); } // 2.7
  link_wait = false;                                                                 // 2.7
  link_doc = doc; link_cs = cs; link_file = file;                                    // 2.7
  link_end = millis() + play_ms;                                                     // 2.7
  link_sent = false;                                                                 // 2.7
  link_timed = !forever && link_n > 0 && !connectedRemote;                           // 2.7
  return agreed;                                                                     // 2.7
}                                                                                    // 2.7
// -- the linked prop -- // 2.7
#define LINK_CLOCKS 32                                                               // 2.7
#define LINK_CLOCKS_MIN 8                                                            // 2.7 fewer than this: not sure enough yet
static uint32_t clock_diff[LINK_CLOCKS];                                             // 2.7 my millis() - the lead's, last ones heard
static int clock_n = 0, clock_at = 0;                                                // 2.7
static portMUX_TYPE link_mux = portMUX_INITIALIZER_UNLOCKED;                         // 2.7 heard on the Bluetooth task, used by the playing loop
struct link_step { volatile bool set; bool timed; uint32_t end, start; char json[LINK_JSON]; }; // 2.7
static link_step link_next = {};                                                     // 2.7
static volatile bool link_paused = false;                                            // 2.7 the lead is paused: hold the LEDs as they are
static bool my_wait = false; static uint32_t my_start = 0;                           // 2.7 show the picture from this moment
static void link_reset()                                                             // 2.7 new connection, or lost
{                                                                                    // 2.7
  portENTER_CRITICAL(&link_mux); link_next.set = false; portEXIT_CRITICAL(&link_mux); // 2.7
  clock_n = clock_at = 0; link_paused = false; my_wait = false;                      // 2.7
}                                                                                    // 2.7
static void clock_heard(uint32_t lead, uint32_t now)                                 // 2.7
{                                                                                    // 2.7
  clock_diff[clock_at] = now - lead;                                                 // 2.7
  clock_at = (clock_at + 1) % LINK_CLOCKS;                                           // 2.7
  if (clock_n < LINK_CLOCKS) clock_n++;                                              // 2.7
}                                                                                    // 2.7
static uint32_t clock_best()                                                         // 2.7 the smallest: least delay on the way
{                                                                                    // 2.7
  uint32_t best = clock_diff[0];                                                     // 2.7
  for (int i = 1; i < clock_n; i++) if ((int32_t)(clock_diff[i] - best) < 0) best = clock_diff[i]; // 2.7
  return best;                                                                       // 2.7
}                                                                                    // 2.7
static void link_heard(const uint8_t *d, size_t len)                                 // 2.7 everything the lead sends, on the Bluetooth task
{                                                                                    // 2.7
  uint32_t now = millis();                                                           // 2.7
  char m[LINK_JSON + 32];                                                            // 2.7
  if (len < 2 || len >= sizeof(m)) return;                                           // 2.7
  memcpy(m, d, len); m[len] = 0;                                                     // 2.7
  if (!strncmp(m, "{-y", 3)) { clock_heard(strtoul(m + 3, NULL, 10), now); return; } // 2.7
  if (incoming_pattern || incoming_sequence) return;                                 // 2.7 the phone is sending this prop a picture
  if (!strncmp(m, "{-n", 3))                                                         // 2.7
  {                                                                                  // 2.7
    char *p = NULL;                                                                  // 2.7
    uint32_t end = strtoul(m + 3, &p, 10);                                           // 2.7
    if (*p != ',' || clock_n < LINK_CLOCKS_MIN) return;                              // 2.7 "@" follows when it starts
    uint32_t start = strtoul(p + 1, &p, 10), diff = clock_best();                    // 2.7
    if (*p != ';' || strlen(p + 1) >= LINK_JSON) return;                             // 2.7
    end += diff; start += diff;                                                      // 2.7 now in this prop's millis()
    if (abs((int32_t)(end - now)) > 5000 || abs((int32_t)(start - now)) > 5000) return; // 2.7 can't be right
    portENTER_CRITICAL(&link_mux);                                                   // 2.7
    strcpy(link_next.json, p + 1); link_next.end = end; link_next.start = start; link_next.timed = true; link_next.set = true; // 2.7
    portEXIT_CRITICAL(&link_mux);                                                    // 2.7
    return;                                                                          // 2.7
  }                                                                                  // 2.7
  if (!lead_command(d, len)) return;                                                 // 2.7 2.7.049 anything else is for the phone
  if (m[0] == '@')                                                                   // 2.7 this step starts now
  {                                                                                  // 2.7
    if (len - 1 >= LINK_JSON) return;                                                // 2.7
    portENTER_CRITICAL(&link_mux);                                                   // 2.7
    bool known = link_next.set && link_next.timed && !strcmp(link_next.json, m + 1); // 2.7
    if (!known) { strcpy(link_next.json, m + 1); link_next.timed = false; link_next.start = now; } // 2.7
    link_next.end = now;                                                             // 2.7
    link_next.set = true;                                                            // 2.7
    portEXIT_CRITICAL(&link_mux);                                                    // 2.7
    link_paused = false;                                                             // 2.7
    if (command != '@') command = '@';                                               // 2.7
    return;                                                                          // 2.7
  }                                                                                  // 2.7
  portENTER_CRITICAL(&link_mux); link_next.set = false; portEXIT_CRITICAL(&link_mux); // 2.7 "st" or "sp": nothing is next
  link_paused = m[1] == 'p' && command == '@';                                       // 2.7
  if (m[1] == 't' && (command == '@' || command == 's')) command = 'o';              // 2.7 stopped: LEDs off (was: played its own sequence)
}                                                                                    // 2.7
// From the playing loops of the linked prop. true = stop this step, display_image_parameters is the next one. // 2.7
static bool link_due()                                                               // 2.7
{                                                                                    // 2.7
  if (!connectedRemote) return false;                                                // 2.7
  while (link_paused && command == '@' && connectedRemote && !(link_next.set && !wait_ms_left(link_next.end))) { feed_hardware_watchdog(); live_tick(); delay(2); } // 2.7 2.7.056 live_tick()
  if (command != '@' || !link_next.set || wait_ms_left(link_next.end)) return false; // 2.7
  static link_step now;                                                              // 2.7
  portENTER_CRITICAL(&link_mux);                                                     // 2.7
  bool got = link_next.set;                                                          // 2.7
  if (got) { now.timed = link_next.timed; now.start = link_next.start; strcpy(now.json, link_next.json); } // 2.7
  link_next.set = false;                                                             // 2.7
  portEXIT_CRITICAL(&link_mux);                                                      // 2.7
  if (!got) return false;                                                            // 2.7
  if (!now.timed && current_display_image_parameters.equals(now.json)) return false; // 2.7 already playing it (or starts it again, if the LEDs were off)
  display_image_parameters = now.json;                                               // 2.7
  my_wait = now.timed; my_start = now.start;                                         // 2.7
  return true;                                                                       // 2.7
}                                                                                    // 2.7
static bool link_my_go()                                                             // 2.7 the picture is ready: wait for the moment agreed. true = it was agreed
{                                                                                    // 2.7
  bool agreed = my_wait;                                                             // 2.7
  my_wait = false;                                                                   // 2.7
  while (agreed && wait_ms_left(my_start) && command == '@') { feed_hardware_watchdog(); delay(1); } // 2.7
  return agreed;                                                                     // 2.7
}                                                                                    // 2.7
struct LinkQuiet : public Print { size_t write(uint8_t) override { return 1; } size_t write(const uint8_t *, size_t n) override { return n; } }; // 2.7
static LinkQuiet link_quiet;                                                         // 2.7
static Print &link_out() { if (connectedRemote) return link_quiet; return Serial; }  // 2.7 a linked prop doesn't print each step: it took about 0.1 s
static void notifyCallback(
  BLERemoteCharacteristic& remoteCharacteristic,
  const uint8_t* pData,
  size_t length,
  BLESubscription kind) {
    link_heard(pData, length); // 2.7 2.7.055 was: printed the message three times, then process_characteristic(). The printing alone held each step up
}

void onRemoteConnect() {
    Serial.println("Remote BLE Prop Connect");
    number_devices_connected++;
    // number_devices_connected - can fall out of any of the callbacks so we need to make sure they are all covered.
}

void onRemoteDisconnect() {
    connectedRemote = false;
    link_reset(); // 2.7 2.7.055
    doScanRemote = true;
    // jump back to sequence on a disconnect.
    last_command='s';
    command='v';
    Serial.println("Remote BLE Prop onDisconnect");
    number_devices_connected--;
}

 /**
   * Called for each advertising BLE server.
   */
void onScanResult(const BLEAdvertisedDevice &advertisedDevice) {
    Serial.print("BLE Advertised Device found: ");
    Serial.println(advertisedDevice.toString().c_str());

    // We have found a device, let us now see if it contains the service we are looking for.
    //if (advertisedDevice.haveServiceUUID() && advertisedDevice.isAdvertisingService(serviceUUID)) {

    String prop=ble_connect_prop_name;

    Serial.print("Looking for ");
    Serial.println(ble_connect_prop_name);
    Serial.println("advertisedDevice.getName().compare(prop)");
    Serial.println(advertisedDevice.getName().compareTo(prop));

    if (advertisedDevice.getName() == prop) {

      Serial.print("BLE Advertised Device found: ");
      Serial.println(advertisedDevice.getName().c_str());
      BLE.getScan().stop();
      myDevice = advertisedDevice;
      doConnectRemote  = true;
      doScanRemote  = false;

    } // Found our server
    else
    {
      Serial.println("this is not the server your looking for");
    }
} // onScanResult



//void scan_for_ble_prop(void *pvParameters)
void scan_for_ble_prop()
{



  if (doScanRemote)
  { //Serial.println("doscanremote is true");
  }
  else
  {
     //Serial.println("doscanremote is false");
  }
  
    if (connectedRemote)
  { //Serial.println("connectedRemote is true");
  }
  else
  {
     //Serial.println("connectedRemote is false");
  }

 Serial.print("number_devices_connected");
  Serial.println(number_devices_connected);

  // only scan every 15 seconds - keep advertising the rest of the time.

  //connect_to_prop is flag on boot to say to connect
  //doScanRemote - we have found the prop and dont want to do any more scanning.
  

  if (connect_to_prop  && !incoming_pattern && !incoming_sequence && doScanRemote && !connectedRemote && number_devices_connected==0)
  {

    if (connectedRemote)
    {
      Serial.println("connectedRemote is true - we shouldbt be here");
    }
    else
    {
      Serial.println("connectedRemote is false - this is correct");
    }
    

    #ifdef HOOP_DEBUG
    Serial.println("millis()>ble_scan_next - start scan!.");
    Serial.println(millis());
    Serial.println(ble_scan_next);
    #endif


    #ifdef HOOP_DEBUG
    Serial.print(" BLE prop name if set is  ");  
    Serial.println(ble_connect_prop_name);
   // Serial.print("Running task : scan_for_ble_prop ");
    #endif

    //BLEDevice::getScan()->stop();
    pAdvertising.stop();
    pServer.stopAdvertising();
  //  blackit();
    delay(100);

    BLEScan pBLEScan = BLE.getScan();
    pBLEScan.onResult(onScanResult);
    pBLEScan.setInterval(1349);
    pBLEScan.setWindow(449);
    pBLEScan.setActiveScan(true);
    pBLEScan.startBlocking(BLE_SCAN_TIME_SECONDS * 1000);
    ble_scan_start=millis();
    ble_scan_next=millis()+BLE_SCAN_NEXT_INTERVAL_MILLIS;
    ble_readvertise_time=millis()+(BLE_SCAN_TIME_SECONDS*1000);
    ble_restart_required=true;
   
    //delay(2000);
    //vTaskDelete(NULL);
    
    #ifdef HOOP_DEBUG
   Serial.print("Closing  : scan_for_ble_prop ");
    #endif

  }
}

bool connectToServer() {

  delay(3500);
    // we may have found the remote service and reconnecting
    doScanRemote=false;
    
    Serial.print("Forming a connection to ");
    Serial.println(myDevice.getAddress().toString().c_str());
    
    pClient = BLE.createClient();
    Serial.println(" - Created client");

    BLE.setMTU(150);
    Serial.println(" - set MTU 150");

    pClient.onConnect([](BLEClient &, const BLEConnInfo &) { onRemoteConnect(); });
    pClient.onDisconnect([](BLEClient &, const BLEConnInfo &, uint8_t) { onRemoteDisconnect(); });

    BLERemoteService pRemoteService;

    if ( !doScanRemote)
    {
      
    // Connect to the remove BLE Server.
      pClient.connect(myDevice);
      pClient.discoverServices();  // if you pass BLEAdvertisedDevice instead of address, it will be recognized type of peer device address (public or private)
      Serial.println(" - Connected to server");
    }
    else
    {


       Serial.println(" doScanRemote is false somehow.");
      return false;
    }
    
    if ( !doScanRemote)
    {
      // Obtain a reference to the service we are after in the remote BLE server.
      pRemoteService = pClient.getService(serviceUUID);
      if (!pRemoteService) {
        Serial.print("Failed to find our service UUID: ");
        Serial.println(serviceUUID.toString().c_str());
        pClient.disconnect();
        return false;
      }
      Serial.println(" - Found our service");
    }
    else
    {
      return false;
    }

    if ( !doScanRemote)
    {
      // Obtain a reference to the characteristic in the service of the remote BLE server.
      pRemoteCharacteristic = pRemoteService.getCharacteristic(charUUID);
      if (!pRemoteCharacteristic) {
        Serial.print("Failed to find our characteristic UUID: ");
        Serial.println(charUUID.toString().c_str());
        pClient.disconnect();
        return false;
      }
      Serial.println(" - Found our characteristic");
    }
    else
    {
      return false;
    }

    if ( !doScanRemote)
    {

      // Read the value of the characteristic.
      if(pRemoteCharacteristic.canRead()) {
        String value = pRemoteCharacteristic.readValue();
        Serial.print("The characteristic value was: ");
        Serial.println(value.c_str());
      }
    }
    else
    {
      return false;
    }  

    if ( !doScanRemote)
    {
      if(pRemoteCharacteristic.canNotify())
        { // 2.7 2.7.055
        link_reset(); // 2.7
        pRemoteCharacteristic.subscribe(BLESubscription::Notify, notifyCallback);
        BLERemoteCharacteristic to_lead = pRemoteService.getCharacteristic(BLEUUID(CHARACTERISTIC_UUID_RX)); // 2.7
        if (to_lead) to_lead.writeValue(String("^link1")); // 2.7 this prop can keep in step. Older firmware ignores it
    } // 2.7
    }
    else
    {
      return false;
    }  

    connectedRemote = true;
    doConnectRemote=false;
    command='m';
    last_command='z';
    
    return true;
}


void restart_ble_if_required()
{

// once connectedRemote is set - dont touch bluetooth.

    if ( !incoming_pattern && !incoming_sequence && !connectedRemote)
    {
      
      #ifdef HOOP_DEBUG
      Serial.println("*********Restarting BLE Advertising*******");

      Serial.println("millis() > ble_readvertise_time ");
      Serial.println(millis());
      Serial.println(ble_readvertise_time);
 
      if (deviceConnected)
      {
        Serial.println("Device connected - restarting advertising");
        //deviceConnected=false;
      }
      else
      {
        Serial.println("Device disconnected or Multi Prop scan finished. - restarting advertising");
      }
      
      #endif
      pServer.startAdvertising();
      ble_restart_required=false;
    }


/*
  if (!deviceConnected && oldDeviceConnected)
  {
    delay(500);                  // give the bluetooth stack the chance to get things ready
    pServer.startAdvertising(); // restart advertising
    #ifdef HOOP_DEBUG
    Serial.println("Device DisConnected.**************************");
    Serial.println("start advertising");
    #endif
    oldDeviceConnected = deviceConnected;
  }
  // connecting
  if (deviceConnected && !oldDeviceConnected)
  {
    // do stuff here on connecting
    #ifdef HOOP_DEBUG
    Serial.println("Device Connected.");
    pServer.startAdvertising(); // restart advertising
    #endif
    oldDeviceConnected = deviceConnected;
  }
*/

}


void onServerConnect(int conn) // 2.7 2.7.046 conn: which connection
{
    pass_forget(conn); // 2.7 2.7.046 starts locked, if there is a password
    link_forget(conn); // 2.7 2.7.055
    live_forget(conn); // 2.7 2.7.056
    deviceConnected = true;
    number_devices_connected++;
    ble_restart_required=true;
    Serial.print("Device connected - number connected devices : ");
    Serial.print(number_devices_connected);
}

void onServerDisconnect(int conn) // 2.7 2.7.031 conn: which connection ended
{
    pass_forget(conn); // 2.7 2.7.046
    link_forget(conn); // 2.7 2.7.055
    live_forget(conn); // 2.7 2.7.056
    if (upload_lock) xSemaphoreTake(upload_lock, portMAX_DELAY);                      // 2.7 2.7.031
    if (conn == upload_conn)                                                          // 2.7 only the one that was sending (was: big uploads only, any device)
    {                                                                                 // 2.7
      if (upload_wait) upload_drop(false);                                            // 2.7
      upload_skip = 0; upload_conn = -1;                                              // 2.7
    }                                                                                 // 2.7
    if (upload_lock) xSemaphoreGive(upload_lock);                                     // 2.7
    deviceConnected = false;
    number_devices_connected--;
    if (number_devices_connected<=0) { gyro_ble_on = false; image_ble_on = true; }    // 2.7 2.7.032 phone gone with the diagnostics screen open: it can't send j0
    ble_restart_required=true;
    Serial.print("Device Disconnected - number connected devices : ");
    Serial.print(number_devices_connected);
}

// 2.7.031 from loop(): the phone is still connected (or wasn't noticed leaving) but has stopped sending // 2.7
static void upload_check()                                                            // 2.7
{                                                                                     // 2.7
  if (!upload_wait || !upload_lock || xSemaphoreTake(upload_lock, 0) != pdTRUE) return; // 2.7 busy: something is arriving now
  bool stopped = upload_wait && millis() - upload_data_ms > UPLOAD_QUIET_MS;          // 2.7
  if (stopped) upload_drop(true);                                                     // 2.7
  xSemaphoreGive(upload_lock);                                                        // 2.7
  if (stopped) diag_say("upload timed out");                                          // 2.7 after the lock is free
}                                                                                     // 2.7
void onRxWrite(BLECharacteristic &characteristic, const BLEConnInfo &info)            // 2.7 2.7.031 info: which connection it came from
{
    size_t length = 0;
    const uint8_t *data = characteristic.getValue(&length);
    if (data && length) {
      int conn = info.getHandle();                                                    // 2.7 2.7.031
      if (length == 6 && conn != upload_conn && !memcmp(data, "^link1", 6)) { link_add(conn); return; } // 2.7 2.7.055 a linked prop that can keep in step; no password needed, it only listens
      if (upload_lock) xSemaphoreTake(upload_lock, portMAX_DELAY);                    // 2.7
      if (!pass_gate(conn, data, length, incoming_pattern || incoming_sequence) && !upload_late_piece(conn, data, length))                                     // 2.7
      {                                                                               // 2.7
      if ((incoming_pattern || incoming_sequence) && !upload_piece) upload_piece = length; // 2.7
      ble_answering = true;                                                           // 2.7 2.7.032
      rx_conn = conn;                                                                 // 2.7
      process_characteristic(std::string(reinterpret_cast<const char *>(data), length));  // keeps zero bytes
      ble_answering = false;                                                          // 2.7 2.7.032
      rx_conn = -1;                                                                   // 2.7
      if (conn == upload_conn) upload_data_ms = millis();                             // 2.7
      if (upload_sized && !incoming_pattern && !incoming_sequence) upload_wait = false; // 2.7 finished
      }                                                                               // 2.7
      if (upload_lock) xSemaphoreGive(upload_lock);                                   // 2.7
    }
}

void do_ble()
{

  // bit of housekeeping - if the esp doesnt catch the remote disconnect.
  if ( number_devices_connected<0)
  {
    number_devices_connected=0;
  }

  if (millis()>ble_scan_next)
  {
   
    scan_for_ble_prop();
  }

  if (doConnectRemote)
  {
     #ifdef HOOP_DEBUG
    Serial.println("Master prop found connecting to prop.");
    #endif
    if (connectToServer())
    {
      Serial.println("We are now connected to the BLE Prop.");
    }
    else
    {
      Serial.println("We have failed to connect to the prop; try again after next pattern");
    }
    //doConnect = false;
    // lets try and scan and connect again.
   // doConnectRemote=false;
  }

  if ( millis() > ble_readvertise_time && ble_restart_required)
  {
//
 //   ble_restart_required=true;

    restart_ble_if_required();
  }

  

}



void send_string_s(std::string data)
{

    if (number_devices_connected>0 && !incoming_pattern && !incoming_sequence)
    {
      Serial.print("sending data ");
      Serial.println (data.c_str());
      pTxCharacteristic.setValue(String(("s"+data).c_str()));
      pTxCharacteristic.notify();
    }
}

// Used by the update code to talk to the app
bool update_app_connected()
{
    return number_devices_connected>0;
}
void update_send_to_app(const char *message)
{
    if (number_devices_connected>0 && !incoming_pattern && !incoming_sequence)
    {
      pTxCharacteristic.setValue(String(message));
      pTxCharacteristic.notify();
    }
}
// 2.7 Update diagnostics for the app: the line goes to the serial monitor and to the app as {-ouL<text>.
// 2.7 Apps that don't know {-ouL ignore it.
void update_log(const char *fmt, ...)                                               // 2.7
{                                                                                   // 2.7
  char line[160];                                                                   // 2.7
  strcpy(line, "{-ouL");                                                            // 2.7
  va_list ap;                                                                       // 2.7
  va_start(ap, fmt);                                                                // 2.7
  vsnprintf(line + 5, sizeof(line) - 5, fmt, ap);                                   // 2.7
  va_end(ap);                                                                       // 2.7
  Serial.printf("Update (to app): %s\n", line + 5);                                 // 2.7
  update_send_to_app(line);                                                         // 2.7
}                                                                                   // 2.7
// 2.7 LEDs for the main firmware's own update download (the old route in pixel_props_ota.cpp).
// 2.7 Same 7-LED display as the updater (updateoldprop) but with PURPLE ends, so you can tell
// 2.7 which program is running: spoke 1 LED 1 and LED 7 purple, LEDs 2-6 green progress,
// 2.7 every other LED on every spoke off. Only writes LEDs below number_leds (some props have < 7).
#define UPDATE_LED_SHOW    7    // 2.7 first 7 LEDs of spoke 1
#define UPDATE_LED_GREENS  5    // 2.7 LEDs 2-6
#define UPDATE_LED_LEVEL   8    // 2.7 colour value at full brightness: about the updater's 255 at APA102 brightness 1/31
#define UPDATE_LED_BLINK_MS 250 // 2.7 next green on/off time while data arrives
// 2.7.050 All through an update, LED 8 of spoke 1 pulses from off to medium purple and back, every 2 // 2.7
// seconds. Drawn from the update's own waits and downloads (no task of its own), so if it stops, the // 2.7
// update is waiting for something. Props with fewer than 8 LEDs don't show it. // 2.7
#define UPDATE_PULSE_LED   8    // 2.7 which LED, counted from 1
#define UPDATE_PULSE_LEVEL 128  // 2.7 brightest: half of 255
#define UPDATE_PULSE_MS    2000 // 2.7 off, up and back to off
static bool update_pulse_on = false;                                                // 2.7
static int update_pulse_shown = 0;                                                  // 2.7
static void update_pulse_set()                                                      // 2.7 puts it in leds[]; the caller shows it
{                                                                                   // 2.7
  if (number_leds < UPDATE_PULSE_LED) return;                                       // 2.7
  uint32_t x = millis() % UPDATE_PULSE_MS, half = UPDATE_PULSE_MS / 2;              // 2.7
  if (x > half) x = UPDATE_PULSE_MS - x;                                            // 2.7
  update_pulse_shown = update_pulse_on ? (int)(x * x * UPDATE_PULSE_LEVEL / (half * half)) : 0; // 2.7 squared: looks even to the eye
  leds[UPDATE_PULSE_LED - 1] = CRGB(update_pulse_shown, 0, update_pulse_shown);     // 2.7
}                                                                                   // 2.7
static void update_pulse_tick()                                                     // 2.7 call often: redraws at most every 40 ms
{                                                                                   // 2.7
  static uint32_t last_ms = 0;                                                      // 2.7
  if (!update_pulse_on || leds == NULL || number_leds < UPDATE_PULSE_LED || millis() - last_ms < 40) return; // 2.7
  last_ms = millis();                                                               // 2.7
  int before = update_pulse_shown;                                                  // 2.7
  update_pulse_set();                                                               // 2.7
  if (update_pulse_shown != before) FastLED.show(255);                              // 2.7
}                                                                                   // 2.7
void update_pulse_stop() { update_pulse_on = false; }                               // 2.7 the next thing drawn leaves it off
void update_wait(int ms)                                                            // 2.7 delay(ms) that keeps the pulse going
{                                                                                   // 2.7
  uint32_t start = millis(), gone = 0;                                              // 2.7
  while (gone < (uint32_t)ms)                                                       // 2.7
  {                                                                                 // 2.7
    update_pulse_tick();                                                            // 2.7
    gone = millis() - start;                                                        // 2.7
    if (gone < (uint32_t)ms) delay(ms - gone < 20 ? ms - gone : 20);                // 2.7
    gone = millis() - start;                                                        // 2.7
  }                                                                                 // 2.7
}                                                                                   // 2.7
static int update_led_last = -1;                                                    // 2.7 last frame drawn (filled * 2 + blink on), -1 = none
void update_leds(int filled, bool blink)                                            // 2.7
{                                                                                   // 2.7
  if (leds == NULL || number_leds < 1) return;                                      // 2.7 LEDs not set up
  if (filled < 0) filled = 0;                                                       // 2.7
  if (filled > UPDATE_LED_GREENS) filled = UPDATE_LED_GREENS;                       // 2.7
  bool blink_on = blink && filled < UPDATE_LED_GREENS && ((millis() / UPDATE_LED_BLINK_MS) % 2 == 0); // 2.7 by time, not by chunks
  int frame = filled * 2 + (blink_on ? 1 : 0);                                      // 2.7
  if (frame == update_led_last) { update_pulse_tick(); return; }                    // 2.7 nothing changed: don't redraw; 2.7.050 only the pulse
  update_led_last = frame;                                                          // 2.7
  bool three = (prop_type == "f" || prop_type == "d");                              // 2.7 spokes 2 and 3
  for (int i = 0; i < number_leds; i++)                                             // 2.7 every LED off first
  {                                                                                 // 2.7
    leds[i] = CRGB::Black;                                                          // 2.7
    if (three && leds_spoke_2 != NULL) leds_spoke_2[i] = CRGB::Black;               // 2.7
    if (three && leds_spoke_3 != NULL) leds_spoke_3[i] = CRGB::Black;               // 2.7
    if (three && leds_spoke_4 != NULL) leds_spoke_4[i] = CRGB::Black;               // 2.7 2.7.037
  }                                                                                 // 2.7
  for (int i = 0; i < UPDATE_LED_SHOW && i < number_leds; i++)                      // 2.7 only what fits
  {                                                                                 // 2.7
    if (i == 0 || i == UPDATE_LED_SHOW - 1)                                         // 2.7 LED 1 and LED 7
      leds[i] = CRGB(UPDATE_LED_LEVEL, 0, UPDATE_LED_LEVEL);                        // 2.7 purple
    else if (i - 1 < filled || (blink_on && i - 1 == filled))                       // 2.7 LEDs 2-6
      leds[i] = CRGB(0, UPDATE_LED_LEVEL, 0);                                       // 2.7 green
  }                                                                                 // 2.7
  update_pulse_set();                                                               // 2.7 2.7.050
  FastLED.show(255);                                                                // 2.7 full scale, so the user's brightness setting doesn't dim it; setting unchanged
}                                                                                   // 2.7
// 2.7
// 2.7.029 Before the download starts (saved details, Wi-Fi connecting) the LEDs used to be dark. // 2.7
// Now LED 5 of spoke 1 flashes purple at half brightness, every other LED off, so you can // 2.7
// see the update is doing something. The updater or update_leds() takes over from it. // 2.7
#define UPDATE_BUSY_LED    5    // 2.7 which LED, counted from 1
#define UPDATE_BUSY_LEVEL 128   // 2.7 half of 255
static bool update_busy_lit = false;                                                // 2.7
static void update_busy_draw(bool on)                                               // 2.7 2.7.050 was update_busy_led()
{                                                                                   // 2.7
  if (leds == NULL || number_leds < 1) return;                                      // 2.7 LEDs not set up
  update_busy_lit = on;                                                             // 2.7
  update_led_last = -1;                                                             // 2.7 update_leds() must draw its next frame
  bool three = (prop_type == "f" || prop_type == "d");                              // 2.7 spokes 2 and 3
  for (int i = 0; i < number_leds; i++)                                             // 2.7
  {                                                                                 // 2.7
    leds[i] = CRGB::Black;                                                          // 2.7
    if (three && leds_spoke_2 != NULL) leds_spoke_2[i] = CRGB::Black;               // 2.7
    if (three && leds_spoke_3 != NULL) leds_spoke_3[i] = CRGB::Black;               // 2.7
    if (three && leds_spoke_4 != NULL) leds_spoke_4[i] = CRGB::Black;               // 2.7 2.7.037
  }                                                                                 // 2.7
  if (on) leds[number_leds < UPDATE_BUSY_LED ? number_leds - 1 : UPDATE_BUSY_LED - 1] = CRGB(UPDATE_BUSY_LEVEL, 0, UPDATE_BUSY_LEVEL); // 2.7
  update_pulse_set();                                                               // 2.7 2.7.050
  FastLED.show(255);                                                                // 2.7 full scale, as in update_leds(): the user's brightness setting doesn't change it
}                                                                                   // 2.7
void update_busy_led(bool on) { update_pulse_on = on; update_busy_draw(on); }       // 2.7 2.7.050 on: the update has begun; off: it has stopped, so the pulse stops too
void update_busy_blink() { update_busy_draw(!update_busy_lit); }                    // 2.7 on / off, called about every half second

void send_power_space()
{

    if (number_devices_connected>0 && !incoming_pattern && !incoming_sequence)
    {
      float v_bat=getBattery();

      std::string send,sendparam,senddatabat,senddataspace,spacer;

      sendparam = "{-ps";
      senddatabat = String(v_bat).c_str();
      spacer=":";

      int space_left=SPIFFS.totalBytes()-SPIFFS.usedBytes();
      senddataspace = String(space_left).c_str();
      send=sendparam+senddatabat+spacer+senddataspace;

  //  //  Serial.println (senddatabat.c_str());
   //   Serial.println (senddataspace.c_str());
   //   Serial.println (send.c_str());

      pTxCharacteristic.setValue(String(send.c_str()));
      pTxCharacteristic.notify();
    }


}

void send_pattern_ble(String tosend )
{
    // !connectedRemote - means prop is master so send data.
    // connectedRemote - prop is slave to listen only.

    if (number_devices_connected>0 && !incoming_pattern && !incoming_sequence && !connectedRemote)
    {
      

     // const size_t CAPACITY = JSON_ARRAY_SIZE(5);

    //  StaticJsonDocument<CAPACITY> doc;
 //     JsonArray array = doc.to<JsonArray>();

  //    array.add (sfile);
  //    array.add (4);
   //   array.add("32%");

    //  serializeJson(doc, Serial);
   //   serializeJson(doc, tosend);
      Serial.print("tosend:-");
      Serial.println(tosend);
      
      std::string send,sendparam,senddata,spacer;

      sendparam = "@";
      senddata = String(tosend).c_str();
     // spacer=":";

      send=sendparam+senddata; //+spacer;

      Serial.println ("Sending slave prop data");
      
      Serial.println (senddata.c_str());

      Serial.println (send.c_str());

      pTxCharacteristic.setValue(String(send.c_str()));
      pTxCharacteristic.notify();
    }


}


// 2.7.042 "Play forever". A time of HOLD_TIME_MS or more (1000000 seconds, the app's infinity sign) stays // 2.7
// on that item until the app sends something else. Older firmware plays the same number for 11.5 days.     // 2.7
#define HOLD_TIME_MS 1000000000L                                                        // 2.7
static bool seq_hold = false;           // the item playing now has no end              // 2.7
static String seq_hold_msg;             // what linked props were sent for it           // 2.7
static int seq_hold_devs = 0;           // devices connected when last looked           // 2.7
static uint32_t seq_hold_new_ms = 0;    // when another one connected                   // 2.7
static int seq_hold_send = 0;           // sends still to do for it                     // 2.7
// Called from the playing loops. true = stop playing this item. While an item is held it also does  // 2.7
// the Bluetooth jobs that are otherwise done between items. Always false for an ordinary time.       // 2.7
static bool hold_stop()                                                                 // 2.7
{                                                                                       // 2.7
  if (command == 's' && (sequence_player_command != 'a' || sequence_player_last_command != 'a')) return true; // 2.7 2.7.054 next, back, pause, stop: now for every item, so the rainbow, flash and sparkle steps stop too
  live_tick();                                                                          // 2.7 2.7.056 also during the rainbow, flash and sparkle steps
  if (command == 's') link_tick();                                                      // 2.7 2.7.055 the lead: send the next step early
  if (command == '@' && link_due()) return true;                                        // 2.7 2.7.055 a linked prop: the next step
  if (!seq_hold) return false;                                                          // 2.7
  if (command == '@') return !current_display_image_parameters.equals(display_image_parameters); // 2.7 a linked or single pattern: another one has arrived
  if (command != 's') return false;     // the loops stop for this themselves           // 2.7
  if (sequence_player_command != 'a') return true; // next, back, pause, stop           // 2.7
  if (incoming_pattern || incoming_sequence) return false;                              // 2.7
  uint32_t now = millis();                                                              // 2.7
  static uint32_t link_try_ms = 0;      // connecting to the other prop stops the picture for a few seconds, so only now and then // 2.7
  bool link_try = doConnectRemote && (link_try_ms == 0 || now - link_try_ms > BLE_SCAN_NEXT_INTERVAL_MILLIS); // 2.7
  if (link_try) link_try_ms = now | 1;                                                  // 2.7
  if (link_try || (!doConnectRemote && !connectedRemote && ble_restart_required && now > ble_readvertise_time) // 2.7 let the phone connect again
      || (!doConnectRemote && connect_to_prop && doScanRemote && !connectedRemote && number_devices_connected <= 0 && now > ble_scan_next)) do_ble(); // 2.7 look for the prop this one follows
  int devs = number_devices_connected;                                                  // 2.7
  if (devs > seq_hold_devs) { seq_hold_new_ms = now; seq_hold_send = 2; }                // 2.7 a phone or linked prop has just connected
  seq_hold_devs = devs;                                                                 // 2.7
  if (seq_hold_send > 0 && now - seq_hold_new_ms > (seq_hold_send == 2 ? 3000u : 10000u)) // 2.7 tell it what is playing, twice in case the first is too early
  {                                                                                     // 2.7
    if (seq_hold_send == 2) send_power_space();                                         // 2.7
    seq_hold_send--;                                                                    // 2.7
    if (seq_hold_msg.length() > 0) send_pattern_ble(seq_hold_msg);                      // 2.7
  }                                                                                     // 2.7
  return false;                                                                         // 2.7
}                                                                                       // 2.7

//v1.1  - moved into task to run constantly so web doesnt freeze.
void web_task(void *pvParameters)
{
  delay(5000);
  while (1)
  {

 //   Web_loop();

    delay(250);
    //	   Serial.print("WEB TASK uxTaskGetStackHighWaterMark ");
    //   Serial.println(uxTaskGetStackHighWaterMark( NULL ));
  }
}

typedef struct colorledsB
{
  uint8_t red, green, blue, brightness;
} colorledsB;

typedef struct colorledsB leds_example[500];

//                         0									   10									   20									   30									   40									   50									   60									   70									   80									   90									   100									   110									   120
//uint8_t red[number_leds] = {255, 255, 255, 000, 000, 000, 000, 000, 000, 000, 000, 000, 000, 000, 000};   //,255,255,255,255,255,150,100,050,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000}; //255,255,255,000,000,255,255,255,255,255,255,255,255,000,000,255,255,255,255,255,255,255,255,000,
//uint8_t green[number_leds] = {000, 000, 000, 255, 255, 255, 000, 000, 000, 255, 255, 255, 000, 000, 000}; //,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000,255,255,255,255,255,255,255,255,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000};
//uint8_t blue[number_leds] = {000, 000, 000, 000, 000, 000, 255, 255, 255, 000, 000, 000, 000, 000, 000};  //,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,255,255,255,255,255,255,255,000,000,255,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000};
//uint8_t bri[number_leds] = {031, 031, 031, 031, 031, 031, 031, 031, 031, 031, 031, 031, 031, 031, 031};   //,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031,031};

void writeByte(uint8_t b)
{
  uint8_t pos;
  for (pos = 0; pos <= 7; pos++)
  {
    digitalWrite(led_data_pin, b >> (7 - pos) & 1); // 2.7 was dataPin (4); follows pins1/2/3
    digitalWrite(led_clock_pin, HIGH);              // 2.7 was clockPin (12)
    digitalWrite(led_clock_pin, LOW);               // 2.7 was clockPin (12)
  }
}

void startFrame()
{
// Serial.println("startFrame");
  writeByte(0);
  writeByte(0);
  writeByte(0);
  writeByte(0);
}

void endFrame(uint16_t count)
{
 // Serial.println("endFrame");
  writeByte(0xFF);
  writeByte(0xFF);
  writeByte(0xFF);
  writeByte(0xFF);
}

void writeleds(uint8_t red, uint8_t green, uint8_t blue, uint8_t brightness)
{
  writeByte(0b11100000 | brightness);
  writeByte(blue);
  writeByte(green);
  writeByte(red);
}

void writeColor(colorledsB color)
{
  writeleds(color.red, color.green, color.blue, color.brightness);
}

void writeColors(colorledsB *colors, uint16_t count)
{
  //Serial.println("writeColors");
  startFrame();
  for (uint16_t i = 0; i < (count+6); i++)
  {
    writeColor(colors[i]);
   // Serial.print("writeColor ");Serial.println(i);
    //delay(500);
  }
  endFrame(count);
}

// 2.7.052 Start-up lights: a small battery gauge on LEDs 1 to 5 and a rainbow that runs out along the rest, // 2.7
// then fades away and leaves the gauge. The old display (21 LEDs, mostly red when the reading is low, and // 2.7
// the version in yellow) is still what 'p' shows. // 2.7
#define START_GAUGE_LEDS 5                                                           // 2.7
#define START_LIGHTS_MS  1500    // 2.7 as long as the old display was held
#define START_LEVEL      45      // 2.7 brightness out of 255: the same as brightness 4
void doBattery();                // 2.7 further down
static bool battery_ask = false; // 2.7 true: doBattery() only works out the level
static int battery_level = 1;    // 2.7 1 to 10
static void start_lights_frame(uint32_t ms)                                          // 2.7 ms since it began
{                                                                                    // 2.7
  int lit = constrain((battery_level + 1) / 2, 1, START_GAUGE_LEDS);                 // 2.7
  CRGB gauge = lit == 1 ? CRGB(255, 0, 0) : (lit == 2 ? CRGB(255, 110, 0) : CRGB(0, 255, 0)); // 2.7 red, amber, green
  int first = START_GAUGE_LEDS + 1, room = number_leds - first;                      // 2.7 one LED off between them
  float head = ms * (room + 8.0f) / 900;                                             // 2.7 reaches the end in 0.9 s, with an 8 LED soft front
  float fade = ms > 1100 ? (ms >= START_LIGHTS_MS ? 0 : (START_LIGHTS_MS - ms) / 400.0f) : 1; // 2.7 gone over the last 0.4 s
  for (int i = 0; i < number_leds; i++)                                              // 2.7
  {                                                                                  // 2.7
    CRGB c = CRGB(0, 0, 0);                                                          // 2.7
    if (i < lit) c = gauge;                                                          // 2.7
    else if (i >= first)                                                             // 2.7
    {                                                                                // 2.7
      float b = constrain((head - (i - first)) / 8.0f, 0.0f, 1.0f) * fade;           // 2.7
      c = CHSV((uint8_t)((i - first) * 255 / room - ms / 5), 255, 255);              // 2.7 one rainbow along the LEDs, moving outwards
      c.nscale8((uint8_t)(b * 255));                                                 // 2.7
    }                                                                                // 2.7
    leds[i] = c;                                                                     // 2.7
  }                                                                                  // 2.7
  FastLED.show(START_LEVEL);                                                         // 2.7
}                                                                                    // 2.7
static void start_lights()                                                           // 2.7
{                                                                                    // 2.7
  battery_ask = true; doBattery(); battery_ask = false;                              // 2.7
  uint32_t start = millis(), ms;                                                     // 2.7
  while ((ms = millis() - start) < START_LIGHTS_MS) { start_lights_frame(ms); delay(5); } // 2.7
  start_lights_frame(START_LIGHTS_MS);                                               // 2.7 only the gauge left, until the first pattern
}                                                                                    // 2.7
void writeBattery(uint16_t count)
{
  if (battery_ask) { battery_level = count; return; }                                // 2.7 2.7.052
  //Serial.println("writeColors");

  // colorledsB colors;
 // 
#ifdef HOOP_DEBUG
  Serial.print("writing battery level ");
  Serial.println(count);
#endif
  for (uint16_t i = 0; i < number_leds; i++)
  {

    if (i == 0)
    {
      leds[i].red = 0;
      leds[i].green = 0;
      leds[i].blue = 255;
      leds[i].maximizeBrightness();

      /*    for(uint16_t j = 1; i < number_leds; i++)
          {
            	      leds[j].red=0;
				  	  leds[j].green=0;
				  	  leds[j].blue=0;
          leds[j].maximizeBrightness()=0;
		  }
          FastLED.show();
          delay(1500);
*/
    }

    if (i > 0 && i <= count * 2)
    {
      leds[i].red = 0;
      leds[i].green = 255;
      leds[i].blue = 0;
      leds[i].maximizeBrightness();
    }
    if (i > (count * 2) && i < 22)
    {
      leds[i].red = 255;
      leds[i].green = 0;
      leds[i].blue = 0;
      leds[i].maximizeBrightness();
    }
    if (i == 22)
    {
      leds[i].red = 0;
      leds[i].green = 0;
      leds[i].blue = 255;
      leds[i].maximizeBrightness();
    }
    if (i > 22)
    {
      leds[i].red = 0;
      leds[i].green = 0;
      leds[i].blue = 0;
      //leds[i].setBrightness(0);
    }
  }
  for (int vL = 24; vL < 24 + versionMain && vL < number_leds; vL++) // 2.7 stop at the end of the strip (short strips overran the LED array)
  {
    leds[vL].red = 255;
    leds[vL].green = 255;
    leds[vL].blue = 0;
    leds[vL].maximizeBrightness();

    //Serial.print("dooing main");
   // Serial.println(vL);
  }

  if (24 + versionMain < number_leds) // 2.7 only if the strip is that long
  { // 2.7
  leds[24 + versionMain].red = 0;
  leds[24 + versionMain].green = 0;
  leds[24 + versionMain].blue = 0;
 // leds[24 + versionMain].setBrightness(0);
  } // 2.7

  for (int vL = 25 + versionMain; vL < 25 + versionMain + versionDot && vL < number_leds; vL++) // 2.7 stop at the end of the strip
  {
    leds[vL].red = 0;
    leds[vL].green = 255;
    leds[vL].blue = 255;
    leds[vL].maximizeBrightness();
  //  Serial.print("dooing dot");
  //  Serial.println(vL);
  }

   leds[number_leds-1].red = 255;
      leds[number_leds-1].green = 255;
      leds[number_leds-1].blue = 0;
      leds[number_leds-1].maximizeBrightness();
  
  //writeColors(leds, number_leds);
FastLED.show();
#ifdef HOOP_DEBUG
  Serial.print("done battery level ");
#endif
  /*  for(uint32_t pos = 0; pos < 40; pos++) {
       for(uint16_t i = 0; i < number_leds; i++) {
        if (i==((number_leds)-(pos%(number_leds)))) {
          leds[i].red=random(0,255);
          leds[i].green=random(0,255);
          leds[i].blue=random(0,255);
          leds[i].maximizeBrightness()=31;
        } else {
          leds[i].red=0;
          leds[i].green=0;
          leds[i].blue=0;
          leds[i].maximizeBrightness()=0;
        }
       }
        FastLED.show();
        delay(100);

  }
*/
}

void blackit()
{

 // 

  for (uint16_t i = 0; i < number_leds; i++)
  {

    leds[i].red = 0;
    leds[i].green = 0;
    leds[i].blue = 0;
    //leds[i].setBrightness(0);
  }
FastLED.show();
  //writeColors(leds, number_leds+1);
}

void green_flash()
{

 // 

  for (uint16_t i = 0; i < number_leds; i++)
  {

    leds[i].red = 0;
    leds[i].green = 255;
    leds[i].blue = 0;
    //leds[i].setBrightness(0);
  }
FastLED.show();
  delay(100);
  command=last_command;
  blackit();

}


void blue_flash()
{

 // 
  blackit();
  delay(250);

  for (uint16_t i = 0; i < number_leds; i++)
  {

    leds[i].red = 0;
    leds[i].green = 0;
    leds[i].blue = 255;
    //leds[i].setBrightness(0);
  }
  FastLED.show();
  delay(100);
  command=last_command;
  blackit();

}

void red_flash()
{

 // 
  blackit();
  delay(250);

  for (uint16_t i = 0; i < number_leds; i++)
  {

    leds[i].red = 255;
    leds[i].green = 0;
    leds[i].blue = 0;
    //leds[i].setBrightness(0);
  }
  FastLED.show();
  delay(100);
  command=last_command;
  blackit();

}

void blackit400()
{

 // colorledsB leds[400];

  for (uint16_t i = 0; i < number_leds; i++)
  {

    leds[i].red = 0;
    leds[i].green = 0;
    leds[i].blue = 0;
    //leds[i].setBrightness(0);
  }

  //writeColors(leds, 400);
  FastLED.show();
}




void tracer1e(int runtime)
{
  
  blackit();
  //delay(500);

  //colorledsB leds[number_leds] = {};

 int endtime=millis()+runtime;
 
  while(( endtime>millis() && command == 's' ) || (command == 't' && command1 == '1') ) 
  {
    for (uint16_t i = 0; i < number_leds; i++)
    {
      //Serial.println(i);
      if (i % 10 == 0)
      {

        //Serial.println("setting i");
        //Serial.println(i);

        leds[i].red = 255;
        leds[i].green = 255;
        leds[i].blue = 255;
        //leds[i].maximizeBrightness() ;
      }
    }
    FastLED.show();
    //FastLED.show();
    delay(500);
  }
}

void tracer2e(int runtime)
{
  
  blackit();
 // delay(500);

  //colorledsB leds[number_leds] = {};

  int endtime=millis()+runtime;
  while(( endtime>millis() && command == 's' ) || (command == 't' && command1 == '2') ) 
  {
  
    for (uint16_t i = 0; i < number_leds; i++)
    {
      //Serial.println(i);
      if (i % 10 == 0)
      {

        //Serial.println("setting i");
        //Serial.println(i);

        leds[i].red = 255;
        leds[i].green = 0;
        leds[i].blue = 0;
        //leds[i].maximizeBrightness() ;
      }
    }
    FastLED.show();
    delay(100);
    for (uint16_t i = 0; i < number_leds; i++)
    {
      //Serial.println(i);
      if (i % 10 == 0)
      {

        //Serial.println("setting i");
        //Serial.println(i);

        leds[i].red = 0;
        leds[i].green = 0;
        leds[i].blue = 255;
        //leds[i].maximizeBrightness() ;
      }
    }
    FastLED.show();
    delay(100);
    for (uint16_t i = 0; i < number_leds; i++)
    {
      //Serial.println(i);
      if (i % 10 == 0)
      {

        //Serial.println("setting i");
        //Serial.println(i);

        leds[i].red = 0;
        leds[i].green = 255;
        leds[i].blue = 0;
        //leds[i].maximizeBrightness() ;
      }
    }
    FastLED.show();
    delay(100);
  }
}


void tracer1()
{
  
  blackit();
 // delay(500);

  //colorledsB leds[number_leds] = {};

  while (command == '1')
  {
    for (uint16_t i = 0; i < number_leds; i++)
    {
      //Serial.println(i);
      if (i % 10 == 0)
      {

        //Serial.println("setting i");
        //Serial.println(i);

        leds[i].red = 255;
        leds[i].green = 255;
        leds[i].blue = 255;
        //leds[i].maximizeBrightness() ;
      }
    }
    FastLED.show();
    delay(500);
  }
}

void tracer2()
{
  
  blackit();
 // delay(500);

  //colorledsB leds[number_leds] = {};

  while (command == '2')
  {
    for (uint16_t i = 0; i < number_leds; i++)
    {
      //Serial.println(i);
      if (i % 10 == 0)
      {

        //Serial.println("setting i");
        //Serial.println(i);

        leds[i].red = 255;
        leds[i].green = 0;
        leds[i].blue = 0;
        //leds[i].maximizeBrightness() ;
      }
    }
    FastLED.show();
    delay(100);
    for (uint16_t i = 0; i < number_leds; i++)
    {
      //Serial.println(i);
      if (i % 10 == 0)
      {

        //Serial.println("setting i");
        //Serial.println(i);

        leds[i].red = 0;
        leds[i].green = 0;
        leds[i].blue = 255;
        //leds[i].maximizeBrightness() ;
      }
    }
    FastLED.show();
    delay(100);
    for (uint16_t i = 0; i < number_leds; i++)
    {
      //Serial.println(i);
      if (i % 10 == 0)
      {

        //Serial.println("setting i");
        //Serial.println(i);

        leds[i].red = 0;
        leds[i].green = 255;
        leds[i].blue = 0;
        //leds[i].maximizeBrightness() ;
      }
    }
    FastLED.show();
    delay(100);
  }
}

void randomWalk(uint32_t loops, uint16_t delayms)
{
  

  for (uint32_t pos = 0; pos < loops; pos++)
  {
    if (command != 's')
      return;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's')
        return;
      if (i == (pos % (number_leds)))
      {
        leds[i].red = random(0, 255);
        leds[i].green = random(0, 255);
        leds[i].blue = random(0, 255);
        //leds[i].maximizeBrightness() ;
      }
      else
      {
        leds[i].red = 0;
        leds[i].green = 0;
        leds[i].blue = 0;
        //leds[i].setBrightness(0);
      }
    }
    FastLED.show();
    delay(delayms);
  }
}

void randomBackWalk(uint32_t loops, uint16_t delayms)
{
  

  for (uint32_t pos = 0; pos < loops; pos++)
  {
    if (command != 's')
      return;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's')
        return;
      if (i == ((number_leds) - (pos % (number_leds))))
      {
        leds[i].red = random(0, 255);
        leds[i].green = random(0, 255);
        leds[i].blue = random(0, 255);
        //leds[i].maximizeBrightness() ;
      }
      else
      {
        leds[i].red = 0;
        leds[i].green = 0;
        leds[i].blue = 0;
        //leds[i].setBrightness(0);
      }
    }
    FastLED.show();
    delay(delayms);
  }
}

void randomStep(uint32_t loops, uint16_t delayms)
{
  

  for (uint32_t pos = 0; pos < loops; pos++)
  {
    if (command != 's')
      return;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's')
        return;
      if (i <= (pos % (number_leds)))
      {
        leds[i].red = random(0, 255);
        leds[i].green = random(0, 255);
        leds[i].blue = random(0, 255);
        //leds[i].maximizeBrightness() ;
      }
      else
      {
        leds[i].red = 0;
        leds[i].green = 0;
        leds[i].blue = 0;
        //leds[i].setBrightness(0);
      }
    }
    FastLED.show();
    delay(delayms);
  }
}

void randomStepR(uint32_t loops, uint16_t delayms)
{
  

  for (uint32_t pos = 0; pos < loops; pos++)
  {
    if (command != 's')
      return;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's')
        return;
      if (i <= ((number_leds) - (pos % (number_leds))))
      {
        leds[i].red = random(0, 255);
        leds[i].green = random(0, 255);
        leds[i].blue = random(0, 255);
        //leds[i].maximizeBrightness() ;
      }
      else
      {
        leds[i].red = 0;
        leds[i].green = 0;
        leds[i].blue = 0;
        //leds[i].setBrightness(0);
      }
    }
    FastLED.show();
    delay(delayms);
  }
}

void randomBackStep(uint32_t loops, uint16_t delayms)
{
  

  for (uint32_t pos = 0; pos < loops; pos++)
  {
    if (command != 's')
      return;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's')
        return;
      if (i >= ((number_leds) - (pos % (number_leds))))
      {
        leds[i].red = random(0, 255);
        leds[i].green = random(0, 255);
        leds[i].blue = random(0, 255);
        //leds[i].maximizeBrightness() ;
      }
      else
      {
        leds[i].red = 0;
        leds[i].green = 0;
        leds[i].blue = 0;
        //leds[i].setBrightness(0);
      }
    }
    FastLED.show();
    delay(delayms);
  }
}

void randomBackStepR(uint32_t loops, uint16_t delayms)
{
  

  for (uint32_t pos = 0; pos < loops; pos++)
  {
    if (command != 's')
      return;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's')
        return;
      if (i >= (pos % (number_leds)))
      {
        leds[i].red = random(0, 255);
        leds[i].green = random(0, 255);
        leds[i].blue = random(0, 255);
        //leds[i].maximizeBrightness() ;
      }
      else
      {
        leds[i].red = 0;
        leds[i].green = 0;
        leds[i].blue = 0;
        //leds[i].setBrightness(0);
      }
    }
    FastLED.show();
    delay(delayms);
  }
}

void randomSingle(uint32_t runtime, uint16_t delayms)
{
  //blackit();
#ifdef HOOP_DEBUG
  Serial.println("Run randomsingle");
#endif
  
  uint16_t randLED, r, r1, r2, r3, r4;

  int endtime=millis()+runtime;
  while( ((endtime>millis() && command == 's' ) || command == 'd' || (endtime>millis() && command == '@' )) && !hold_stop()) // 2.7 2.7.042
  {
    feed_hardware_watchdog();
    

    randLED = random(0, number_leds);
    r = random(0, number_leds);
    r1 = random(0, number_leds);
    r2 = random(0, number_leds);
    r3 = random(0, number_leds);
    r4 = random(0, number_leds);

    for (uint16_t i = 0; i < number_leds; i++)
    {
    
      if (i == randLED || i == r || i == r1 || i == r2 || i == r3 || i == r4)
      {
        leds[i].red = random(0, 255);
        leds[i].green = random(0, 255);
        leds[i].blue = random(0, 255);
        //leds[i].maximizeBrightness() = (31);
      }
      else
      {
        leds[i].red = 0;
        leds[i].green = 0;
        leds[i].blue = 0;
        //leds[i].setBrightness(0);
      }
    }
    FastLED.show();
    delay(delayms);
  }
}

void randomPAC(uint32_t loops, uint16_t delayms)
{
  
  uint16_t l;
  for (l = 0; l < loops; l++)
  {
    if (command != 's')
      return;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's')
        return;
      leds[i].red = random(0, 255);
      leds[i].green = random(0, 255);
      leds[i].blue = random(0, 255);
    //  leds[i].maximizeBrightness() = random(1, 31);

      FastLED.show();
      delay(1);
    }
  }
}

void g(uint32_t runtime, uint16_t delayms)
{
  
 
  int endtime=millis()+runtime;
  while(( endtime>millis() && command == 's' ) || command == 'g' ) 
  {
    if (command != 's' && command != 'g')
      return;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's' && command != 'g')
        return;
      leds[i].red = 0;
      leds[i].green = 255;
      leds[i].blue = 0;
      ;
      //leds[i].maximizeBrightness() ;

      FastLED.show();
    }
    delay(10);
  }
  blackit();
}

void g1(uint32_t loops, uint16_t delayms)
{
  
  uint16_t l;
  for (l = 0; l < loops; l++)
  {
    if (command != 's' && command != 'g')
      return;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's' && command != 'g')
        return;
      leds[i].red = 0;
      leds[i].green = 255;
      leds[i].blue = 0;
      ;
     // leds[i].maximizeBrightness() = 21;

      FastLED.show();
    }
    delay(10);
  }
}

void r(uint32_t runtime, uint16_t delayms)
{
  
 
 int endtime=millis()+runtime;
  while(( endtime>millis() && command == 's' ) || (command == 'r' && command1 == '\0') ) 
  {
    if (command != 's' && command != 'r')
      return;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's' && command != 'r')
        return;
      leds[i].red = 255;
      leds[i].green = 0;
      leds[i].blue = 0;
      ;
      //leds[i].maximizeBrightness() ;

      FastLED.show();
    }
    delay(10);
  }
  blackit();
}

void runpattern(uint32_t runtime, uint16_t delayms, int image_number)
{
   tick=0;
   currentBitmap.next();

   char dig[1];
   char digs[2];
  
  int endtime=millis()+runtime;
#ifdef HOOP_DEBUG

  Serial.print("image_number =");
      Serial.println(image_number);
#endif
// save the current commands and if ble receives a command then drop out of this loop and 
// should reenter with a new image number.

  //char currentCommand=command;
  //char currentCommand1=command1;
  #ifdef HOOP_DEBUG

    printf("current free heap: %d, minimum ever free heap: %d\n", xPortGetFreeHeapSize(), xPortGetMinimumEverFreeHeapSize());
    #endif
  //while(( endtime>millis() && command == 's' ) || (currentCommand==command && currentCommand1==command1 && isDigit(command) ) )
  while(( endtime>millis()  ||  isDigit(command) ))
  {

    feed_hardware_watchdog();
    
    if (isDigit(command) && command1=='\0')
    {
      dig[0]=command;
      image_number=atoi(dig);
      tick=0;
      currentBitmap.next();
    }

    if (isDigit(command) && isDigit(command))
    {
      digs[0]=command;
      digs[1]=command1;
      image_number=atoi(digs);
      tick=0;
      currentBitmap.next();
    }


    for (uint16_t i = 0; i < number_leds; i++)
    {
      currentBitmap.displayRow(images[(image_number >= 0 && image_number < BUILTIN_PICTURES) ? image_number : PATTERN_FILE_NO], tick); // 2.7 was images[image_number]: removed built-ins show the no-pattern logo (no reading past the list)
      FastLED.show();
      tick++;
      delay(delayms);
    }
    
  }
  //blackit();
}




void display_pattern(uint32_t runtime, uint16_t delayms)
{
  


    //WHY CAN  I NOT JUST RUN THIS !?!?!!

     // int endtime=millis()+runtime;

// save the current commands and if ble receives a command then drop out of this loop and 
// should reenter with a new image number.

  //char currentCommand=command;
  //char currenaaaaatCommand1=command1;
delay(10);
yield();

Serial.println("  display_pattern(uint32_t runtime, uint16_t delayms) display_image");
Serial.println(display_image_parameters);

     

    // Deserialize the JSON document
      DeserializationError error = deserializeJson(jsonPatternParameters, display_image_parameters);

      // Test if parsing succeeds.
      if (error) {
        #ifdef HOOP_DEBUG
        Serial.print(F("deserializeJson in Run Pattern() failed: "));
        Serial.println(error.c_str());
        #endif
        yield();
        delay(1000);
       
        return;
      }



      const char* display_image_c= jsonPatternParameters[0];
      display_image=String(display_image_c);
      long brightness= jsonPatternParameters[1];
      long defaultspeed= jsonPatternParameters[2];
      const char* pattern_time=jsonPatternParameters[3];
      const char* display_type=jsonPatternParameters[4];
    
    Serial.println(display_image);
    Serial.println(brightness);
    Serial.println(defaultspeed);
    Serial.println(pattern_time);
    Serial.println(display_type);

     File f;


     if (!current_display_image_parameters.equals(display_image_parameters))
     {
      tick=0;
      Serial.println("currentBitmap.nextFree: ");
      currentBitmap.nextFree();
      Serial.println("ccccccccccccccccccccccccccccccccc open file: ");
      display_image="/"+display_image;
      current_display_image_parameters=display_image_parameters;
      f = SPIFFS.open(display_image, "r");
      Serial.println(" file opened: ");
      #ifdef HOOP_DEBUG
      Serial.print("image to display in func display_pattern:ssssssssssssssssssssssssssssssssssssssssssssssssssssssssss ");
      Serial.println(display_image);
      printf("current free heap: %d, minimum ever free heap: %d\n", xPortGetFreeHeapSize(), xPortGetMinimumEverFreeHeapSize());
      unsigned long timeis=millis()/1000;
      Serial.print("Current run time display pattern in secoddddddddddddddddddddddddddnds: ");
      Serial.println(timeis);
      #endif
      
    }
      // currentBitmap.next();

  //while(( endtime>millis() && command == 's' ) || (currentCommand==command && currentCommand1==command1 && isDigit(command) ) )
  while(  command == '@' && current_display_image_parameters.equals(display_image_parameters))   
  {
    feed_hardware_watchdog();

  //  for (uint16_t i = 0; i < number_leds; i++)
  ////  {
//if (command != '@' || !current_display_image.equals(display_image))
   //   {
   //     Serial.print("Breaking out ");
    //    break;
    //  }
      currentBitmap.displayRow(f, tick);
     
      FastLED.show();
      tick++;
      delay(delayms);
   // }
    
  }

   if (!current_display_image_parameters.equals(display_image_parameters))
   {
     Serial.println("closing file: ");
    f.close();
    Serial.println("closing file closed: ");

   }
  
  //blackit();
}

/* new one

void display_pattern(uint32_t runtime, uint16_t delayms)
{
   tick=0;
   currentBitmap.nextFree();
  
 // int endtime=millis()+runtime;

// save the current commands and if ble receives a command then drop out of this loop and 
// should reenter with a new image number.

  //char currentCommand=command;
  //char currentCommand1=command1;
    display_image="/"+display_image;
    current_display_image=display_image;
#ifdef HOOP_DEBUG
    Serial.print("image to display in func");
    Serial.println(display_image);
#endif
     File f = SPIFFS.open(display_image, "r");
    // currentBitmap.next();
#ifdef HOOP_DEBUG
     printf("current free heap: %d, minimum ever free heap: %d\n", xPortGetFreeHeapSize(), xPortGetMinimumEverFreeHeapSize());
     unsigned long timeis=millis()/1000;
     Serial.print("Current run time display pattern in seconds: ");
     Serial.println(timeis);
#endif


  //while(( endtime>millis() && command == 's' ) || (currentCommand==command && currentCommand1==command1 && isDigit(command) ) )
  while(  command == '@' && current_display_image.equals(display_image) )  
  {
    feed_hardware_watchdog();

    for (uint16_t i = 0; i < number_leds; i++)
    {
      currentBitmap.displayRow(f, tick);
     
      FastLED.show();
      tick++;
      delay(delayms);
    }
    
  }
  f.close();
  
  //blackit();
}


*/
void display_hoop_colour()
{



  //Serial.println(atoi(redcolour));
//Serial.println(atoi(greencolour));
//Serial.println(atoi(bluecolour));

  int r=display_colour.substring(0,3).toInt();
  int g=display_colour.substring(3,6).toInt();
  int b=display_colour.substring(6,9).toInt();


  new_colour=true;

  while( command == '+' && new_colour ) 
  {
    
    if (command != '+')
      return;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != '+' )
        return;
      leds[i].red = r;
      leds[i].green =g;
      leds[i].blue = b;
      ;
      leds[i].maximizeBrightness() ;

      FastLED.show();
    }
    delay(600);
  }
  //blackit();
}



void b(uint32_t runtime, uint16_t delayms)
{
  
  
   int endtime=millis()+runtime;
  while(( endtime>millis() && command == 's' ) || command == 'b'  ) 
  {
    if (command != 's' && command != 'b')
      return;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's' && command != 'b')
        return;
      leds[i].red = 0;
      leds[i].green = 0;
      leds[i].blue = 255;
      ;
      //leds[i].maximizeBrightness() ;

      FastLED.show();
    }
    delay(10);
  }
  //blackit();
}

void rgb_ble(uint32_t runtime, uint16_t delayms)
{
  
  
  // sent from ble command from master( endtime>millis() && command == '@' ) 

  unsigned long endtime=millis()+runtime;

 

  while( endtime>millis() && !hold_stop()) // 2.7 2.7.042
  {
  
    for (uint16_t i = 0; i < number_leds; i++)
    {
    
      leds[i].red = 255;
      leds[i].green = 255;
      leds[i].blue = 0;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();

    delay(delayms);
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != '@' )
        return;
      leds[i].red = 0;
      leds[i].green = 255;
      leds[i].blue = 0;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();
    delay(delayms);
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != '@')
        return;
      leds[i].red = 0;
      leds[i].green = 0;
      leds[i].blue = 255;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();
    delay(delayms);
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != '@')
        return;
      leds[i].red = 0;
      leds[i].green = 0;
      leds[i].blue = 0;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();
    delay(delayms);
  }
}

void rgb(uint32_t runtime, uint16_t delayms)
{
  
  // sent from ble command from master( endtime>millis() && command == '@' ) 

  int endtime=millis()+runtime;
  while((( endtime>millis() && command == 's' ) || command == 'a'  ) && !hold_stop()) // 2.7 2.7.042
  {

    for (uint16_t i = 0; i < number_leds; i++)
    {
    
      leds[i].red = 255;
      leds[i].green = 255;
      leds[i].blue = 0;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();

    delay(delayms);
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's' && command != 'a')
        return;
      leds[i].red = 0;
      leds[i].green = 255;
      leds[i].blue = 0;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();
    delay(delayms);
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's' && command != 'a')
        return;
      leds[i].red = 0;
      leds[i].green = 0;
      leds[i].blue = 255;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();
    delay(delayms);
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's' && command != 'a')
        return;
      leds[i].red = 0;
      leds[i].green = 0;
      leds[i].blue = 0;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();
    delay(delayms);
  }
}

void rainbowflash(uint32_t runtime, uint16_t delayms)
{
  
 
  int endtime=millis()+runtime;
  while( endtime>millis())
  {
    if (command != 's' && command != 'a')
      return;
      //RED
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's' && command != 'a')
        return;
      leds[i].red = 255;
      leds[i].green = 0;
      leds[i].blue = 0;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();

    delay(delayms);
    //ORANGE
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's' && command != 'a')
        return;
      leds[i].red = 255;
      leds[i].green = 127;
      leds[i].blue = 0;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();
    delay(delayms);
    // GREEN
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's' && command != 'a')
        return;
      leds[i].red = 0;
      leds[i].green = 255;
      leds[i].blue = 0;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();
    delay(delayms);
    // BLUE
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's' && command != 'a')
        return;
      leds[i].red = 0;
      leds[i].green = 0;
      leds[i].blue = 255;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();
    delay(delayms);
        // INDIGO
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's' && command != 'a')
        return;
      leds[i].red = 75;
      leds[i].green = 0;
      leds[i].blue = 130;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();
    delay(delayms);
        // Violet
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's' && command != 'a')
        return;
      leds[i].red = 148;
      leds[i].green = 0;
      leds[i].blue =211;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();
    delay(delayms);


    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's' && command != 'a')
        return;
      leds[i].red = 0;
      leds[i].green = 0;
      leds[i].blue = 0;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();
    delay(delayms);
  }
}

/*void squares(uint32_t loops, uint16_t delayms)
{

	blackit();
	int delaytime=1000;
	Serial.println("squares");
	
	SQUARE_SIZE=20;
	
	colorledsB leds[number_leds]={};

	while( command =='4')
	{
		for(uint16_t s = 0; s < SQUARE_SIZE; s++)
		{
			if (s==0)
			{
				Serial.println("line out");
				for(uint16_t i = 0; i < number_leds; i++)
				{
			//Serial.println(i);
					leds[i].red=255;
					leds[i].green=255;
					leds[i].blue=255;
					leds[i].maximizeBrightness()=31;

				}
				FastLED.show();
				delay(delaytime);
			}
			else
			{
				Serial.println("dots out");
				for(uint16_t i = 0; i < number_leds; i++)
				{
			//Serial.println(i);
				   if (i % SQUARE_SIZE == 0 )
				   {
						leds[i].red=255;
						leds[i].green=255;
						leds[i].blue=255;
						leds[i].maximizeBrightness()=31;
					}
				}
				FastLED.show();
				delay(delaytime);
			}
		}
	}
}


*/

void squares(uint32_t loops, uint16_t delayms)
{
  
  blackit();
  //delay(500);

  //colorledsB leds[number_leds] = {};
  colorledsB ledsl[number_leds] = {};

  SQUARE_SIZE = 20;

  while (command == '4')
  {
    for (uint16_t s = 0; s < SQUARE_SIZE; s++)
    {
      if (s == 0)
      {
        //rial.println("lines");
        for (uint16_t i = 0; i < number_leds; i++)
        {

          ledsl[i].red = 255;
          ledsl[i].green = 255;
          ledsl[i].blue = 255;
          ;
          //ledsl[i].maximizeBrightness() ;
        }
        writeColors(ledsl, number_leds);
        delay(flash);
        //blackit();
        //delay(100);
      }
      else
      {
        //	Serial.println("dots");
        for (uint16_t i = 0; i < number_leds; i++)
        {
          //Serial.println(i);
          if (i % 10 == 0)
          {

            //Serial.println("setting i");
            //Serial.println(i);

            leds[i].red = 255;
            leds[i].green = 255;
            leds[i].blue = 255;
            //leds[i].maximizeBrightness() ;
          }
          else
          {
            leds[i].red = 0;
            leds[i].green = 0;
            leds[i].blue = 0;
            //leds[i].setBrightness(0);
          }
        }

        FastLED.show();
        delay(flash);
      }
    }
  }
}

void squares5(uint32_t runtime, uint16_t delayms, int r, int g, int b)
{
  
  blackit();
  //delay(500);

  //colorledsB leds[number_leds] = {};
  colorledsB ledsl[number_leds] = {};

  SQUARE_SIZE = 20;

  bool squareplace = false;

   int endtime=millis()+runtime;
  while( (endtime>millis() && command == 's' ) || (command == 'r' && command1 == '5') ) 
  {
    feed_hardware_watchdog();

    for (uint16_t s = 0; s < SQUARE_SIZE; s++)
    {
      if (s == 0)
      {
        //rial.println("lines");
        for (uint16_t i = 0; i < number_leds; i++)
        {

          ledsl[i].red = r;
          ledsl[i].green = g;
          ledsl[i].blue = b;
          ;
          //ledsl[i].maximizeBrightness() ;
        }
        writeColors(ledsl, number_leds);
        delay(flash);
        if (squareplace)
        {
          squareplace = false;
        }
        else
        {
          squareplace = true;
        }

        //blackit();
        //delay(100);
      }
      else
      {
        //	Serial.println("dots");
        bool whitesquare;
        if (squareplace)
        {
          whitesquare = true;
        }
        else
        {
          whitesquare = false;
        }

        for (uint16_t i = 0; i < number_leds; i++)
        {
          //Serial.println(i);

          if (i % 10 == 0)
          {

            //Serial.println("setting i");
            //Serial.println(i);

            leds[i].red = r;
            leds[i].green = g;
            leds[i].blue = b;
            //leds[i].maximizeBrightness() ;
            if (whitesquare)
            {
        //      Serial.println("whites");
              whitesquare = false;
            }
            else
            {
              whitesquare = true;
          //    Serial.println("notwhites");
            }
          }
          else
          {
            if (whitesquare)
            {

              leds[i].red = r;
              leds[i].green = g;
              leds[i].blue = b;
              //leds[i].maximizeBrightness() ;
            }
            else
            {

              leds[i].red = 0;
              leds[i].green = 0;
              leds[i].blue = 0;
              //leds[i].setBrightness(0);
            }
          }
        }

        FastLED.show();
        delay(flash);
      }
    }
  }
}

void squares5e(uint32_t runtime, uint16_t delayms)
{
  
  blackit();
  //delay(500);

  //colorledsB leds[number_leds] = {};
  colorledsB ledsl[number_leds] = {};

  SQUARE_SIZE = 20;

  bool squareplace = false;

   int endtime=millis()+runtime;
  while( endtime>millis())
  {
   // if(command != '5' && command != 's') return;
    for (uint16_t s = 0; s < SQUARE_SIZE; s++)
    {
      if (s == 0)
      {
        //rial.println("lines");
        for (uint16_t i = 0; i < number_leds; i++)
        {

          ledsl[i].red = 255;
          ledsl[i].green = 255;
          ledsl[i].blue = 255;
          ;
          //ledsl[i].maximizeBrightness() ;
        }
        writeColors(ledsl, number_leds);
        delay(flash);
        if (squareplace)
        {
          squareplace = false;
        }
        else
        {
          squareplace = true;
        }

        //blackit();
        //delay(100);
      }
      else
      {
        //	Serial.println("dots");
        bool whitesquare;
        if (squareplace)
        {
          whitesquare = true;
        }
        else
        {
          whitesquare = false;
        }

        for (uint16_t i = 0; i < number_leds; i++)
        {
          //Serial.println(i);

          if (i % 10 == 0)
          {

            //Serial.println("setting i");
            //Serial.println(i);

            leds[i].red = 255;
            leds[i].green = 255;
            leds[i].blue = 255;
            //leds[i].maximizeBrightness() ;
            if (whitesquare)
            {
           //   Serial.println("whites");
              whitesquare = false;
            }
            else
            {
              whitesquare = true;
       //       Serial.println("notwhites");
            }
          }
          else
          {
            if (whitesquare)
            {

              leds[i].red = 255;
              leds[i].green = 255;
              leds[i].blue = 255;
              //leds[i].maximizeBrightness() ;
            }
            else
            {

              leds[i].red = 0;
              leds[i].green = 0;
              leds[i].blue = 0;
              //leds[i].setBrightness(0);
            }
          }
        }

        FastLED.show();
        delay(flash);
      }
    }
  }
}

void bgw(uint32_t loops, uint16_t delayms)
{
  
  uint16_t l;
  for (l = 0; l < loops; l++)
  {
    if (command != 's')
      return;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's')
        return;
      leds[i].red = 0;
      leds[i].green = 0;
      leds[i].blue = 255;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();

    delay(delayms);
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's')
        return;
      leds[i].red = 0;
      leds[i].green = 255;
      leds[i].blue = 0;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();
    delay(delayms);
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's')
        return;
      leds[i].red = 255;
      leds[i].green = 255;
      leds[i].blue = 255;
      ;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();
    delay(delayms);
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's')
        return;
      leds[i].red = 0;
      leds[i].green = 0;
      leds[i].blue = 0;
      //leds[i].maximizeBrightness() ;
    }
    FastLED.show();
    delay(delayms);
  }
}

void stripeit(uint32_t loops, uint16_t delayms)
{
  
  uint16_t l;

  int missing = 0;
  for (l = 0; l < loops; l++)
  {
    if (command != 's')
      return;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's')
        return;
      if (i < missing || i > (missing + 30))
      {
        //  Serial.print(i);
        // Serial.println ("add blue");
        leds[i].red = 0;
        leds[i].green = 0;
        leds[i].blue = 255;
        //leds[i].maximizeBrightness() ;
      }
      else
      { //Serial.print(i);
        //Serial.println ("add black");
        leds[i].red = 0;
        leds[i].green = 0;
        leds[i].blue = 0;
        //leds[i].setBrightness(0);
      }
    }
    FastLED.show();
    delay(delayms);
    missing = missing + 2;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's')
        return;
      if (i < missing || i > missing + 30)
      {
        if (command != 's')
          return;
        leds[i].red = 0;
        leds[i].green = 255;
        leds[i].blue = 0;
        //leds[i].maximizeBrightness() ;
      }
      else
      {
        leds[i].red = 0;
        leds[i].green = 0;
        leds[i].blue = 0;
        //leds[i].setBrightness(0);
      }
    }
    FastLED.show();
    delay(delayms);
    missing = missing + 2;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's')
        return;
      if (i < missing || i > missing + 30)
      {
        if (command != 's')
          return;
        leds[i].red = 255;
        leds[i].green = 0;
        leds[i].blue = 0;
        //leds[i].maximizeBrightness() ;
      }
      else
      {
        leds[i].red = 0;
        leds[i].green = 0;
        leds[i].blue = 0;
        //leds[i].setBrightness(0);
      }
    }
    FastLED.show();
    delay(delayms);
    missing = missing + 2;
    if (missing > number_leds)
    {
      missing = 0;
    }
  }
}

void randomWalk3(uint32_t loops, uint16_t delayms)
{
  

  for (uint32_t pos = 0; pos < loops; pos++)
  {
    if (command != 's')
      return;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's')
        return;
      if (i == (pos % (number_leds)))
      {
        leds[i].red = random(0, 255);
        leds[i].green = random(0, 255);
        leds[i].blue = random(0, 255);
        //leds[i].maximizeBrightness() ;
      }
      else
      {
        leds[i].red = 0;
        leds[i].green = 0;
        leds[i].blue = 0;
        //leds[i].setBrightness(0);
      }
    }
    FastLED.show();
    delay(delayms);
  }
}

void rain(uint32_t loops, uint16_t delayms)
{
  
  uint16_t l;

  //  int place=0;
  for (l = 0; l < loops; l++)
  {
    if (command != 's')
      return;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's')
        return;
      Serial.print("here");
      if (i > 0 && i < 53)
      {
        //  Serial.print(i);
        // Serial.println ("add blue");
        leds[i].red = 0;
        leds[i].green = 0;
        leds[i].blue = 255;
        //leds[i].maximizeBrightness() ;
      }
      if (i >= 53 && i < 106)
      {
        //  Serial.print(i);
        // Serial.println ("add blue");
        leds[i].red = 0;
        leds[i].green = 255;
        leds[i].blue = 0;
        //leds[i].maximizeBrightness() ;
      }

      if (i >= 106 && i < 159)
      {
        //  Serial.print(i);
        // Serial.println ("add blue");
        leds[i].red = 255;
        leds[i].green = 255;
        leds[i].blue = 0;
        //leds[i].maximizeBrightness() ;
      }

      if (i >= 159 && i < 202)
      {
        //  Serial.print(i);
        // Serial.println ("add blue");
        leds[i].red = 51;
        leds[i].green = 255;
        leds[i].blue = 255;
        //leds[i].maximizeBrightness() ;
      }

      if (i >= 202 && i < 255)
      {
        //  Serial.print(i);
        // Serial.println ("add blue");
        leds[i].red = 153;
        leds[i].green = 51;
        leds[i].blue = 255;
        //leds[i].maximizeBrightness() ;
      }

      if (i >= 255 && i < 308)
      {
        //  Serial.print(i);
        // Serial.println ("add blue");
        leds[i].red = 160;
        leds[i].green = 160;
        leds[i].blue = 160;
        //leds[i].maximizeBrightness() ;
      }
      if (i >= 308 && i < 371)
      {
        //  Serial.print(i);
        // Serial.println ("add blue");
        leds[i].red = 255;
        leds[i].green = 255;
        leds[i].blue = 255;
        //leds[i].maximizeBrightness() ;
      }
    }
    FastLED.show();
    delay(delayms);
  }
}

void ygflash(uint32_t loops, uint16_t delayms)
{
  /*
  uint16_t l = 0;

  //    int place=0;
  //uint8_t maximizeBrightness()=0;
  //uint8_t g=0;
  //uint8_t b=0;
  //	uint8_t r=0;
  int t = millis() + 10000;

  while (t > millis())
  {
    if (command != 's' && command != '3')
      return;
    // Serial.println("t");
    //           Serial.println(t);
    //          Serial.println(millis());

    for (uint16_t i = 0; i < 110; i++)
    {
      if (command != 's' && command != '3')
        return;

      //   Serial.println("start here");
      //    Serial.println("i");
      //   Serial.println(i);

      //  Serial.print(i);
      // Serial.println ("add blue");
      leds[i + l].red = red[i];
      leds[i + l].green = green[i];
      leds[i + l].blue = blue[i];
      //leds[i + l].maximizeBrightness() = bri[i];
      leds[2 * i + l].red = red[i];
      leds[2 * i + l].green = green[i];
      leds[2 * i + l].blue = blue[i];
    //  leds[2 * i + l].maximizeBrightness() = bri[i];
      if ((3 * i + l) < 371)
      {
        //       Serial.println("z under");
        //Serial.println(z);
        leds[3 * i + l].red = red[i];
        leds[3 * i + l].green = green[i];
        leds[3 * i + l].blue = blue[i];
     //   leds[3 * i + l].maximizeBrightness() = bri[i];
      }
      else
      {
        int z;
        z = (3 * i + l) - 371;
        //      Serial.println("z over");
        //                    Serial.println(z);
        leds[z].red = red[i];
        leds[z].green = green[i];
        leds[z].blue = blue[i];
       // leds[z].maximizeBrightness() = bri[i];
      }
    }
    FastLED.show();
    yield();

    if (l > 123)
    {
      l = 0;
    }
    else
    {
      l++;
    }
    // delay(1000);
  }
  blackit();

  */
}

// Lends the image buffer's memory to the update. Not while an image is arriving.
void release_pattern_buffer()
{
  if (pattern_to_save == nullptr || incoming_pattern) return;
  unsigned char *buffer = pattern_to_save;
  pattern_to_save = nullptr;   // clear first, so nothing new is written to it
  free(buffer);
  printf("Update: image buffer released, free memory %d bytes\n", (int)xPortGetFreeHeapSize());
}

// Takes the image buffer back. Restarts the prop if the memory cannot be had.
void reclaim_pattern_buffer()
{
  if (pattern_to_save != nullptr) return;
  pattern_to_save = (unsigned char *)calloc(PATTERN_BUFFER_SIZE, 1);
  if (pattern_to_save == nullptr)
  {
    printf("Update: could not get the image buffer back, restarting\n");
    fflush(stdout);
    delay(500);
    esp_restart();
  }
  printf("Update: image buffer reserved again\n");
}

void update_web()
{
  live_on = false; // 2.7 2.7.056 frees its memory for the update
#ifdef HOOP_DEBUG
  Serial.println("Checking web");
  #endif
  if (dragon_startup_on) dragon_startup_stop();                                      // 2.7 2.7.029 the dragon's rainbow must not draw over the update light
  blackit();
  update_busy_led(true);                                                            // 2.7 2.7.029
  update_log("Update: checking the saved Wi-Fi details");                          // 2.7
  wifiname=osHoop_preferences.getString("wifiname","");                              // 2.7 2.7.043 as saved now: these were only read at switch-on, so
  wifipasswd=osHoop_preferences.getString("wifipasswd","");                          // 2.7 details the app had just sent were not used until a restart
  update_wait(500);                                                                 // 2.7 2.7.050 was delay(500); 2.7.029 was delay(1000): now two halves with the light changing between them
  update_busy_blink();                                                              // 2.7
  update_wait(500);                                                                 // 2.7 2.7.050 was delay(500)
#ifdef HOOP_DEBUG

  Serial.print("Connecting to Web with params :-");
  Serial.print(wifiname);
  Serial.print(" ");
  Serial.println(mask_password(wifipasswd.c_str()).c_str());
#endif

  if (wifiname.compareTo("")==0)
  {
#ifdef HOOP_DEBUG

    Serial.println("Wifi Name =\"\" - abort update");
    #endif
    update_busy_led(false);                                                        // 2.7 2.7.029
    update_log("Update: no Wi-Fi name saved - update stopped");                    // 2.7
    return;
  }
  
  if (wifipasswd.compareTo("")==0)
  {
    #ifdef HOOP_DEBUG

    Serial.println("Wifi Password =\"\" - abort update");
    #endif
    update_busy_led(false);                                                        // 2.7 2.7.029
    update_log("Update: no Wi-Fi password saved - update stopped");                // 2.7
    return;
  }


        wifiname.toCharArray(hoopSsid, wifiname.length()+1);
        wifipasswd.toCharArray(hoopPassword,wifipasswd.length()+1);

  currentBitmap.ramFree();                                                          // 2.7 give the picture's RAM copy back before the update (2.7.010)
  release_pattern_buffer();
  update_log("Update: connecting to Wi-Fi \"%s\", password %s", hoopSsid, mask_password(hoopPassword).c_str()); // 2.7
  uint32_t wifi_start_ms = millis();                                                // 2.7
  WiFi_setup();
  //
  //Web_setup();

  if (WiFi.status() == WL_CONNECTED)
  {
    #ifdef HOOP_DEBUG
    Serial.println(" connected to Internet");
    #endif
    update_busy_led(true);                                                         // 2.7 2.7.029 connected: stays lit until the download's own lights
    update_log("Update: Wi-Fi connected in %.1f s, IP %s, signal %d dBm, channel %d", // 2.7
               (millis() - wifi_start_ms) / 1000.0f, WiFi.localIP().toString().c_str(), // 2.7
               (int)WiFi.RSSI(), (int)WiFi.channel());                              // 2.7
  }
  else
  {
    #ifdef HOOP_DEBUG
    Serial.println("Hoop- failed to connect to Internet - abort update");
    #endif
    update_busy_led(false);                                                        // 2.7 2.7.029
    update_log("Update: Wi-Fi did not connect - update stopped");                  // 2.7
    reclaim_pattern_buffer();
    return;
  }


  //xTaskCreatePinnedToCore(web_task, "web_task", 6500, NULL, 1, NULL, ARDUINO_RUNNING_CORE1);

  update_wait(500); // 2.7 2.7.050 was delay(500)
  update_refresh_updater();                                                         // 2.7 new updater from the server, if it differs
  update_log("Update: Wi-Fi OK, handing over to the updater");                     // 2.7
  if (!update_via_updater()) // 2.7 props with the updater slot: it does the download
  {                                                                                 // 2.7
    if (update_has_updater_slot())                                                  // 2.7 converted prop, but its updater is damaged
    {                                                                               // 2.7
      update_busy_led(false);                                                      // 2.7 2.7.029
      update_log("Update: the updater is damaged and wasn't replaced - update stopped, firmware not touched. Press update again"); // 2.7
      WiFi.disconnect(true);                                                        // 2.7 Wi-Fi off again, back to the patterns
      WiFi.mode(WIFI_OFF);                                                          // 2.7
      reclaim_pattern_buffer();                                                     // 2.7 as for a Wi-Fi failure
      return;                                                                       // 2.7
    }                                                                               // 2.7
    update_log("Update: no updater on this prop, using the old download");         // 2.7
    update_hoopfx(true);     // 2.7 otherwise the old download (fetches the updater as hoopfx.bin)
  }                                                                                 // 2.7

  delay(50);
#ifdef HOOP_DEBUG
  Serial.println(" configuration completed, lets go !");
  #endif
}


void setpixel(int pixel,int pause,int red,int green, int blue)
{
  

  for (int i = 0; i < number_leds; i++)
  {
    if (i==pixel)
    {
      leds[i].red = red;
      leds[i].green = green;
      leds[i].blue = blue;
      //leds[i].maximizeBrightness() ;
      /*      Serial.print("setting led ");Serial.println(i);
Serial.print("setting red ");Serial.println(red);
Serial.print("setting blue ");Serial.println(blue);
Serial.print("setting green ");Serial.println(green);
 */
    }
    else
    {
      leds[i].red = 0;
      leds[i].green = 0;
      leds[i].blue = 0;
      //leds[i].setBrightness(0);
    }
    
  }

  FastLED.show();

  delay(pause);
  blackit();
}

void rainbow(uint32_t runtime, uint16_t delayms)
{
  Serial.println("into RAINBOW!!!!!!!!!!!!!!!!!!!!!!!!!!!!!");
    
  int endtime=millis()+runtime;
 // while(( endtime>millis() && command == 's' ) || (command == 'r' && command1 == 'a') ) 
  //{
   
//Serial.print("command ");Serial.println(command);

 int k = 0;
  int l = 0;
  int m = 0;
  int red=0,green=0,blue = 0;

  for (int i = 0; i < number_leds; i++) {
    if ( ( i >= 0 ) && ( i < number_leds * 1 / 3 ) ) {
      red = 255 * k / (number_leds / 3);
      green = 0;
      blue = 255 - (255 * k / (number_leds / 3) );
      k++;
    }
    if ( ( i >= number_leds * 1 / 3 ) && ( i < number_leds * 2 / 3 ) ) {
      red = 255 - (255 * l / (number_leds / 3) );
      green = 255 * l / (number_leds / 3);
      blue = 0;
      l++;
    }
    if ( ( i >= number_leds * 2 / 3 ) && ( i < number_leds * 3 / 3 ) ) {
      red = 0;
      green = 255 - (255 * m / (number_leds / 3) );
      blue = 255 * m / (number_leds / 3);
      m++;
    }

      leds[i].red = red;
      leds[i].green = green;
      leds[i].blue = blue;
      //leds[i].maximizeBrightness() ;


      
      ////Serial.print("setting led ");Serial.println(i);
//Serial.print("setting red ");Serial.println(red);
//Serial.print("setting blue ");Serial.println(blue);
//Serial.print("setting green ");Serial.println(green);


  //  strip.number_ledsColor((i + j) % number_leds, RgbColor(red, green, blue));
  }


  FastLED.show();





   /*  for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's' && command != 'b')return;

      leds[i].red = 0;
      leds[i].green = 0;
      leds[i].blue = 255;
      //leds[i].maximizeBrightness() ;

      FastLED.show();
    }
    */
    while((( endtime>millis() && command == 's' ) || (command == 'r' && command1 == 'a') ) && !hold_stop()) // 2.7 2.7.042
    {

//Serial.println("Wiaiting");
    delay(10);
    }
 // blackit();
}



void rainbowrotate(uint32_t runtime, uint16_t delayms)
{
  
  //uint16_t l;

   int endtime=millis()+runtime;


 int k = 0;
  int l = 0;
  int m = 0;
  int red=0,green=0,blue = 0;

  for (int i = 0; i < number_leds; i++) {
    if ( ( i >= 0 ) && ( i < number_leds * 1 / 3 ) ) {
      red = 255 * k / (number_leds / 3);
      green = 0;
      blue = 255 - (255 * k / (number_leds / 3) );
      k++;
    }
    if ( ( i >= number_leds * 1 / 3 ) && ( i < number_leds * 2 / 3 ) ) {
      red = 255 - (255 * l / (number_leds / 3) );
      green = 255 * l / (number_leds / 3);
      blue = 0;
      l++;
    }
    if ( ( i >= number_leds * 2 / 3 ) && ( i < number_leds * 3 / 3 ) ) {
      red = 0;
      green = 255 - (255 * m / (number_leds / 3) );
      blue = 255 * m / (number_leds / 3);
      m++;
    }

      leds[i].red = red;
      leds[i].green = green;
      leds[i].blue = blue;
      //leds[i].maximizeBrightness() ;


      
   /*   Serial.print("setting led ");Serial.println(i);
Serial.print("setting red ");Serial.println(red);
Serial.print("setting blue ");Serial.println(blue);
Serial.print("setting green ");Serial.println(green);
 */

  //  strip.number_ledsColor((i + j) % number_leds, RgbColor(red, green, blue));
  
  }

 // FastLED.show();


     
  while( ((endtime>millis() && command == 's' ) || (command == 'r' && command1 == 'r') || (endtime>millis() && command == '@' )) && !hold_stop()) // 2.7 2.7.042 
  {
  
    feed_hardware_watchdog();

    int next_green=leds[0].green; int next_red=leds[0].red;int next_blue=leds[0].blue;
    for (uint16_t i = 0; i < number_leds; i++)
    {
      
     // if (command != 's' && command != 'b')return;
      if (i==(number_leds-1))
      {
        
        leds[number_leds-1].red = next_red;
        leds[number_leds-1].green = next_green;
        leds[number_leds-1].blue =next_blue;
        leds[number_leds-1].red = next_red;
        leds[number_leds-1].green = next_green;
        leds[number_leds-1].blue =next_blue;

        leds[number_leds-1].maximizeBrightness();
    //    Serial.print("setting first");
      }
      else
      {
        leds[i].red = leds[i+1].red;
        leds[i].green = leds[i+1].green;
        leds[i].blue = leds[i+1].blue;
        leds[i].red = leds[i+1].red;
        leds[i].green = leds[i+1].green;
        leds[i].blue = leds[i+1].blue;
        leds[i].maximizeBrightness();
      }

    }

    //FastLED.show();
      FastLED.show();
      delay(delayms);
     
      
   }
  
  blackit();
}


/*void orange_white(int runtime)
{
  //blackit();

  
  
     if (command != 's' )return;


    int orange=5;white=20;gap=20;
     
    for (uint16_t i = 0; i < number_leds; i++)
    {
      if (command != 's' ) return;

        leds[i].red = 0;
        leds[i].green = 0;
        leds[i].blue = 0;
        //leds[i].setBrightness(0);
      
    }
    FastLED.show();

  int endtime=millis()+runtime;
  while( endtime>millis())
  {

  delay(10);
  }
}
 */

bool fade_out( const char* sfileCurrent)
{


          if( sfileCurrent[0]==FADEOUT[0] &&
               sfileCurrent[1]==FADEOUT[1] &&
               sfileCurrent[2]==FADEOUT[2] &&
               sfileCurrent[3]==FADEOUT[3] &&
               sfileCurrent[4]==FADEOUT[4] &&
               sfileCurrent[5]==FADEOUT[5] &&
               sfileCurrent[6]==FADEOUT[6] &&
               sfileCurrent[7]==FADEOUT[7])
               {
                 return true;
               }
  return  false;

}


bool fade_in( const char* sfileCurrent)
{


          if( sfileCurrent[0]==FADEIN[0] &&
               sfileCurrent[1]==FADEIN[1] &&
               sfileCurrent[2]==FADEIN[2] &&
               sfileCurrent[3]==FADEIN[3] &&
               sfileCurrent[4]==FADEIN[4] &&
               sfileCurrent[5]==FADEIN[5] &&
               sfileCurrent[6]==FADEIN[6])
               {
                
                 return true; 
                 
                 
               }
                
  return  false;
 
}

bool no_light( const char* sfileCurrent)
{


          if( sfileCurrent[0]==NOLIGHT[0] &&
               sfileCurrent[1]==NOLIGHT[1] &&
               sfileCurrent[2]==NOLIGHT[2] &&
               sfileCurrent[3]==NOLIGHT[3] &&
               sfileCurrent[4]==NOLIGHT[4] &&
               sfileCurrent[5]==NOLIGHT[5] &&
               sfileCurrent[6]==NOLIGHT[6])
               {
                
                 return true; 
                                
               }
                
  return  false;
 
}

bool hue__change( const char* sfileCurrent)
{


          if( sfileCurrent[0]==HUECHANGE[0] &&
               sfileCurrent[1]==HUECHANGE[1] &&
               sfileCurrent[2]==HUECHANGE[2] &&
               sfileCurrent[3]==HUECHANGE[3] &&
               sfileCurrent[4]==HUECHANGE[4] &&
               sfileCurrent[5]==HUECHANGE[5] &&
               sfileCurrent[6]==HUECHANGE[6])
               {
                
                 return true; 
                                
               }
                
  return  false;
 
}

bool randomPattern( const char* sfileCurrent)
{


          if( sfileCurrent[0]==RANDOM[0] &&
               sfileCurrent[1]==RANDOM[1] &&
               sfileCurrent[2]==RANDOM[2] &&
               sfileCurrent[3]==RANDOM[3] &&
               sfileCurrent[4]==RANDOM[4] &&
               sfileCurrent[5]==RANDOM[5] &&
               sfileCurrent[6]==RANDOM[6])
               {
                
                 return true; 
                                
               }
                
  return  false;
 
}

bool randomAll( const char* sfileCurrent)
{


          if( sfileCurrent[0]==SEQUENCERANDOM[0] &&
               sfileCurrent[1]==SEQUENCERANDOM[1] &&
               sfileCurrent[2]==SEQUENCERANDOM[2] &&
               sfileCurrent[3]==SEQUENCERANDOM[3] &&
               sfileCurrent[4]==SEQUENCERANDOM[4] &&
               sfileCurrent[5]==SEQUENCERANDOM[5] &&
               sfileCurrent[6]==SEQUENCERANDOM[6])
               {
                
                 return true; 
                                
               }
                
  return  false;
 
}

bool Israinbow( const char* sfileCurrent)
{

 // Serial.print("In Israinbow - file is ");
  //Serial.println(sfileCurrent);

    if( sfileCurrent[0]==RAINBOW[0] &&
          sfileCurrent[1]==RAINBOW[1] &&
          sfileCurrent[2]==RAINBOW[2] &&
          sfileCurrent[3]==RAINBOW[3] &&
          sfileCurrent[4]==RAINBOW[4] &&
          sfileCurrent[5]==RAINBOW[5] &&
          sfileCurrent[6]==RAINBOW[6])
          {
              return true; 
          }
                
    return  false;
 
}

bool Isrrotate( const char* sfileCurrent)
{

  
  //Serial.print("In Israinbow Rotate - file is ");
  //Serial.println(sfileCurrent);


    if( sfileCurrent[0]==RRAINBOW[0] &&
          sfileCurrent[1]==RRAINBOW[1] &&
          sfileCurrent[2]==RRAINBOW[2] &&
          sfileCurrent[3]==RRAINBOW[3] &&
          sfileCurrent[4]==RRAINBOW[4] &&
          sfileCurrent[5]==RRAINBOW[5] &&
          sfileCurrent[8]==RRAINBOW[8])
          {
              return true; 
          }
                
    return  false;
 
}

bool Isflashrbg( const char* sfileCurrent)
{

//Serial.print("in flash rbg");

 // Serial.print(sfileCurrent);
    if( sfileCurrent[0]==FLASHRGB[0] &&
          sfileCurrent[1]==FLASHRGB[1] &&
          sfileCurrent[2]==FLASHRGB[2] &&
          sfileCurrent[3]==FLASHRGB[3] &&
          sfileCurrent[4]==FLASHRGB[4] &&
          sfileCurrent[5]==FLASHRGB[5] &&
          sfileCurrent[6]==FLASHRGB[6])
          {
              return true; 
          }
                
    return  false;
 
}

bool Issparkles( const char* sfileCurrent)
{
    if( sfileCurrent[0]==SPARKLES[0] &&
          sfileCurrent[1]==SPARKLES[1] &&
          sfileCurrent[2]==SPARKLES[2] &&
          sfileCurrent[3]==SPARKLES[3] &&
          sfileCurrent[4]==SPARKLES[4] &&
          sfileCurrent[5]==SPARKLES[5] &&
          sfileCurrent[6]==SPARKLES[6])
          {
              return true; 
          }
                
    return  false;
 
}


// ===== Poi 128 HD (prop type '1'): speed print and LED test mode =====                // 2.7
                                                                                        // 2.7
#define LED_SPEED_DEBUG   // prints columns per second and send time once a second (type '1' only); comment out to turn off // 2.7
static uint32_t led_speed_ms = 0, led_speed_cols = 0, led_speed_show_us = 0;            // 2.7
static void led_speed_tick(uint32_t show_us)                                            // 2.7 called after each column's show()
{                                                                                       // 2.7
#ifdef LED_SPEED_DEBUG                                                                  // 2.7
  if (!led_poi128) return;                                                              // 2.7
  uint32_t now = millis();                                                              // 2.7
  if (now - led_speed_ms > 2000) { led_speed_ms = now; led_speed_cols = 0; led_speed_show_us = 0; return; } // 2.7 after a pause: start counting again
  led_speed_cols++;                                                                     // 2.7
  led_speed_show_us += show_us;                                                         // 2.7
  if (now - led_speed_ms >= 1000)                                                       // 2.7
  {                                                                                     // 2.7
    Serial.printf("LED speed: %lu columns/s, show() %lu us per column\n",               // 2.7
      (unsigned long)(led_speed_cols * 1000UL / (now - led_speed_ms)), (unsigned long)(led_speed_show_us / led_speed_cols)); // 2.7
    led_speed_ms = now; led_speed_cols = 0; led_speed_show_us = 0;                      // 2.7
  }                                                                                     // 2.7
#endif                                                                                  // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
// When a picture starts, report its size to the serial log and the diagnostics      // 2.7
// screen, with a warning if it won't show properly on this strip:                   // 2.7
//   narrower than the strip: it repeats along the strip; wider: the end is cut off;  // 2.7
//   (2.7.009: the length warning is gone - the tick is no longer 8-bit, so any length plays in full) // 2.7
static void image_fail_report()                                                      // 2.7 2.7.023 why a picture file is not showing, once per picture
{                                                                                    // 2.7
  if (!currentBitmap.fail_new) return;                                               // 2.7
  currentBitmap.fail_new = false;                                                    // 2.7
  const char *why = "! pic: cannot play";                                            // 2.7
  switch (currentBitmap.fail_why)                                                    // 2.7
  {                                                                                  // 2.7
    case BMP_INVALID_FORMAT:            why = currentBitmap.fail_len == 0 ? "! pic: empty file" : "! pic: not a BMP"; break; // 2.7
    case BMP_UNSUPPORTED_HEADER:        why = "! pic: odd header"; break;            // 2.7
    case BMP_TOO_MANY_COLOURS:          why = "! pic: 32-bit"; break;                // 2.7
    case BMP_COMPRESSION_NOT_SUPPORTED: why = "! pic: compressed"; break;            // 2.7
    case BMP_UNSUPPORTED_COLOURS:       why = "! pic: odd colours"; break;           // 2.7
    case 100: why = currentBitmap.fail_len > DRAGON_MAX_FILE ? "! pic: too big" : "! pic: no memory"; break; // 2.7
  }                                                                                  // 2.7
  const uint8_t *s = currentBitmap.fail_start;                                       // 2.7
  char m[32];                                                                        // 2.7
  Serial.printf("Image: %s, %u bytes, starts %02X %02X %02X %02X\n", why, (unsigned)currentBitmap.fail_len, s[0], s[1], s[2], s[3]); // 2.7
  diag_say(why);                                                                     // 2.7
  snprintf(m, sizeof(m), "size %u bytes", (unsigned)currentBitmap.fail_len);         // 2.7
  diag_say(m);                                                                       // 2.7
  snprintf(m, sizeof(m), "starts %02X %02X %02X %02X", s[0], s[1], s[2], s[3]);      // 2.7
  diag_say(m);                                                                       // 2.7
}                                                                                    // 2.7
static void image_report()                                                              // 2.7
{                                                                                       // 2.7
  image_fail_report();                                                               // 2.7 2.7.023
  if (!currentBitmap.just_loaded) return;                                               // 2.7
  currentBitmap.just_loaded = false;                                                    // 2.7
  int w = currentBitmap.getWidth(), h = currentBitmap.getHeight(), b = currentBitmap.getDepth(); // 2.7
  bool spokes = (prop_type == "d" || prop_type == "f");                                 // 2.7 drawn differently: no warnings
  Serial.printf("Image: %d wide (along the strip), %d long, %d-bit; strip %d LEDs\n", w, h, b, number_leds); // 2.7
  char m[40];                                                                           // 2.7 lines sent are 20 characters at most
  const char *warn[3] = { nullptr, nullptr, nullptr };                                  // 2.7
  if (!spokes && w < number_leds) warn[0] = "! narrow: repeats";                        // 2.7
  if (!spokes && w > number_leds) warn[0] = "! wide: end cut off";                      // 2.7
  if (!spokes && currentBitmap.flash_play) warn[1] = "! flash: no RAM";                 // 2.7 2.7.010: played from flash, gaps possible
  // 2.7.009: "! len N: jumps" / "cut 256" removed - pictures of any length now play in full // 2.7
  for (int i = 0; i < 2; i++) if (warn[i]) Serial.println(String("Image: ") + warn[i]); // 2.7
#ifdef SENSOR_DIAG                                                                      // 2.7
  if (!deviceConnected || !image_ble_on) return;                                        // 2.7 only while the app is connected and diagnostics not stopped (j0)
  snprintf(m, sizeof(m), "img %dx%d %dbit", w, h, b);                                   // 2.7
  pTxCharacteristic.setValue(String(m));                                                // 2.7
  pTxCharacteristic.notify();                                                           // 2.7
  if (currentBitmap.animFrames()) { snprintf(m, sizeof(m), "anim %u x %ums", currentBitmap.animFrames(), currentBitmap.animMs()); diag_say(m); } // 2.7 2.7.023 frames and the time each is shown
  for (int i = 0; i < 2; i++)                                                           // 2.7
    if (warn[i]) { pTxCharacteristic.setValue(String(warn[i])); pTxCharacteristic.notify(); } // 2.7
#else                                                                                   // 2.7
  (void)m;                                                                              // 2.7
#endif                                                                                  // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
// LED test: *test in the diagnostics screen starts it, *stop (or any other command) ends it. // 2.7
// Each setting runs for LED_TEST_MS, after LED_TEST_GAP_MS dark, and the test number    // 2.7
// is sent to the diagnostics screen between ###### marks. It then loops round again.    // 2.7
// Picture: the last image shown from the app (the '@' command), or a white grid if none. // 2.7
#define LED_TEST_MS      5000   // time each setting runs                               // 2.7
#define LED_TEST_GAP_MS   500   // dark gap before each setting                         // 2.7
struct LedTest {                                                                        // 2.7
  uint16_t col_us;     // time for one column                                           // 2.7
  uint8_t  on_pct;     // % of the column time the LEDs are lit (then black)            // 2.7
  uint8_t  bright8;    // FastLED brightness, 8-bit scaling (255 = full)                // 2.7
  uint8_t  global5;    // APA102 5-bit brightness (31 = full)                           // 2.7
  bool     dither;     // FastLED dithering (on = as now)                               // 2.7
  bool     gamma;      // gamma 2.2 applied to the colours                              // 2.7
  bool     every_other;// odd LEDs off                                                  // 2.7
  bool     doubled;    // each image column shown for two columns                      // 2.7
  const char *name;    // shown in diagnostics, 20 characters at most                   // 2.7
};                                                                                      // 2.7
static const LedTest led_tests[] = {                                                    // 2.7
  {  700, 100, 255, 31, true,  false, false, false, "baseline 0.7ms" },                 // 2.7  1
  {  300, 100, 255, 31, true,  false, false, false, "column 0.3ms" },                   // 2.7  2
  {  500, 100, 255, 31, true,  false, false, false, "column 0.5ms" },                   // 2.7  3
  { 1000, 100, 255, 31, true,  false, false, false, "column 1.0ms" },                   // 2.7  4
  { 1500, 100, 255, 31, true,  false, false, false, "column 1.5ms" },                   // 2.7  5
  {  700,  80, 255, 31, true,  false, false, false, "on-time 80%" },                    // 2.7  6
  {  700,  60, 255, 31, true,  false, false, false, "on-time 60%" },                    // 2.7  7
  {  700,  40, 255, 31, true,  false, false, false, "on-time 40%" },                    // 2.7  8
  {  700,  25, 255, 31, true,  false, false, false, "on-time 25%" },                    // 2.7  9
  {  700, 100, 128, 31, true,  false, false, false, "bright 50% 8bit" },                // 2.7 10
  {  700, 100,  64, 31, true,  false, false, false, "bright 25% 8bit" },                // 2.7 11
  {  700, 100,  64, 31, false, false, false, false, "25% 8bit no dither" },             // 2.7 12
  {  700, 100, 255, 16, true,  false, false, false, "bright 50% 5bit" },                // 2.7 13
  {  700, 100, 255,  8, true,  false, false, false, "bright 25% 5bit" },                // 2.7 14
  {  700, 100, 255, 31, true,  true,  false, false, "gamma 2.2 on" },                   // 2.7 15
  {  700, 100, 255, 31, true,  false, true,  false, "every other LED" },                // 2.7 16
  {  700, 100, 255, 31, true,  false, false, true,  "columns doubled" },                // 2.7 17
};                                                                                      // 2.7
                                                                                        // 2.7
static void led_test_say(const char *msg)                                               // 2.7 serial and the diagnostics screen
{                                                                                       // 2.7
  Serial.println(msg);                                                                  // 2.7
  if (deviceConnected)                                                                  // 2.7
  {                                                                                     // 2.7
    pTxCharacteristic.setValue(String(msg));                                            // 2.7
    pTxCharacteristic.notify();                                                         // 2.7
  }                                                                                     // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
static void led_test_grid(uint8_t col)                                                  // 2.7 white grid every 16 LEDs and 16 columns
{                                                                                       // 2.7
  for (int i = 0; i < number_leds; i++)                                                 // 2.7
    leds[i] = (col % 16 == 0 || i % 16 == 0) ? CRGB::White : CRGB::Black;               // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
// Which picture an entry means: "!NN" a built-in image, otherwise an uploaded file.   // 2.7
// Fade in / fade out entries use the file in their second field, as the sequence does. // 2.7
// Returns "" if the entry has no picture (rainbow, no light, random, missing file).    // 2.7
static String led_test_picture(const char *f, const char *special)                     // 2.7
{                                                                                       // 2.7
  if (f == nullptr) return "";                                                          // 2.7
  if ((fade_out(f) || fade_in(f)) && special != nullptr) f = special;                   // 2.7
  if (f[0] == '!' && isDigit(f[1]) && isDigit(f[2]))                                    // 2.7
  {                                                                                     // 2.7
    if ((f[1] - '0') * 10 + (f[2] - '0') < BUILTIN_PICTURES) return String(f);          // 2.7 was < NUM_IMAGES
    f += 3;                                                                             // 2.7 removed built-in: try the uploaded file of the same name
  }                                                                                     // 2.7
  if (f[0] && SPIFFS.exists("/" + String(f))) return "/" + String(f);                   // 2.7
  return "";                                                                            // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
#define LED_TEST_MAX_SEQ 40             // 2.7 most sequence patterns used by the test
                                                                                        // 2.7
// Runs all the settings once on one picture. pic: "" grid, "!NN" built-in, "/name" file. // 2.7
static void led_test_one_picture(const String &pic, const uint8_t *gam)                 // 2.7
{                                                                                       // 2.7
  const int n_tests = sizeof(led_tests) / sizeof(led_tests[0]);                         // 2.7
  int src = 0, builtin = 0;                                                             // 2.7 0 grid, 1 built-in image, 2 file
  File sf;                                                                              // 2.7
  if (pic.length() == 3 && pic[0] == '!') { builtin = (pic[1] - '0') * 10 + (pic[2] - '0'); src = 1; } // 2.7
  else if (pic.length() > 1) { sf = SPIFFS.open(pic, "r"); if (sf) src = 2; }          // 2.7
  currentBitmap.nextFree();                                                             // 2.7 load the picture fresh
                                                                                        // 2.7
  for (int k = 0; k < n_tests && command == '*' && !led_test_change; k++)               // 2.7
  {                                                                                     // 2.7
    const LedTest &t = led_tests[k];                                                    // 2.7
    char head[24];                                                                      // 2.7
    snprintf(head, sizeof(head), "###### %02d/%02d ######", k + 1, n_tests);            // 2.7 19 characters
    led_test_say(head);                                                                 // 2.7
    led_test_say(t.name);                                                               // 2.7
    do_ble();                                                                           // 2.7 Bluetooth housekeeping (re-advertise after a disconnect), as the normal loop does
                                                                                        // 2.7
    FastLED.setBrightness(255);                                                         // 2.7 dark gap
    fill_solid(leds, number_leds, CRGB::Black);                                         // 2.7
    FastLED.show();                                                                     // 2.7
    uint32_t gap = millis();                                                            // 2.7
    while (millis() - gap < LED_TEST_GAP_MS && command == '*' && !led_test_change) { feed_hardware_watchdog(); delay(10); } // 2.7
                                                                                        // 2.7
    FastLED.setBrightness(t.bright8);                                                   // 2.7 this setting
    led_global5 = t.global5;                                                            // 2.7
    FastLED.setDither(t.dither ? BINARY_DITHER : DISABLE_DITHER);                       // 2.7
    uint32_t on_us = (uint32_t)t.col_us * t.on_pct / 100;                               // 2.7
    uint32_t img_col = 0; uint8_t rep = 0;                                              // 2.7 img_col was uint8_t (wrapped at 256 like the old tick)
    uint32_t cols = 0, late = 0, show_us = 0;                                           // 2.7
                                                                                        // 2.7
    auto draw = [&]() {                                                                 // 2.7 next column into leds[]
      if (src == 2) currentBitmap.displayRow(sf, img_col);                              // 2.7
      else if (src == 1) currentBitmap.displayRow(images[builtin], img_col);            // 2.7
      else led_test_grid(img_col);                                                      // 2.7
      if (t.gamma)                                                                      // 2.7
        for (int i = 0; i < number_leds; i++) { leds[i].r = gam[leds[i].r]; leds[i].g = gam[leds[i].g]; leds[i].b = gam[leds[i].b]; } // 2.7
      if (t.every_other)                                                                // 2.7
        for (int i = 1; i < number_leds; i += 2) leds[i] = CRGB::Black;                 // 2.7
    };                                                                                  // 2.7
                                                                                        // 2.7
    draw();                                                                             // 2.7 first column
    image_report();                                                                     // 2.7 picture size to diagnostics (once per picture)
    uint32_t start = millis();                                                          // 2.7
    uint32_t next = micros();                                                           // 2.7 start of the next column
    while (millis() - start < LED_TEST_MS && command == '*' && !led_test_change)        // 2.7
    {                                                                                   // 2.7
      while ((int32_t)(micros() - next) < 0) { }                                        // 2.7 wait for the column start
      uint32_t t0 = micros();                                                           // 2.7
      if (t0 - next > 50) { late++; next = t0; }                                        // 2.7 drawing took too long: count it, start from now
      next += t.col_us;                                                                 // 2.7
      FastLED.show();                                                                   // 2.7 light this column
      show_us += micros() - t0;                                                         // 2.7
      if (on_us < t.col_us)                                                             // 2.7 on-time: black for the rest of the column
      {                                                                                 // 2.7
        while (micros() - t0 < on_us) { }                                               // 2.7
        fill_solid(leds, number_leds, CRGB::Black);                                     // 2.7
        FastLED.show();                                                                 // 2.7
      }                                                                                 // 2.7
      if (!t.doubled || ++rep >= 2) { rep = 0; img_col++; }                             // 2.7
      draw();                                                                           // 2.7 ready for the next column
      cols++;                                                                           // 2.7
      feed_hardware_watchdog();                                                         // 2.7
      yield();                                                                          // 2.7 same as the normal image loop
    }                                                                                   // 2.7
    Serial.printf("LED test %02d: %lu columns, %lu late, show() %lu us\n", k + 1,       // 2.7
      (unsigned long)cols, (unsigned long)late, (unsigned long)(cols ? show_us / cols : 0)); // 2.7
  }                                                                                     // 2.7
  if (sf) sf.close();                                                                   // 2.7
  currentBitmap.nextFree();                                                             // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
void run_led_test()                                                                     // 2.7
{                                                                                       // 2.7
  uint8_t old_bright = FastLED.getBrightness();                                         // 2.7 put back at the end
  static uint8_t gam[256];                                                              // 2.7 gamma 2.2 table
  for (int i = 0; i < 256; i++) gam[i] = (uint8_t)(powf(i / 255.0f, 2.2f) * 255.0f + 0.5f); // 2.7
                                                                                        // 2.7
  while (command == '*')                                                                // 2.7 loops round until another command
  {                                                                                     // 2.7
    led_test_change = false;                                                            // 2.7
    String pics[LED_TEST_MAX_SEQ];                                                      // 2.7 the pictures to test, in order
    int n_pics = 0;                                                                     // 2.7
    if (led_test_seq)                                                                   // 2.7 *cpatt: the saved sequence, its times ignored
    {                                                                                   // 2.7
      File seq = SPIFFS.open(SEQUENCE_FILENAME, FILE_READ);                             // 2.7
      if (seq)                                                                          // 2.7
      {                                                                                 // 2.7
        DynamicJsonDocument doc(8192);                                                  // 2.7 same size runsesh() uses
        if (!deserializeJson(doc, seq))                                                 // 2.7
          for (size_t i = 0; i < doc.size() && n_pics < LED_TEST_MAX_SEQ; i++)          // 2.7
          {                                                                             // 2.7
            String p = led_test_picture(doc[i][0] | "", doc[i][1] | "");                 // 2.7
            if (p.length() > 0) pics[n_pics++] = p;                                     // 2.7 entries with no picture are skipped
          }                                                                             // 2.7
        seq.close();                                                                    // 2.7
      }                                                                                 // 2.7
      Serial.printf("LED test: sequence has %d patterns with a picture\n", n_pics);     // 2.7
      if (n_pics == 0) { led_test_say("sequence: no pictures"); led_test_seq = false; } // 2.7 back to the single picture
    }                                                                                   // 2.7
    if (!led_test_seq)                                                                  // 2.7 *test: the last image shown from the app, or the grid
    {                                                                                   // 2.7
      String p = "";                                                                    // 2.7
      if (current_display_image_parameters.length() > 0)                                // 2.7
      {                                                                                 // 2.7
        DynamicJsonDocument doc(256);                                                   // 2.7
        if (!deserializeJson(doc, current_display_image_parameters))                    // 2.7
          p = led_test_picture(doc[0] | "", doc[1] | "");                               // 2.7
      }                                                                                 // 2.7
      pics[0] = p;                                                                      // 2.7 "" = white grid
      n_pics = 1;                                                                       // 2.7
      led_test_say(p.length() == 0 ? "test picture: grid" : (p[0] == '!' ? "test picture: built-in" : "test picture: file")); // 2.7
      Serial.println("LED test picture: " + (p.length() ? p : String("white grid")));   // 2.7
    }                                                                                   // 2.7
                                                                                        // 2.7
    for (int n = 0; n < n_pics && command == '*' && !led_test_change; n++)              // 2.7
    {                                                                                   // 2.7
      if (led_test_seq)                                                                 // 2.7 say which sequence pattern
      {                                                                                 // 2.7
        char m[24];                                                                     // 2.7
        snprintf(m, sizeof(m), "patt %02d/%02d", n + 1, n_pics);                        // 2.7
        led_test_say(m);                                                                // 2.7
        String nm = pics[n].startsWith("/") ? pics[n].substring(1) : pics[n];           // 2.7
        if (nm.length() > 20) nm = nm.substring(0, 20);                                 // 2.7 diagnostics lines are 20 characters at most
        led_test_say(nm.c_str());                                                       // 2.7
        Serial.println("LED test pattern: " + pics[n]);                                 // 2.7
      }                                                                                 // 2.7
      led_test_one_picture(pics[n], gam);                                               // 2.7 all the settings on this picture
    }                                                                                   // 2.7
  }                                                                                     // 2.7
                                                                                        // 2.7
  fill_solid(leds, number_leds, CRGB::Black);                                           // 2.7 put everything back
  FastLED.setBrightness(old_bright);                                                    // 2.7
  led_global5 = 31;                                                                     // 2.7
  FastLED.setDither(lab.dith ? BINARY_DITHER : DISABLE_DITHER);                        // 2.7 back to the Image Lab setting (1 = FastLED's default, as before)
  FastLED.show();                                                                       // 2.7
  led_test_seq = false;                                                                 // 2.7 next *test starts with one picture
  led_test_say("LED test stopped");                                                     // 2.7
}                                                                                       // 2.7
                                                                                        // 2.7
// 2.7.035 Will the step after cs show the picture that is on now? Works out the next step and its // 2.7
// picture the same way as runsesh() does. Random steps and no light count as different.        // 2.7
static bool sequence_same_next(JsonDocument &doc, int cs, const char *now)               // 2.7
{                                                                                       // 2.7
  if (command != 's' || now == nullptr) return false;                                   // 2.7 leaving the sequence
  int last = (int)doc.size() - 1, n = cs;                                               // 2.7
  switch (sequence_player_command)                                                      // 2.7
  {                                                                                     // 2.7
    case 'a': if (seq_hold && sequence_player_last_command != 's') break;               // 2.7 2.7.042 held: the same one again
              if (sequence_player_last_command != 'p') n = (cs >= last || sequence_player_last_command == 's') ? 0 : cs + 1; break; // 2.7
    case 'f': n = (cs >= last) ? 0 : cs + 1; break;                                     // 2.7
    case 'c': n = (cs == 0) ? last : cs - 1; break;                                     // 2.7
    case 'r': n = 0; break;                                                             // 2.7
    case 'j': n = sequence_jump; break;                                                 // 2.7
    case 'p': return true;                                                              // 2.7 paused: keep showing it (2.7.034 left the LEDs black)
    default: return false;                                                              // 2.7 stopped
  }                                                                                     // 2.7
  const char *step = doc[n][0];                                                         // 2.7
  if (step == nullptr || no_light(step) || randomPattern(step) || randomAll(step)) return false; // 2.7
  if (fade_out(step) || hue__change(step)) step = doc[n == 0 ? last - 1 : n - 1][0];    // 2.7 these show the picture before
  else if (fade_in(step)) step = doc[n == last && n != 0 ? 0 : n + 1][0];               // 2.7 and this the one after
  return step != nullptr && strcmp(step, now) == 0;                                     // 2.7
}                                                                                       // 2.7
// 2.7.041 A pattern's time is seconds, now with fractions ("1.5", "0.25"). Returns whole milliseconds. // 2.7
static long time_ms(JsonVariantConst seconds)                                           // 2.7
{                                                                                       // 2.7
  double s = seconds.as<double>();                                                      // 2.7 2.7.042
  if (s >= 1000000.0) return 1000000000L; // play forever (HOLD_TIME_MS); more would not fit  // 2.7
  return lround(s * 1000.0);                                                            // 2.7
}                                                                                       // 2.7
static bool image_same_next()                                                           // 2.7 2.7.035 single picture: only its speed or brightness changed?
{                                                                                       // 2.7
  if (command != '@') return false;                                                     // 2.7
  int a = current_display_image_parameters.indexOf('"'), b = current_display_image_parameters.indexOf('"', a + 1); // 2.7 the name is the first thing in quotes
  return a >= 0 && b > a && display_image_parameters.startsWith(current_display_image_parameters.substring(0, b + 1)); // 2.7
}                                                                                       // 2.7
void run_ble_pattern()
{
  link_due(); // 2.7 2.7.055 a step from the lead goes into display_image_parameters
  Print &Serial = link_out(); // 2.7 2.7.055 no printing here on a linked prop, so it is ready sooner

Serial.println("*********************************************In run_ble_pattern");
Serial.println("display_image_parameters  are ");
Serial.println(display_image_parameters);

    if (!connectedRemote) delay(10); // 2.7 2.7.055 not on a linked prop
    yield();

    DynamicJsonDocument jsonDoc(256);

    // Deserialize the JSON document
      DeserializationError error = deserializeJson(jsonDoc, display_image_parameters);

      // Test if parsing succeeds.
      if (error) {
        #ifdef HOOP_DEBUG
        Serial.print(F("deserializeJson() failed: "));
        Serial.println(error.c_str());
        #endif
        yield();
        delay(1000);
        return;
      }
    //  JsonObject jsonObj = jsonDoc.as<JsonObject>();
  
     /* const char* filename= jsonDoc[0]["file"];


      Serial.print(">>>>>>>>>>>>>>>>>>>>>>>first in json is ");
      Serial.println(filename);

      Serial.print(">>>>>>>>>>>>>>>>>>>>>>>lenght json is ");
      Serial.println(jsonDoc.size());
      Serial.print(">>>>>>>>>>>>>>>>>>>>>>>lenght json ins ");
      Serial.println(jsonDoc[0].size());
*/

      current_display_image_parameters=display_image_parameters;
      bool fadeout=false;
      bool nolight=false;
      [[maybe_unused]] bool huechange=false; // 2.7 marked unused (compiler warning), no change
      bool fadein=false;
      bool randompat=false;
      bool randomseq=false;
      double fadestart=0;
      double fade_start_bright=0;
      double fade_end_bright=0;
      [[maybe_unused]] int next_file=0; // 2.7 marked unused (compiler warning), no change
      int previous_file=0;
      int current_file=0;
      bool mempattern=false;
      char mempatternno[3]={0,0,0}; // 2.7 2.7.036 was [2]: room for the end marker, so atoi and the print stop after 2 digits
      int pattno=0;
      [[maybe_unused]] bool not_sent_seq_stop_pause=true; // 2.7 marked unused (compiler warning), no change

        #ifdef HOOP_DEBUG
        Serial.println("\033[1;32mRunning Pattern>>>>>>>>>>>>>>>>\033[0m");
        #endif
        [[maybe_unused]] int sDelay=1; // 2.7 marked unused (compiler warning), no change
        

     //   char* sfile;
        long sbrightness=0;
        long stime_ms=0; // 2.7 2.7.041 was stime, in whole seconds
        // loop will restart to 0

    //  while (command=='s')
     // {
        if (!connectedRemote) delay(10); // 2.7 2.7.055 not on a linked prop
        

        // only check to restart ble after every pattern has run, keep the leds running perfectly.
     //   restart_ble_if_required();
        //
     //   scan_for_ble_prop();


        do_ble();

      

          
        #ifdef HOOP_DEBUG
        Serial.print("\033[1;32mRProcessing Pattern  number >>>>\033[0m");
        //Serial.println(cs);
        #endif

       // for (int cs=0;cs<jsonDoc.size();cs++)
     //   {

       //   send_power_space();




          const char* sfile= jsonDoc[0];



            const char* sfileCurrent= jsonDoc[0];
            const char* sfileSpecial= jsonDoc[1];
            stime_ms= time_ms(jsonDoc[2]); // 2.7 2.7.041
            seq_hold= stime_ms >= HOLD_TIME_MS; // 2.7 2.7.042
            sbrightness= jsonDoc[3];

       //     Serial.println(jsonDoc[cs].size());

             Serial.println( "running pattern with params - @");
             Serial.println( sfile);
             Serial.println( sfileSpecial);
             Serial.println( stime_ms/1000.0); // 2.7 2.7.041
             Serial.println( sbrightness);
             
        //     Serial.println( jsonDoc[4]);


            if (jsonDoc.size()==4)
            {

              pattern_delay=250;
              Serial.print("running pattern speed v2.2 at ");
            }
            else
            {
              pattern_delay=pattern_speed_from_percentage(jsonDoc[4]);
              Serial.print("running pattern speed from file at ");

            }
            
             Serial.println(pattern_delay);

          //  pattern_delay=pattern_speed_from_percentage(jsonDoc[cs][4]);

           
        //  Serial.println(sfile1[0]);
         //  Serial.println(FADEOUT);

       //    const char* sfile= jsonDoc[current_file]["file"];

            fadein=false;
            fadeout=false;
            nolight=false;
            huechange=false;
            randompat=false;
            randomseq=false;
            mempattern=false;



String sFiletoPlay;


           if ( fade_out(sfileCurrent))//sizeof(sfileCurrent)>7 &&
           {
             
             Serial.println("Found a Fade out");
             fadeout=true;
             fadestart=millis();
             fade_start_bright=fade_level(sbrightness); // 2.7 2.7.040
             Serial.print("bright starts at ");
             Serial.println(fade_start_bright);
             sFiletoPlay="/"+String(sfileSpecial);
           }
           else
           {
              if ( fade_in(sfileCurrent))//sizeof(sfileCurrent)>7 &&
              {
                
                Serial.println("Found a Fade in");
                fadein=true;
                fadestart=millis();
                fade_end_bright=fade_level(sbrightness); // 2.7 2.7.040
                Serial.print("bright starts at 0");
                Serial.print("bright ends at");
                Serial.println(fade_end_bright);
                sFiletoPlay="/"+String(sfileSpecial);
              }
              else
              {
                if ( no_light(sfileCurrent))//sizeof(sfileCurrent)>7 &&
                {
                  Serial.println("Found a NO LIGHT");

                  nolight=true;
             //     current_file=cs;
                }
                else
                {
                  if ( hue__change(sfileCurrent))//sizeof(sfileCurrent)>7 &&
                  {
                    Serial.println("Found a HUE CHANGE");

                    huechange=true;
                    current_file=previous_file;
                  }
                  else
                  {
                    
                    if (randomPattern(sfileCurrent))
                    {
                      Serial.println("Found a Random");
                      randompat=true;
    
                    }
                    else
                    {
                   
                      if (randomAll(sfileCurrent))
                      {
                         Serial.println("Found a Sequence Random");
                         
                        randompat=true;
                      }
                      else
                      {
                        if (sfileCurrent[0]=='!' && isDigit(sfileCurrent[1]) && isDigit(sfileCurrent[2]) )
                        {
                           Serial.println("Found a ! - Pattern on Drive.");
                           mempatternno[0]=sfileCurrent[1];
                           mempatternno[1]=sfileCurrent[2];
                           mempattern=true;
                           Serial.print("displaying pattern number ");
                           Serial.println(mempatternno);
                           pattno=atoi(mempatternno);
                //            current_file=cs;

                        }
                        else
                        {
                          /* code */
                        
                        

                        
                            Serial.println("setting all options off");
                      //    sfile= jsonDoc[cs]["file"];
                //          current_file=cs;
                        }
                      }
                    }
                  }
                }
              }
           }
           
        

        //  const char* sfile= jsonDoc[0];
         
          
          if (sfile[0]=='!' && isDigit(sfile[1]) && isDigit(sfile[2]) )
                        {
                           Serial.println("Making sure ! has been sorted in file");
                           mempatternno[0]=sfile[1];
                           mempatternno[1]=sfile[2];
                           mempattern=true;
                           Serial.print("displaying pattern number ");
                           Serial.println(mempatternno);
                           pattno=atoi(mempatternno);
                    

          }

            Serial.println(sfile);
             Serial.println(current_file);
       //   const char* rndFile=jsonDoc[random(0,sequence_array_size)][0];

            Serial.println("Continue");
            if (prop_type=="f" || prop_type=="d")do_accel(); // 2.7 motion sensor reads back on (2 Dec)
           tick=0;
           
           
           
           File sf; 
           bool nopattern=false;
        
             if (randompat)
          {
            Serial.print("Random pattern is ");
            

            sFiletoPlay=patternlist[random(0,patterns_on_hoop)];
           // sFiletoPlay="/"+String(sFiletoPlay);
            Serial.println("number");
            Serial.println(patterns_on_hoop);
            Serial.println(sFiletoPlay);

          }
          else
          {
            if (randomseq)
            {
                  sFiletoPlay=patternlist[random(0,patterns_on_hoop)];
           // sFiletoPlay="/"+String(sFiletoPlay);
            Serial.println(sFiletoPlay);
            }
            else
            {
              if (mempattern)
              {
                  Serial.print("Image number to display is \033[1;34m");
                  Serial.print(pattno);
           //       Serial.println((char*)images[pattno]);
              }
              else
              {
                if (!fadein && !fadeout)
                {
                  Serial.print("Image to display is \033[1;34m");
            
                  sFiletoPlay="/"+String(sfile);
                  Serial.print(sFiletoPlay);
                }
              }
            }
          }
          


  #ifdef HOOP_DEBUG
           
           Serial.print(" at brightness ");
           Serial.print(sbrightness);
           Serial.print(" for ");
           Serial.print(stime_ms/1000.0); // 2.7 2.7.041
           Serial.println(" seconds.");     
           if (!connectedRemote) printf("current free heap: %d, minimum ever free heap: %d\n", xPortGetFreeHeapSize(), xPortGetMinimumEverFreeHeapSize());   
      
          unsigned long timeis=millis()/1000;
     Serial.print("Current run time in seconds: ");
     Serial.println(timeis);
           
       #endif
       
      //      Serial.println(sfile);
             
          
              if (mempattern && pattno >= BUILTIN_PICTURES)                         // 2.7 built-in picture removed in 2.7.007
              {                                                                     // 2.7
                if (sfile[0] == '!' && isDigit(sfile[1]) && isDigit(sfile[2]) && sfile[3]) // 2.7 e.g. "!05burst_blue_sun"
                {                                                                   // 2.7
                  mempattern = false;                                               // 2.7 play the uploaded file of the same name instead
                  sFiletoPlay = "/" + String(sfile + 3);                            // 2.7 -> "/burst_blue_sun"; if missing, the no-pattern logo shows as for any missing file
                  Serial.printf("Built-in %d removed, playing file %s\n", pattno, sFiletoPlay.c_str()); // 2.7
                }                                                                   // 2.7
                else pattno = PATTERN_FILE_NO;                                      // 2.7 no name to look for: the no-pattern logo (never past the end of images[])
              }                                                                     // 2.7
              if ( !nolight)
              {  
                if (mempattern )
                {
                  currentBitmap.nextFree();
                }
                else
                {
                  /* code */
                  if (sFiletoPlay.substring(0,1)=="!")
                  {
                    #ifdef HOOP_DEBUG
                        Serial.println("In a special with a mempattern around it");
                        #endif
                        currentBitmap.nextFree();
                         nopattern=false;
                         mempattern=true;
                  }
                  else
                  {
                      /* code */
                    
                    
                    currentBitmap.nextFree();
                    if (!SPIFFS.exists(sFiletoPlay))
                    {
                      nopattern=true;
                      #ifdef DRAGON_DIAG                                                // 2.7
                      if (currentBitmap.dragon) dragon_diag_missing(sFiletoPlay);       // 2.7 why the no-pattern logo shows
                      #endif                                                            // 2.7
                      #ifdef HOOP_DEBUG
                          Serial.println("Pattern file does not exist - could be running a special");
                          Serial.println(sFiletoPlay);
                          #endif
                    }
                    else
                    {
                  
                
                    
                      sf = SPIFFS.open(sFiletoPlay, "r");
                      if (!sf)
                      {
                          #ifdef HOOP_DEBUG
                          Serial.println("There was an error opening the pattern file for writing");
                          Serial.println(sFiletoPlay);
                          #endif
                          return;
                      }
                    }
                }
                }
             }
        
        

           switch (sbrightness)
            {
              case 1:
                FastLED.setBrightness(BRIGHTNESS1);
                break; 
              case 2:
                FastLED.setBrightness(BRIGHTNESS2);
                break; 
              case 3:
                FastLED.setBrightness(BRIGHTNESS3);
                break; 
              case 4:
                FastLED.setBrightness(BRIGHTNESS4);
                break; 
              case 5:
                FastLED.setBrightness(BRIGHTNESS5);
                break; 
              case 6: // 2.7 2.7.040
                FastLED.setBrightness(BRIGHTNESS6); // 2.7
                break; // 2.7
              case 7: // 2.7 2.7.040
                FastLED.setBrightness(BRIGHTNESS7); // 2.7
                break; // 2.7
            }
 
           if (link_my_go() && (fadein || fadeout)) fadestart=millis(); // 2.7 2.7.055 a linked prop: start with the lead
           if (Israinbow(jsonDoc[0]))
           {
              Serial.println("Running rainbow");    

             rainbow(stime_ms,10); // 2.7 2.7.041
           }
           else
           {
             if (Isrrotate(jsonDoc[0]))
             {
               Serial.println("Running R Rotate rainbow");    
               rainbowrotate(stime_ms,10); // 2.7 2.7.041
             }
             else
             {
               if (Isflashrbg(jsonDoc[0]))
               {
                 Serial.println("Running flash rgb"); 
                 Serial.println("stime");   
                 Serial.println(stime_ms/1000.0); // 2.7 2.7.041
                 rgb_ble(stime_ms, 20); // 2.7 2.7.041
               }
               else
               {
                 
               
                if (Issparkles(jsonDoc[0]))
                {
                  Serial.println("Running sparkles");    
                  randomSingle(stime_ms, 1); // 2.7 2.7.041
                }
                else
                {
 
             
                  
                  
                
                
                    [[maybe_unused]] int endtime=millis()+stime_ms; // 2.7 marked unused (compiler warning), no change


              /*      Serial.print("Current millis is ");
                    Serial.println(millis());
                    Serial.print("Playing pattern until");
                    Serial.println(endtime);
                  */
                    while(  command == '@' && !link_due() && current_display_image_parameters.equals(display_image_parameters)) // 2.7 2.7.055 link_due()
                    //while( endtime>millis() && command == 's' && sequence_player_command=='a' )
                    {


                        if ( millis() > ble_readvertise_time && ble_restart_required)
                      {
                        //
                        //   ble_restart_required=true;

                            restart_ble_if_required();
                          }
                          
    feed_hardware_watchdog();

                                      // wtf needs checking out.
                  //     for (uint16_t i = 0; i < number_leds; i++)
                    //    {
                          if (fadeout)
                          {
                            double bright;
                            bright=fade_start_bright*(1-((double)(millis()-fadestart)/(double)stime_ms)); // 2.7 2.7.041

                        //   bright=fade_start_bright-(fade_start_bright*((cbrt  (fade_start_bright-bright))/cbrt (fade_start_bright)));
                              bright=fade_start_bright-(fade_start_bright*((pow((fade_start_bright-bright),1.0/10.0))/pow((fade_start_bright),1.0/10.0)));
                        //    Serial.print("Setting brightness    ");
                    //       Serial.println(bright);



                            FastLED.setBrightness(bright);
                          //  Serial.println("fade out");
         //  Serial.println(bright);

                          }
                          else
                          {
                            if (fadein)
                            {
                              double bright;
                              bright=fade_end_bright*(((double)(millis()-fadestart)/(double)stime_ms)); // 2.7 2.7.041
                              bright=fade_end_bright-(fade_end_bright*((pow((fade_end_bright-bright),1.0/10.0))/pow((fade_end_bright),1.0/10.0)));
                              FastLED.setBrightness(bright);
                     //         Serial.println("fade in");
    //       Serial.println(bright);

                            }
                        //    Serial.println("no fade out");
                          }

                          if (nolight)
                          {
                            blackit();
                            delay(10);
                          }
                          else
                          {
                            if (nopattern)
                            {
                                #ifdef HOOP_DEBUG
                          //      Serial.println("displaying no pattern");
                                #endif
                              currentBitmap.displayRow(images[PATTERN_FILE_NO], tick); 
                              #ifdef SENSOR_DIAG // 2.7
                              gyro_ble_tick(); // 2.7 gyro readings over Bluetooth while playing
                              #endif // 2.7
                              dragon_gyro_tick(); // 2.7 spin rate from the gyro for the dragon
                              yield();  
                            }
                            else
                            {
                              if (mempattern)
                              {
                                
                              // Serial.println(images[atoi(mempatternno)]);
                                currentBitmap.displayRow(images[pattno], tick);
                                #ifdef SENSOR_DIAG // 2.7
                                gyro_ble_tick(); // 2.7 gyro readings over Bluetooth while playing
                                #endif // 2.7
                                dragon_gyro_tick(); // 2.7 spin rate from the gyro for the dragon
                                 yield();
                              }
                              else
                              {
                                currentBitmap.displayRow(sf, tick);
                                #ifdef SENSOR_DIAG // 2.7
                                gyro_ble_tick(); // 2.7 gyro readings over Bluetooth while playing
                                #endif // 2.7
                                dragon_gyro_tick(); // 2.7 spin rate from the gyro for the dragon
                                yield();
                              }
                            }
                        //   if ( huechange)
                        //   {
                        //     for (int i=0;i<number_leds;i++)
                        //     {
                              // leds[i].setHue(160);
                          //      Serial.println("changing hue to 160");
                        //     }
                        //   }
                          // Serial.println("show");
                            bool rest_bg = false;                                    // 2.7 2.7.025 true while the rest rainbow task is showing the LEDs
                            if (currentBitmap.dragon)                               // 2.7 rest mode: still staff plays the rainbow run
                            {                                                       // 2.7
                              dragon_rest_tick();                                   // 2.7
                              rest_bg = dragon_rest_run(nolight);                    // 2.7 2.7.025 was drawn over this frame here; the sequence keeps running
                              dragon_up_frame();                                     // 2.7 2.7.016 *dup: green spoke while it is being set
#ifdef SENSOR_DIAG                                                                   // 2.7
                              dragon_ble_tick();                                     // 2.7 2.7.012 report to the diagnostics screen
#endif                                                                               // 2.7
                            }                                                       // 2.7
                            if (!rest_bg) lab_after_draw();                                       // 2.7 Image Lab colour / mapping (nothing at neutral values)
                            uint32_t show_us = rest_bg ? 0 : lab_show(currentBitmap.dragon ? DRAGON_FRAME_US : pattern_delay); // 2.7 was FastLED.show(); the same at neutral values
                            led_speed_tick(show_us);                                // 2.7 poi 128: columns/s once a second
                            image_report();                                         // 2.7 picture size to diagnostics (once per picture)
                            if (lab_advance()) tick++;                              // 2.7 was tick++; Image Lab "columns doubled" shows each twice
                            lab_wait(currentBitmap.dragon ? DRAGON_FRAME_US : pattern_delay); // 2.7 was delayMicroseconds(); the same at neutral values. Dragon staff: speed is set by the spin rate instead
                              if (command!='@')
                                {
                                #ifdef HOOP_DEBUG 
                                  Serial.println("\033[1;32mFinished Pattern inside for loop>>>>>>>>>>>>>>>>\033[0m");
                                  #endif
                                  
                                  break;
                                }
                            }
                    }

                    picture_end_black(image_same_next()); // 2.7 2.7.034, 2.7.035
                    if (!nolight)
                    {
                      if (!nopattern)
                      {
                        if (!mempattern)
                        {
                          #ifdef HOOP_DEBUG 
                                    Serial.println("\033[1;32mClosing File\033[0m");
                                    #endif
                          sf.close();
                        }
                      }
                    }
                  }
           }
          }
          }
         
        

   //    }

     // delay(5111);
    #ifdef HOOP_DEBUG
     Serial.println("\033[1;32mFinished Pattern>>>>>>>>>>>>>>>>\033[0m");
     #endif
     

}

void runsesh()
{

  bool off_file=true;

  if (off_file)
  {

    File sequence_f;
    sequence_f=SPIFFS.open(SEQUENCE_FILENAME, FILE_READ);
  
    if(!sequence_f){
      #ifdef HOOP_DEBUG
       Serial.println("Failed to open sequence file for reading ");
       #endif
      return;
    }

    size_t filesize = sequence_f.size();
    //sequence=sequence_file.readAsString();

    sequence_f.read(sequence_to_save,filesize);

    sequence_f.close();

// 2.7.033 The whole sequence file was read again here and printed on the serial monitor each time // 2.7
// the sequence starts, with the LEDs stopped: up to 0.3 s. Set to 1 to have it back for testing. // 2.7
#define PRINT_SEQUENCE_EACH_TIME 0 // 2.7
#if defined(HOOP_DEBUG) && PRINT_SEQUENCE_EACH_TIME // 2.7 was #ifdef HOOP_DEBUG
    String readS;
    sequence_f=SPIFFS.open(SEQUENCE_FILENAME, FILE_READ);
   while(sequence_f.available()){
    Serial.write(sequence_f.read());
    }
    sequence_f.close();
     #endif

    

//printf(sequence_to_save);

    String sequence;
    DynamicJsonDocument jsonDoc(8192);

    // Deserialize the JSON document
      DeserializationError error = deserializeJson(jsonDoc, sequence_to_save);

      // Test if parsing succeeds.
      if (error) {
        #ifdef HOOP_DEBUG
        Serial.print(F("deserializeJson() failed: "));
        Serial.println(error.c_str());
        #endif
        yield();
        delay(1000);

        
        return;
      }
    //  JsonObject jsonObj = jsonDoc.as<JsonObject>();
  
     /* const char* filename= jsonDoc[0]["file"];


      Serial.print(">>>>>>>>>>>>>>>>>>>>>>>first in json is ");
      Serial.println(filename);

      Serial.print(">>>>>>>>>>>>>>>>>>>>>>>lenght json is ");
      Serial.println(jsonDoc.size());
      Serial.print(">>>>>>>>>>>>>>>>>>>>>>>lenght json ins ");
      Serial.println(jsonDoc[0].size());
*/
      bool fadeout=false;
      bool nolight=false;
      [[maybe_unused]] bool huechange=false; // 2.7 marked unused (compiler warning), no change
      bool fadein=false;
      bool randompat=false;
      bool randomseq=false;
      double fadestart=0;
      double fade_start_bright=0;
      double fade_end_bright=0;
      int next_file=0;
      int previous_file=0;
      int current_file=0;
      bool mempattern=false;
      char mempatternno[3]={0,0,0}; // 2.7 2.7.036 was [2]: room for the end marker, so atoi and the print stop after 2 digits
      int pattno=0;
      bool not_sent_seq_stop_pause=true;

        #ifdef HOOP_DEBUG
        Serial.println("\033[1;32mRunning Sequence>>>>>>>>>>>>>>>>\033[0m");
        #endif
        [[maybe_unused]] int sDelay=1; // 2.7 marked unused (compiler warning), no change
        

        [[maybe_unused]] const char* sfile="fire_purple_comet_r"; // 2.7 was char* (compiler warnings), not used
        long sbrightness=0;
        long stime_ms=0; // 2.7 2.7.041 was stime, in whole seconds
        // loop will restart to 0
        int cs=jsonDoc.size();
        int sequence_array_size=jsonDoc.size()-1;
        seq_hold=false; // 2.7 2.7.042 always begin with the first item


      while (command=='s')
      {
        delay(10);
        

        // only check to restart ble after every pattern has run, keep the leds running perfectly.
     //   restart_ble_if_required();
        //
     //   scan_for_ble_prop();


        do_ble();



        //xTaskCreatePinnedToCore(scan_for_ble_prop, "scan_for_ble_prop", 6500, NULL, 1, NULL, ARDUINO_RUNNING_CORE1);

  //      const char* sfile;
//weirdness with const char etc
// save previous filename and process.

        // sort next file to play here.

/*
'c' - seq back
'r' - seq restart
'p' - seq pause
's' - seq stop
'a' - seq play
'f' - seq forward
*/

            #ifdef HOOP_DEBUG
            Serial.print("Sorting Sequence command ");
            Serial.print(sequence_player_command);
            
            #endif 

        char seq_cmd=sequence_player_command; // 2.7 2.7.054 the button dealt with in this pass; one that arrives later waits for the next pass
        switch (seq_cmd) // 2.7 2.7.054
        {
          case 'c':
            if (cs==0) 
            {
              cs=sequence_array_size;
            }
            else
            {
              cs--;
            }
            sequence_player_command=sequence_player_last_command;
            #ifdef HOOP_DEBUG
            Serial.print("\033[1;32mseq back >>>>\033[0m");
            Serial.println(cs);
            #endif            
            break;      
          case 'r':
            cs=0;
            sequence_player_command=sequence_player_last_command;   
            #ifdef HOOP_DEBUG
            Serial.print("\033[1;32mseq restart >>>>\033[0m");
            Serial.println(cs);
            #endif                     
            break;   
          case 'p':
            not_sent_seq_stop_pause=true;
            #ifdef HOOP_DEBUG
            Serial.print("\033[1;32mseq pause >>>>\033[0m");
            Serial.println(cs);
            #endif
            break; 
          case 's':
            not_sent_seq_stop_pause=true;
            cs=0; // 2.7 2.7.054 play starts from the beginning
            blackit();
            #ifdef HOOP_DEBUG
            Serial.print("\033[1;32mseq stop >>>>\033[0m");
            Serial.println(cs);
            #endif            
            break;             
          case 'a':
          // if last command was pause , dont move on pattern.
            if (sequence_player_last_command!='p' && !(seq_hold && sequence_player_last_command!='s')) // 2.7 2.7.042 a held item is played again, not passed
            {
              if (cs>=sequence_array_size || sequence_player_last_command=='s') 
              {
                cs=0;
              }
              else
              {
                cs++;
              }

            }
            sequence_player_command=sequence_player_last_command='a';
            #ifdef HOOP_DEBUG
            Serial.print("\033[1;32mseq play >>>>\033[0m");
            Serial.println(cs);
            #endif            
            break;      
          case 'f':
            if (cs>=sequence_array_size) 
            {
              cs=0;
            }
            else
            {
              cs++;
            }
            sequence_player_command=sequence_player_last_command;
            #ifdef HOOP_DEBUG
            Serial.print("\033[1;32mseq forward >>>>\033[0m");
            Serial.println(cs);
            #endif            
            break;    
          case 'j':
            #ifdef HOOP_DEBUG
            Serial.print("\033[1;32mseq jump >>>>\033[0m");
            Serial.println(cs);
            #endif 
            cs=sequence_jump;
            sequence_player_command=sequence_player_last_command;
            break;                              
        } 
        char seq_state=(seq_cmd=='a' || seq_cmd=='p' || seq_cmd=='s') ? seq_cmd : sequence_player_last_command; // 2.7 2.7.054 playing, paused or stopped, for the whole of this pass
        if (seq_state!='a') link_sent=false; // 2.7 2.7.055 paused or stopped: the step sent early isn't next any more
        if (live_on && seq_state!='a') live_idle(400); // 2.7 2.7.056 paused or stopped: keep reading the sensor
        if (cs<0 || cs>sequence_array_size) cs=0; // 2.7 2.7.054 there is no such item (paused before the sequence had begun)
       

        
        // sort prev and next file
        if ( cs==0)
        {
          previous_file=sequence_array_size-1;
          next_file=cs+1;

        }
        else
        {
            if (cs==sequence_array_size)
            {
              previous_file=cs-1;
              next_file=0;
            }
            else
            {
              previous_file=cs-1;
              next_file=cs+1;
            }
        }
          

          
        #ifdef HOOP_DEBUG
        Serial.print("\033[1;32mRProcessing Pattern  number >>>>\033[0m");
        Serial.println(cs);
        #endif

       // for (int cs=0;cs<jsonDoc.size();cs++)
     //   {

          send_power_space();

          [[maybe_unused]] const char* sfilePreviousFile= jsonDoc[previous_file][0]; // 2.7 marked unused (compiler warning), no change
          [[maybe_unused]] const char* sfile= jsonDoc[cs][0]; // 2.7 marked unused (compiler warning), no change
          [[maybe_unused]] const char* sfileNextFile= jsonDoc[next_file][0]; // 2.7 marked unused (compiler warning), no change

          if ( command=='s')
          {


            const char* sfileCurrent= jsonDoc[cs][0];
            
            stime_ms= time_ms(jsonDoc[cs][2]); // 2.7 2.7.041
            seq_hold= stime_ms >= HOLD_TIME_MS; // 2.7 2.7.042 play forever
            seq_hold_msg=""; seq_hold_send=0; seq_hold_devs=number_devices_connected; // 2.7
            sbrightness= jsonDoc[cs][3];

       //     Serial.println(jsonDoc[cs].size());

            if (jsonDoc[cs].size()==4)
            {

              pattern_delay=250;
              Serial.print("running pattern speed v2.2 at ");
            }
            else
            {
              pattern_delay=pattern_speed_from_percentage(jsonDoc[cs][4]);
              Serial.print("running pattern speed from file at ");

            }
            
             Serial.println(pattern_delay);

          //  pattern_delay=pattern_speed_from_percentage(jsonDoc[cs][4]);

           
        //  Serial.println(sfile1[0]);
         //  Serial.println(FADEOUT);

       //    const char* sfile= jsonDoc[current_file]["file"];

            fadein=false;
            fadeout=false;
            nolight=false;
            huechange=false;
            randompat=false;
            randomseq=false;
            mempattern=false;

           if ( fade_out(sfileCurrent))//sizeof(sfileCurrent)>7 &&
           {
             
             Serial.println("Found a Fade out");
             fadeout=true;
             fadestart=millis();
             fade_start_bright=fade_level(sbrightness); // 2.7 2.7.040
             Serial.print("bright starts at ");
             Serial.println(fade_start_bright);
             current_file=previous_file;
           }
           else
           {
              if ( fade_in(sfileCurrent))//sizeof(sfileCurrent)>7 &&
              {
                
                Serial.println("Found a Fade in");
                fadein=true;
                fadestart=millis();
                fade_end_bright=fade_level(sbrightness); // 2.7 2.7.040
                Serial.print("bright starts at 0");
                Serial.print("bright ends at");
                Serial.println(fade_end_bright);
                current_file=next_file;
              }
              else
              {
                if ( no_light(sfileCurrent))//sizeof(sfileCurrent)>7 &&
                {
                  Serial.println("Found a NO LIGHT");

                  nolight=true;
                  current_file=cs;
                }
                else
                {
                  if ( hue__change(sfileCurrent))//sizeof(sfileCurrent)>7 &&
                  {
                    Serial.println("Found a HUE CHANGE");

                    huechange=true;
                    current_file=previous_file;
                  }
                  else
                  {
                    
                    if (randomPattern(sfileCurrent))
                    {
                      Serial.println("Found a Random");
                      randompat=true;
    
                    }
                    else
                    {
                   
                      if (randomAll(sfileCurrent))
                      {
                         Serial.println("Found a Sequence Random");
                         
                        randomseq=true;
                      }
                      else
                      {
                        if (sfileCurrent[0]=='!' && isDigit(sfileCurrent[1]) && isDigit(sfileCurrent[2]) )
                        {
                           Serial.println("Found a ! - Pattern on Drive.");
                           mempatternno[0]=sfileCurrent[1];
                           mempatternno[1]=sfileCurrent[2];
                           mempattern=true;
                           Serial.print("displaying pattern number ");
                           Serial.println(mempatternno);
                           pattno=atoi(mempatternno);
                            current_file=cs;

                        }
                        else
                        {
                          /* code */
                        
                        

                        
                            Serial.println("setting all options off");
                      //    sfile= jsonDoc[cs]["file"];
                          current_file=cs;
                        }
                      }
                    }
                  }
                }
              }
           }
           
        

          const char* sfile= jsonDoc[current_file][0];
         
          
          if (sfile[0]=='!' && isDigit(sfile[1]) && isDigit(sfile[2]) )
                        {
                           Serial.println("Making sure ! has been sorted in file");
                           mempatternno[0]=sfile[1];
                           mempatternno[1]=sfile[2];
                           mempattern=true;
                           Serial.print("displaying pattern number ");
                           Serial.println(mempatternno);
                           pattno=atoi(mempatternno);
                    

          }
Serial.print("sfile ");
            Serial.println(sfile);
            Serial.print("current_file ");
             Serial.println(current_file);
          const char* rndFile=jsonDoc[random(0,sequence_array_size)][0];

            Serial.println("Continue");
            if (prop_type=="f"|| prop_type=="d")do_accel(); // 2.7 motion sensor reads back on (2 Dec)
           tick=0;
           
           
          String sFiletoPlay;
           File sf; 
           bool nopattern=false;
        
          if (randompat)
          {
            Serial.print("Random pattern is ");
            

            sFiletoPlay=patternlist[random(0,patterns_on_hoop)];
           // sFiletoPlay="/"+String(sFiletoPlay);
            Serial.println(sFiletoPlay);

          }
          else
          {
            if (randomseq)
            {Serial.println("Random pattern out of sequence");
            Serial.println(rndFile);

              sFiletoPlay=String(rndFile);
              sFiletoPlay="/"+String(sFiletoPlay);
            }
            else
            {
              if (mempattern)
              {
                  Serial.print("Image number to display is \033[1;34m");
                  Serial.print(pattno);
           //       Serial.println((char*)images[pattno]);
              }
              else
              {
                Serial.print("Image to display is \033[1;34m");
            
                sFiletoPlay="/"+String(sfile);
                Serial.print(sFiletoPlay);
              }
            }
          }
          


  #ifdef HOOP_DEBUG
           
           Serial.print(" at brightness ");
           Serial.print(sbrightness);
           Serial.print(" for ");
           Serial.print(stime_ms/1000.0); // 2.7 2.7.041
           Serial.println(" seconds.");     
           printf("current free heap: %d, minimum ever free heap: %d\n", xPortGetFreeHeapSize(), xPortGetMinimumEverFreeHeapSize());   
      
          unsigned long timeis=millis()/1000;
     Serial.print("Current run time in seconds: ");
     Serial.println(timeis);
           
       #endif
           if (seq_state=='s') // 2.7 2.7.054
           {  
                if ( not_sent_seq_stop_pause)
                {
                  Serial.print("Sending stop to connected device: ");
                  send_string_s("t");
                  not_sent_seq_stop_pause=false;
                }
           }
           else
           { 
             
             if (seq_state=='p') // 2.7 2.7.054
             {
               if ( not_sent_seq_stop_pause)
                {
                  Serial.print("Sending pause to connected device: ");
                  send_string_s("p");  
                  not_sent_seq_stop_pause=false;
                }         
              }
              else
              { 
                String tosend="";

                jsonDoc[cs][1]=sfile;
                serializeJson(jsonDoc[cs], tosend);
                

                if (seq_hold) seq_hold_msg=tosend; // 2.7 2.7.042 for a prop that links up later
                link_begin(tosend); // 2.7 2.7.055 linked props: when it starts
                send_pattern_ble(tosend);
              }
           }

      //      Serial.println(sfile);
             
          
              if (mempattern && pattno >= BUILTIN_PICTURES)                         // 2.7 built-in picture removed in 2.7.007
              {                                                                     // 2.7
                if (sfile[0] == '!' && isDigit(sfile[1]) && isDigit(sfile[2]) && sfile[3]) // 2.7 e.g. "!05burst_blue_sun"
                {                                                                   // 2.7
                  mempattern = false;                                               // 2.7 play the uploaded file of the same name instead
                  sFiletoPlay = "/" + String(sfile + 3);                            // 2.7 -> "/burst_blue_sun"; if missing, the no-pattern logo shows as for any missing file
                  Serial.printf("Built-in %d removed, playing file %s\n", pattno, sFiletoPlay.c_str()); // 2.7
                }                                                                   // 2.7
                else pattno = PATTERN_FILE_NO;                                      // 2.7 no name to look for: the no-pattern logo (never past the end of images[])
              }                                                                     // 2.7
              if ( !nolight)
              {  
                if (mempattern )
                {
                  currentBitmap.nextFree();
                }
                else
                {
                  /* code */
                  if (sFiletoPlay.substring(0,1)=="!")
                  {
                    #ifdef HOOP_DEBUG
                        Serial.println("In a special with a mempattern around it");
                        #endif
                        currentBitmap.nextFree();
                         nopattern=false;
                         mempattern=true;
                  }
                  else
                  {
                      /* code */
                    
                    
                    currentBitmap.nextFree();
                    if (!SPIFFS.exists(sFiletoPlay))
                    {
                      nopattern=true;
                      #ifdef DRAGON_DIAG                                                // 2.7
                      if (currentBitmap.dragon) dragon_diag_missing(sFiletoPlay);       // 2.7 why the no-pattern logo shows
                      #endif                                                            // 2.7
                      #ifdef HOOP_DEBUG
                          Serial.print("Pattern file does not exist : ");
                          Serial.println(sFiletoPlay);
                          #endif
                    }
                    else
                    {
                  
                
                    
                      sf = SPIFFS.open(sFiletoPlay, "r");
                      if (!sf)
                      {
                          #ifdef HOOP_DEBUG
                          Serial.print("There was an error opening the pattern file for writing");
                          Serial.println(sFiletoPlay);
                          #endif
                          return;
                      }
                    }
                }
                }
             }
        
        

           switch (sbrightness)
            {
              case 1:
                FastLED.setBrightness(BRIGHTNESS1);
                break; 
              case 2:
                FastLED.setBrightness(BRIGHTNESS2);
                break; 
              case 3:
                FastLED.setBrightness(BRIGHTNESS3);
                break; 
              case 4:
                FastLED.setBrightness(BRIGHTNESS4);
                break; 
              case 5:
                FastLED.setBrightness(BRIGHTNESS5);
                break; 
              case 6: // 2.7 2.7.040
                FastLED.setBrightness(BRIGHTNESS6); // 2.7
                break; // 2.7
              case 7: // 2.7 2.7.040
                FastLED.setBrightness(BRIGHTNESS7); // 2.7
                break; // 2.7
            }
 
           if (seq_state=='a' && link_go(&jsonDoc, cs, current_file, stime_ms, seq_hold) && (fadein || fadeout)) fadestart=millis(); // 2.7 2.7.055 start with the linked props
           if (Israinbow(jsonDoc[cs][0]))
           {
                     if (seq_state=='a') rainbow(stime_ms,10); // 2.7 2.7.041, 2.7.054
           }
           else
           {
             if (Isrrotate(jsonDoc[cs][0]))
             {
               if (seq_state=='a') rainbowrotate(stime_ms,10); // 2.7 2.7.041, 2.7.054
             }
             else
             {
               if (Isflashrbg(jsonDoc[cs][0]))
               {
                 if (seq_state=='a') rgb(stime_ms, 20); // 2.7 2.7.041, 2.7.054
               }
               else
               {
                 
               
                if (Issparkles(jsonDoc[cs][0]))
                {
                  if (seq_state=='a') randomSingle(stime_ms, 1); // 2.7 2.7.041, 2.7.054
                }
                else
                {
 
             
                  
                  
                
                
                    int endtime=millis()+stime_ms; // 2.7 2.7.041


              /*      Serial.print("Current millis is ");
                    Serial.println(millis());
                    Serial.print("Playing pattern until");
                    Serial.println(endtime);
                  */
                    while( endtime>millis() && command == 's' && seq_state=='a' && sequence_player_command=='a' && !hold_stop()) // 2.7 2.7.042, 2.7.054
                    {

                        if ( millis() > ble_readvertise_time && ble_restart_required)
  {
                        //
                        //   ble_restart_required=true;

                            restart_ble_if_required();
                          }
                          
    feed_hardware_watchdog();

                                      // wtf needs checking out.
                  //     for (uint16_t i = 0; i < number_leds; i++)
                    //    {
                          if (fadeout)
                          {
                            double bright;
                            bright=fade_start_bright*(1-((double)(millis()-fadestart)/(double)stime_ms)); // 2.7 2.7.041

                        //   bright=fade_start_bright-(fade_start_bright*((cbrt  (fade_start_bright-bright))/cbrt (fade_start_bright)));
                              bright=fade_start_bright-(fade_start_bright*((pow((fade_start_bright-bright),1.0/10.0))/pow((fade_start_bright),1.0/10.0)));
                        //    Serial.print("Setting brightness    ");
                    //       Serial.println(bright);



                            FastLED.setBrightness(bright);
                          //  Serial.println("fade out");
         //  Serial.println(bright);

                          }
                          else
                          {
                            if (fadein)
                            {
                              double bright;
                              bright=fade_end_bright*(((double)(millis()-fadestart)/(double)stime_ms)); // 2.7 2.7.041
                              bright=fade_end_bright-(fade_end_bright*((pow((fade_end_bright-bright),1.0/10.0))/pow((fade_end_bright),1.0/10.0)));
                              FastLED.setBrightness(bright);
                     //         Serial.println("fade in");
    //       Serial.println(bright);

                            }
                        //    Serial.println("no fade out");
                          }

                          if (nolight)
                          {
                            blackit();
                            delay(10);
                          }
                          else
                          {
                            if (nopattern)
                            {
                                #ifdef HOOP_DEBUG
                          //      Serial.println("displaying no pattern");
                                #endif
                              currentBitmap.displayRow(images[PATTERN_FILE_NO], tick); 
                              #ifdef SENSOR_DIAG // 2.7
                              gyro_ble_tick(); // 2.7 gyro readings over Bluetooth while playing
                              #endif // 2.7
                              dragon_gyro_tick(); // 2.7 spin rate from the gyro for the dragon
                              yield();  
                            }
                            else
                            {
                              if (mempattern)
                              {
                                
                              // Serial.println(images[atoi(mempatternno)]);
                                currentBitmap.displayRow(images[pattno], tick);
                                #ifdef SENSOR_DIAG // 2.7
                                gyro_ble_tick(); // 2.7 gyro readings over Bluetooth while playing
                                #endif // 2.7
                                dragon_gyro_tick(); // 2.7 spin rate from the gyro for the dragon
                                 yield();
                              }
                              else
                              {
                                currentBitmap.displayRow(sf, tick);
                                #ifdef SENSOR_DIAG // 2.7
                                gyro_ble_tick(); // 2.7 gyro readings over Bluetooth while playing
                                #endif // 2.7
                                dragon_gyro_tick(); // 2.7 spin rate from the gyro for the dragon
                                yield();
                              }
                            }
                        //   if ( huechange)
                        //   {
                        //     for (int i=0;i<number_leds;i++)
                        //     {
                              // leds[i].setHue(160);
                          //      Serial.println("changing hue to 160");
                        //     }
                        //   }
                          // Serial.println("show");
                            bool rest_bg = false;                                    // 2.7 2.7.025 true while the rest rainbow task is showing the LEDs
                            if (currentBitmap.dragon)                               // 2.7 rest mode: still staff plays the rainbow run
                            {                                                       // 2.7
                              dragon_rest_tick();                                   // 2.7
                              rest_bg = dragon_rest_run(nolight);                    // 2.7 2.7.025 was drawn over this frame here; the sequence keeps running
                              dragon_up_frame();                                     // 2.7 2.7.016 *dup: green spoke while it is being set
#ifdef SENSOR_DIAG                                                                   // 2.7
                              dragon_ble_tick();                                     // 2.7 2.7.012 report to the diagnostics screen
#endif                                                                               // 2.7
                            }                                                       // 2.7
                            if (!rest_bg) lab_after_draw();                                       // 2.7 Image Lab colour / mapping (nothing at neutral values)
                            uint32_t show_us = rest_bg ? 0 : lab_show(currentBitmap.dragon ? DRAGON_FRAME_US : pattern_delay); // 2.7 was FastLED.show(); the same at neutral values
                            led_speed_tick(show_us);                                // 2.7 poi 128: columns/s once a second
                            image_report();                                         // 2.7 picture size to diagnostics (once per picture)
                            if (lab_advance()) tick++;                              // 2.7 was tick++; Image Lab "columns doubled" shows each twice
                            lab_wait(currentBitmap.dragon ? DRAGON_FRAME_US : pattern_delay); // 2.7 was delayMicroseconds(); the same at neutral values. Dragon staff: speed is set by the spin rate instead
                              if (command!='s')
                                {
                                #ifdef HOOP_DEBUG 
                                  Serial.println("\033[1;32mFinished Sequence inside for loop>>>>>>>>>>>>>>>>\033[0m");
                                  #endif
                                  
                                  break;
                                }
                            }
                    }

                    picture_end_black(!randompat && !randomseq && sequence_same_next(jsonDoc, cs, sfile)); // 2.7 2.7.034, 2.7.035
                    if (!nolight)
                    {
                      if (!nopattern)
                      {
                        if (!mempattern)
                        {
                          #ifdef HOOP_DEBUG 
                                    Serial.println("\033[1;32mClosing File\033[0m");
                                    #endif
                          sf.close();
                          if (prop_type=="f" || prop_type=="d")do_accel(); // 2.7 motion sensor reads back on (2 Dec)
                        }
                      }
                    }
                  }
           }
          }
          }
         }
  
        

       }

     // delay(5111);
    #ifdef HOOP_DEBUG
     Serial.println("\033[1;32mFinished Sequence>>>>>>>>>>>>>>>>\033[0m");
     #endif
     

  }
   

  //set brightness to global brightness
  switch (brightness)
  {
    case 1:
      FastLED.setBrightness(BRIGHTNESS1);
      break; 
    case 2:
      FastLED.setBrightness(BRIGHTNESS2);
      break; 
    case 3:
      FastLED.setBrightness(BRIGHTNESS3);
      break; 
    case 4:
      FastLED.setBrightness(BRIGHTNESS4);
      break; 
    case 5:
      FastLED.setBrightness(BRIGHTNESS5);
      break; 
    case 6: // 2.7 2.7.040
      FastLED.setBrightness(BRIGHTNESS6); // 2.7
      break; // 2.7
    case 7: // 2.7 2.7.040
      FastLED.setBrightness(BRIGHTNESS7); // 2.7
      break; // 2.7
  }

}

void runrandomsesh()
{

  randomSeed(millis()); 
  runpattern(10000,1,random(0, 65));

}

float getBattery()
{
  float VBAT = (183.0f / 150.0f) * 3.30f * float(analogRead(34)) / 4096.0f; // LiPo battery
  float VBAT1 = (183.0f / 150.0f) * 3.30f * float(analogRead(35)) / 4096.0f; // LiPo battery

  
  if ( VBAT1>VBAT)
  {
    VBAT=VBAT1;
  }

  return VBAT;
}

void doBattery()
{
  //float VBAT = (183.0f / 150.0f) * 3.30f * float(analogRead(34)) / 4096.0f; // LiPo battery
//  float VBAT1 = (183.0f / 150.0f) * 3.30f * float(analogRead(35)) / 4096.0f; // LiPo battery

  
//  if ( VBAT1>VBAT)
 // {
 //   VBAT=VBAT1;
//  }

  float VBAT = getBattery();

  #ifdef HOOP_DEBUG
  Serial.print("Battery Voltage = ");
  Serial.print(VBAT, 2);
  Serial.println(" V");
  #endif

  VBAT = VBAT + 0.7;

  if (VBAT <= 3.3)
  {
    writeBattery(1);
  }
  if (VBAT > 3.3 && VBAT <= 3.4)
  {
    writeBattery(2);
  }
  if (VBAT > 3.4 && VBAT <= 3.5)
  {
    writeBattery(3);
  }
  if (VBAT > 3.5 && VBAT <= 3.6)
  {
    writeBattery(4);
  }
  if (VBAT > 3.6 && VBAT <= 3.7)
  {
    writeBattery(5);
  }
  if (VBAT > 3.7 && VBAT <= 3.8)
  {
    writeBattery(6);
  }
  if (VBAT > 3.8 && VBAT <= 3.9)
  {
    writeBattery(7);
  }
  if (VBAT > 3.9 && VBAT <= 4)
  {
    writeBattery(8);
  }
  if (VBAT > 4 && VBAT <= 4.1)
  {
    writeBattery(9);
  }
  if (VBAT >= 4.1)
  {
    writeBattery(10);
  }
}

void run_command()
{

 
  switch (command)
  {
    case 's':
      switch (command1)
      {
        case 's':
          runrandomsesh();
          break;
        default:
          runsesh();
          break;
      }
      break; 
    case 'd':
      #ifdef HOOP_DEBUG
      Serial.println("Running dust.");
      #endif
      randomSingle(2000, 5);
      break;  
    case 'o':
      #ifdef HOOP_DEBUG
      Serial.println("Leds off.");
      #endif
      blackit();
    //  last_command=command;
      command='z';
      delay(500);
      break;    
    case '_':
      #ifdef HOOP_DEBUG
      Serial.println("Leds on.");
      #endif
      command=last_command;
      break;                
    case 'g':
      #ifdef HOOP_DEBUG
      Serial.println("Hello green from Arduino loop ");
      #endif
      g(1, 1);
      break;   
    case 'r':
      #ifdef HOOP_DEBUG
      Serial.println("red-rainbow from Arduino loop ");
      #endif 
      switch (command1)
      {
        case 'a':
          rainbow(10000,1);
          break;
        case 'r':
          rainbowrotate(15000,0);
          break;
        default:
          r(1, 1);
          break;
      }            
      break;   
    case 'b':
      #ifdef HOOP_DEBUG
      Serial.println("Hello blue from Arduino loop ");
      #endif 
      b(1, 1);
      break;         
    case '@':
      #ifdef HOOP_DEBUG
      Serial.println("@ - displaying pattern");
      #endif 
      //display_pattern(10000,1);
      run_ble_pattern();

      break;
    case '*':                                                           // 2.7
      run_led_test();                                                   // 2.7 poi 128 LED test loop (*test / *stop)
      break;                                                            // 2.7
    case 'u':
      #ifdef HOOP_DEBUG
      Serial.println("U - Updating your prop");
      #endif 
      update_web();
      break;      
    case 'a':
      #ifdef HOOP_DEBUG
      Serial.println("a - start rgb 40.");
      #endif 
      rgb(90, 40);
      break;   
    case 't':
      #ifdef HOOP_DEBUG
      Serial.println("t - tracers ");
      #endif 
      switch (command1)
      {
        case '1':
          tracer1();
          break;
        case '2':
          tracer2();
          break;
        case '3':
          ygflash(1, 1);
          break;
        case '4':
          squares(1, 1);
          break;
        case '5':
          squares5(1, 1,255,255,0);
          break;                              
        default:
          break;
      }     
      break;   
    case 'f':
      #ifdef HOOP_DEBUG
      Serial.println("f- confirmation flash ");
      #endif 
      green_flash();
      break;   
    case 'm':
      #ifdef HOOP_DEBUG
      Serial.println("f- confirmation flash ");
      #endif 
      blue_flash();
      blue_flash();
      break;  
    case 'v':
      #ifdef HOOP_DEBUG
      Serial.println("f- confirmation flash ");
      #endif 
      red_flash();
      red_flash();
      break;      
    case '+':
      #ifdef HOOP_DEBUG
      Serial.println("+ - display hoop colour. ");
      #endif 
      display_hoop_colour();
      break;   
    case 'p':
      #ifdef HOOP_DEBUG
      Serial.println("p - hoop power");
      #endif 
      doBattery();
      break;   
    case '-':
      #ifdef HOOP_DEBUG
      Serial.print("- - playing pattern number ");
      Serial.println(stored_pattern);
      #endif 
      [[fallthrough]]; // 2.7 '-' carries on into 'z' as before; this just tells the compiler it's meant
    case 'z':
      #ifdef HOOP_DEBUG
      Serial.println("z - run nothing");
      #endif 
      if (live_on) live_idle(400); // 2.7 2.7.056
      else if (!connectedRemote) delay(100); // 2.7 2.7.055
      else { char was = command; for (int i = 0; i < 100 && command == was; i++) delay(1); } // 2.7 a linked prop starts as soon as the lead does
      yield();
      break; 
    default:
      #ifdef HOOP_DEBUG
      Serial.println("Command not found");
      #endif
      break; 
  }
}

void three_spoke_test()
{



}

// Dragon staff fast LED driver. FastLED's APA102 driver took about 14 ms per frame   // 2.7
// for the three spokes; this one writes the pins directly, about 0.3 ms.             // 2.7
// FastLED still calls it for every mode, with brightness and fades applied as usual. // 2.7
#include "soc/soc.h"                                                                    // 2.7
#include "soc/gpio_reg.h"                                                               // 2.7
// 2.7.008: the three dragon spokes are sent at the same time. Each spoke only prepares // 2.7
// its bytes; when all three are ready they go out together, one bit of each spoke per // 2.7
// clock, so a frame takes about as long as one spoke used to. Same bytes as before.  // 2.7
// A strip on its own (poi, group -1) is sent exactly as before.                     // 2.7
// 2.7.022 The start-up rainbow runs in its own task while setup() carries on (file check, // 2.7
// motion sensor, first picture), so the spokes are not dark in between. Anything else // 2.7
// that shows LEDs stops it first: every dragon LED goes through showPixels() below. // 2.7
// (2.7.025: dragon_startup_on and dragon_startup_stop() are now defined further up, by dragon_rest_frame()) // 2.7
#define SPOKE_GROUP 4                                                                   // 2.7 spokes sent together
class DragonSpokeLeds : public CPixelLEDController<BGR>                                  // 2.7 same byte order as before
{                                                                                       // 2.7
  uint8_t data_pin, clock_pin;                                                          // 2.7
  uint32_t data_mask, clock_mask;                                                       // 2.7
  int8_t group;                                                                         // 2.7 -1 on its own, else spoke 0..2 of the dragon group
  uint8_t *buf = nullptr;                                                               // 2.7 this spoke's prepared bytes (group only)
  int buf_size = 0, buf_len = 0;                                                        // 2.7
  static inline DragonSpokeLeds *members[SPOKE_GROUP] = { nullptr, nullptr, nullptr, nullptr };  // 2.7
  static inline bool ready[SPOKE_GROUP] = { false, false, false, false };                      // 2.7 prepared since the last send
  static void sendGroup()                                                               // 2.7 all prepared spokes together
  {                                                                                     // 2.7
    const uint8_t *p[SPOKE_GROUP]; int len[SPOKE_GROUP]; uint32_t dm[SPOKE_GROUP];      // 2.7
    uint32_t clk = 0; int most = 0;                                                     // 2.7
    for (int k = 0; k < SPOKE_GROUP; k++)                                               // 2.7
    {                                                                                   // 2.7
      DragonSpokeLeds *m = members[k];                                                  // 2.7
      bool use = m && ready[k];                                                         // 2.7
      p[k] = use ? m->buf : nullptr; len[k] = use ? m->buf_len : 0;                     // 2.7
      dm[k] = use ? m->data_mask : 0; if (use) clk |= m->clock_mask;                    // 2.7
      if (len[k] > most) most = len[k];                                                 // 2.7
      ready[k] = false;                                                                 // 2.7
    }                                                                                   // 2.7
    for (int i = 0; i < most; i++)                                                      // 2.7 a shorter spoke gets extra zero bytes: more end frame, no change
    {                                                                                   // 2.7
      uint8_t b0 = i < len[0] ? p[0][i] : 0, b1 = i < len[1] ? p[1][i] : 0, b2 = i < len[2] ? p[2][i] : 0, b3 = i < len[3] ? p[3][i] : 0; // 2.7
      for (uint8_t bit = 0x80; bit; bit >>= 1)                                          // 2.7 most significant bit first, as before
      {                                                                                 // 2.7
        uint32_t hi = ((b0 & bit) ? dm[0] : 0) | ((b1 & bit) ? dm[1] : 0) | ((b2 & bit) ? dm[2] : 0) | ((b3 & bit) ? dm[3] : 0); // 2.7
        uint32_t lo = (dm[0] | dm[1] | dm[2] | dm[3]) & ~hi;                                    // 2.7
        if (hi) REG_WRITE(GPIO_OUT_W1TS_REG, hi);                                       // 2.7 data pins that are 1
        if (lo) REG_WRITE(GPIO_OUT_W1TC_REG, lo);                                       // 2.7 data pins that are 0
        REG_WRITE(GPIO_OUT_W1TS_REG, clk);                                              // 2.7 all clocks high
        __asm__ __volatile__("nop; nop; nop; nop;");                                    // 2.7 same pulse width as before
        REG_WRITE(GPIO_OUT_W1TC_REG, clk);                                              // 2.7 all clocks low
      }                                                                                 // 2.7
    }                                                                                   // 2.7
  }                                                                                     // 2.7
  inline void sendByte(uint8_t b)                                                       // 2.7
  {                                                                                     // 2.7
    for (uint8_t bit = 0x80; bit; bit >>= 1)                                            // 2.7 most significant bit first
    {                                                                                   // 2.7
      REG_WRITE((b & bit) ? GPIO_OUT_W1TS_REG : GPIO_OUT_W1TC_REG, data_mask);          // 2.7 data
      REG_WRITE(GPIO_OUT_W1TS_REG, clock_mask);                                         // 2.7 clock high
      __asm__ __volatile__("nop; nop; nop; nop;");                                      // 2.7 keep the pulse a little wider
      REG_WRITE(GPIO_OUT_W1TC_REG, clock_mask);                                         // 2.7 clock low
    }                                                                                   // 2.7
  }                                                                                     // 2.7
public:                                                                                 // 2.7
  DragonSpokeLeds(uint8_t dpin, uint8_t cpin, int8_t grp = -1)                          // 2.7 grp: dragon spoke 0..2, or -1 on its own (as before)
    : data_pin(dpin), clock_pin(cpin), data_mask(1UL << dpin), clock_mask(1UL << cpin), group(grp) // 2.7 pins are all below 32
  { if (group >= 0 && group < SPOKE_GROUP) members[group] = this; else group = -1; }    // 2.7
  void init() FL_NOEXCEPT override                                                      // 2.7
  {                                                                                     // 2.7
    pinMode(data_pin, OUTPUT);                                                          // 2.7
    pinMode(clock_pin, OUTPUT);                                                         // 2.7
    REG_WRITE(GPIO_OUT_W1TC_REG, data_mask | clock_mask);                               // 2.7 both low
  }                                                                                     // 2.7
  void showPixels(PixelController<BGR> &pixels) override                                // 2.7
  {                                                                                     // 2.7
    if (dragon_startup_on) dragon_startup_stop();                                    // 2.7 2.7.022 the first picture ends the start-up rainbow
    int n = pixels.size();                                                              // 2.7
    if (group >= 0)                                                                     // 2.7 dragon spoke: prepare the same bytes, send with the others
    {                                                                                   // 2.7
      int need = 4 + n * 4 + 4 + (n + 15) / 16;                                         // 2.7 start frame, LEDs, end frame
      if (need > buf_size)                                                              // 2.7
      {                                                                                 // 2.7
        uint8_t *nb = (uint8_t *)realloc(buf, need);                                    // 2.7
        if (!nb) return;                                                                // 2.7 no memory: skip this frame
        buf = nb; buf_size = need;                                                      // 2.7
      }                                                                                 // 2.7
      if (ready[group]) sendGroup();                                                    // 2.7 shown twice before the others came: send what is waiting first
      int k = 0;                                                                        // 2.7
      for (int i = 0; i < 4; i++) buf[k++] = 0x00;                                      // 2.7 start frame
      while (pixels.has(1))                                                             // 2.7
      {                                                                                 // 2.7
        uint8_t b = pixels.loadAndScale0();                                             // 2.7 blue
        uint8_t g = pixels.loadAndScale1();                                             // 2.7 green
        uint8_t r = pixels.loadAndScale2();                                             // 2.7 red
        buf[k++] = 0xE0 | (led_global5 & 0x1F);                                         // 2.7 as the single-strip path
        buf[k++] = b; buf[k++] = g; buf[k++] = r;                                       // 2.7
        pixels.advanceData();                                                           // 2.7
        pixels.stepDithering();                                                         // 2.7
      }                                                                                 // 2.7
      for (int i = 0; i < 4 + (n + 15) / 16; i++) buf[k++] = 0x00;                      // 2.7 end frame
      buf_len = k; ready[group] = true;                                                 // 2.7
      bool all = true;                                                                  // 2.7
      for (int j = 0; j < SPOKE_GROUP; j++) if (members[j] && !ready[j]) all = false;   // 2.7
      if (all) sendGroup();                                                             // 2.7 the last of the three sends all of them
      return;                                                                           // 2.7
    }                                                                                   // 2.7
    for (int i = 0; i < 4; i++) sendByte(0x00);                                         // 2.7 start frame
    while (pixels.has(1))                                                               // 2.7
    {                                                                                   // 2.7
      uint8_t b = pixels.loadAndScale0();                                               // 2.7 blue
      uint8_t g = pixels.loadAndScale1();                                               // 2.7 green
      uint8_t r = pixels.loadAndScale2();                                               // 2.7 red
      sendByte(0xE0 | (led_global5 & 0x1F));                                            // 2.7 was 0xFF; the same unless the LED test changes led_global5 (31 = full)
      sendByte(b);                                                                      // 2.7
      sendByte(g);                                                                      // 2.7
      sendByte(r);                                                                      // 2.7
      pixels.advanceData();                                                             // 2.7
      pixels.stepDithering();                                                           // 2.7
    }                                                                                   // 2.7
    for (int i = 0; i < 4 + (n + 15) / 16; i++) sendByte(0x00);                         // 2.7 end frame: extra clocks so the last LEDs update
  }                                                                                     // 2.7
};                                                                                      // 2.7
#ifdef DRAGON_DIAG                                                                      // 2.7
// Dragon mode, pattern file not found: prints the name asked for and every file on     // 2.7
// the prop, marking any that only differ in letter case or a .bmp ending.              // 2.7
void dragon_diag_missing(const String &name)                                            // 2.7
{                                                                                       // 2.7
  Serial.println("Dragon diag: ------------------------------------------");            // 2.7
  Serial.printf("Dragon diag: RESULT NO-PATTERN LOGO - file not on the prop: \"%s\" (%u characters)\n", name.c_str(), (unsigned)name.length()); // 2.7
  Serial.printf("Dragon diag: storage used %u of %u bytes\n", (unsigned)SPIFFS.usedBytes(), (unsigned)SPIFFS.totalBytes()); // 2.7
  String want = name; want.toLowerCase();                                               // 2.7
  if (want.endsWith(".bmp")) want = want.substring(0, want.length() - 4);               // 2.7
  int count = 0;                                                                        // 2.7
  File root = SPIFFS.open("/");                                                         // 2.7
  if (!root || !root.isDirectory()) { Serial.println("Dragon diag: could not open the file list"); return; } // 2.7
  Serial.println("Dragon diag: files on the prop:");                                    // 2.7
  File f = root.openNextFile();                                                         // 2.7
  while (f) {                                                                           // 2.7
    String p = String(f.path());                                                        // 2.7
    String low = p; low.toLowerCase();                                                  // 2.7
    if (low.endsWith(".bmp")) low = low.substring(0, low.length() - 4);                 // 2.7
    Serial.printf("Dragon diag:   %-40s %6u bytes%s\n", p.c_str(), (unsigned)f.size(), // 2.7
                  (low == want) ? "   <-- close match (case or .bmp differs)" : "");    // 2.7
    count++;                                                                            // 2.7
    f = root.openNextFile();                                                            // 2.7
  }                                                                                     // 2.7
  Serial.printf("Dragon diag: %d files\n", count);                                      // 2.7
  Serial.println("Dragon diag: ------------------------------------------");            // 2.7
}                                                                                       // 2.7
#endif                                                                                  // 2.7

// Dragon staff start-up: a short rainbow line runs along the spokes for 3 seconds,      // 2.7
// up spoke 1, down spoke 2, up spoke 3, down spoke 1 and so on, 0.25 s per spoke.     // 2.7
void dragon_startup_animation(bool background = false)                               // 2.7 2.7.022 background: runs until the first picture is ready (15 s at most), else 3 s as before
{                                                                                       // 2.7
  const uint32_t leg_ms = 250;    // time to run the length of one spoke                // 2.7
  const uint32_t run_ms = background ? 15000 : 3000; // total time                        // 2.7 2.7.022 was always 3000
  const int tail = 6;             // length of the line in LEDs                         // 2.7
  CRGB *spokes[4] = { leds, leds_spoke_2, leds_spoke_3, leds_spoke_4 };                               // 2.7
  uint32_t start = millis();                                                            // 2.7
#ifdef DRAGON_DEBUG                                                                     // 2.7
  Serial.printf("Dragon start-up: rainbow run, %d LEDs per spoke, %lu ms per spoke, %lu ms total\n", number_leds, (unsigned long)leg_ms, (unsigned long)run_ms); // 2.7
  Serial.printf("Dragon start-up: LED 1 and LED %d lit white on every spoke\n", number_leds); // 2.7
#endif                                                                                  // 2.7
  while (millis() - start < run_ms && !dragon_startup_quit)                             // 2.7 2.7.022 or until it is asked to stop
  {                                                                                     // 2.7
    uint32_t t = millis() - start;                                                      // 2.7
    int leg = t / leg_ms;                                                               // 2.7
    int s = leg % dragon_spokes;                                                                    // 2.7 which spoke
    bool up = (leg % 2 == 0);                                                           // 2.7 up = hub to tip
    int pos = (int)((t % leg_ms) * (number_leds + tail) / leg_ms);                      // 2.7 head runs off the end so the tail clears
#ifdef DRAGON_DEBUG                                                                     // 2.7
    static int last_leg = -1;                                                           // 2.7
    if (leg != last_leg) {                                                              // 2.7
      Serial.printf("Dragon start-up: %4lu ms, run %2d, spoke %d, %s\n", (unsigned long)t, leg + 1, s + 1, up ? "up (hub to tip)" : "down (tip to hub)"); // 2.7
      last_leg = leg;                                                                   // 2.7
    }                                                                                   // 2.7
#endif                                                                                  // 2.7
    for (int k = 0; k < dragon_spokes; k++) fill_solid(spokes[k], number_leds, CRGB::Black);        // 2.7
    for (int k = 0; k < tail; k++)                                                      // 2.7
    {                                                                                   // 2.7
      int i = pos - k;                                                                  // 2.7
      if (i < 0 || i >= number_leds) continue;                                          // 2.7
      int led = up ? i : (number_leds - 1 - i);                                         // 2.7
      CRGB c = CHSV((uint8_t)(led * 255 / number_leds), 255, 255);                      // 2.7 rainbow along the spoke
      c.nscale8(255 - k * (220 / tail));                                                // 2.7 fade towards the tail
      spokes[s][led] = c;                                                               // 2.7
    }                                                                                   // 2.7
    for (int k = 0; k < dragon_spokes; k++)                                             // 2.7 markers: first and last LED white on
    {                                                                                   // 2.7 every spoke, to check the LED count
      spokes[k][0] = CRGB::White;                                                       // 2.7
      spokes[k][number_leds - 1] = CRGB::White;                                         // 2.7
    }                                                                                   // 2.7
    FastLED.show();                                                                     // 2.7
    feed_hardware_watchdog();                                                           // 2.7
    delay(5);                                                                           // 2.7
  }                                                                                     // 2.7
  if (dragon_startup_quit) return;                                                   // 2.7 2.7.022 the first picture is drawn straight over it
  for (int k = 0; k < dragon_spokes; k++) fill_solid(spokes[k], number_leds, CRGB::Black);          // 2.7
  FastLED.show();                                                                       // 2.7
#ifdef DRAGON_DEBUG                                                                     // 2.7
  Serial.println("Dragon start-up: finished, spokes off");                             // 2.7
#endif                                                                                  // 2.7
}                                                                                       // 2.7

static void dragon_startup_run(void *)                                               // 2.7 2.7.022
{                                                                                    // 2.7
  dragon_startup_animation(true);                                                    // 2.7
  dragon_startup_on = false;                                                         // 2.7
  vTaskDelete(NULL);                                                                 // 2.7
}                                                                                    // 2.7
static void dragon_startup_begin()                                                   // 2.7 2.7.022
{                                                                                    // 2.7
  dragon_startup_quit = false;                                                       // 2.7
  dragon_startup_on = true;                                                          // 2.7
  if (xTaskCreatePinnedToCore(dragon_startup_run, "dragon_start", 4096, NULL, 1, &dragon_startup_task, 0) != pdPASS) // 2.7 the other core from setup() and loop()
  {                                                                                  // 2.7
    dragon_startup_on = false;                                                       // 2.7
    dragon_startup_animation();                                                      // 2.7 no memory for the task: 3 s first, as before
  }                                                                                  // 2.7
}                                                                                    // 2.7

void setup()
{

  esp_log_level_set("*", ESP_LOG_VERBOSE);

  WiFi.disconnect(true);

  Serial.flush();
  Serial.setTxBufferSize(4096); // 2.7 2.7.033 messages go out in the background; without it the LEDs wait for each one (about 11 characters a ms). Must be before begin()
  Serial.begin(115200);

  delay(10);
  Serial.println("CPU0 reset reason:");
  print_reset_reason(rtc_get_reset_reason(0));
  verbose_print_reset_reason(rtc_get_reset_reason(0));

  Serial.println("CPU1 reset reason:");
  print_reset_reason(rtc_get_reset_reason(1));
  verbose_print_reset_reason(rtc_get_reset_reason(1));
  delay(10);


  Serial.print("Startup Pixel Props - Version ");
  Serial.print(versionMain);
  Serial.print(".");
  Serial.print(versionDot);                         // 2.7 was println
  Serial.printf(".%03d\n", versionBuild);           // 2.7 build number
  reclaim_pattern_buffer();   // reserve it early, before Bluetooth starts
#ifdef HOOP_DEBUG
  Serial.println("Loading config file");
#endif
	osHoop_preferences.begin("osHoop", false);
  pass_load();                                                                       // 2.7 2.7.046 connection password; 2.7.047 moved up here from below
  pass_starts_check();                                                               // 2.7 2.7.047 forgotten password: saved before the LEDs light
  number_leds=osHoop_preferences.getInt("number_leds",288);
  #ifdef HOOP_DEBUG
	Serial.println("number_leds=" + String(number_leds));
  #endif

	//osHoop_preferences.begin("osHoop", false);
  hoopname=osHoop_preferences.getString("hoopname","my Prop");
  #ifdef HOOP_DEBUG
	Serial.println("hoopname=" + hoopname);
  #endif

  wifiname=osHoop_preferences.getString("wifiname","");
  #ifdef HOOP_DEBUG
	Serial.println("wifiname=" + wifiname);
  #endif

  ble_connect_prop_name=osHoop_preferences.getString("c_prop_name","");
  #ifdef HOOP_DEBUG
	Serial.println("c_prop_name=" + ble_connect_prop_name);  
  #endif

  wifipasswd=osHoop_preferences.getString("wifipasswd","");
  #ifdef HOOP_DEBUG
	Serial.println(("wifipasswd=" + mask_password(wifipasswd.c_str())).c_str());  
  #endif

  brightness=osHoop_preferences.getInt("brightness",6); // 2.7 2.7.040 default was 5; a saved number is used as it is
  #ifdef HOOP_DEBUG
	Serial.println("brightness=" + String( brightness));  
  #endif

  power_at_start=osHoop_preferences.getString("power_at_start","y");
  #ifdef HOOP_DEBUG
	Serial.println("power_at_start=" + String( brightness));  
  #endif

  if (osHoop_preferences.getString("connect_to_prop","n") == "y")
  {
    connect_to_prop=true;
    #ifdef HOOP_DEBUG
    Serial.println("connect_to_prop=y");
    #endif
  }
  else
  {
    #ifdef HOOP_DEBUG
    connect_to_prop=false;
    Serial.println("connect_to_prop=n");
    #endif
  }
  
  prop_type=osHoop_preferences.getString("prop_type","h");
  #ifdef HOOP_DEBUG
	Serial.println("prop_type=" + String( prop_type));  
  #endif

 // osHoop_preferences.end();
#ifdef HOOP_DEBUG
  Serial.println("Config file loaded");
  
  Serial.println("Mounting Spiffs - wtf ");
#endif


#ifdef HOOP_DEBUG

  Serial.println("Mallocing leds");
    #endif
  leds=( CRGB *) malloc (number_leds*4);

  if (prop_type != "d" && prop_type != "f")                                             // 2.7 pins1/2/3: one-strip props only
    led_pins = osHoop_preferences.getInt("led_pins", 1);                                // 2.7 1 if never set, as before
  if (led_pins == 2) { led_data_pin = DATA_PIN_2; led_clock_pin = CLOCK_PIN_2; }        // 2.7
  else if (led_pins == 3) { led_data_pin = DATA_PIN_3; led_clock_pin = CLOCK_PIN_3; }   // 2.7
  else led_pins = 1;                                                                    // 2.7 anything else: the original pins
  Serial.printf("LED strip: pins%d (data GPIO %d, clock GPIO %d)\n", led_pins, led_data_pin, led_clock_pin); // 2.7
  dragon_spokes_saved = (osHoop_preferences.getInt("dragon_spokes", 3) == 4) ? 4 : 3;   // 2.7 2.7.037 *dspokes: anything but 4 is 3, as before
  dragon_spokes = (prop_type == "d") ? dragon_spokes_saved : 3;                         // 2.7 2.7.037
  dsize_load();                                                                      // 2.7 2.7.051 dragon centre size
  rest_load();                                                                       // 2.7 2.7.045 standby settings
  fire_load();                                                                       // 2.7 2.7.027 Fire Dragon: this prop's saved colours, or the defaults
  lab_load();                                                                           // 2.7 Image Lab: this prop's saved values, or the type defaults

  if (prop_type=="d")                                                                   // 2.7
    FastLED.addLeds(new DragonSpokeLeds(DATA_PIN_1, CLOCK_PIN_1, 0), leds, number_leds); // 2.7 dragon staff: fast driver, spoke 1 of the group (2.7.008)
  else if (prop_type=="1")                                                              // 2.7 poi 128 HD: the same fast driver, on the chosen pins
  {                                                                                     // 2.7
    FastLED.addLeds(new DragonSpokeLeds(led_data_pin, led_clock_pin), leds, number_leds); // 2.7
    led_poi128 = true;                                                                  // 2.7 speed print and *test
  }                                                                                     // 2.7
  else if (led_pins == 2)                                                               // 2.7
    FastLED.addLeds<APA102, DATA_PIN_2, CLOCK_PIN_2, BGR>(leds, number_leds);           // 2.7 same driver, dragon spoke 2 pins
  else if (led_pins == 3)                                                               // 2.7
    FastLED.addLeds<APA102, DATA_PIN_3, CLOCK_PIN_3, BGR>(leds, number_leds);           // 2.7 same driver, dragon spoke 3 pins
  else                                                                                  // 2.7
  FastLED.addLeds<APA102, DATA_PIN_1, CLOCK_PIN_1, BGR>(leds, number_leds);

  pass_removed_flash();                                                              // 2.7 2.7.047 only when this start removed the password
  if (power_at_start=="y")
  {
    #ifdef HOOP_DEBUG
        Serial.print("Start up time is ");
        Serial.println(millis());
      #endif
      
      #ifdef HOOP_DEBUG
        Serial.print("writing battery level ");
      #endif
        //for (int f=0;f<10;f++)
        //{
        start_lights(); // 2.7 2.7.052 was doBattery() and delay(1500)
 #ifdef HOOP_DEBUG
        Serial.print("Start up time is ");
        Serial.println(millis());
      #endif
        //}
        #ifdef HOOP_DEBUG
        Serial.print(" END Battery Voltage ");
  }



  if(!SPIFFS.begin(true, "/littlefs", 5, "storage")){
#ifdef HOOP_DEBUG    
      Serial.println("An Error has occurred while mounting SPIFFS");
#endif      
      return;
      
  }

  bool create_start_seq=false;

  if (!SPIFFS.exists(SEQUENCE_FILENAME))
  {
    create_start_seq=true;
  }
  else
  {
    File sequence_f=SPIFFS.open(SEQUENCE_FILENAME, FILE_READ);
    unsigned char old_seq[5];
    sequence_f.read(old_seq,5);
    sequence_f.close();
    if (old_seq[1]=='{' && old_seq[2]=='\"'  && old_seq[3]=='l'  && old_seq[4]=='f' )
    {
      create_start_seq=true;
    }

  }


  
  if (create_start_seq)
  {

      Serial.println("Deleting a Start Sequence");
       deleteFile(SPIFFS,SEQUENCE_FILE);
    //   String SAMPLE_SEQUENCE_JSON="[{\"lfile\":\"Rainbows/afkrc.bmp\",\"file\":\"afkrc\",\"time\":\"2\",\"brightness\":\"5\"},{\"lfile\":\"Psychedelics/firey.bmp\",\"file\":\"firey\",\"time\":\"3\",\"brightness\":\"2\"}]";
      delay(100);
      //sequence_to_save="";
    //   String SAMPLE_SEQUENCE_JSON=String(sequence_to_save);

       Serial.println("Creating a new Start Sequence");
        File file = SPIFFS.open(SEQUENCE_FILENAME, FILE_WRITE);
      
        if (!file) {
          #ifdef HOOP_DEBUG
          Serial.println("There was an error opening the file SEQUENCE_FILENAME for writing");
          #endif
          return;
        }

       // if (file.print(SAMPLE_SEQUENCE_JSON)) {
         if (file.write(sequence_to_save,3500)) {
          /*for (int f=0;f<sizeof(science_static_5_comets);f++)
          {
            file.print(science_static_5_comets[f]);
          }*/
          #ifdef HOOP_DEBUG
              Serial.println("Sample Sequence File was written");
              #endif
        } else {
          #ifdef HOOP_DEBUG
          Serial.println("Sample Sequence File write failed");
          #endif
        }
        file.close();

  }
#ifdef HOOP_DEBUG
  Serial.println("SPIFFS.totalBytes");
  Serial.println(SPIFFS.totalBytes());
  
  Serial.println("SPIFFS.usedBytes");
  Serial.println(SPIFFS.usedBytes());
#endif
  
   ssid= osHoop_preferences.getString("prop_id","");

   if (ssid=="")
   {
      randomSeed(analogRead(14));
      long pid=random(1,4294967);
      Serial.println(pid);
      ssid="PP-"+String(pid);
      osHoop_preferences.putString("prop_id",ssid);
      #ifdef HOOP_DEBUG
      Serial.print("Creating prop  id on first run : - ");
      Serial.println(ssid);
      #endif
   }
   else
   {
     #ifdef HOOP_DEBUG
     Serial.print("Prop ID has already been created !first run :- ");
     Serial.println(ssid);
     #endif
   }
   
   
  /*chipid=ESP.getEfuseMac();//The chip ID is essentially its MAC address(length: 6 bytes).
  #ifdef HOOP_DEBUG
	Serial.printf("ESP32 Chip ID = %04X",(uint16_t)(chipid>>32));//print High 2 bytes
	Serial.printf("%08X\n",(uint32_t)chipid);//print Low 4bytes.
  #endif
  snprintf(ssid, 23, "PP-%04X%08X", chip, (uint32_t)chipid);


  File file2 = SPIFFS.open("/test.txt");
  if(!file2){
    Serial.println("Failed to open file for reading ");
    return;
   }

   while(file2.available()){
    Serial.write(file2.read());
   }
   file2.close();
*/

  listDir(SPIFFS, "/", 0);


  
  
 //prop_type="f";

  if (prop_type=="f" || prop_type=="d")
  {
    Serial.println("Setting up for 3 spoke");
    leds_spoke_2=( CRGB *) malloc (number_leds*4);
    leds_spoke_3=( CRGB *) malloc (number_leds*4);
    if (prop_type=="d")                                                                 // 2.7
    {                                                                                   // 2.7
      dragon_swap23 = osHoop_preferences.getBool("dragon_swap23", false);            // 2.7 2.7.011 *dpins: normal if never set, as before
      Serial.printf("Dragon pins: spokes 2 and 3 %s\n", dragon_swap23 ? "swapped" : "normal"); // 2.7
      dragon_swap24 = (dragon_spokes == 4) && osHoop_preferences.getBool("dragon_swap24", false); // 2.7 2.7.038 *dpins4: only with 4 spokes, normal if never set
      if (dragon_spokes == 4) Serial.printf("Dragon pins: spokes 2 and 4 %s\n", dragon_swap24 ? "swapped" : "normal"); // 2.7
      uint8_t s2_data = dragon_swap23 ? DATA_PIN_3 : DATA_PIN_2, s2_clock = dragon_swap23 ? CLOCK_PIN_3 : CLOCK_PIN_2; // 2.7 2.7.038 spoke 2 pins, as before
      FastLED.addLeds(new DragonSpokeLeds(dragon_swap24 ? DATA_PIN_4 : s2_data, dragon_swap24 ? CLOCK_PIN_4 : s2_clock, 1), leds_spoke_2, number_leds); // 2.7 dragon staff: fast driver, spoke 2 of the group (2.7.008); 2.7.038 spoke 4's pins if *dpins4
      FastLED.addLeds(new DragonSpokeLeds(dragon_swap23 ? DATA_PIN_2 : DATA_PIN_3, dragon_swap23 ? CLOCK_PIN_2 : CLOCK_PIN_3, 2), leds_spoke_3, number_leds); // 2.7 spoke 3 of the group (2.7.008)
      if (dragon_spokes == 4)                                                        // 2.7 2.7.037
      {                                                                              // 2.7
        leds_spoke_4 = (CRGB *)malloc(number_leds * 4);                              // 2.7 as the other spokes
        FastLED.addLeds(new DragonSpokeLeds(dragon_swap24 ? s2_data : DATA_PIN_4, dragon_swap24 ? s2_clock : CLOCK_PIN_4, 3), leds_spoke_4, number_leds);// 2.7 spoke 4 of the group; 2.7.038 spoke 2's pins if *dpins4
      }                                                                              // 2.7
      Serial.printf("Dragon spokes: %d\n", dragon_spokes);                           // 2.7
    }                                                                                   // 2.7
    else                                                                                // 2.7
    {                                                                                   // 2.7
    FastLED.addLeds<APA102, DATA_PIN_2, CLOCK_PIN_2, BGR>(leds_spoke_2, number_leds);
    FastLED.addLeds<APA102, DATA_PIN_3, CLOCK_PIN_3, BGR>(leds_spoke_3, number_leds);
    }                                                                                   // 2.7
    if (prop_type=="d") currentBitmap.setDragon(leds, leds_spoke_2, leds_spoke_3, leds_spoke_4, number_leds); // 2.7 dragon staff draws the full-circle image
  }
  //#############

  esp_bt_controller_mem_release(ESP_BT_MODE_CLASSIC_BT);
  #ifdef HOOP_DEBUG

  printf("current free heap: %d, minimum ever free heap: %d", xPortGetFreeHeapSize(), xPortGetMinimumEverFreeHeapSize());
  Serial.println("");
  // Create the BLE Device
  Serial.print("Starting BLE with hoopname = ");
  Serial.println(hoopname);
#endif
  

  BLE.begin(hoopname);
#ifdef BLE_SERVER_MTU // 2.7 trial: let the app use bigger pieces (up to 512 bytes) for faster uploads
  Serial.printf("BLE MTU trial: before setMTU(%d): free memory %u, largest block %u\n", BLE_SERVER_MTU, (unsigned)ESP.getFreeHeap(), (unsigned)ESP.getMaxAllocHeap()); // 2.7
  BLE.setMTU(BLE_SERVER_MTU); // 2.7
  Serial.printf("BLE MTU trial: after  setMTU(%d): free memory %u, largest block %u\n", BLE_SERVER_MTU, (unsigned)ESP.getFreeHeap(), (unsigned)ESP.getMaxAllocHeap()); // 2.7
#endif // 2.7
  #ifdef HOOP_DEBUG

  Serial.println("Started BLE");
  //esp_bt_controller_mem_release(ESP_BT_MODE_CLASSIC_BT);
#endif
  // Create the BLE Server
  //esp_bt_controller_mem_release(ESP_BT_MODE_CLASSIC_BT);
  upload_lock = xSemaphoreCreateMutex(); // 2.7 2.7.031
  pServer = BLE.createServer();
  // esp_bt_controller_mem_release(ESP_BT_MODE_CLASSIC_BT);

  pServer.onConnect([](BLEServer &, const BLEConnInfo &info) { onServerConnect(info.getHandle()); }); // 2.7 2.7.046 says which one
  pServer.onDisconnect([](BLEServer &, const BLEConnInfo &info, uint8_t) { onServerDisconnect(info.getHandle()); }); // 2.7 2.7.031 says which one

  // Create the BLE Service
  BLEService pService = pServer.createService(BLEUUID(SERVICE_UUID));

  // Create a BLE Characteristic
  pTxCharacteristic = pService.createCharacteristic(
      BLEUUID(CHARACTERISTIC_UUID_TX),
      BLEProperty::Read | BLEProperty::Write | BLEProperty::Notify,
      BLEPermission::ReadWriteOpen);

  BLECharacteristic pRxCharacteristic = pService.createCharacteristic(
      BLEUUID(CHARACTERISTIC_UUID_RX),
      BLEProperty::Write,
      BLEPermission::WriteOpen);
  pRxCharacteristic.onWrite(onRxWrite);

  // Start the server
  pServer.start();
  char str[14]="HDpixelprops";   // "HD" company ID + "pixelprops" (was "HiDefHoops")
  str[12] = prop_type[0];         // prop type letter, so the app can show the icon before connecting
  str[13] = 0;
  
  #ifdef HOOP_DEBUG
  Serial.println("Setting manu data...");
  #endif

  // Start advertising
  pAdvertising = BLE.getAdvertising();

  // The first two characters ("HD") form the company ID, as in the old library
  BLEAdvertisementData advertisementData;
  advertisementData.setManufacturerData(uint16_t(str[0] | (str[1] << 8)),
      reinterpret_cast<const uint8_t *>(str + 2), strlen(str + 2));
  pAdvertising.setAdvertisementData(advertisementData);

  // Send the hoop name so that other props can find it
  BLEAdvertisementData scanResponseData;
  scanResponseData.setName(hoopname);
  pAdvertising.setScanResponseData(scanResponseData);

  pAdvertising.start();

  BLE.setPower(9);  // dBm
  
  #ifdef HOOP_DEBUG
  Serial.println("Waiting a client connection to notify...");
  #endif

  //#####################

 
  /*digitalWrite(dataPin, LOW);
  pinMode(dataPin, OUTPUT);
  digitalWrite(clockPin, LOW);
  pinMode(clockPin, OUTPUT);
   */

 // looppos = 0;
  randomSeed(0);

  //blackit();

  delay(50);
  //	WiFi.onEvent(WiFiEvent);
#ifdef HOOP_DEBUG

  Serial.println("Setting saved brightness " + String(brightness));
#endif
  switch (brightness)
  {
    case 1:
      FastLED.setBrightness(BRIGHTNESS1);
      break; 
    case 2:
      FastLED.setBrightness(BRIGHTNESS2);
      break; 
    case 3:
      FastLED.setBrightness(BRIGHTNESS3);
      break; 
    case 4:
      FastLED.setBrightness(BRIGHTNESS4);
      break; 
    case 5:
      FastLED.setBrightness(BRIGHTNESS5);
      break; 
    case 6: // 2.7 2.7.040
      FastLED.setBrightness(BRIGHTNESS6); // 2.7
      break; // 2.7
    case 7: // 2.7 2.7.040
      FastLED.setBrightness(BRIGHTNESS7); // 2.7
      break; // 2.7
  }
  if (SPIFFS.exists(UPLOAD_TMP)) SPIFFS.remove(UPLOAD_TMP); // 2.7 left from a big upload that never finished
  if (currentBitmap.dragon) dragon_startup_begin(); // 2.7 dragon staff start-up rainbow; 2.7.022 runs while the rest of setup() carries on
#ifdef PATTERN_DIAG // 2.7
  pattern_diag_all(); // 2.7 one line per pattern file, after the prop type is known
#endif // 2.7

 // blackit();

  printf("current free heap: %d, minimum ever free heap: %d", xPortGetFreeHeapSize(), xPortGetMinimumEverFreeHeapSize());
  Serial.println("");
  #endif
  delay(10);
#ifdef HOOP_DEBUG
  Serial.println("Hello ESP32 from Arduino setup");
  #endif
  WiFi.disconnect(true);

  WiFi.mode(WIFI_OFF);
  // btStop();
// 2.7 motion sensor start-up: commented out on 1 Dec while no sensor was fitted, back on 2 Dec
if (sensor_type=='m') // 2.7 back on
{ // 2.7 back on
    Serial.println(F("MPU9250 Sensor coming online")); Serial.println(""); // 2.7 back on
  Wire.begin(MPU9250_SDA_PIN, MPU9250_SCL_PIN); // 2.7 back on
  mySensor.setWire(&Wire); // 2.7 back on
//#endif // 2.7 back on
  Wire.beginTransmission(0x68); // 2.7 is the MPU-9250 there? (one try, so at most one i2c error line)
  sensor_found = (Wire.endTransmission() == 0); // 2.7
  if (!sensor_found) { // 2.7
    Serial.println("Motion sensor: nothing at 0x68 - sensor code switched off, dragon uses the speed slider"); // 2.7
    dragon_gyro_dead = true; // 2.7
  } // 2.7
  else { // 2.7 only when the sensor answered

  mySensor.beginAccel(); // 2.7 back on
  mySensor.beginGyro(); // 2.7 back on
  mySensor.beginMag(); // 2.7 back on
  dragon_use_gyro = osHoop_preferences.getBool("dragon_gyro", true); // 2.7 saved switch: gyro (default) or speed slider
  Serial.println(dragon_use_gyro ? "Dragon: spin from the gyro (switch: jg / js)" : "Dragon: spin from the speed slider (switch: jg / js)"); // 2.7
  dragon_spin_axis = osHoop_preferences.getInt("dragon_axis", DRAGON_GYRO_AXIS);     // 2.7 2.7.014 saved by *dx / *dy / *dz; y if never set (2.7.015, was z)
  if (dragon_spin_axis < 0 || dragon_spin_axis > 2) dragon_spin_axis = DRAGON_GYRO_AXIS; // 2.7
  dragon_up_off = osHoop_preferences.getFloat("dragon_up", NAN);                     // 2.7 2.7.016 saved by *dup
  dragon_trim = constrain(osHoop_preferences.getInt("dragon_trim", 0), -180, 180);   // 2.7 2.7.021 saved by *dtrim=N
  dragon_up_set = !isnan(dragon_up_off);                                             // 2.7 never set: pictures start at any angle, as before
  gyro_zero(); // 2.7 the gyro's still reading, for the dragon (keep it still while it powers on)
  dragon_gyro_good_ms = millis(); // 2.7
#ifdef SENSOR_DIAG // 2.7
  sensor_diag(); // 2.7 is it there and giving sensible readings?
#endif // 2.7
  } // 2.7 end of "only when the sensor answered"
} // 2.7 back on
else // 2.7 back on
{ // 2.7 back on
  Serial.println(F("Adafruit 9 DOF Pitch/Roll/Heading Sensor coming online")); Serial.println(""); // 2.7 back on

  /* Initialise the sensors */ // 2.7 back on
  initSensors(); // 2.7 back on

  three_spoke_test(); // 2.7 back on

} // 2.7 back on
  delay(50);

  //show_leds();
}

// 2.7.048 While a picture is being uploaded: LED 1 and LED 10 of spoke 1 purple, and a rainbow that // 2.7
// fills the LEDs between them as the data arrives. Drawn from loop(), never from the Bluetooth task, and // 2.7
// only when another LED is due (at most 9 times in an upload), so it doesn't hold the data up. // 2.7
#define UPLOAD_BAR_LEDS 10                                                           // 2.7
static bool upload_bar_on = false;                                                   // 2.7 it is on the LEDs now
static void upload_bar_draw(int filled)                                              // 2.7 -1 = every LED off
{                                                                                    // 2.7
  if (dragon_startup_on) dragon_startup_stop();                                      // 2.7 the dragon's rainbow must not draw over it
  CRGB *spokes[4] = { leds, leds_spoke_2, leds_spoke_3, leds_spoke_4 };              // 2.7 NULL if the prop doesn't have it
  for (int s = 0; s < 4; s++)                                                        // 2.7
    if (spokes[s] != NULL) for (int i = 0; i < number_leds; i++) spokes[s][i] = CRGB::Black; // 2.7
  int n = number_leds < UPLOAD_BAR_LEDS ? number_leds : UPLOAD_BAR_LEDS;             // 2.7
  if (filled >= 0)                                                                   // 2.7
  {                                                                                  // 2.7
    for (int i = 1; i <= filled && i < n - 1; i++) leds[i] = CHSV((uint8_t)((i - 1) * 160 / (UPLOAD_BAR_LEDS - 3)), 255, 255); // 2.7 red to blue
    leds[0] = leds[n - 1] = CRGB(255, 0, 255);                                       // 2.7 purple
  }                                                                                  // 2.7
  FastLED.show(BRIGHTNESS4);                                                         // 2.7 the middle brightness, whatever the slider is set to
}                                                                                    // 2.7
static void upload_bar_tick()                                                        // 2.7
{                                                                                    // 2.7
  if (leds == NULL || number_leds < 1) return;                                       // 2.7
  int room = (number_leds < UPLOAD_BAR_LEDS ? number_leds : UPLOAD_BAR_LEDS) - 2, filled; // 2.7 LEDs between the purple ones
  if (room < 0) room = 0;                                                            // 2.7
  if (incoming_pattern) filled = number_bytes > 0 ? (int)((int64_t)current_byte * room / number_bytes) : 0; // 2.7
  else if (upload_bar_on && command == '@') filled = room;                           // 2.7 all here, about to play
  else return;                                                                       // 2.7
  if (filled > room) filled = room;                                                  // 2.7
  if (filled <= upload_bar_last) return;                                             // 2.7 nothing new to show
  upload_bar_last = filled;                                                          // 2.7
  upload_bar_on = true;                                                              // 2.7
  upload_bar_draw(filled);                                                           // 2.7
}                                                                                    // 2.7
static void upload_bar_end()                                                         // 2.7 finished or stopped: LEDs off, as after the green flash
{                                                                                    // 2.7
  if (!upload_bar_on || incoming_pattern) return;                                    // 2.7
  upload_bar_on = false;                                                             // 2.7
  upload_bar_draw(-1);                                                               // 2.7
}                                                                                    // 2.7

void loop()
{
#ifdef SENSOR_DIAG // 2.7
  gyro_ble_tick(); // 2.7 gyro readings over Bluetooth
#endif // 2.7
dragon_gyro_tick(); // 2.7 spin rate from the gyro for the dragon



  #ifdef HOOP_DEBUG
  unsigned long timeis=millis()/1000;
  Serial.print("Loop - Current run time in seconds: ");
 Serial.println(timeis);
 //printf("current free heap: %d, minimum ever free heap: %d\n", xPortGetFreeHeapSize(), xPortGetMinimumEverFreeHeapSize());
  #endif

  upload_check(); // 2.7 2.7.031 drops an upload that has stopped part way
  if ( incoming_pattern || incoming_sequence)
  {
    for (int i = 0; i < 25; i++) { upload_bar_tick(); delay(20); } // 2.7 2.7.048 was delay(500): the same wait, with the upload bar kept up to date
    yield();
  }
  else
  {
    //delay(10);
   // yield();
  }
  
   //xTaskCreatePinnedToCore(scan_for_ble_prop, "scan_for_ble_prop", 6500, NULL, 1, NULL, ARDUINO_RUNNING_CORE1);
  // everytime we switch pattern or command - check for master prop, then leds arent slowed.
  // but only do every 10 seconds max.
 
  do_ble();

  if (prop_type=="f" || prop_type=="d")do_accel(); // 2.7 motion sensor reads back on (2 Dec)
   
  upload_bar_end(); // 2.7 2.7.048
  run_command();

}
