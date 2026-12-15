#import "SensorManager.h"
#import <AppKit/AppKit.h>
#import <IOKit/IOKitLib.h>
#import <IOKit/hid/IOHIDDevice.h>
#import <IOKit/hid/IOHIDKeys.h>
#import <unistd.h>

typedef struct {
    const char *name;
    int usagePage;
    int usage;
} TargetSensorSpec;

static const TargetSensorSpec kTargetSensors[] = {
    {"Accelerometer", 0xFF00, 3},
    {"Gyroscope",     0xFF00, 9},
};
static const int kTargetSensorCount = 2;

@implementation SensorClientInfo
@end

@implementation SensorStatus
@end

@interface SensorManager () {
    IOHIDDeviceRef _lockedDevices[2];
    SensorLockState _states[2];
    BOOL _isLockedDesired;
}
@end

@implementation SensorManager

- (instancetype)init {
    self = [super init];
    if (self) {
        for (int i = 0; i < kTargetSensorCount; i++) {
            _lockedDevices[i] = NULL;
            _states[i] = SensorLockStateUnlocked;
        }
        _isLockedDesired = NO;
    }
    return self;
}

- (void)dealloc {
    [self releaseHandles];
}

- (BOOL)isLockedDesired {
    return _isLockedDesired;
}

- (NSArray<SensorStatus *> *)sensorStatuses {
    NSMutableArray<SensorStatus *> *list = [NSMutableArray arrayWithCapacity:kTargetSensorCount];
    for (int i = 0; i < kTargetSensorCount; i++) {
        SensorStatus *s = [[SensorStatus alloc] init];
        s.name = [NSString stringWithUTF8String:kTargetSensors[i].name];
        s.state = _states[i];
        [list addObject:s];
    }
    return list;
}

static int getIntProperty(io_service_t service, CFStringRef key) {
    CFTypeRef ref = IORegistryEntryCreateCFProperty(service, key, kCFAllocatorDefault, 0);
    if (!ref) return -1;
    int val = -1;
    if (CFGetTypeID(ref) == CFNumberGetTypeID()) {
        CFNumberGetValue((CFNumberRef)ref, kCFNumberIntType, &val);
    }
    CFRelease(ref);
    return val;
}

- (void)releaseHandles {
    for (int i = 0; i < kTargetSensorCount; i++) {
        if (_lockedDevices[i] != NULL) {
            IOHIDDeviceClose(_lockedDevices[i], kIOHIDOptionsTypeNone);
            CFRelease(_lockedDevices[i]);
            _lockedDevices[i] = NULL;
        }
    }
}

- (BOOL)lockSensors {
    _isLockedDesired = YES;
    [self releaseHandles];

    for (int i = 0; i < kTargetSensorCount; i++) {
        _states[i] = SensorLockStateUnavailable;
    }

    CFMutableDictionaryRef matching = IOServiceMatching("AppleSPUHIDDevice");
    if (!matching) return NO;

    io_iterator_t iter = 0;
    kern_return_t kr = IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iter);
    if (kr != KERN_SUCCESS) return NO;

    io_service_t service;
    while ((service = IOIteratorNext(iter)) != 0) {
        int up = getIntProperty(service, CFSTR("PrimaryUsagePage"));
        int u = getIntProperty(service, CFSTR("PrimaryUsage"));

        for (int i = 0; i < kTargetSensorCount; i++) {
            if (up == kTargetSensors[i].usagePage && u == kTargetSensors[i].usage && _lockedDevices[i] == NULL) {
                IOHIDDeviceRef dev = IOHIDDeviceCreate(kCFAllocatorDefault, service);
                if (!dev) {
                    _states[i] = SensorLockStateUnavailable;
                    continue;
                }
                IOReturn r = IOHIDDeviceOpen(dev, kIOHIDOptionsTypeSeizeDevice);
                if (r == kIOReturnSuccess) {
                    _lockedDevices[i] = dev;
                    _states[i] = SensorLockStateLocked;
                } else {
                    CFRelease(dev);
                    _states[i] = (r == kIOReturnExclusiveAccess) ? SensorLockStateBusy : SensorLockStateUnavailable;
                }
            }
        }
        IOObjectRelease(service);
    }
    IOObjectRelease(iter);

    BOOL allLocked = YES;
    for (int i = 0; i < kTargetSensorCount; i++) {
        if (_states[i] != SensorLockStateLocked) {
            allLocked = NO;
        }
    }
    return allLocked;
}

- (void)unlockSensors {
    _isLockedDesired = NO;
    [self releaseHandles];

    // Check which target sensors exist so the UI shows Unlocked vs Unavailable accurately.
    for (int i = 0; i < kTargetSensorCount; i++) {
        _states[i] = SensorLockStateUnavailable;
    }

    CFMutableDictionaryRef matching = IOServiceMatching("AppleSPUHIDDevice");
    if (!matching) return;

    io_iterator_t iter = 0;
    if (IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iter) != KERN_SUCCESS) return;

    io_service_t service;
    while ((service = IOIteratorNext(iter)) != 0) {
        int up = getIntProperty(service, CFSTR("PrimaryUsagePage"));
        int u = getIntProperty(service, CFSTR("PrimaryUsage"));
        for (int i = 0; i < kTargetSensorCount; i++) {
            if (up == kTargetSensors[i].usagePage && u == kTargetSensors[i].usage) {
                _states[i] = SensorLockStateUnlocked;
            }
        }
        IOObjectRelease(service);
    }
    IOObjectRelease(iter);
}

- (void)refreshLockAfterWake {
    if (_isLockedDesired) {
        [self lockSensors];
    }
}

- (NSArray<SensorClientInfo *> *)activeReaders {
    NSMutableArray<SensorClientInfo *> *clients = [NSMutableArray array];
    pid_t myPid = getpid();

    CFMutableDictionaryRef matching = IOServiceMatching("AppleSPUHIDDevice");
    if (!matching) return clients;

    io_iterator_t iter = 0;
    if (IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iter) != KERN_SUCCESS) return clients;

    io_service_t service;
    while ((service = IOIteratorNext(iter)) != 0) {
        int up = getIntProperty(service, CFSTR("PrimaryUsagePage"));
        int u = getIntProperty(service, CFSTR("PrimaryUsage"));
        NSString *sensorName = nil;
        for (int i = 0; i < kTargetSensorCount; i++) {
            if (up == kTargetSensors[i].usagePage && u == kTargetSensors[i].usage) {
                sensorName = [NSString stringWithUTF8String:kTargetSensors[i].name];
                break;
            }
        }

        if (sensorName != nil) {
            io_iterator_t childIter = 0;
            if (IORegistryEntryGetChildIterator(service, kIOServicePlane, &childIter) == KERN_SUCCESS) {
                io_registry_entry_t child;
                while ((child = IOIteratorNext(childIter)) != 0) {
                    CFTypeRef creatorRef = IORegistryEntryCreateCFProperty(child, CFSTR("IOUserClientCreator"), kCFAllocatorDefault, 0);
                    if (creatorRef && CFGetTypeID(creatorRef) == CFStringGetTypeID()) {
                        NSString *creator = (__bridge NSString *)creatorRef;
                        // Format is typically "pid 1234, processname"
                        pid_t pid = 0;
                        NSString *name = creator;
                        if ([creator hasPrefix:@"pid "]) {
                            NSScanner *scanner = [NSScanner scannerWithString:creator];
                            [scanner scanString:@"pid " intoString:nil];
                            int parsedPid = 0;
                            if ([scanner scanInt:&parsedPid]) {
                                pid = (pid_t)parsedPid;
                            }
                            NSRange commaRange = [creator rangeOfString:@", "];
                            if (commaRange.location != NSNotFound) {
                                name = [creator substringFromIndex:commaRange.location + 2];
                            }
                        }

                        if (pid != myPid) {
                            if (pid > 0) {
                                NSRunningApplication *app = [NSRunningApplication runningApplicationWithProcessIdentifier:pid];
                                if (app.localizedName.length > 0) {
                                    name = app.localizedName;
                                }
                            }
                            SensorClientInfo *info = [[SensorClientInfo alloc] init];
                            info.processName = name;
                            info.pid = pid;
                            info.sensorName = sensorName;
                            [clients addObject:info];
                        }
                    }
                    if (creatorRef) CFRelease(creatorRef);
                    IOObjectRelease(child);
                }
                IOObjectRelease(childIter);
            }
        }
        IOObjectRelease(service);
    }
    IOObjectRelease(iter);

    return clients;
}

@end
