#import "../src/SensorManager.h"
#import <IOKit/IOKitLib.h>
#import <IOKit/hid/IOHIDDevice.h>
#import <IOKit/hid/IOHIDKeys.h>
#import <stdio.h>
#import <string.h>
#import <sys/wait.h>
#import <unistd.h>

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

static int runChildProbe(int holdMs) {
    CFMutableDictionaryRef matching = IOServiceMatching("AppleSPUHIDDevice");
    io_iterator_t iter = 0;
    if (IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iter) != KERN_SUCCESS) return 2;

    IOHIDDeviceRef opened[2] = {NULL, NULL};
    int openedCount = 0;
    int blockedCount = 0;

    io_service_t service;
    while ((service = IOIteratorNext(iter)) != 0) {
        int up = getIntProp(service, CFSTR("PrimaryUsagePage"));
        int u = getIntProp(service, CFSTR("PrimaryUsage"));
        if (up == 0xFF00 && (u == 3 || u == 9)) {
            IOHIDDeviceRef dev = IOHIDDeviceCreate(kCFAllocatorDefault, service);
            if (dev) {
                IOReturn r = IOHIDDeviceOpen(dev, kIOHIDOptionsTypeNone);
                if (r == kIOReturnSuccess) {
                    if (openedCount < 2) opened[openedCount++] = dev;
                } else {
                    if (r == kIOReturnExclusiveAccess) blockedCount++;
                    CFRelease(dev);
                }
            }
        }
        IOObjectRelease(service);
    }
    IOObjectRelease(iter);

    if (holdMs > 0 && openedCount > 0) {
        usleep((useconds_t)holdMs * 1000);
    }
    for (int i = 0; i < openedCount; i++) {
        IOHIDDeviceClose(opened[i], kIOHIDOptionsTypeNone);
        CFRelease(opened[i]);
    }

    // Encode result: 10 = both blocked, 20 = both opened, anything else = unexpected
    if (blockedCount == 2 && openedCount == 0) return 10;
    if (openedCount == 2 && blockedCount == 0) return 20;
    printf("  [child] unexpected: opened=%d blocked=%d\n", openedCount, blockedCount);
    return 1;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc > 1 && strcmp(argv[1], "child-blocked") == 0) {
            return runChildProbe(0);
        }
        if (argc > 1 && strcmp(argv[1], "child-hold") == 0) {
            return runChildProbe(600);
        }

        SensorManager *mgr = [[SensorManager alloc] init];

        // 1. Lock sensors
        BOOL locked = [mgr lockSensors];
        printf("1. lockSensors -> %s\n", locked ? "PASS (all locked)" : "FAIL");
        if (!locked) return 1;

        // 2. Verify another process is blocked
        pid_t p1 = fork();
        if (p1 == 0) {
            execl(argv[0], argv[0], "child-blocked", (char *)NULL);
            _exit(127);
        }
        int st1 = 0;
        waitpid(p1, &st1, 0);
        int code1 = WIFEXITED(st1) ? WEXITSTATUS(st1) : -1;
        printf("2. Other app while locked -> %s (code=%d)\n", code1 == 10 ? "PASS (both blocked with ExclusiveAccess)" : "FAIL", code1);
        if (code1 != 10) return 1;

        // 3. Unlock and verify another process can read AND activeReaders detects it
        [mgr unlockSensors];
        pid_t p2 = fork();
        if (p2 == 0) {
            execl(argv[0], argv[0], "child-hold", (char *)NULL);
            _exit(127);
        }
        usleep(250 * 1000);
        NSArray<SensorClientInfo *> *readers = [mgr activeReaders];
        BOOL detected = NO;
        for (SensorClientInfo *c in readers) {
            if (c.pid == p2) detected = YES;
        }
        int st2 = 0;
        waitpid(p2, &st2, 0);
        int code2 = WIFEXITED(st2) ? WEXITSTATUS(st2) : -1;
        printf("3. Other app while unlocked -> %s (code=%d)\n", code2 == 20 ? "PASS (both opened)" : "FAIL", code2);
        printf("4. Live reader detection -> %s (found %lu client entries)\n", detected ? "PASS" : "FAIL", (unsigned long)readers.count);
        if (code2 != 20 || !detected) return 1;

        // 5. Re-lock cleanly
        BOOL relocked = [mgr lockSensors];
        printf("5. Re-lock sensors -> %s\n", relocked ? "PASS" : "FAIL");
        [mgr unlockSensors];
        return relocked ? 0 : 1;
    }
}
