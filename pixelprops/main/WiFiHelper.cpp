#include <WiFi.h>
#include "WiFiHelper.h"
#include "esp_wifi.h"
#include "pixel_props_ota.h" // 2.7 update_log: Wi-Fi diagnostics to the app

// 2.7 Wi-Fi status in words, for the update diagnostics
static const char *wifi_status_name(int s)                                          // 2.7
{                                                                                   // 2.7
  switch (s) {                                                                      // 2.7
    case WL_IDLE_STATUS:     return "idle";                                         // 2.7
    case WL_NO_SSID_AVAIL:   return "network not found";                            // 2.7
    case WL_SCAN_COMPLETED:  return "scan done";                                    // 2.7
    case WL_CONNECTED:       return "connected";                                    // 2.7
    case WL_CONNECT_FAILED:  return "connect failed (wrong password?)";             // 2.7
    case WL_CONNECTION_LOST: return "connection lost";                              // 2.7
    case WL_DISCONNECTED:    return "not connected yet";                            // 2.7
    default:                 return "Wi-Fi off";                                    // 2.7
  }                                                                                 // 2.7
}                                                                                   // 2.7

WiFiClient clientwifi;

// For log display only. Shows the first and last character and * for the rest.
// Passwords of 1 or 2 characters are shown as * only.
std::string mask_password(const std::string &password)
{
  std::string shown(password.length(), '*');
  if (password.length() > 2)
  {
    shown.front() = password.front();
    shown.back() = password.back();
  }
  return shown;
}

// A "p{password}" message has its password masked. Other messages are unchanged.
std::string mask_message(const std::string &message)
{
  if (message.length() > 1 && message[0] == 'p')
  {
    return "p" + mask_password(message.substr(1));
  }
  return message;
}

void WiFi_setup()
{


  update_busy_blink(); // 2.7 2.7.029 flashing light while connecting
  WiFi.mode(WIFI_OFF);
  update_wait(500); // 2.7 2.7.050 was delay(500): the same wait, with LED 8 pulsing
  update_busy_blink(); // 2.7


  //v1.15
  //String uniqueSSID="pixel_props-"+ String(pixel_propsID);

//  char CC[16] ;
  //uniqueSSID.toCharArray(CC,15);
 // sprintf(CC,"pixel_props-%s%s",awHexManu,awHexID);
//  const char* sid = CC;



  if (hoopSsid[0]!='\0' && hoopSsid[0]!=NULL)
  {
  // const char* ssid     = hoopSsid;
 //   const char* password = hoopPassword;
   //2.8 - add reconnect if we are on hard wired as we dont need the wifi for comms.
    //if (wiredDirectly == 'y' || wiredDirectly == 'o' || wiredDirectly == 'v' )
   // {
    //  wifi_station_set_reconnect_policy(true);
  //    wifi_station_set_auto_connect(true);
    //    esp_wifi_set_auto_connect(true);
   // }
   // else
   // {
  //    wifi_station_set_reconnect_policy(false);
  //    wifi_station_set_auto_connect(false);
    //}
    WiFi.status();
    WiFi.mode(WIFI_MODE_STA);

update_wait(100); // 2.7 2.7.050 was delay(100)
    const char* ssid     = hoopSsid;
    const char* password = hoopPassword;
    WiFi.begin(ssid, password);
//    WiFi.begin(hoopSsid, hoopPassword);

    int timeout=0, attempts=0;

    while (WiFi.status() != WL_CONNECTED) {
      update_wait(500); // 2.7 2.7.050 was delay(500)
      update_busy_blink(); // 2.7 2.7.029
      timeout++;
      attempts++;

        Serial.printf("[%ld] - Wifi connect status : %d\r\n", millis(),WiFi.status());
        Serial.println("connecting to wifi with following params");
        Serial.println(hoopSsid);
        Serial.println(mask_password(hoopPassword).c_str());
        update_log("Wi-Fi: try %d of 30, status %d - %s", timeout, (int)WiFi.status(), wifi_status_name(WiFi.status())); // 2.7
if (attempts>10)
{
      if (WiFi.status() == WL_NO_SSID_AVAIL)
	  {
    	  esp_wifi_set_mode(WIFI_MODE_NULL);
    	   esp_wifi_stop();
    	  // esp_wifi_deinit();
    	  // esp_wifi_init();
    	  delay(100);

		  //WiFi.mode(WIFI_OFF);

		        Serial.println("WL_NO_SSID_AVAIL - rebooting wifi");
		        update_log("Wi-Fi: network \"%s\" not found, restarting Wi-Fi and trying again", hoopSsid); // 2.7


		  WiFi.begin(ssid, password);
	//	  WiFi.begin(hoopSsid, hoopPassword);
attempts=0;
	  }
	  }
      if (timeout==30)
      {
        update_log("Wi-Fi: gave up after 30 tries (15 s), last status %d - %s", (int)WiFi.status(), wifi_status_name(WiFi.status())); // 2.7
        WiFi.mode(WIFI_OFF);
        break;
       }
    }
  }
  else
  {
     WiFi.mode(WIFI_OFF);
  }

  if (WiFi.status() == WL_CONNECTED)
  {
   // webUpload=true;

  }
  else
  {
  //  webUpload=false;
    }




}



