#include "hidef.h"
#include "file_commands.h"

char SEQUENCEF[10]= "/sequence";

#define HOOP_DEBUG 1;

void deleteFile(fs::FS &fs, const char * path){
    
    char delete_it[100];
    char delete_file[100];
    delete_file[0]='/';
    delete_file[1]='\0';
    strcpy(delete_it,path);
    #ifdef HOOP_DEBUG
    Serial.printf("Deleting file: %s\r\n", delete_it);
    #endif
    strncat(delete_file,delete_it,sizeof(delete_it));
    #ifdef HOOP_DEBUG
    Serial.printf("Deleting file full path: %s\r\n", delete_file);
    #endif

    
    if(fs.remove(delete_file)){
        #ifdef HOOP_DEBUG
        Serial.println("- file deleted");
        #endif
    } else {
        #ifdef HOOP_DEBUG
        Serial.println("- delete failed");
        #endif
    }
}

void listDir(fs::FS &fs, const char * dirname, uint8_t levels){
    
    patterns_on_hoop=0;
    
    #ifdef HOOP_DEBUG
    Serial.printf("Listing directory: %s\r\n", dirname);
    #endif

    File root = fs.open(dirname);
    if(!root){
        #ifdef HOOP_DEBUG
        Serial.println("- failed to open directory");
        #endif
        return;
    }
    if(!root.isDirectory()){
        #ifdef HOOP_DEBUG
        Serial.println(" - not a directory");
        #endif
        return;
    }

    File file = root.openNextFile();
    while(file){
        if(file.isDirectory()){
            #ifdef HOOP_DEBUG
            Serial.print("  DIR : ");
            Serial.println(file.path());
            #endif
            if(levels){
                listDir(fs, file.path(), levels -1);
            }
        } else {
            #ifdef HOOP_DEBUG
            Serial.print("  FILE: ");
            Serial.print(file.path());


            Serial.print("\tSIZE: ");
            Serial.println(file.size());
            #endif

            if( 
            file.path()[0]==SEQUENCEF[0] &&
               file.path()[1]==SEQUENCEF[1] &&
               file.path()[2]==SEQUENCEF[2] 
)
               {}
               else if (patterns_on_hoop < MAX_PATTERNS) // 2.7 was: else (no limit - could overflow the list)
               {
                  patternlist[patterns_on_hoop]=String(file.path());
            patterns_on_hoop++;  
               }
               
                
                  
            
        }
        file = root.openNextFile();
    }
}


