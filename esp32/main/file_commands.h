#ifndef FILE_COMMANDS_H
#define FILE_COMMANDS_H


#include <Arduino.h>
#include <FS.h>


void deleteFile(fs::FS &fs, const char * path);
void listDir(fs::FS &fs, const char * dirname, uint8_t levels);

extern String patternlist[120];
extern int patterns_on_hoop;




#endif