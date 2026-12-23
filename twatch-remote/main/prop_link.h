// Finding a prop, connecting to it and sending it commands. All of it runs in its own task.
#pragma once
#include <stdint.h>
#include "screens.h"

enum Link { L_LIST, L_CONNECTING, L_READY, L_LOST, L_LOCKED, L_FAILED };

void link_begin();
void link_scan();                              // forget the list and look again
bool link_scanning();
int link_props(Prop *copy);                    // copies the list (MAX_PROPS long), returns how many
int link_prop_count();
void link_connect(const Prop &p);
void link_leave();                             // disconnect, back to L_LIST
Link link_state();
int link_bright_top();                         // 7 from prop firmware 2.7.040, 5 before
void link_send(const char *text, uint8_t tag); // up to 3 letters
bool link_playing(Playing &p);                 // copies what is playing. true if it has changed since the last call
bool link_result(uint8_t &tag, bool &ok);      // the prop has taken a command (ok), or it failed
