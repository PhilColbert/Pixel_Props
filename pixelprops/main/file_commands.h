#ifndef FILE_COMMANDS_H
#define FILE_COMMANDS_H


#include <Arduino.h>
#include <FS.h>


void deleteFile(fs::FS &fs, const char * path);
void listDir(fs::FS &fs, const char * dirname, uint8_t levels);

#define MAX_PATTERNS 120 // 2.7 most patterns the prop keeps (size of patternlist)
extern String patternlist[MAX_PATTERNS]; // 2.7 was [120]
extern int patterns_on_hoop;




#endif