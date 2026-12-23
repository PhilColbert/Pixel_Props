#include "pixel_props_ota.h"

#include <string.h>
#include <sys/socket.h>
#include <netdb.h>
#include <arpa/inet.h>
#include <unistd.h>
#include <errno.h>
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <strings.h>

#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "freertos/event_groups.h"

#include "esp_system.h"
#include "esp_wifi.h"
#include "esp_log.h"
#include "esp_ota_ops.h"
#include "esp_partition.h"
#include "esp_err.h"
#include "esp_timer.h"
#include "esp_image_format.h" // 2.7 esp_image_verify, image header (updater check)

#include "nvs.h"
#include "nvs_flash.h"

#define PIXEL_PROPS_SERVER_IP "37.128.187.9"
#define PIXEL_PROPS_SERVER_PORT "80"
#define PIXEL_PROPS_FILENAME "/downloads/hoopfx.bin" // 2.7 testing: same name as the old props (was /downloads/pixel_props.bin)
#define PIXEL_PROPS_DEV_FILENAME "/downloads/pixel_props.bin"
#define PIXEL_PROPS_URL "www.ledhoop.co.uk"
#define UPDATER_URL "www.pixelprops.co.uk" // 2.7 2.7.053 hoopfx.bin (the updater) comes from here, address looked up by name
#define BUFFSIZE 1024
#define TEXT_BUFFSIZE 1024

static const char *TAG = "ota";
/*an ota data write buffer ready to write to the flash*/
static char ota_write_data[BUFFSIZE + 1] = { 0 };
/*an packet receive buffer*/
static char text[BUFFSIZE + 1] = { 0 };
/* an image total length*/
static int binary_file_length = 0;
/*socket id*/
static int socket_id = -1;
static char http_request[73] = {0};

/* FreeRTOS event group to signal when we are connected & ready to make a request */
static EventGroupHandle_t wifi_event_group;

/* The event group allows multiple bits for each event,
   but we only care about one event - are we connected
   to the AP with an IP? */
const int CONNECTED_BIT = BIT0;

/* ---- Messages to the app over Bluetooth ----
   {-ouS            download starting
   {-ouP:K:S        P percent, K KB/s, S seconds left (-1 = not known)
   {-ouD            finished; repeated until the app replies ^ok
   {-ouF            failed                                        */
#define APP_REPLY_LIMIT_MS 30000
static volatile bool waiting_for_app_reply = false;
static volatile bool app_replied = false;

bool update_handle_app_reply(const char *data, size_t length)
{
    if (!waiting_for_app_reply || length < 3 || strncmp(data, "^ok", 3) != 0) return false;
    app_replied = true;
    return true;
}

/* Tells the app the update has finished, then waits for its reply, but not for ever. */
static void wait_for_app_reply(void)
{
    if (!update_app_connected()) {
        printf("Update: no app connected, not waiting\n");
        fflush(stdout);
        return;
    }

    printf("Update: telling the app we have finished, waiting for its reply...\n");
    fflush(stdout);
    app_replied = false;
    waiting_for_app_reply = true;

    int64_t start_us = esp_timer_get_time();
    while (!app_replied && update_app_connected()
           && esp_timer_get_time() - start_us < APP_REPLY_LIMIT_MS * 1000LL) {
        update_send_to_app("{-ouD");
        for (int i = 0; i < 10 && !app_replied; ++i) {   /* about 1 second */
            update_wait(100); // 2.7 2.7.050 was vTaskDelay: the same wait, with LED 8 pulsing
        }
    }
    waiting_for_app_reply = false;

    if (app_replied) {
        printf("Update: the app replied\n");
    } else if (!update_app_connected()) {
        printf("Update: the app disconnected, carrying on\n");
    } else {
        printf("Update: no reply from the app, carrying on\n");
    }
    fflush(stdout);
}

/* ---- Update status messages for the serial monitor. Display only. ---- */
#define PROGRESS_EVERY_US 2000000LL
#define STILL_WAITING_EVERY_US 10000000LL

static const char * volatile update_stage = "starting";
static int64_t stage_start_us = 0;
static int64_t last_status_us = 0;
static int64_t download_start_us = 0;
static int content_length = 0;     /* 0 = the server did not say */
static bool reply_shown = false;
static bool all_received_shown = false;
static esp_timer_handle_t status_timer = NULL;

static void status_line_sent(void)
{
    last_status_us = esp_timer_get_time();
    fflush(stdout);
}

static void set_stage(const char *stage)
{
    update_stage = stage;
    stage_start_us = esp_timer_get_time();
    printf("Update: %s...\n", stage);
    status_line_sent();
}

/* Runs every second; speaks only if nothing has been shown for 10 seconds. */
static void still_waiting(void *arg)
{
    int64_t now = esp_timer_get_time();
    if (now - last_status_us < STILL_WAITING_EVERY_US) return;
    printf("Update: still %s... %d s, %d bytes received\n", update_stage,
           (int)((now - stage_start_us) / 1000000), binary_file_length);
    status_line_sent();
}

static void start_status_timer(void)
{
    esp_timer_create_args_t args = {};
    args.callback = &still_waiting;
    args.name = "ota_status";
    /* if the timer cannot be made, carry on without the "still" messages */
    if (esp_timer_create(&args, &status_timer) != ESP_OK) { status_timer = NULL; return; }
    esp_timer_start_periodic(status_timer, 1000000);
}

static void stop_status_timer(void)
{
    if (status_timer == NULL) return;
    esp_timer_stop(status_timer);
    esp_timer_delete(status_timer);
    status_timer = NULL;
}

/* Shows the first line of the server's reply and picks up the file size. Only reads data. */
static void show_server_reply(const char *data)
{
    if (reply_shown) return;
    reply_shown = true;

    int line_length = (int)strcspn(data, "\r\n");
    if (line_length > 80) line_length = 80;
    if (strncmp(data, "HTTP/", 5) != 0) {
        printf("Update: server replied, but not with an HTTP status line\n");
        status_line_sent();
        return;
    }

    const char *header_end = strstr(data, "\r\n\r\n");
    const char *line = strchr(data, '\n');
    while (line != NULL && (header_end == NULL || line < header_end)) {
        ++line;
        if (strncasecmp(line, "Content-Length:", 15) == 0) {
            content_length = atoi(line + 15);
            break;
        }
        line = strchr(line, '\n');
    }

    if (content_length > 0) {
        printf("Update: server replied: %.*s, size %d bytes\n", line_length, data, content_length);
    } else {
        printf("Update: server replied: %.*s, size not given\n", line_length, data);
    }
    status_line_sent();
}

/* 2.7 Green LEDs lit (0-5) for the bytes received so far: bytes_received * 5 / total. 0 if the server didn't say the size. */ // 2.7
static int update_leds_filled(void) // 2.7
{ // 2.7
    if (content_length <= 0) return 0; // 2.7
    int filled = (int)(binary_file_length * 5LL / content_length); // 2.7
    return filled > 5 ? 5 : (filled < 0 ? 0 : filled); // 2.7
} // 2.7
/* A progress line every 2 seconds, and once when the whole file has arrived. */
static void show_progress(void)
{
    int64_t now = esp_timer_get_time();
    bool all_received = content_length > 0 && binary_file_length >= content_length;
    bool first_time_complete = all_received && !all_received_shown;

    if (!first_time_complete && now - last_status_us < PROGRESS_EVERY_US) return;

    int64_t elapsed_us = now - download_start_us;
    int bytes_per_second = elapsed_us > 0 ? (int)(binary_file_length * 1000000LL / elapsed_us) : 0;

    if (content_length > 0) {
        int percent = (int)(binary_file_length * 100LL / content_length);
        if (percent > 100) percent = 100;
        printf("Update: %d%%  %d of %d KB  %d KB/s", percent, binary_file_length / 1024,
               content_length / 1024, bytes_per_second / 1024);
        if (!all_received && bytes_per_second > 0) {
            printf("  about %d s left", (content_length - binary_file_length) / bytes_per_second + 1);
        }
        printf("\n");
    } else {
        printf("Update: %d KB received  %d KB/s\n", binary_file_length / 1024, bytes_per_second / 1024);
    }
    status_line_sent();

    int percent_for_app = -1;
    int seconds_left_for_app = -1;
    if (content_length > 0) {
        percent_for_app = (int)(binary_file_length * 100LL / content_length);
        if (percent_for_app > 100) percent_for_app = 100;
        if (all_received) seconds_left_for_app = 0;
        else if (bytes_per_second > 0) seconds_left_for_app = (content_length - binary_file_length) / bytes_per_second + 1;
    }
    char app_message[40];
    snprintf(app_message, sizeof(app_message), "{-ou%d:%d:%d", percent_for_app,
             bytes_per_second / 1024, seconds_left_for_app);
    update_send_to_app(app_message);

    if (first_time_complete) {
        all_received_shown = true;
        set_stage("waiting for the server to close the connection");
    }
}

/*static void initialise_wifi(void)
{
    tcpip_adapter_init();
    wifi_event_group = xEventGroupCreate();
    ESP_ERROR_CHECK( esp_event_loop_init(event_handler, NULL) );
    wifi_init_config_t cfg = WIFI_INIT_CONFIG_DEFAULT();
    ESP_ERROR_CHECK( esp_wifi_init(&cfg) );
    ESP_ERROR_CHECK( esp_wifi_set_storage(WIFI_STORAGE_RAM) );
    wifi_config_t wifi_config = {
        .sta = {
            .ssid = EXAMPLE_WIFI_SSID,
            .password = EXAMPLE_WIFI_PASS,
        },
    };
    ESP_LOGI(TAG, "Setting WiFi configuration SSID %s...", wifi_config.sta.ssid);
    ESP_ERROR_CHECK( esp_wifi_set_mode(WIFI_MODE_STA) );
    ESP_ERROR_CHECK( esp_wifi_set_config(ESP_IF_WIFI_STA, &wifi_config) );
    ESP_ERROR_CHECK( esp_wifi_start() );
}
*/
/*read buffer by byte still delim ,return read bytes counts*/
static int read_until(char *buffer, char delim, int len)
{
//  /*TODO: delim check,buffer check,further: do an buffer length limited*/
    int i = 0;
    while (buffer[i] != delim && i < len) {
        ++i;
    }
    return i + 1;
}

/* resolve a packet from http socket
 * return true if packet including \r\n\r\n that means http packet header finished,start to receive packet body
 * otherwise return false
 * */
static bool read_past_http_header(char text[], int total_len, esp_ota_handle_t update_handle)
{
    /* i means current position */
    int i = 0, i_read_len = 0;
    while (text[i] != 0 && i < total_len) {
        i_read_len = read_until(&text[i], '\n', total_len);
        // if we resolve \r\n line,we think packet header is finished
        if (i_read_len == 2) {
            int i_write_len = total_len - (i + 2);
            memset(ota_write_data, 0, BUFFSIZE);
            /*copy first http packet body to write buffer*/
            memcpy(ota_write_data, &(text[i + 2]), i_write_len);

            esp_err_t err = esp_ota_write( update_handle, (const void *)ota_write_data, i_write_len);
            if (err != ESP_OK) {
                ESP_LOGE(TAG, "Error: esp_ota_write failed! err=0x%x", err);
                return false;
            } else {
                ESP_LOGI(TAG, "esp_ota_write header OK");
                binary_file_length += i_write_len;
            }
            return true;
        }
        i += i_read_len;
    }
    return false;
}

/* 2.7 2.7.053 Look up the address of the website that has hoopfx.bin. false = not found */ // 2.7
static bool updater_server_address(struct in_addr *address) // 2.7
{ // 2.7
    struct addrinfo hints; // 2.7
    struct addrinfo *found = NULL; // 2.7
    memset(&hints, 0, sizeof(hints)); // 2.7
    hints.ai_family = AF_INET; // 2.7
    hints.ai_socktype = SOCK_STREAM; // 2.7
    int err = getaddrinfo(UPDATER_URL, PIXEL_PROPS_SERVER_PORT, &hints, &found); // 2.7
    if (err != 0 || found == NULL) { // 2.7
        printf("Update: can't find %s (error %d)\n", UPDATER_URL, err); // 2.7
        if (found) freeaddrinfo(found); // 2.7
        return false; // 2.7
    } // 2.7
    *address = ((struct sockaddr_in *)found->ai_addr)->sin_addr; // 2.7
    freeaddrinfo(found); // 2.7
    return true; // 2.7
} // 2.7

static bool connect_to_http_server(bool pixel_props_live)
{
    ESP_LOGI(TAG, "Server IP: %s Server Port:%s", PIXEL_PROPS_SERVER_IP, PIXEL_PROPS_SERVER_PORT);
    if (pixel_props_live)
    {
       snprintf(http_request, sizeof(http_request), "GET %s HTTP/1.1\r\nHost: %s:%s \r\n\r\n", PIXEL_PROPS_FILENAME, UPDATER_URL, PIXEL_PROPS_SERVER_PORT); // 2.7 2.7.053
    }
    else
    {
       snprintf(http_request, sizeof(http_request), "GET %s HTTP/1.1\r\nHost: %s:%s \r\n\r\n", PIXEL_PROPS_DEV_FILENAME, PIXEL_PROPS_URL, PIXEL_PROPS_SERVER_PORT);
    }

    ESP_LOGI(TAG, "Connection url : %s", http_request);

    int  http_connect_flag = -1;
    struct sockaddr_in sock_info;

    socket_id = socket(AF_INET, SOCK_STREAM, 0);
    if (socket_id == -1) {
        ESP_LOGE(TAG, "Create socket failed!");
        return false;
    }

    // set connect info
    memset(&sock_info, 0, sizeof(struct sockaddr_in));
    sock_info.sin_family = AF_INET;
    sock_info.sin_addr.s_addr = inet_addr(PIXEL_PROPS_SERVER_IP);
    if (pixel_props_live && !updater_server_address(&sock_info.sin_addr)) { // 2.7 2.7.053
        close(socket_id); // 2.7
        return false; // 2.7
    } // 2.7
    sock_info.sin_port = htons(atoi(PIXEL_PROPS_SERVER_PORT));

    // connect to http server
    http_connect_flag = connect(socket_id, (struct sockaddr *)&sock_info, sizeof(sock_info));
    if (http_connect_flag == -1) {
        ESP_LOGE(TAG, "Connect to server failed! errno=%d", errno);
        close(socket_id);
        return false;
    } else {
        ESP_LOGI(TAG, "Connected to server");
        return true;
    }
    return false;
}

static void __attribute__((noreturn)) task_fatal_error()
{
    ESP_LOGE(TAG, "Exiting task due to fatal error...");
    update_pulse_stop(); // 2.7 2.7.050
    update_leds(0, false); // 2.7 error: only the two purples
    stop_status_timer();
    update_send_to_app("{-ouF");
    printf("Update: FAILED while %s. The program stops here and will not reboot - restart the prop.\n", update_stage);
    fflush(stdout);
    close(socket_id);
    (void)vTaskDelete(NULL);

    esp_restart();
    while (1) {
        ;
    }
}

//static void ota_example_task(void *pvParameter)
void ota_example_task(bool pixel_props_live)
{

	esp_log_level_set(TAG,ESP_LOG_VERBOSE);

    esp_err_t err;
    /* update handle : set by esp_ota_begin(), must be freed via esp_ota_end() */
    esp_ota_handle_t update_handle = 0 ;
    const esp_partition_t *update_partition = NULL;

    ESP_LOGI(TAG, "Starting pixel_props Update...");
    printf( "pixel_props OTA Start Update current free heap: %d, minimum ever free heap: %d\n", xPortGetFreeHeapSize(), xPortGetMinimumEverFreeHeapSize());
    const esp_partition_t *configured = esp_ota_get_boot_partition();
    const esp_partition_t *running = esp_ota_get_running_partition();

    assert(configured == running); /* fresh from reset, should be running from configured boot partition */
    ESP_LOGI(TAG, "Running partition type %d subtype %d (offset 0x%08x)",
             configured->type, configured->subtype, configured->address);

    update_leds(0, false); // 2.7 update starting: every LED off, then only the two purples
    start_status_timer();
    update_send_to_app("{-ouS");
    set_stage("connecting to server");
    if (connect_to_http_server(pixel_props_live)) {
        ESP_LOGI(TAG, "Connected to http server");
    } else {
        ESP_LOGE(TAG, "Connect to http server failed!");
        task_fatal_error();
    }

    set_stage("sending request");
    int res = -1;
    /*send GET request to http server*/
    res = send(socket_id, http_request, strlen(http_request), 0);
    if (res == -1) {
        ESP_LOGE(TAG, "Send GET request to server failed");
        task_fatal_error();
    } else {
        ESP_LOGI(TAG, "Send GET request to server succeeded - %d", res);

    }

    update_partition = esp_ota_get_next_update_partition(NULL);
    ESP_LOGI(TAG, "Writing to partition subtype %d at offset 0x%x",
             update_partition->subtype, update_partition->address);
    assert(update_partition != NULL);

    set_stage("preparing flash");
    err = esp_ota_begin(update_partition, OTA_WITH_SEQUENTIAL_WRITES, &update_handle); // 2.7 was OTA_SIZE_UNKNOWN: erase as it goes, not all at once
    if (err != ESP_OK) {
        ESP_LOGE(TAG, "esp_ota_begin failed, error=%d", err);
        task_fatal_error();
    }
    ESP_LOGI(TAG, "esp_ota_begin succeeded");
    printf( "pixel_props OTA Begin Successful\n");

    set_stage("waiting for server reply");
    bool resp_body_start = false, flag = true;
    /*deal with all receive packet*/
    while (flag) {
        memset(text, 0, TEXT_BUFFSIZE);
        memset(ota_write_data, 0, BUFFSIZE);

        int buff_len = recv(socket_id, text, TEXT_BUFFSIZE, 0);

        if (buff_len < 0) { /*receive error*/
            ESP_LOGE(TAG, "Error: receive data error! errno=%d", errno);
            task_fatal_error();
        } else if (buff_len > 0 && !resp_body_start) { /*deal with response header*/
            show_server_reply(text);
            memcpy(ota_write_data, text, buff_len);
            resp_body_start = read_past_http_header(text, buff_len, update_handle);
            if (resp_body_start) {
                download_start_us = esp_timer_get_time();
                set_stage("downloading");
                show_progress();
                update_leds(update_leds_filled(), true); // 2.7 progress, next green blinks
            }
        } else if (buff_len > 0 && resp_body_start) { /*deal with response body*/
            memcpy(ota_write_data, text, buff_len);
    //        ESP_LOGI(TAG, "here 4");
            err = esp_ota_write( update_handle, (const void *)ota_write_data, buff_len);
            if (err != ESP_OK) {
                ESP_LOGE(TAG, "Error: esp_ota_write failed! err=0x%x", err);
                task_fatal_error();
            }
     //       ESP_LOGI(TAG, "here 5");
            binary_file_length += buff_len;
            show_progress();
            update_leds(update_leds_filled(), true); // 2.7 progress, next green blinks
        } else if (buff_len == 0) {  /*packet over*/
            flag = false;
            update_leds(update_leds_filled(), false); // 2.7 data stopped arriving: no blink
            ESP_LOGI(TAG, "Connection closed, all packets received");
            printf( "pixel_props OTA Successful - new version installed\n");
            close(socket_id);
        } else {
        	printf( "pixel_props OTA Failed - please try again\n");
            ESP_LOGE(TAG, "Unexpected recv result");
        }

    }


    ESP_LOGI(TAG, "Total Write binary data length : %d", binary_file_length);

    set_stage("checking the downloaded file");
    if (esp_ota_end(update_handle) != ESP_OK) {
        ESP_LOGE(TAG, "esp_ota_end failed!");
        task_fatal_error();
    }
    set_stage("file OK, selecting the new version");
    err = esp_ota_set_boot_partition(update_partition);
    if (err != ESP_OK) {
        ESP_LOGE(TAG, "esp_ota_set_boot_partition failed! err=0x%x", err);
        task_fatal_error();
    }
    ESP_LOGI(TAG, "Prepare to restart system!");
    stop_status_timer();
    wait_for_app_reply();
    printf("Update: finished, rebooting...\n");
    fflush(stdout);
    esp_restart();
    return ;
}

void update_hoopfx(bool pixel_props_live)
{
    // Initialize NVS.
    esp_err_t err = nvs_flash_init();
    if (err == ESP_ERR_NVS_NO_FREE_PAGES) {
        // OTA app partition table has a smaller NVS partition size than the non-OTA
        // partition table. This size mismatch may cause NVS initialization to fail.
        // If this happens, we erase NVS partition and initialize NVS again.
        const esp_partition_t* nvs_partition = esp_partition_find_first(
                ESP_PARTITION_TYPE_DATA, ESP_PARTITION_SUBTYPE_DATA_NVS, NULL);
        assert(nvs_partition && "partition table must have an NVS partition");
        ESP_ERROR_CHECK( esp_partition_erase_range(nvs_partition, 0, nvs_partition->size) );
        err = nvs_flash_init();
    }
    ESP_ERROR_CHECK( err );


  //  initialise_wifi();
    //xTaskCreate(&ota_example_task, "ota_example_task", 8192, NULL, 5, NULL);
    ota_example_task(pixel_props_live);
    esp_restart();
}

/* 2.7 If this prop has the updater in its own (factory) slot, hand the update
   over to it: tell the app, then restart into the updater, which downloads
   and installs the firmware itself. Returns false, having changed nothing,
   if there is no updater (the old download is used instead). */
#define UPDATER_PROJECT_NAME "updateoldprop" // 2.7 project() name of the updater
bool update_via_updater(void) // 2.7
{ // 2.7
    const esp_partition_t *updater = esp_partition_find_first( // 2.7
            ESP_PARTITION_TYPE_APP, ESP_PARTITION_SUBTYPE_APP_FACTORY, NULL); // 2.7
    if (updater == NULL) return false; // 2.7 old layout: no updater slot
    esp_app_desc_t desc; // 2.7
    if (esp_ota_get_partition_description(updater, &desc) != ESP_OK) return false; // 2.7 slot empty
    if (strncmp(desc.project_name, UPDATER_PROJECT_NAME, sizeof(desc.project_name)) != 0) return false; // 2.7
    esp_partition_pos_t updater_pos = { updater->address, updater->size }; // 2.7 never restart into a damaged updater
    esp_image_metadata_t updater_meta; // 2.7
    if (esp_image_verify(ESP_IMAGE_VERIFY, &updater_pos, &updater_meta) != ESP_OK) { // 2.7
        printf("Update: the updater in its slot did not check out (damaged)\n"); // 2.7
        return false; // 2.7
    } // 2.7
    if (esp_ota_set_boot_partition(updater) != ESP_OK) { // 2.7
        printf("Update: could not select the updater\n"); // 2.7
        return false; // 2.7
    } // 2.7
    printf("Update: handing over to the updater (version %.32s)\n", desc.version); // 2.7
    fflush(stdout); // 2.7
    update_send_to_app("{-ouS"); // 2.7
    wait_for_app_reply(); // 2.7 sends {-ouD until the app answers ^ok
    printf("Update: restarting into the updater...\n"); // 2.7
    fflush(stdout); // 2.7
    esp_restart(); // 2.7
    return true; // 2.7 (not reached)
} // 2.7
/* 2.7 Updater refresh over Wi-Fi (props without USB access). // 2.7
   Called during an update, after Wi-Fi connects, before the hand-over. Reads the start of the  // 2.7
   server's hoopfx.bin; if it is the updater and differs from the one in the prop's updater slot  // 2.7
   (or the slot is damaged), downloads it into the slot and checks the whole image.  // 2.7
   Safe if the power goes: the running firmware (ota_0) is never touched and stays the boot slot, // 2.7
   so the prop starts its firmware as normal and the next update tries again.  */ // 2.7
#define UPDATER_REFRESH_TIMEOUT_S 15 // 2.7 give up if the server sends nothing for this long
static char refresh_buf[BUFFSIZE + 1]; // 2.7
bool update_has_updater_slot(void) // 2.7 converted prop (updater layout)?
{ // 2.7
    return esp_partition_find_first(ESP_PARTITION_TYPE_APP, ESP_PARTITION_SUBTYPE_APP_FACTORY, NULL) != NULL; // 2.7
} // 2.7
static bool updater_slot_ok(const esp_partition_t *slot, esp_app_desc_t *desc) // 2.7 a complete, checked updater?
{ // 2.7
    if (esp_ota_get_partition_description(slot, desc) != ESP_OK) return false; // 2.7
    if (strncmp(desc->project_name, UPDATER_PROJECT_NAME, sizeof(desc->project_name)) != 0) return false; // 2.7
    esp_partition_pos_t pos = { slot->address, slot->size }; // 2.7
    esp_image_metadata_t meta; // 2.7
    return esp_image_verify(ESP_IMAGE_VERIFY, &pos, &meta) == ESP_OK; // 2.7 checksum and SHA-256
} // 2.7
void update_refresh_updater(void) // 2.7
{ // 2.7
    const esp_partition_t *slot = esp_partition_find_first(ESP_PARTITION_TYPE_APP, ESP_PARTITION_SUBTYPE_APP_FACTORY, NULL); // 2.7
    if (slot == NULL) return; // 2.7 not converted: the old download fetches the updater anyway
    if (slot == esp_ota_get_running_partition() || slot == esp_ota_get_boot_partition()) { // 2.7 never rewrite what runs or boots
        update_log("Updater: running from the updater slot - not replacing it"); // 2.7
        return; // 2.7
    } // 2.7
    esp_app_desc_t local; // 2.7
    bool local_ok = updater_slot_ok(slot, &local); // 2.7
    if (local_ok) update_log("Updater: on this prop: version %.32s", local.version); // 2.7
    else update_log("Updater: the one on this prop is missing or damaged"); // 2.7
    update_log("Updater: checking %s%s", UPDATER_URL, PIXEL_PROPS_FILENAME); // 2.7 2.7.053
    int s = socket(AF_INET, SOCK_STREAM, 0); // 2.7
    if (s < 0) { update_log("Updater: no socket - keeping the current updater"); return; } // 2.7
    struct timeval tv = { UPDATER_REFRESH_TIMEOUT_S, 0 }; // 2.7
    setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv)); // 2.7
    struct sockaddr_in addr; // 2.7
    memset(&addr, 0, sizeof(addr)); // 2.7
    addr.sin_family = AF_INET; // 2.7
    if (!updater_server_address(&addr.sin_addr)) { // 2.7 2.7.053
        update_log("Updater: can't find %s - keeping the current updater", UPDATER_URL); // 2.7
        close(s); return; // 2.7
    } // 2.7
    addr.sin_port = htons(atoi(PIXEL_PROPS_SERVER_PORT)); // 2.7
    if (connect(s, (struct sockaddr *)&addr, sizeof(addr)) != 0) { // 2.7
        update_log("Updater: can't reach the server (errno %d) - keeping the current updater", errno); // 2.7
        close(s); return; // 2.7
    } // 2.7
    char req[160]; // 2.7
    snprintf(req, sizeof(req), "GET %s HTTP/1.1\r\nHost: %s:%s \r\nConnection: close\r\n\r\n", // 2.7
             PIXEL_PROPS_FILENAME, UPDATER_URL, PIXEL_PROPS_SERVER_PORT); // 2.7 2.7.053
    if (send(s, req, strlen(req), 0) < 0) { // 2.7
        update_log("Updater: request failed (errno %d) - keeping the current updater", errno); // 2.7
        close(s); return; // 2.7
    } // 2.7
    // Read the HTTP header. refresh_buf then holds the first body bytes. // 2.7
    int have = 0; // 2.7
    char *body = NULL; // 2.7
    while (body == NULL && have < BUFFSIZE) { // 2.7
        int n = recv(s, refresh_buf + have, BUFFSIZE - have, 0); // 2.7
        if (n <= 0) break; // 2.7
        have += n; // 2.7
        refresh_buf[have] = 0; // 2.7
        char *end = strstr(refresh_buf, "\r\n\r\n"); // 2.7
        if (end) body = end + 4; // 2.7
    } // 2.7
    if (body == NULL) { update_log("Updater: no reply from the server - keeping the current updater"); close(s); return; } // 2.7
    int status = 0, length = 0; // 2.7
    if (strncmp(refresh_buf, "HTTP/", 5) == 0) { const char *sp = strchr(refresh_buf, ' '); if (sp) status = atoi(sp + 1); } // 2.7
    for (const char *line = strchr(refresh_buf, '\n'); line && line < body; line = strchr(line, '\n')) { // 2.7
        ++line; // 2.7
        if (strncasecmp(line, "Content-Length:", 15) == 0) { length = atoi(line + 15); break; } // 2.7
    } // 2.7
    if (status != 200) { update_log("Updater: server says %d - keeping the current updater", status); close(s); return; } // 2.7
    if (length <= 0) { update_log("Updater: server didn't give the size - keeping the current updater"); close(s); return; } // 2.7
    if ((uint32_t)length > slot->size) { // 2.7
        update_log("Updater: server's file is %d KB, too big for the %d KB slot - keeping the current updater", length / 1024, (int)(slot->size / 1024)); // 2.7
        close(s); return; // 2.7
    } // 2.7
    // Make sure we have the image header and app description (first 288 bytes). // 2.7
    int body_len = have - (int)(body - refresh_buf); // 2.7
    memmove(refresh_buf, body, body_len); // 2.7
    const int head_len = sizeof(esp_image_header_t) + sizeof(esp_image_segment_header_t) + sizeof(esp_app_desc_t); // 2.7
    while (body_len < head_len) { // 2.7
        int n = recv(s, refresh_buf + body_len, BUFFSIZE - body_len, 0); // 2.7
        if (n <= 0) break; // 2.7
        body_len += n; // 2.7
    } // 2.7
    if (body_len < head_len) { update_log("Updater: download stopped early - keeping the current updater"); close(s); return; } // 2.7
    esp_app_desc_t server; // 2.7
    memcpy(&server, refresh_buf + sizeof(esp_image_header_t) + sizeof(esp_image_segment_header_t), sizeof(server)); // 2.7
    if ((uint8_t)refresh_buf[0] != ESP_IMAGE_HEADER_MAGIC || server.magic_word != ESP_APP_DESC_MAGIC_WORD || // 2.7
        strncmp(server.project_name, UPDATER_PROJECT_NAME, sizeof(server.project_name)) != 0) { // 2.7
        update_log("Updater: server's %s is not the updater - keeping the current updater", PIXEL_PROPS_FILENAME); // 2.7
        close(s); return; // 2.7
    } // 2.7
    if (local_ok && memcmp(local.app_elf_sha256, server.app_elf_sha256, sizeof(local.app_elf_sha256)) == 0) { // 2.7 same build
        update_log("Updater: up to date (version %.32s)", local.version); // 2.7
        close(s); return; // 2.7
    } // 2.7
    // Replace it. Erase each 4K sector just before writing into it. // 2.7
    update_log("Updater: replacing it with version %.32s from the server (%d KB)", server.version, length / 1024); // 2.7
    update_leds(0, false); // 2.7 purple ends
    int written = 0, erased = 0, last_quarter = 0; // 2.7
    bool ok = true; // 2.7
    while (ok && written < length) { // 2.7
        if (body_len > length - written) body_len = length - written; // 2.7 ignore anything past the file
        while (erased < written + body_len) { // 2.7
            if (esp_partition_erase_range(slot, erased, 4096) != ESP_OK) { ok = false; break; } // 2.7
            erased += 4096; // 2.7
        } // 2.7
        if (!ok) { update_log("Updater: erasing the slot failed"); break; } // 2.7
        if (esp_partition_write(slot, written, refresh_buf, body_len) != ESP_OK) { // 2.7
            update_log("Updater: writing the slot failed"); ok = false; break; // 2.7
        } // 2.7
        written += body_len; // 2.7
        update_leds((int)(written * 5LL / length), true); // 2.7 green progress, next one blinks
        int quarter = (int)(written * 4LL / length); // 2.7
        if (quarter > last_quarter) { last_quarter = quarter; update_log("Updater: %d%% (%d of %d KB)", quarter * 25, written / 1024, length / 1024); } // 2.7
        if (written >= length) break; // 2.7
        body_len = recv(s, refresh_buf, BUFFSIZE, 0); // 2.7 waits up to UPDATER_REFRESH_TIMEOUT_S
        if (body_len <= 0) { // 2.7
            update_log("Updater: download stopped at %d of %d KB (errno %d)", written / 1024, length / 1024, errno); // 2.7
            ok = false; // 2.7
        } // 2.7
    } // 2.7
    close(s); // 2.7
    update_leds(ok ? 5 : 0, false); // 2.7 all green, or purples only on a problem
    esp_app_desc_t fresh; // 2.7
    if (ok && updater_slot_ok(slot, &fresh) && // 2.7
        memcmp(fresh.app_elf_sha256, server.app_elf_sha256, sizeof(fresh.app_elf_sha256)) == 0) { // 2.7
        update_log("Updater: replaced and checked OK (version %.32s)", fresh.version); // 2.7
    } else { // 2.7
        update_log("Updater: the new updater did not check out - firmware not touched, press update again"); // 2.7
    } // 2.7
} // 2.7
