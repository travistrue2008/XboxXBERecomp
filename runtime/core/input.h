#pragma once
#include <cstdint>

namespace input {

// the console controller's report, analog buttons are 0-255
struct Pad {
    bool connected = false;
    uint16_t buttons = 0;  // dpad up/down/left/right, start, back, left thumb, right thumb
    uint8_t analog[8] = {};  // A B X Y black white left trigger right trigger
    int16_t lx = 0, ly = 0, rx = 0, ry = 0;
};

void Init();  // window thread, before boot
// the controller on that port, then GameInfo::pad
Pad Poll(int port);
void Rumble(int port, uint16_t left, uint16_t right);
#if defined(__APPLE__)
// window thread: a controller plugged in or unplugged (SDL_EVENT_GAMEPAD_ADDED / _REMOVED and its id).
// Apple pumps events on the main thread alone, so the window loop forwards these instead of Poll
// taking them from the queue as it does elsewhere.
void DeviceEvent(uint32_t type, uint32_t which);
#endif

}  // namespace input
