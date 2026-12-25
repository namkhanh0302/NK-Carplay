#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <notify.h>
#import "CSPaths.h"
#import "CSConfig.h"
#import "CSPrivateHeaders.h"
#import "CSSceneHostManager.h"
#import "CSAudioFocusManager.h"
#import "CSThermalManager.h"
#import "CSVoiceCommandManager.h"
#import "CSContainerViewController.h"

@interface CSOvManager : NSObject
@property (nonatomic, strong, nullable) UIWindow *overlayWindow;
@property (nonatomic, strong, nullable) UIWindow *floatingToggleWindow;
@property (nonatomic, strong, nullable) CSContainerViewController *containerVC;
@property (nonatomic, assign) BOOL overlayVisible;
@property (nonatomic, strong, nullable) UIScreen *carScreen;
@property (nonatomic, assign) BOOL isCarPlayAppProcess;
+ (instancetype)sharedInstance;
- (void)attachToCarScreenIfNeeded:(UIScreen *)screen;
- (void)detachCarScreen:(UIScreen *)screen;
- (void)toggleOverlay;
- (void)showOverlay;
- (void)hideOverlay;
- (void)handlePreferencesChanged;
- (void)handleExternalCommandNotification;
@end

@implementation CSOvManager

+ (instancetype)sharedInstance {
    static CSOvManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[CSOvManager alloc] init];
    });
    return instance;
}

- (void)writeDiagnosticStatus:(NSDictionary *)extra {
    NSMutableDictionary *status = [[NSDictionary dictionaryWithContentsOfFile:CSStatusFilePath()] mutableCopy] ?: [NSMutableDictionary dictionary];
    status[@"scheme"] = CS_SCHEME_NAME;
    status[@"process"] = [NSBundle mainBundle].bundleIdentifier ?: @"unknown";
    status[@"overlayVisible"] = @(self.overlayVisible);
    status[@"hasCarScreen"] = @(self.carScreen != nil);
    if (extra) {
        [status addEntriesFromDictionary:extra];
    }
    NSString *path = CSStatusFilePath();
    NSString *dir = [path stringByDeletingLastPathComponent];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    [status writeToFile:path atomically:YES];
}

- (BOOL)isCarPlayScreen:(UIScreen *)screen {
    if (!screen || screen == [UIScreen mainScreen]) return NO;
    SEL cfgSel = NSSelectorFromString(@"displayConfiguration");
    if ([screen respondsToSelector:cfgSel]) {
        FBSDisplayConfiguration *cfg = ((FBSDisplayConfiguration *(*)(id, SEL))[screen methodForSelector:cfgSel])(screen, cfgSel);
        if (cfg && [cfg respondsToSelector:@selector(identity)]) {
            FBSDisplayIdentity *identity = cfg.identity;
            if ([identity respondsToSelector:@selector(isCarDisplay)] && identity.isCarDisplay) {
                return YES;
            }
            if ([identity respondsToSelector:@selector(isExternal)] && identity.isExternal) {
                return YES;
            }
        }
    }
    CGRect bounds = screen.bounds;
    return (CGRectGetWidth(bounds) > 300.0 && CGRectGetHeight(bounds) > 200.0);
}

- (void)attachToCarScreenIfNeeded:(UIScreen *)screen {
    if (![CSConfig sharedConfig].enabled) return;
    if (![self isCarPlayScreen:screen]) return;
    if (self.carScreen == screen && self.floatingToggleWindow) return;

    self.carScreen = screen;

    dispatch_async(dispatch_get_main_queue(), ^{
        if (!self.isCarPlayAppProcess) {
            [[CSThermalManager sharedManager] startMonitoring];
        }
        [self buildWindowsForScreen:screen];
        if (!self.isCarPlayAppProcess && [CSConfig sharedConfig].autoOpenOnCarPlayConnect) {
            [self showOverlay];
        }
    });
}

- (nullable UIWindowScene *)findWindowSceneForScreen:(UIScreen *)screen {
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            UIWindowScene *ws = (UIWindowScene *)scene;
            if (ws.screen == screen) {
                return ws;
            }
        }
    }
    return nil;
}

- (UIWindow *)makeWindowForScreen:(UIScreen *)screen frame:(CGRect)frame {
    UIWindowScene *ws = [self findWindowSceneForScreen:screen];
    if (ws) {
        UIWindow *win = [[UIWindow alloc] initWithWindowScene:ws];
        win.frame = frame;
        return win;
    }

    if (!self.isCarPlayAppProcess) {
        FBSDisplayConfiguration *cfg = [[CSSceneHostManager sharedManager] findCarPlayDisplayConfiguration];
        Class rootWinClass = NSClassFromString(@"UIRootSceneWindow");
        if (cfg && rootWinClass && [rootWinClass instancesRespondToSelector:@selector(initWithDisplayConfiguration:)]) {
            UIWindow *win = [[rootWinClass alloc] initWithDisplayConfiguration:cfg];
            if (win) {
                win.frame = frame;
                return win;
            }
        }
    }

    UIWindow *win = [[UIWindow alloc] initWithFrame:frame];
    win.screen = screen;
    return win;
}

- (void)buildWindowsForScreen:(UIScreen *)screen {
    [self teardownWindows];

    if (!self.isCarPlayAppProcess) {
        self.overlayWindow = [self makeWindowForScreen:screen frame:screen.bounds];
        self.overlayWindow.windowLevel = UIWindowLevelAlert + 10.0;
        self.overlayWindow.backgroundColor = [UIColor blackColor];
        if ([self.overlayWindow respondsToSelector:@selector(_setSecure:)]) {
            [self.overlayWindow _setSecure:YES];
        }

        self.containerVC = [[CSContainerViewController alloc] init];
        __weak typeof(self) weakSelf = self;
        self.containerVC.onRequestHide = ^{
            [weakSelf hideOverlay];
        };
        self.containerVC.onRequestShow = ^{
            [weakSelf showOverlay];
        };
        self.overlayWindow.rootViewController = self.containerVC;
        self.overlayWindow.hidden = YES;
    }

    CGFloat pillW = 68.0;
    CGFloat pillH = 34.0;
    CGRect pillFrame = CGRectMake(CGRectGetWidth(screen.bounds) - pillW - 12.0, 10.0, pillW, pillH);
    self.floatingToggleWindow = [self makeWindowForScreen:screen frame:pillFrame];
    self.floatingToggleWindow.windowLevel = UIWindowLevelAlert + 50.0;
    self.floatingToggleWindow.backgroundColor = [UIColor clearColor];

    UIViewController *pillVC = [[UIViewController alloc] init];
    pillVC.view.backgroundColor = [UIColor clearColor];

    UIButton *pillBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    pillBtn.frame = pillVC.view.bounds;
    pillBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [pillBtn setTitle:@"Split" forState:UIControlStateNormal];
    [pillBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    pillBtn.backgroundColor = [UIColor colorWithRed:0.12 green:0.49 blue:0.98 alpha:0.92];
    pillBtn.layer.cornerRadius = 17.0;
    pillBtn.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightBold];
    pillBtn.layer.borderWidth = 1.0;
    pillBtn.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.45].CGColor;
    [pillBtn addTarget:self action:@selector(handlePillTap) forControlEvents:UIControlEventTouchUpInside];

    UIPanGestureRecognizer *drag = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePillDrag:)];
    [pillBtn addGestureRecognizer:drag];

    UILongPressGestureRecognizer *longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handlePillLongPress:)];
    longPress.minimumPressDuration = 0.45;
    [pillBtn addGestureRecognizer:longPress];

    [pillVC.view addSubview:pillBtn];
    self.floatingToggleWindow.rootViewController = pillVC;
    self.floatingToggleWindow.hidden = NO;

    [self writeDiagnosticStatus:@{
        @"attached": @YES,
        @"screenBounds": NSStringFromCGRect(screen.bounds),
    }];
    NSLog(@"[CarSplit] Attached (%@ / %@) to CarPlay screen: %@",
          CS_SCHEME_NAME,
          self.isCarPlayAppProcess ? @"CarPlayApp" : @"SpringBoard",
          NSStringFromCGRect(screen.bounds));
}

- (void)handlePillTap {
    if (self.isCarPlayAppProcess) {
        // Launch CarSplit.app on CarPlay when tapped from CarPlayApp
        Class wsClass = NSClassFromString(@"LSApplicationWorkspace");
        if (wsClass && [wsClass respondsToSelector:@selector(defaultWorkspace)]) {
            LSApplicationWorkspace *ws = [wsClass defaultWorkspace];
            if ([ws respondsToSelector:@selector(openApplicationWithBundleID:)]) {
                [ws openApplicationWithBundleID:@"com.carsplit.app"];
                return;
            }
        }
        notify_post([kCSOpenOverlayNotification UTF8String]);
        return;
    }
    [self toggleOverlay];
}

- (void)handlePillDrag:(UIPanGestureRecognizer *)pan {
    if (!self.floatingToggleWindow || !self.carScreen) return;
    CGPoint delta = [pan translationInView:self.floatingToggleWindow];
    CGRect frame = self.floatingToggleWindow.frame;
    CGRect bounds = self.carScreen.bounds;

    frame.origin.x = MIN(MAX(frame.origin.x + delta.x, 4.0), CGRectGetWidth(bounds) - CGRectGetWidth(frame) - 4.0);
    frame.origin.y = MIN(MAX(frame.origin.y + delta.y, 4.0), CGRectGetHeight(bounds) - CGRectGetHeight(frame) - 4.0);
    self.floatingToggleWindow.frame = frame;
    [pan setTranslation:CGPointZero inView:self.floatingToggleWindow];
}

- (void)handlePillLongPress:(UILongPressGestureRecognizer *)lp {
    if (lp.state != UIGestureRecognizerStateBegan) return;
    if (self.isCarPlayAppProcess) {
        [self handlePillTap];
        return;
    }
    if (!self.overlayVisible) {
        [self showOverlay];
    }
    [[CSVoiceCommandManager sharedManager] toggleListening];
}

- (void)detachCarScreen:(UIScreen *)screen {
    if (screen && self.carScreen != screen) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!self.isCarPlayAppProcess) {
            [[CSThermalManager sharedManager] stopMonitoring];
        }
        [self teardownWindows];
        self.carScreen = nil;
    });
}

- (void)teardownWindows {
    if (!self.isCarPlayAppProcess) {
        [[CSThermalManager sharedManager] restorePhoneScreenBrightnessIfNeeded];
    }
    if (self.containerVC) {
        [self.containerVC shutdownScenes];
        self.containerVC = nil;
    }
    if (self.overlayWindow) {
        self.overlayWindow.hidden = YES;
        self.overlayWindow = nil;
    }
    if (self.floatingToggleWindow) {
        self.floatingToggleWindow.hidden = YES;
        self.floatingToggleWindow = nil;
    }
    self.overlayVisible = NO;
}

- (void)toggleOverlay {
    if (self.isCarPlayAppProcess) return;
    if (self.overlayVisible) {
        [self hideOverlay];
    } else {
        [self showOverlay];
    }
}

- (void)showOverlay {
    if (self.isCarPlayAppProcess) return;
    if (!self.overlayWindow && self.carScreen) {
        [self buildWindowsForScreen:self.carScreen];
    }
    if (!self.overlayWindow) return;

    self.overlayWindow.hidden = NO;
    [self.overlayWindow makeKeyAndVisible];
    self.overlayVisible = YES;
    [[CSAudioFocusManager sharedManager] applySpringBoardSessionPolicy];
    [[CSThermalManager sharedManager] applyPhoneScreenDimmingIfEnabled:YES];
    [self.containerVC applyConfigurationAndReloadScenes:YES];
    [self writeDiagnosticStatus:@{@"lastAction": @"showOverlay"}];
}

- (void)hideOverlay {
    if (!self.overlayWindow) return;
    [[CSVoiceCommandManager sharedManager] stopListening];
    [[CSThermalManager sharedManager] restorePhoneScreenBrightnessIfNeeded];
    self.overlayWindow.hidden = YES;
    self.overlayVisible = NO;
    [self writeDiagnosticStatus:@{@"lastAction": @"hideOverlay"}];
}

- (void)handlePreferencesChanged {
    [[CSConfig sharedConfig] reload];
    if (self.isCarPlayAppProcess) return;
    [[CSAudioFocusManager sharedManager] applySpringBoardSessionPolicy];
    dispatch_async(dispatch_get_main_queue(), ^{
        if (![CSConfig sharedConfig].enabled) {
            [self teardownWindows];
            return;
        }
        [[CSThermalManager sharedManager] applyPhoneScreenDimmingIfEnabled:self.overlayVisible];
        if (self.overlayVisible && self.containerVC) {
            [self.containerVC applyConfigurationAndReloadScenes:YES];
        }
    });
}

- (void)handleExternalCommandNotification {
    if (self.isCarPlayAppProcess) return;
    NSDictionary *dict = [NSDictionary dictionaryWithContentsOfFile:CSCommandFilePath()];
    if (![dict isKindOfClass:[NSDictionary class]]) return;

    NSString *action = [dict[@"action"] isKindOfClass:[NSString class]] ? dict[@"action"] : @"";
    if ([action isEqualToString:@"hostpane"] || [action isEqualToString:@"hostPane"]) {
        NSUInteger pane = [dict[@"pane"] unsignedIntegerValue];
        NSString *bundle = [dict[@"bundle"] isKindOfClass:[NSString class]] ? dict[@"bundle"] : @"";
        CGSize sz = CGSizeMake([dict[@"width"] doubleValue], [dict[@"height"] doubleValue]);
        dispatch_async(dispatch_get_main_queue(), ^{
            [[CSSceneHostManager sharedManager] serverHandleHostBundleID:bundle forPaneIndex:pane size:sz];
        });
        return;
    }
    if ([action isEqualToString:@"resizepane"] || [action isEqualToString:@"resizePane"]) {
        NSUInteger pane = [dict[@"pane"] unsignedIntegerValue];
        CGSize sz = CGSizeMake([dict[@"width"] doubleValue], [dict[@"height"] doubleValue]);
        dispatch_async(dispatch_get_main_queue(), ^{
            [[CSSceneHostManager sharedManager] serverHandleResizePaneIndex:pane size:sz];
        });
        return;
    }
    if ([action isEqualToString:@"closepane"] || [action isEqualToString:@"closePane"]) {
        NSUInteger pane = [dict[@"pane"] unsignedIntegerValue];
        dispatch_async(dispatch_get_main_queue(), ^{
            [[CSSceneHostManager sharedManager] serverHandleClosePaneIndex:pane];
        });
        return;
    }

    dispatch_async(dispatch_get_main_queue(), ^{
        CSVoiceCommand *cmd = [[CSVoiceCommandManager sharedManager] commandFromURLDictionary:dict];
        if (!cmd) return;
        if (!self.overlayVisible && cmd.type != CSVoiceActionHideOverlay) {
            [self showOverlay];
        }
        [self.containerVC executeVoiceCommand:cmd];
    });
}

@end

// SpringBoard hooks: keep active CarSplit scenes awake when allowed by Thermal policy
%group SpringBoardHooks

%hook FBScene
- (void)updateSettingsWithBlock:(void (^)(FBSMutableSceneSettings *settings))block {
    if (block && [CSConfig sharedConfig].enabled && [CSConfig sharedConfig].keepAppsAwake) {
        NSString *sid = [self respondsToSelector:@selector(identifier)] ? self.identifier : nil;
        if (sid && [[CSSceneHostManager sharedManager] isHostingSceneIdentifier:sid]) {
            BOOL critical = ([CSConfig sharedConfig].autoThermalProtection &&
                             [CSThermalManager sharedManager].currentState == NSProcessInfoThermalStateCritical);
            BOOL isPrimary = [sid hasPrefix:@"com.carsplit.pane.0."];
            if (!critical || isPrimary) {
                void (^wrapped)(FBSMutableSceneSettings *) = ^(FBSMutableSceneSettings *settings) {
                    block(settings);
                    settings.foreground = YES;
                    if ([settings respondsToSelector:@selector(setOccluded:)]) {
                        settings.occluded = NO;
                    }
                };
                %orig(wrapped);
                return;
            }
        }
    }
    %orig;
}
%end

%end

static NSString *CSGetBundleIdentifier(id obj) {
    if (!obj) return nil;
    SEL sel = @selector(bundleIdentifier);
    if (![obj respondsToSelector:sel]) return nil;
    return ((NSString *(*)(id, SEL))objc_msgSend)(obj, sel);
}

// Guarded CarPlay Home Screen icon declaration hooks so com.carsplit.app shows on CarPlay grid
%group CarPlayDeclHook
%hook CRCarPlayAppDeclaration
- (BOOL)isSystemApp {
    if ([CSGetBundleIdentifier(self) isEqualToString:@"com.carsplit.app"]) {
        return YES;
    }
    return %orig;
}
- (BOOL)requiresGeoSupported {
    if ([CSGetBundleIdentifier(self) isEqualToString:@"com.carsplit.app"]) {
        return NO;
    }
    return %orig;
}
%end
%end

%group CarPlayPolicyHook
%hook CRCarPlayAppPolicy
- (BOOL)isCarPlaySupported {
    if ([CSGetBundleIdentifier(self) isEqualToString:@"com.carsplit.app"]) {
        return YES;
    }
    return %orig;
}
- (BOOL)canDisplayOnCarScreen {
    if ([CSGetBundleIdentifier(self) isEqualToString:@"com.carsplit.app"]) {
        return YES;
    }
    return %orig;
}
%end
%end

static void CSHandlePrefsNotification(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    [[CSOvManager sharedInstance] handlePreferencesChanged];
}

static void CSHandleToggleNotification(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    [[CSOvManager sharedInstance] toggleOverlay];
}

static void CSHandleCommandNotification(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    [[CSOvManager sharedInstance] handleExternalCommandNotification];
}

static void CSScanConnectedScreens(void) {
    for (UIScreen *screen in [UIScreen screens]) {
        [[CSOvManager sharedInstance] attachToCarScreenIfNeeded:screen];
    }
}

%ctor {
    @autoreleasepool {
        NSString *bundleID = [NSBundle mainBundle].bundleIdentifier;

        if (NSClassFromString(@"CRCarPlayAppDeclaration")) {
            %init(CarPlayDeclHook);
        }
        if (NSClassFromString(@"CRCarPlayAppPolicy")) {
            %init(CarPlayPolicyHook);
        }

        BOOL isSB = [bundleID isEqualToString:@"com.apple.springboard"];
        BOOL isCP = [bundleID isEqualToString:@"com.apple.CarPlayApp"];
        if (!isSB && !isCP) {
            return;
        }

        [CSOvManager sharedInstance].isCarPlayAppProcess = isCP;
        NSLog(@"[CarSplit] Loaded into %@ (%@)", bundleID, CS_SCHEME_NAME);

        if (isSB) {
            %init(SpringBoardHooks);
            [[CSAudioFocusManager sharedManager] applySpringBoardSessionPolicy];

            CFNotificationCenterAddObserver(
                CFNotificationCenterGetDarwinNotifyCenter(),
                NULL,
                CSHandlePrefsNotification,
                (__bridge CFStringRef)kCSPrefsChangedNotification,
                NULL,
                CFNotificationSuspensionBehaviorDeliverImmediately
            );

            CFNotificationCenterAddObserver(
                CFNotificationCenterGetDarwinNotifyCenter(),
                NULL,
                CSHandleToggleNotification,
                (__bridge CFStringRef)kCSOpenOverlayNotification,
                NULL,
                CFNotificationSuspensionBehaviorDeliverImmediately
            );

            CFNotificationCenterAddObserver(
                CFNotificationCenterGetDarwinNotifyCenter(),
                NULL,
                CSHandleCommandNotification,
                (__bridge CFStringRef)kCSCommandNotification,
                NULL,
                CFNotificationSuspensionBehaviorDeliverImmediately
            );
        }

        [[NSNotificationCenter defaultCenter] addObserverForName:UIScreenDidConnectNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(NSNotification *note) {
            UIScreen *screen = note.object;
            [[CSOvManager sharedInstance] attachToCarScreenIfNeeded:screen];
        }];

        [[NSNotificationCenter defaultCenter] addObserverForName:UIScreenDidDisconnectNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(NSNotification *note) {
            UIScreen *screen = note.object;
            [[CSOvManager sharedInstance] detachCarScreen:screen];
        }];

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            CSScanConnectedScreens();
        });
    }
}
