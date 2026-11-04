#include "CPrivateAPIs.h"

#include <dispatch/dispatch.h>
#include <dlfcn.h>

_Static_assert(sizeof(MTTouch) == 96, "MTTouch must match the layout MultitouchSupport writes");

static struct {
    CFArrayRef (*deviceCreateList)(void);
    void (*registerCallback)(MTDeviceRef, MTFrameCallback);
    void (*unregisterCallback)(MTDeviceRef, MTFrameCallback);
    int32_t (*deviceStart)(MTDeviceRef, int32_t);
    int32_t (*deviceStop)(MTDeviceRef);
    bool (*deviceIsBuiltIn)(MTDeviceRef);
    int32_t (*deviceGetSurfaceSize)(MTDeviceRef, int32_t *, int32_t *);
    int32_t (*deviceGetID)(MTDeviceRef, uint64_t *);
    CFTypeRef (*actuatorCreate)(uint64_t);
    int32_t (*actuatorOpen)(CFTypeRef);
    int32_t (*actuatorClose)(CFTypeRef);
    int32_t (*actuatorActuate)(CFTypeRef, int32_t, uint32_t, float, float);
} mt;

bool VPMultitouchLoad(void) {
    static bool loaded;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *framework = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW);
        if (!framework) return;
        mt.deviceCreateList = dlsym(framework, "MTDeviceCreateList");
        mt.registerCallback = dlsym(framework, "MTRegisterContactFrameCallback");
        mt.unregisterCallback = dlsym(framework, "MTUnregisterContactFrameCallback");
        mt.deviceStart = dlsym(framework, "MTDeviceStart");
        mt.deviceStop = dlsym(framework, "MTDeviceStop");
        mt.deviceIsBuiltIn = dlsym(framework, "MTDeviceIsBuiltIn");
        mt.deviceGetSurfaceSize = dlsym(framework, "MTDeviceGetSensorSurfaceDimensions");
        mt.deviceGetID = dlsym(framework, "MTDeviceGetDeviceID");
        mt.actuatorCreate = dlsym(framework, "MTActuatorCreateFromDeviceID");
        mt.actuatorOpen = dlsym(framework, "MTActuatorOpen");
        mt.actuatorClose = dlsym(framework, "MTActuatorClose");
        mt.actuatorActuate = dlsym(framework, "MTActuatorActuate");
        loaded = mt.deviceCreateList && mt.registerCallback && mt.unregisterCallback && mt.deviceStart
            && mt.deviceStop && mt.deviceIsBuiltIn && mt.deviceGetSurfaceSize && mt.deviceGetID
            && mt.actuatorCreate && mt.actuatorOpen && mt.actuatorClose && mt.actuatorActuate;
    });
    return loaded;
}

CFArrayRef VPDeviceCreateList(void) {
    return VPMultitouchLoad() ? mt.deviceCreateList() : NULL;
}

void VPDeviceRegisterCallback(MTDeviceRef device, MTFrameCallback callback) {
    mt.registerCallback(device, callback);
}

void VPDeviceUnregisterCallback(MTDeviceRef device, MTFrameCallback callback) {
    mt.unregisterCallback(device, callback);
}

int32_t VPDeviceStart(MTDeviceRef device) {
    return mt.deviceStart(device, 0);
}

int32_t VPDeviceStop(MTDeviceRef device) {
    return mt.deviceStop(device);
}

bool VPDeviceIsBuiltIn(MTDeviceRef device) {
    return mt.deviceIsBuiltIn(device);
}

void VPDeviceGetSurfaceSize(MTDeviceRef device, int32_t *width, int32_t *height) {
    mt.deviceGetSurfaceSize(device, width, height);
}

uint64_t VPDeviceGetID(MTDeviceRef device) {
    uint64_t identifier = 0;
    mt.deviceGetID(device, &identifier);
    return identifier;
}

CFTypeRef VPActuatorCreate(uint64_t deviceID) {
    return VPMultitouchLoad() ? mt.actuatorCreate(deviceID) : NULL;
}

int32_t VPActuatorOpen(CFTypeRef actuator) {
    return mt.actuatorOpen(actuator);
}

int32_t VPActuatorClose(CFTypeRef actuator) {
    return mt.actuatorClose(actuator);
}

int32_t VPActuatorActuate(CFTypeRef actuator, int32_t waveform, uint32_t flags, float scale, float extraMilliseconds) {
    return mt.actuatorActuate(actuator, waveform, flags, scale, extraMilliseconds);
}

static struct {
    int32_t (*getBrightness)(uint32_t, float *);
    int32_t (*setBrightness)(uint32_t, float);
} ds;

static bool VPDisplayServicesLoad(void) {
    static bool loaded;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *framework = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW);
        if (!framework) return;
        ds.getBrightness = dlsym(framework, "DisplayServicesGetBrightness");
        ds.setBrightness = dlsym(framework, "DisplayServicesSetBrightness");
        loaded = ds.getBrightness && ds.setBrightness;
    });
    return loaded;
}

bool VPDisplayGetBrightness(uint32_t display, float *level) {
    return VPDisplayServicesLoad() && ds.getBrightness(display, level) == 0;
}

bool VPDisplaySetBrightness(uint32_t display, float level) {
    return VPDisplayServicesLoad() && ds.setBrightness(display, level) == 0;
}

bool VPAllowCursorHidingInBackground(void) {
    int32_t (*defaultConnection)(void) = dlsym(RTLD_DEFAULT, "_CGSDefaultConnection");
    int32_t (*setProperty)(int32_t, int32_t, CFStringRef, CFTypeRef) = dlsym(RTLD_DEFAULT, "CGSSetConnectionProperty");
    if (!defaultConnection || !setProperty) return false;
    int32_t connection = defaultConnection();
    return setProperty(connection, connection, CFSTR("SetsCursorInBackground"), kCFBooleanTrue) == 0;
}
