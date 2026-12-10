#ifndef WIFIHELPER_H
#define WIFIHELPER_H

#include "hidef.h"
#include <string>
//#include "timeFunctions.h"


void WiFi_setup(void);

// For log display only: hide a password, keeping the first and last character.
std::string mask_password(const std::string &password);
std::string mask_message(const std::string &message);

//#include <DNSServer.h>
//extern DNSServer dnsServer;

extern bool webUpload;
extern char hoopSsid[32];
extern char hoopPassword[32];


#endif /* WIFIHELPER_H */

