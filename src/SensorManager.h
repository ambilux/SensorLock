#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, SensorLockState) {
    SensorLockStateUnlocked = 0,
    SensorLockStateLocked,
    SensorLockStateBusy,
    SensorLockStateUnavailable
};

@interface SensorClientInfo : NSObject
@property (nonatomic, copy) NSString *processName;
@property (nonatomic, assign) pid_t pid;
@property (nonatomic, copy) NSString *sensorName;
@end

@interface SensorStatus : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, assign) SensorLockState state;
@end

@interface SensorManager : NSObject

@property (nonatomic, assign, readonly) BOOL isLockedDesired;
@property (nonatomic, strong, readonly) NSArray<SensorStatus *> *sensorStatuses;

- (BOOL)lockSensors;
- (void)unlockSensors;
- (void)refreshLockAfterWake;
- (NSArray<SensorClientInfo *> *)activeReaders;

@end
