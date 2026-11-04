#pragma once

#include <CoreFoundation/CoreFoundation.h>
#include <stdbool.h>
#include <stdint.h>

CF_ASSUME_NONNULL_BEGIN

// MARK: - MultitouchSupport.framework
//
// Private framework, loaded with dlopen so that a missing symbol on some future
// macOS shows up as "no trackpad found" in the UI instead of a failure to launch.

typedef const void *MTDeviceRef;

typedef CF_ENUM(int32_t, MTStage) {
    MTStageNotTracking,
    MTStageStartInRange,
    MTStageHoverInRange,
    MTStageMakeTouch,
    MTStageTouching,
    MTStageBreakTouch,
    MTStageLingerInRange,
    MTStageOutOfRange,
};

typedef struct { float x, y; } MTPoint;
typedef struct { MTPoint position, velocity; } MTVector;

typedef struct {
    int32_t frame;
    double timestamp;
    int32_t pathIndex;   // Stable for the lifetime of one finger contact.
    MTStage stage;
    int32_t fingerID;
    int32_t handID;
    MTVector normalized; // Position is 0...1 with the origin at the pad's bottom-left.
    float zTotal;
    int32_t reserved0;
    float angle;
    float majorAxis;
    float minorAxis;
    MTVector absolute;
    int32_t reserved1;
    int32_t reserved2;
    float zDensity;
} MTTouch;

typedef int (*MTFrameCallback)(MTDeviceRef device, const MTTouch *_Nullable touches, int32_t count, double timestamp, int32_t frame);

bool VPMultitouchLoad(void);

CFArrayRef _Nullable VPDeviceCreateList(void) CF_RETURNS_RETAINED;
void VPDeviceRegisterCallback(MTDeviceRef device, MTFrameCallback callback);
void VPDeviceUnregisterCallback(MTDeviceRef device, MTFrameCallback callback);
int32_t VPDeviceStart(MTDeviceRef device);
int32_t VPDeviceStop(MTDeviceRef device);
bool VPDeviceIsBuiltIn(MTDeviceRef device);
// Hundredths of a millimetre.
void VPDeviceGetSurfaceSize(MTDeviceRef device, int32_t *width, int32_t *height);
uint64_t VPDeviceGetID(MTDeviceRef device);

// MARK: - Force Touch actuator

CFTypeRef _Nullable VPActuatorCreate(uint64_t deviceID) CF_RETURNS_RETAINED;
int32_t VPActuatorOpen(CFTypeRef actuator);
int32_t VPActuatorClose(CFTypeRef actuator);
// `flags`: bits 0/1/2 pick the Light/Medium/Firm column of the waveform table.
// `scale`: multiplies that column's amplitude and tone, clamped to 2.0.
// `extraMilliseconds`: lengthens the pulse.
int32_t VPActuatorActuate(CFTypeRef actuator, int32_t waveform, uint32_t flags, float scale, float extraMilliseconds);

// MARK: - DisplayServices.framework
//
// Also private and loaded with dlopen. It's the way to set one display's brightness by its ID:
// IODisplaySetFloatParameter doesn't work on Apple silicon, and the brightness keys leave it to the
// system to choose which display they affect.

// `display` is a CGDirectDisplayID.
bool VPDisplayGetBrightness(uint32_t display, float *level);
bool VPDisplaySetBrightness(uint32_t display, float level);

// MARK: - Cursor

// CGDisplayHideCursor only works for the frontmost app unless the WindowServer
// connection has this property set, and a menu bar app is almost never frontmost.
bool VPAllowCursorHidingInBackground(void);

CF_ASSUME_NONNULL_END
