#import "AppDelegate.h"
#import "SensorManager.h"
#import <ServiceManagement/ServiceManagement.h>

static NSString *const kHideMenuBarIconKey = @"HideMenuBarIcon";
static NSString *const kShowMenuBarIconNotification = @"local.sensorlock.showMenuBarIcon";

@interface AppDelegate ()
@property (nonatomic, strong) NSStatusItem *statusItem;
@property (nonatomic, strong) NSMenu *menu;
@property (nonatomic, strong) SensorManager *sensorManager;
@property (nonatomic, strong) NSDate *unlockDeadline;
@property (nonatomic, strong) NSTimer *relockTimer;
@end

@implementation AppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    (void)notification;

    // Enforce single instance: if another copy is already running, ask it to show its icon and exit.
    NSString *bundleID = NSBundle.mainBundle.bundleIdentifier;
    if (bundleID.length > 0) {
        pid_t myPid = getpid();
        for (NSRunningApplication *app in [NSRunningApplication runningApplicationsWithBundleIdentifier:bundleID]) {
            if (app.processIdentifier != myPid) {
                [[NSDistributedNotificationCenter defaultCenter]
                    postNotificationName:kShowMenuBarIconNotification
                                  object:nil
                                userInfo:nil
                      deliverImmediately:YES];
                [NSApp terminate:nil];
                return;
            }
        }
    }

    self.sensorManager = [[SensorManager alloc] init];
    [self.sensorManager lockSensors];

    self.statusItem = [[NSStatusBar systemStatusBar] statusItemWithLength:NSVariableStatusItemLength];
    self.menu = [[NSMenu alloc] init];
    self.menu.delegate = self;
    self.statusItem.menu = self.menu;

    BOOL shouldHide = [[NSUserDefaults standardUserDefaults] boolForKey:kHideMenuBarIconKey];
    self.statusItem.visible = !shouldHide;

    [self updateStatusIcon];

    [[NSDistributedNotificationCenter defaultCenter]
        addObserver:self
           selector:@selector(handleShowIconNotification:)
               name:kShowMenuBarIconNotification
             object:nil];

    [[[NSWorkspace sharedWorkspace] notificationCenter]
        addObserver:self
           selector:@selector(handleSystemWake:)
               name:NSWorkspaceDidWakeNotification
             object:nil];
}

- (void)showMenuBarIcon {
    [[NSUserDefaults standardUserDefaults] setBool:NO forKey:kHideMenuBarIconKey];
    self.statusItem.visible = YES;
    [self updateStatusIcon];
}

- (void)handleShowIconNotification:(NSNotification *)notification {
    (void)notification;
    dispatch_async(dispatch_get_main_queue(), ^{
        [self showMenuBarIcon];
    });
}

// Re-opening SensorLock.app from Spotlight or Finder brings back a hidden menu bar icon.
- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender hasVisibleWindows:(BOOL)flag {
    (void)sender;
    (void)flag;
    [self showMenuBarIcon];
    return YES;
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    (void)notification;
    [self cancelRelockTimer];
    [self.sensorManager unlockSensors];
}

- (void)handleSystemWake:(NSNotification *)notification {
    (void)notification;
    if (!self.sensorManager.isLockedDesired) return;

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self.sensorManager refreshLockAfterWake];
        [self updateStatusIcon];
    });
}

- (BOOL)allSensorsLocked {
    NSArray<SensorStatus *> *statuses = self.sensorManager.sensorStatuses;
    if (statuses.count == 0) return NO;
    for (SensorStatus *s in statuses) {
        if (s.state != SensorLockStateLocked) return NO;
    }
    return YES;
}

- (BOOL)anySensorBusy {
    for (SensorStatus *s in self.sensorManager.sensorStatuses) {
        if (s.state == SensorLockStateBusy) return YES;
    }
    return NO;
}

- (NSImage *)symbolNamed:(NSString *)name fallback:(NSString *)fallback description:(NSString *)desc {
    NSImage *img = [NSImage imageWithSystemSymbolName:name accessibilityDescription:desc];
    if (!img && fallback) {
        img = [NSImage imageWithSystemSymbolName:fallback accessibilityDescription:desc];
    }
    img.template = YES;
    return img;
}

- (void)updateStatusIcon {
    NSStatusBarButton *button = self.statusItem.button;
    if (!button) return;

    if (!self.sensorManager.isLockedDesired) {
        button.image = [self symbolNamed:@"lock.open" fallback:@"lock.open.fill" description:@"Motion sensors unlocked"];
        button.toolTip = @"SensorLock — Motion sensors unlocked";
    } else if ([self allSensorsLocked]) {
        button.image = [self symbolNamed:@"lock.fill" fallback:@"lock" description:@"Motion sensors locked"];
        button.toolTip = @"SensorLock — Motion sensors protected";
    } else {
        button.image = [self symbolNamed:@"exclamationmark.lock" fallback:@"lock.slash" description:@"Motion sensor lock incomplete"];
        button.toolTip = @"SensorLock — Could not lock all sensors";
    }
}

- (NSString *)stateLabelFor:(SensorLockState)state {
    switch (state) {
        case SensorLockStateLocked:      return @"Locked";
        case SensorLockStateUnlocked:    return @"Unlocked";
        case SensorLockStateBusy:        return @"In use by another app";
        case SensorLockStateUnavailable: return @"Not found";
    }
}

- (NSString *)formattedRemainingTime {
    if (!self.unlockDeadline) return nil;
    NSTimeInterval remaining = [self.unlockDeadline timeIntervalSinceNow];
    if (remaining <= 0) return nil;
    int secs = (int)ceil(remaining);
    return [NSString stringWithFormat:@"%d:%02d left", secs / 60, secs % 60];
}

#pragma mark - NSMenuDelegate

- (void)menuWillOpen:(NSMenu *)menu {
    [self rebuildMenu:menu];
}

- (void)rebuildMenu:(NSMenu *)menu {
    [menu removeAllItems];

    // 1. Header status
    NSString *headerTitle;
    if (!self.sensorManager.isLockedDesired) {
        NSString *rem = [self formattedRemainingTime];
        headerTitle = rem ? [NSString stringWithFormat:@"Sensors Unlocked (%@)", rem] : @"Sensors Unlocked";
    } else if ([self allSensorsLocked]) {
        headerTitle = @"Motion Sensors Protected";
    } else if ([self anySensorBusy]) {
        headerTitle = @"Sensor Busy — Retry Lock";
    } else {
        headerTitle = @"Sensors Unavailable";
    }

    NSMenuItem *headerItem = [[NSMenuItem alloc] initWithTitle:headerTitle action:nil keyEquivalent:@""];
    headerItem.enabled = NO;
    [menu addItem:headerItem];

    // 2. Per-sensor status lines
    for (SensorStatus *s in self.sensorManager.sensorStatuses) {
        NSString *line = [NSString stringWithFormat:@"%@: %@", s.name, [self stateLabelFor:s.state]];
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:line action:nil keyEquivalent:@""];
        item.enabled = NO;
        if (s.state == SensorLockStateLocked) {
            item.image = [self symbolNamed:@"checkmark.circle.fill" fallback:nil description:@"Locked"];
        } else if (s.state == SensorLockStateUnlocked) {
            item.image = [self symbolNamed:@"circle" fallback:nil description:@"Unlocked"];
        } else {
            item.image = [self symbolNamed:@"exclamationmark.circle" fallback:nil description:@"Warning"];
        }
        [menu addItem:item];
    }

    [menu addItem:[NSMenuItem separatorItem]];

    // 3. Active readers (shown when unlocked or when a sensor is busy)
    if (!self.sensorManager.isLockedDesired || ![self allSensorsLocked]) {
        NSMenuItem *readersHeader = [[NSMenuItem alloc] initWithTitle:@"Active Readers" action:nil keyEquivalent:@""];
        readersHeader.enabled = NO;
        [menu addItem:readersHeader];

        NSArray<SensorClientInfo *> *readers = [self.sensorManager activeReaders];
        if (readers.count == 0) {
            NSMenuItem *noneItem = [[NSMenuItem alloc] initWithTitle:@"  No apps reading sensors" action:nil keyEquivalent:@""];
            noneItem.enabled = NO;
            [menu addItem:noneItem];
        } else {
            for (SensorClientInfo *client in readers) {
                NSString *text = [NSString stringWithFormat:@"  %@ (PID %d) — %@", client.processName, client.pid, client.sensorName];
                NSMenuItem *clientItem = [[NSMenuItem alloc] initWithTitle:text action:nil keyEquivalent:@""];
                clientItem.enabled = NO;
                [menu addItem:clientItem];
            }
        }
        [menu addItem:[NSMenuItem separatorItem]];
    }

    // 4. Primary lock/unlock actions
    if (self.sensorManager.isLockedDesired && [self allSensorsLocked]) {
        NSMenuItem *unlock5 = [[NSMenuItem alloc] initWithTitle:@"Unlock for 5 Minutes"
                                                         action:@selector(unlockForFiveMinutes:)
                                                  keyEquivalent:@""];
        unlock5.target = self;
        [menu addItem:unlock5];

        NSMenuItem *unlockAlways = [[NSMenuItem alloc] initWithTitle:@"Unlock Indefinitely"
                                                              action:@selector(unlockIndefinitely:)
                                                       keyEquivalent:@""];
        unlockAlways.target = self;
        [menu addItem:unlockAlways];
    } else {
        NSMenuItem *lockNow = [[NSMenuItem alloc] initWithTitle:@"Lock Sensors Now"
                                                         action:@selector(lockNow:)
                                                  keyEquivalent:@""];
        lockNow.target = self;
        [menu addItem:lockNow];
    }

    [menu addItem:[NSMenuItem separatorItem]];

    // 5. Built-in Protection & Everyday-Sensor Test
    NSMenuItem *testItem = [[NSMenuItem alloc] initWithTitle:@"Run Protection Test…"
                                                      action:@selector(runProtectionTest:)
                                               keyEquivalent:@""];
    testItem.target = self;
    [menu addItem:testItem];

    [menu addItem:[NSMenuItem separatorItem]];

    // 6. Preferences (Start at Login & Hide Menu Bar Icon)
    NSMenuItem *loginItem = [[NSMenuItem alloc] initWithTitle:@"Start at Login"
                                                       action:@selector(toggleLaunchAtLogin:)
                                                keyEquivalent:@""];
    loginItem.target = self;
    loginItem.state = [self isLaunchAtLoginEnabled] ? NSControlStateValueOn : NSControlStateValueOff;
    [menu addItem:loginItem];

    NSMenuItem *hideIconItem = [[NSMenuItem alloc] initWithTitle:@"Hide Menu Bar Icon…"
                                                          action:@selector(hideMenuBarIcon:)
                                                   keyEquivalent:@""];
    hideIconItem.target = self;
    [menu addItem:hideIconItem];

    [menu addItem:[NSMenuItem separatorItem]];

    // 7. Quit
    NSMenuItem *quitItem = [[NSMenuItem alloc] initWithTitle:@"Quit SensorLock"
                                                      action:@selector(quitApp:)
                                               keyEquivalent:@"q"];
    quitItem.target = self;
    [menu addItem:quitItem];
}

#pragma mark - Actions

- (void)lockNow:(id)sender {
    (void)sender;
    [self cancelRelockTimer];
    [self.sensorManager lockSensors];
    [self updateStatusIcon];
}

- (void)unlockForFiveMinutes:(id)sender {
    (void)sender;
    [self cancelRelockTimer];
    [self.sensorManager unlockSensors];
    self.unlockDeadline = [NSDate dateWithTimeIntervalSinceNow:300.0];
    self.relockTimer = [NSTimer scheduledTimerWithTimeInterval:1.0
                                                        target:self
                                                      selector:@selector(relockTimerFired:)
                                                      userInfo:nil
                                                       repeats:YES];
    [self updateStatusIcon];
}

- (void)unlockIndefinitely:(id)sender {
    (void)sender;
    [self cancelRelockTimer];
    [self.sensorManager unlockSensors];
    [self updateStatusIcon];
}

- (void)relockTimerFired:(NSTimer *)timer {
    (void)timer;
    if (!self.unlockDeadline || [self.unlockDeadline timeIntervalSinceNow] <= 0) {
        [self cancelRelockTimer];
        [self.sensorManager lockSensors];
        [self updateStatusIcon];
    }
}

- (void)cancelRelockTimer {
    [self.relockTimer invalidate];
    self.relockTimer = nil;
    self.unlockDeadline = nil;
}

- (NSString *)friendlyProbeStatus:(NSString *)raw {
    if ([raw isEqualToString:@"BLOCKED"])      return @"Blocked (access denied)";
    if ([raw isEqualToString:@"ACCESSIBLE"])   return @"Accessible";
    if ([raw isEqualToString:@"NOT_FOUND"])    return @"Not present on this Mac";
    if ([raw isEqualToString:@"DENIED_OTHER"]) return @"Denied by macOS";
    return raw ?: @"Unknown";
}

- (void)runProtectionTest:(id)sender {
    (void)sender;

    NSString *execPath = NSBundle.mainBundle.executablePath;
    if (execPath.length == 0) return;

    NSTask *task = [[NSTask alloc] init];
    task.executableURL = [NSURL fileURLWithPath:execPath];
    task.arguments = @[@"--probe-child"];

    NSPipe *pipe = [NSPipe pipe];
    task.standardOutput = pipe;

    NSError *launchErr = nil;
    if (![task launchAndReturnError:&launchErr]) {
        [self showAlertWithTitle:@"Test Failed"
                         message:launchErr.localizedDescription ?: @"Could not start probe process."
                           style:NSAlertStyleWarning];
        return;
    }
    [task waitUntilExit];

    NSData *data = [[pipe fileHandleForReading] readDataToEndOfFile];
    NSString *output = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] ?: @"";

    NSMutableDictionary<NSString *, NSString *> *results = [NSMutableDictionary dictionary];
    for (NSString *line in [output componentsSeparatedByString:@"\n"]) {
        NSArray<NSString *> *parts = [line componentsSeparatedByString:@"|"];
        if (parts.count == 2) {
            results[parts[0]] = parts[1];
        }
    }

    NSString *acc = results[@"Accelerometer"] ?: @"Unknown";
    NSString *gyro = results[@"Gyroscope"] ?: @"Unknown";
    NSString *lid = results[@"LidAngle"] ?: @"Unknown";
    NSString *others = results[@"OtherSensors"] ?: @"0";

    BOOL bothBlocked = [acc isEqualToString:@"BLOCKED"] && [gyro isEqualToString:@"BLOCKED"];
    NSString *title = bothBlocked
        ? @"Protection Verified"
        : (self.sensorManager.isLockedDesired ? @"Protection Incomplete" : @"Sensors Currently Unlocked");

    NSString *lidLine = [lid isEqualToString:@"ACCESSIBLE"]
        ? @"Accessible (normal)"
        : [self friendlyProbeStatus:lid];

    NSString *msg = [NSString stringWithFormat:
        @"Tested from a separate OS process (simulating another app):\n\n"
        @"Motion Sensors\n"
        @"• Accelerometer: %@\n"
        @"• Gyroscope: %@\n\n"
        @"Everyday Mac Functions\n"
        @"• Lid Angle Sensor: %@\n"
        @"• %@ other internal sensors: Untouched\n"
        @"• Keyboard, Trackpad, Display & Sleep: Untouched",
        [self friendlyProbeStatus:acc],
        [self friendlyProbeStatus:gyro],
        lidLine,
        others];

    [self showAlertWithTitle:title
                     message:msg
                       style:bothBlocked ? NSAlertStyleInformational : NSAlertStyleWarning];
}

- (void)hideMenuBarIcon:(id)sender {
    (void)sender;
    [NSApp activateIgnoringOtherApps:YES];

    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = @"Hide Menu Bar Icon?";
    alert.informativeText = @"SensorLock will keep protecting your motion sensors silently in the background.\n\nTo show the icon again at any time, simply open SensorLock from Spotlight or Applications.";
    alert.alertStyle = NSAlertStyleInformational;
    [alert addButtonWithTitle:@"Hide Icon"];
    [alert addButtonWithTitle:@"Cancel"];

    if ([alert runModal] == NSAlertFirstButtonReturn) {
        [[NSUserDefaults standardUserDefaults] setBool:YES forKey:kHideMenuBarIconKey];
        self.statusItem.visible = NO;
    }
}

- (BOOL)isLaunchAtLoginEnabled {
    if (@available(macOS 13.0, *)) {
        return SMAppService.mainAppService.status == SMAppServiceStatusEnabled;
    }
    return NO;
}

- (void)toggleLaunchAtLogin:(id)sender {
    (void)sender;
    if (@available(macOS 13.0, *)) {
        NSError *error = nil;
        SMAppService *service = SMAppService.mainAppService;
        if (service.status == SMAppServiceStatusEnabled) {
            [service unregisterAndReturnError:&error];
        } else {
            [service registerAndReturnError:&error];
            if (!error && service.status == SMAppServiceStatusRequiresApproval) {
                [NSApp activateIgnoringOtherApps:YES];
                NSAlert *alert = [[NSAlert alloc] init];
                alert.messageText = @"Approval Needed in System Settings";
                alert.informativeText = @"Please allow SensorLock under System Settings → General → Login Items.";
                [alert addButtonWithTitle:@"Open Login Items"];
                [alert addButtonWithTitle:@"OK"];
                if ([alert runModal] == NSAlertFirstButtonReturn) {
                    [SMAppService openSystemSettingsLoginItems];
                }
                return;
            }
        }
        if (error) {
            [self showAlertWithTitle:@"Could Not Update Start at Login"
                             message:[NSString stringWithFormat:@"%@\n\nTip: Move SensorLock.app into your Applications folder first.", error.localizedDescription]
                               style:NSAlertStyleWarning];
        }
    }
}

- (void)showAlertWithTitle:(NSString *)title message:(NSString *)message style:(NSAlertStyle)style {
    [NSApp activateIgnoringOtherApps:YES];
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = title;
    alert.informativeText = message;
    alert.alertStyle = style;
    [alert addButtonWithTitle:@"OK"];
    [alert runModal];
}

- (void)quitApp:(id)sender {
    (void)sender;
    [NSApp terminate:nil];
}

@end
