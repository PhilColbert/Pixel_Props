// The watch's own parts: power chip, screen, touch, vibration motor and side button.
#pragma once
#include <stdint.h>
#include "canvas.h"

void hw_begin();                          // everything on, with the screen black
void lcd_flush(Canvas &c);                // sends the changed rows
void lcd_power(bool on);                  // screen and backlight
bool touch_read(int &x, int &y);          // true while a finger is on the screen
void motor_on(bool on);
bool side_button_pressed();               // true once for each short press
int battery_percent();                    // -1 = not known
bool battery_charging();
