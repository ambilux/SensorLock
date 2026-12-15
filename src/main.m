#import <Cocoa/Cocoa.h>
#import <IOKit/IOKitLib.h>
#import <IOKit/hid/IOHIDDevice.h>
#import <IOKit/hid/IOHIDKeys.h>
#import <stdio.h>
#import <string.h>
#import "AppDelegate.h"

static int getIntProp(io_service_t service, CFStringRef key) {
    CFTypeRef ref = IORegistryEntryCreateCFProperty(service, key, kCFAllocatorDefault, 0);
    if (!ref) return -1;
    int val = -1;
    if (CFGetTypeID(ref) == CFNumberGetTypeID()) {
        CFNumberGetValue((CFNumberRef)ref, kCFNumberIntType, &val);
    }
    CFRelease(ref);
    return val;
}

// Runs as an independent process (simulating a third-party app) to verify
// whether motion sensors are blocked while everyday sensors stay accessible.
static int runExternalProbe(void) {
    CFMutableDictionaryRef matching = IOServiceMatching("AppleSPUHIDDevice");
    io_iterator_t iter = 0;
    if (IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iter) != KERN_SUCCESS) {
        printf("ERROR|IOServiceGetMatchingServices failed\n");
        return 1;
    }

    struct {
        const char *key;
        int usagePage;
        int usage;
        int found;
        const char *result;
    } checks[] = {
        {"Accelerometer", 0xFF00, 3,   0, "NOT_FOUND"},
        {"Gyroscope",     0xFF00, 9,   0, "NOT_FOUND"},
        {"LidAngle",      0x20,   138, 0, "NOT_FOUND"},
    };
    int otherCount = 0;

    io_service_t service;
    while ((service = IOIteratorNext(iter)) != 0) {
        int up = getIntProp(service, CFSTR("PrimaryUsagePage"));
        int u = getIntProp(service, CFSTR("PrimaryUsage"));
        int matched = 0;

        for (int i = 0; i < 3; i++) {
            if (up == checks[i].usagePage && u == checks[i].usage && !checks[i].found) {
                matched = 1;
                checks[i].found = 1;
                IOHIDDeviceRef dev = IOHIDDeviceCreate(kCFAllocatorDefault, service);
                if (!dev) {
                    checks[i].result = "UNAVAILABLE";
                } else {
                    IOReturn r = IOHIDDeviceOpen(dev, kIOHIDOptionsTypeNone);
                    if (r == kIOReturnSuccess) {
                        checks[i].result = "ACCESSIBLE";
                        IOHIDDeviceClose(dev, kIOHIDOptionsTypeNone);
                    } else if (r == kIOReturnExclusiveAccess) {
                        checks[i].result = "BLOCKED";
                    } else {
                        checks[i].result = "DENIED_OTHER";
                    }
                    CFRelease(dev);
                }
            }
        }
        if (!matched) {
            otherCount++;
        }
        IOObjectRelease(service);
    }
    IOObjectRelease(iter);

    for (int i = 0; i < 3; i++) {
        printf("%s|%s\n", checks[i].key, checks[i].result);
    }
    printf("OtherSensors|%d\n", otherCount);
    fflush(stdout);
    return 0;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc > 1 && strcmp(argv[1], "--probe-child") == 0) {
            return runExternalProbe();
        }

        NSApplication *app = [NSApplication sharedApplication];
        AppDelegate *delegate = [[AppDelegate alloc] init];
        app.delegate = delegate;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        [app run];
    }
    return 0;
}
