#import "CSThermalManager.h"
#import "CSConfig.h"

@interface CSThermalManager ()
@property (nonatomic, assign, readwrite) NSProcessInfoThermalState currentState;
@property (nonatomic, assign, readwrite) BOOL ecoThrottlingActive;
@property (nonatomic, assign, readwrite) BOOL phoneScreenDimmed;
@property (nonatomic, assign) CGFloat savedBrightness;
@property (nonatomic, assign) BOOL hasSavedBrightness;
@property (nonatomic, assign) BOOL monitoring;
@end

@implementation CSThermalManager

+ (instancetype)sharedManager {
    static CSThermalManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[CSThermalManager alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _currentState = [NSProcessInfo processInfo].thermalState;
        _savedBrightness = 0.5;
    }
    return self;
}

- (void)startMonitoring {
    if (self.monitoring) return;
    self.monitoring = YES;
    self.currentState = [NSProcessInfo processInfo].thermalState;
    [self refreshEcoState];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleThermalChange:)
                                                 name:NSProcessInfoThermalStateDidChangeNotification
                                               object:nil];
}

- (void)stopMonitoring {
    if (!self.monitoring) return;
    self.monitoring = NO;
    [[NSNotificationCenter defaultCenter] removeObserver:self
                                                    name:NSProcessInfoThermalStateDidChangeNotification
                                                  object:nil];
    [self restorePhoneScreenBrightnessIfNeeded];
}

- (void)handleThermalChange:(NSNotification *)note {
    self.currentState = [NSProcessInfo processInfo].thermalState;
    [self refreshEcoState];
    NSString *desc = [self descriptionForState:self.currentState];
    NSLog(@"[CarSplit][Thermal] state=%ld (%@) eco=%d", (long)self.currentState, desc, self.ecoThrottlingActive);

    dispatch_async(dispatch_get_main_queue(), ^{
        if ([self.delegate respondsToSelector:@selector(thermalStateDidChange:statusText:)]) {
            [self.delegate thermalStateDidChange:self.currentState statusText:desc];
        }
    });
}

- (void)refreshEcoState {
    BOOL autoProtect = [CSConfig sharedConfig].autoThermalProtection;
    self.ecoThrottlingActive = autoProtect &&
        (self.currentState == NSProcessInfoThermalStateSerious ||
         self.currentState == NSProcessInfoThermalStateCritical);
}

- (void)applyPhoneScreenDimmingIfEnabled:(BOOL)overlayVisible {
    CSConfig *config = [CSConfig sharedConfig];
    BOOL shouldDim = overlayVisible && (config.dimPhoneScreenWhenActive || self.ecoThrottlingActive);

    dispatch_async(dispatch_get_main_queue(), ^{
        UIScreen *mainScreen = [UIScreen mainScreen];
        if (!mainScreen) return;

        if (shouldDim) {
            if (!self.hasSavedBrightness) {
                self.savedBrightness = mainScreen.brightness;
                self.hasSavedBrightness = YES;
            }
            CGFloat target = self.ecoThrottlingActive ? 0.02 : config.dimmedBrightnessLevel;
            mainScreen.brightness = MIN(mainScreen.brightness, target);
            self.phoneScreenDimmed = YES;
        } else {
            [self restorePhoneScreenBrightnessIfNeeded];
        }
    });
}

- (void)restorePhoneScreenBrightnessIfNeeded {
    if (!self.hasSavedBrightness) return;
    CGFloat target = self.savedBrightness;
    self.hasSavedBrightness = NO;
    self.phoneScreenDimmed = NO;

    dispatch_async(dispatch_get_main_queue(), ^{
        [UIScreen mainScreen].brightness = target;
    });
}

- (BOOL)shouldKeepPaneAwake:(NSUInteger)paneIndex
              activeVisible:(BOOL)activeVisible
              maximizedPane:(NSInteger)maximizedPane {
    if (!activeVisible) return NO;
    if (![CSConfig sharedConfig].keepAppsAwake) return NO;

    // When another pane is maximized, always suspend hidden panes to save CPU/GPU/heat
    if (maximizedPane >= 0 && (NSInteger)paneIndex != maximizedPane) {
        return NO;
    }

    // Under Critical thermal state, keep only the primary pane (or maximized pane) awake
    if ([CSConfig sharedConfig].autoThermalProtection &&
        self.currentState == NSProcessInfoThermalStateCritical &&
        maximizedPane < 0 && paneIndex > 0) {
        return NO;
    }

    return YES;
}

- (UIColor *)indicatorColorForCurrentState {
    switch (self.currentState) {
        case NSProcessInfoThermalStateNominal:  return [UIColor systemGreenColor];
        case NSProcessInfoThermalStateFair:     return [UIColor systemYellowColor];
        case NSProcessInfoThermalStateSerious:  return [UIColor systemOrangeColor];
        case NSProcessInfoThermalStateCritical: return [UIColor systemRedColor];
    }
    return [UIColor systemGreenColor];
}

- (NSString *)shortLabelForCurrentState {
    switch (self.currentState) {
        case NSProcessInfoThermalStateNominal:  return @"Mát";
        case NSProcessInfoThermalStateFair:     return @"Ấm";
        case NSProcessInfoThermalStateSerious:  return @"Nóng";
        case NSProcessInfoThermalStateCritical: return @"Quá nóng";
    }
    return @"Mát";
}

- (NSString *)descriptionForState:(NSProcessInfoThermalState)state {
    switch (state) {
        case NSProcessInfoThermalStateNominal:  return @"Nhiệt độ ổn định";
        case NSProcessInfoThermalStateFair:     return @"Máy hơi ấm — theo dõi tự động";
        case NSProcessInfoThermalStateSerious:  return @"Máy nóng — đã giảm tải các ô ẩn & làm tối màn hình iPhone";
        case NSProcessInfoThermalStateCritical: return @"Quá nhiệt — tạm giữ ô chính để hạ nhiệt nhanh";
    }
    return @"Nhiệt độ ổn định";
}

@end
