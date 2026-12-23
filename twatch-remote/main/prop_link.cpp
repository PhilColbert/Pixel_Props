#include "prop_link.h"
#include <stdio.h>
#include <string.h>
#include "freertos/FreeRTOS.h"
#include "freertos/queue.h"
#include "freertos/semphr.h"
#include "freertos/task.h"
#include "esp_bt.h"
#include "esp_log.h"
#include "esp_timer.h"
#include "host/ble_hs.h"
#include "host/util/util.h"
#include "nimble/nimble_port.h"
#include "nimble/nimble_port_freertos.h"

static const char *TAG = "prop_link";

#define SCAN_MS        5000
#define CONNECT_MS     5000
#define STEP_MS        5000                    // longest wait for one answer from the prop
#define RETRY_MS       2000                    // between tries to get a lost prop back

enum Ask : uint8_t { ASK_SCAN, ASK_CONNECT, ASK_LEAVE, ASK_SEND };
struct Request { Ask ask; char text[4]; uint8_t tag; };
struct Result { uint8_t tag; bool ok; };

static QueueHandle_t requests, results;
static SemaphoreHandle_t props_lock, step_done;
static Prop props[MAX_PROPS];                  // guarded by props_lock, and so is props_found
static int props_found = 0;
static Prop chosen;                            // guarded by props_lock
static volatile Link state = L_LIST;
static volatile bool scanning = false, stop_scan = false;
static volatile int bright_top = 5;
static volatile bool link_down = false, prop_locked = false;
static Playing playing;                        // guarded by props_lock, and so is playing_new
static bool playing_new = false;

// Nordic UART service, as in the prop firmware
static const ble_uuid128_t UART_SERVICE = BLE_UUID128_INIT(0x9E, 0xCA, 0xDC, 0x24, 0x0E, 0xE5, 0xA9, 0xE0, 0x93, 0xF3, 0xA3, 0xB5, 0x01, 0x00, 0x40, 0x6E);
static const ble_uuid128_t UART_WRITE   = BLE_UUID128_INIT(0x9E, 0xCA, 0xDC, 0x24, 0x0E, 0xE5, 0xA9, 0xE0, 0x93, 0xF3, 0xA3, 0xB5, 0x02, 0x00, 0x40, 0x6E);
static const ble_uuid128_t UART_NOTIFY  = BLE_UUID128_INIT(0x9E, 0xCA, 0xDC, 0x24, 0x0E, 0xE5, 0xA9, 0xE0, 0x93, 0xF3, 0xA3, 0xB5, 0x03, 0x00, 0x40, 0x6E);
static uint8_t own_addr_type;
static volatile uint16_t conn = BLE_HS_CONN_HANDLE_NONE;
static uint16_t svc_first, svc_last, write_handle, notify_handle, notify_last, cccd_handle;

static uint32_t now_ms() { return (uint32_t)(esp_timer_get_time() / 1000); }

// ---- one Bluetooth step at a time: start it, then wait for its answer ----
// Each step has a number, so an answer that comes after we gave up waiting isn't taken for the next one's.

static volatile uint32_t step_now = 0;
static volatile int step_rc = 0;

static void *step_begin()
{
  xSemaphoreTake(step_done, 0);
  step_now = step_now + 1;
  return (void *)(uintptr_t)step_now;
}
static void step_end(void *arg, int rc)
{
  if ((uint32_t)(uintptr_t)arg != step_now) return;
  step_rc = rc;
  xSemaphoreGive(step_done);
}
static bool step_wait(int started, uint32_t ms = STEP_MS)
{
  bool ok = started == 0 && xSemaphoreTake(step_done, pdMS_TO_TICKS(ms)) == pdTRUE && step_rc == 0;
  step_now = step_now + 1;                     // anything later is too late
  return ok;
}

// ---- what the prop says: its version, whether it wants a password, and what it is playing ----

static void set_playing(const Playing &p)
{
  xSemaphoreTake(props_lock, portMAX_DELAY);
  if (p.state != playing.state || strcmp(p.item, playing.item) || strcmp(p.file, playing.file)) { playing = p; playing_new = true; }
  xSemaphoreGive(props_lock);
}
// Copies the next "text" from s. Returns where to carry on, or nullptr if there isn't one.
static const char *quoted(const char *s, char *to, size_t size)
{
  if (!s || !(s = strchr(s, '"'))) return nullptr;
  size_t n = 0;
  for (s++; *s && *s != '"'; s++)
  {
    if (*s == '\\' && s[1]) s++;
    if (n < size - 1) to[n++] = *s;
  }
  to[n] = 0;
  return *s ? s + 1 : s;
}

static void from_prop(struct os_mbuf *om)
{
  char m[256];
  uint16_t n = 0;
  if (ble_hs_mbuf_to_flat(om, m, sizeof(m) - 1, &n) != 0) return;   // longer ones are not for us
  m[n] = 0;
  int a, b, c;
  if (sscanf(m, "version %d.%d.%d", &a, &b, &c) == 3)
  {
    bright_top = a * 1000000 + b * 1000 + c >= 2007040 ? 7 : 5;
    ESP_LOGI(TAG, "Prop firmware %d.%d.%03d", a, b, c);
  }
  if (!strncmp(m, "pass needed", 11)) prop_locked = true;
  if (!strncmp(m, "@[", 2))                                      // a new step: @["name","file","seconds","brightness","speed"]
  {
    Playing p = {};
    p.state = PLAY_ON;
    quoted(quoted(m, p.item, sizeof(p.item)), p.file, sizeof(p.file));
    if (p.item[0]) set_playing(p);
  }
  if (!strcmp(m, "st") || !strcmp(m, "sp"))                      // it has stopped, or paused
  {
    xSemaphoreTake(props_lock, portMAX_DELAY); Playing p = playing; xSemaphoreGive(props_lock);
    p.state = m[1] == 't' ? PLAY_STOPPED : PLAY_PAUSED;
    set_playing(p);
  }
}

// ---- looking for props ----

static void heard(const struct ble_gap_disc_desc &d)
{
  struct ble_hs_adv_fields f;
  if (ble_hs_adv_parse_fields(&f, d.data, d.length_data) != 0) return;
  bool ours = (f.mfg_data_len >= 12 && !memcmp(f.mfg_data, "HDpixelprops", 12)) ||   // new and old firmware
              (f.mfg_data_len >= 10 && !memcmp(f.mfg_data, "HiDefHoops", 10));
  xSemaphoreTake(props_lock, portMAX_DELAY);
  int i = 0;
  while (i < props_found && (props[i].addr_type != d.addr.type || memcmp(props[i].addr, d.addr.val, 6))) i++;
  if (i == props_found && ours && i < MAX_PROPS)
  {
    memcpy(props[i].addr, d.addr.val, 6);
    props[i].addr_type = d.addr.type;
    strcpy(props[i].name, "(no name)");
    props_found++;
  }
  if (i < props_found && f.name && f.name_len)                   // the name comes in a second message
  {
    int n = f.name_len < sizeof(props[i].name) - 1 ? f.name_len : sizeof(props[i].name) - 1;
    memcpy(props[i].name, f.name, n);
    props[i].name[n] = 0;
  }
  xSemaphoreGive(props_lock);
}
static int on_scan(struct ble_gap_event *e, void *arg)
{
  if (e->type == BLE_GAP_EVENT_DISC) heard(e->disc);
  else if (e->type == BLE_GAP_EVENT_DISC_COMPLETE) step_end(arg, 0);
  return 0;
}
static void scan()
{
  struct ble_gap_disc_params p = {};
  p.itvl = 160; p.window = 144;                                  // in 0.625 ms: listens 90 ms of every 100
  void *step = step_begin();
  int rc = ble_gap_disc(own_addr_type, SCAN_MS, &p, on_scan, step);
  if (rc) ESP_LOGE(TAG, "Scan didn't start: %d", rc);
  else
  {
    uint32_t start = now_ms();
    while (!stop_scan && now_ms() - start < SCAN_MS + 1000 && xSemaphoreTake(step_done, pdMS_TO_TICKS(50)) != pdTRUE) {}
    if (ble_gap_disc_active()) ble_gap_disc_cancel();
  }
  step_now = step_now + 1;
  scanning = false;
}

// ---- connecting ----

static int on_link(struct ble_gap_event *e, void *arg)
{
  switch (e->type)
  {
    case BLE_GAP_EVENT_CONNECT:
      if (e->connect.status == 0) conn = e->connect.conn_handle;
      step_end(arg, e->connect.status);
      break;
    case BLE_GAP_EVENT_DISCONNECT:
      ESP_LOGI(TAG, "Disconnected: 0x%x", e->disconnect.reason);
      conn = BLE_HS_CONN_HANDLE_NONE;
      link_down = true;
      break;
    case BLE_GAP_EVENT_NOTIFY_RX:
      from_prop(e->notify_rx.om);
      break;
  }
  return 0;
}
static int on_service(uint16_t, const struct ble_gatt_error *e, const struct ble_gatt_svc *s, void *arg)
{
  if (e->status == 0) { svc_first = s->start_handle; svc_last = s->end_handle; }
  else step_end(arg, e->status == BLE_HS_EDONE ? 0 : e->status);
  return 0;
}
static int on_characteristic(uint16_t, const struct ble_gatt_error *e, const struct ble_gatt_chr *c, void *arg)
{
  if (e->status == 0)
  {
    if (notify_handle && notify_last == svc_last && c->def_handle > notify_handle) notify_last = c->def_handle - 1;
    if (!ble_uuid_cmp(&c->uuid.u, &UART_WRITE.u)) write_handle = c->val_handle;
    if (!ble_uuid_cmp(&c->uuid.u, &UART_NOTIFY.u)) { notify_handle = c->val_handle; notify_last = svc_last; }
  }
  else step_end(arg, e->status == BLE_HS_EDONE ? 0 : e->status);
  return 0;
}
static int on_descriptor(uint16_t, const struct ble_gatt_error *e, uint16_t, const struct ble_gatt_dsc *d, void *arg)
{
  if (e->status == 0) { if (ble_uuid_u16(&d->uuid.u) == BLE_GATT_DSC_CLT_CFG_UUID16) cccd_handle = d->handle; }
  else step_end(arg, e->status == BLE_HS_EDONE ? 0 : e->status);
  return 0;
}
static int on_mtu(uint16_t, const struct ble_gatt_error *e, uint16_t, void *arg)
{
  step_end(arg, e->status);
  return 0;
}
static int on_written(uint16_t, const struct ble_gatt_error *e, struct ble_gatt_attr *, void *arg)
{
  step_end(arg, e->status);
  return 0;
}
static bool write_and_wait(uint16_t handle, const void *d, uint16_t n)
{
  if (conn == BLE_HS_CONN_HANDLE_NONE || !handle) return false;
  void *step = step_begin();
  return step_wait(ble_gattc_write_flat(conn, handle, d, n, on_written, step));
}
static void close_link()
{
  if (ble_gap_conn_active()) ble_gap_conn_cancel();
  uint16_t c = conn;
  if (c == BLE_HS_CONN_HANDLE_NONE) return;
  ble_gap_terminate(c, BLE_ERR_REM_USER_CONN_TERM);
  for (int i = 0; i < 100 && conn != BLE_HS_CONN_HANDLE_NONE; i++) vTaskDelay(pdMS_TO_TICKS(10));   // it takes a moment
}
static bool open_link()
{
  link_down = false; prop_locked = false;
  set_playing({});
  svc_first = svc_last = write_handle = notify_handle = notify_last = cccd_handle = 0;
  ble_addr_t a;
  xSemaphoreTake(props_lock, portMAX_DELAY);
  a.type = chosen.addr_type; memcpy(a.val, chosen.addr, 6);
  xSemaphoreGive(props_lock);
  void *step = step_begin();
  if (!step_wait(ble_gap_connect(own_addr_type, &a, CONNECT_MS, nullptr, on_link, step), CONNECT_MS + 2000)) return false;
  step = step_begin();
  if (!step_wait(ble_gattc_exchange_mtu(conn, on_mtu, step))) ESP_LOGW(TAG, "Long messages refused: pattern names may be cut short");
  step = step_begin();
  if (!step_wait(ble_gattc_disc_svc_by_uuid(conn, &UART_SERVICE.u, on_service, step)) || !svc_first) return false;
  step = step_begin();
  if (!step_wait(ble_gattc_disc_all_chrs(conn, svc_first, svc_last, on_characteristic, step)) || !write_handle || !notify_handle) return false;
  step = step_begin();
  if (!step_wait(ble_gattc_disc_all_dscs(conn, notify_handle, notify_last, on_descriptor, step)) || !cccd_handle) return false;
  const uint8_t on[2] = {1, 0};                                  // notifications on
  return write_and_wait(cccd_handle, on, 2) && write_and_wait(write_handle, "j?", 2);   // j?: which version are you
}

static void link_task(void *)
{
  uint32_t retry_at = 0;
  Request q;
  for (;;)
  {
    if (xQueueReceive(requests, &q, pdMS_TO_TICKS(50)) == pdTRUE)
    {
      if (q.ask == ASK_SCAN) { close_link(); scan(); }
      else if (q.ask == ASK_LEAVE) close_link();
      else if (q.ask == ASK_CONNECT)
      {
        bool ok = state == L_CONNECTING && open_link();
        ESP_LOGI(TAG, "Connecting %s", ok ? "worked" : "failed");
        if (!ok || state != L_CONNECTING) close_link();          // failed, or Cancel was tapped meanwhile
        if (state == L_CONNECTING) state = ok ? L_READY : L_FAILED;
      }
      else if (q.ask == ASK_SEND)
      {
        Result r = {q.tag, state == L_READY && write_and_wait(write_handle, q.text, strlen(q.text))};
        ESP_LOGI(TAG, "Sent %s: %s", q.text, r.ok ? "ok" : "failed");
        xQueueSend(results, &r, 0);
      }
    }
    if (state == L_READY && prop_locked) { state = L_LOCKED; close_link(); }
    if (state == L_READY && link_down) { state = L_LOST; retry_at = now_ms() + RETRY_MS; }
    if (state == L_LOST && (int32_t)(now_ms() - retry_at) >= 0 && uxQueueMessagesWaiting(requests) == 0)
    {
      if (open_link() && state == L_LOST) state = L_READY;
      else { close_link(); retry_at = now_ms() + RETRY_MS; }
    }
  }
}

// ---- called from the screen ----

static void ask(Ask what, const char *text = "", uint8_t tag = 0)
{
  Request q = {what, "", tag};
  strlcpy(q.text, text, sizeof(q.text));
  xQueueSend(requests, &q, 0);
}
void link_scan()
{
  xSemaphoreTake(props_lock, portMAX_DELAY); props_found = 0; xSemaphoreGive(props_lock);
  stop_scan = false; scanning = true;
  ask(ASK_SCAN);
}
bool link_scanning() { return scanning; }
int link_props(Prop *copy)
{
  xSemaphoreTake(props_lock, portMAX_DELAY);
  int n = props_found;
  memcpy(copy, props, sizeof(props));
  xSemaphoreGive(props_lock);
  return n;
}
int link_prop_count()
{
  xSemaphoreTake(props_lock, portMAX_DELAY); int n = props_found; xSemaphoreGive(props_lock);
  return n;
}
void link_connect(const Prop &p)
{
  xSemaphoreTake(props_lock, portMAX_DELAY); chosen = p; xSemaphoreGive(props_lock);
  bright_top = 5;
  state = L_CONNECTING;
  stop_scan = true;                                              // lets the task go on to the connection
  ask(ASK_CONNECT);
}
void link_leave() { state = L_LIST; ask(ASK_LEAVE); }
Link link_state() { return state; }
int link_bright_top() { return bright_top; }
void link_send(const char *text, uint8_t tag) { ask(ASK_SEND, text, tag); }
bool link_playing(Playing &p)
{
  xSemaphoreTake(props_lock, portMAX_DELAY);
  bool changed = playing_new;
  playing_new = false; p = playing;
  xSemaphoreGive(props_lock);
  return changed;
}
bool link_result(uint8_t &tag, bool &ok)
{
  Result r;
  if (xQueueReceive(results, &r, 0) != pdTRUE) return false;
  tag = r.tag; ok = r.ok;
  return true;
}

static SemaphoreHandle_t ready;
static void on_ready() { xSemaphoreGive(ready); }
static void host_task(void *) { nimble_port_run(); nimble_port_freertos_deinit(); }

void link_begin()
{
  requests = xQueueCreate(8, sizeof(Request));
  results = xQueueCreate(8, sizeof(Result));
  props_lock = xSemaphoreCreateMutex();
  step_done = xSemaphoreCreateBinary();
  ready = xSemaphoreCreateBinary();
  ESP_ERROR_CHECK(nimble_port_init());
  ble_hs_cfg.sync_cb = on_ready;
  nimble_port_freertos_init(host_task);
  xSemaphoreTake(ready, portMAX_DELAY);
  ESP_ERROR_CHECK(ble_hs_util_ensure_addr(0) == 0 && ble_hs_id_infer_auto(0, &own_addr_type) == 0 ? ESP_OK : ESP_FAIL);
  esp_ble_tx_power_set(ESP_BLE_PWR_TYPE_DEFAULT, ESP_PWR_LVL_P9);
  xTaskCreate(link_task, "prop_link", 4096, nullptr, 5, nullptr);
}
