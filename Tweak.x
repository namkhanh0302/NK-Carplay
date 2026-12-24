#import <UIKit/UIKit.h>
#import <notify.h>
#import "CSConfig.h"
#import "CSPrivateHeaders.h"
#import "CSSceneHostManager.h"
#import "CSContainerViewController.h"

@interface CSOvManager : NSObject
@property (nonatomic, strong, nullable) UIWindow *overlayWindow;
@property (nonatomic, strong, nullable) UIWindow *floatingToggleWindow;
@property (nonatomic, strong, nullable) CSContainerViewController *containerVC;
@property (nonatomic, assign) BOOL overlayVisible;
@property (nonatomic, strong, nullable) UIScreen *carScreen;
+ (instancetype)sharedInstance;
- (void)attachToCarScreenIfNeeded:(UIScreen *)screen;
- (void)detachCarScreen:(UIScreen *)screen;
- (void)toggleOverlay;
- (void)showOverlay;
- (void)hideOverlay;
- (void)handlePreferencesChanged;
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

- (BOOL)isCarPlayScreen:(UIScreen *)screen {
    if (!screen || screen == [UIScreen mainScreen]) return NO;
    // Detect CarPlay / external display using FBSDisplayIdentity when available
    SEL cfgSel = NSSelectorFromString(@"displayConfiguration");
    if ([screen respondsToSelector:cfgSel]) {
        id cfg = ((id (*)(id, SEL))[screen methodForSelector:cfgSel])(screen, cfgSel);
        if (cfg && [cfg respondsToSelector:@selector(identity)]) {
            FBSDisplayIdentity *identity = [cfg identity];
            if ([identity respondsToSelector:@selector(isCarDisplay)] && identity.isCarDisplay) {
                return YES;
            }
            if ([identity respondsToSelector:@selector(isExternal)] && identity.isExternal) {
                return YES;
            }
        }
    }
    // Fallback heuristic: external non-main screen in landscape
    CGRect bounds = screen.bounds;
    return (CGRectGetWidth(bounds) > 300.0 && CGRectGetHeight(bounds) > 200.0);
}

- (void)attachToCarScreenIfNeeded:(UIScreen *)screen {
    if (![CSConfig sharedConfig].enabled) return;
    if (![self isCarPlayScreen:screen]) return;
    if (self.carScreen == screen && self.floatingToggleWindow) return;

    self.carScreen = screen;

    dispatch_async(dispatch_get_main_queue(), ^{
        [self buildWindowsForScreen:screen];
        if ([CSConfig sharedConfig].autoOpenOnCarPlayConnect) {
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
    UIWindow *win = nil;
    if (ws) {
        win = [[UIWindow alloc] initWithWindowScene:ws];
        win.frame = frame;
    } else {
        win = [[UIWindow alloc] initWithFrame:frame];
        win.screen = screen;
    }
    return win;
}

- (void)buildWindowsForScreen:(UIScreen *)screen {
    [self teardownWindows];

    // Full split-screen container window on the CarPlay display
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
    self.overlayWindow.rootViewController = self.containerVC;
    self.overlayWindow.hidden = YES;

    // Small persistent floating toggle pill on CarPlay screen so user can open/hide anytime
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
    [pillBtn addTarget:self action:@selector(toggleOverlay) forControlEvents:UIControlEventTouchUpInside];

    UIPanGestureRecognizer *drag = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePillDrag:)];
    [pillBtn addGestureRecognizer:drag];

    [pillVC.view addSubview:pillBtn];
    self.floatingToggleWindow.rootViewController = pillVC;
    self.floatingToggleWindow.hidden = NO;

    NSLog(@"[CarSplit] Attached overlay windows to CarPlay screen: %@", NSStringFromCGRect(screen.bounds));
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

- (void)detachCarScreen:(UIScreen *)screen {
    if (screen && self.carScreen != screen) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        [self teardownWindows];
        self.carScreen = nil;
    });
}

- (void)teardownWindows {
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
    if (self.overlayVisible) {
        [self hideOverlay];
    } else {
        [self showOverlay];
    }
}

- (void)showOverlay {
    if (!self.overlayWindow && self.carScreen) {
        [self buildWindowsForScreen:self.carScreen];
    }
    if (!self.overlayWindow) return;

    self.overlayWindow.hidden = NO;
    [self.overlayWindow makeKeyAndVisible];
    self.overlayVisible = YES;
    [self.containerVC applyConfigurationAndReloadScenes:YES];
}

- (void)hideOverlay {
    if (!self.overlayWindow) return;
    self.overlayWindow.hidden = YES;
    self.overlayVisible = NO;
}

- (void)handlePreferencesChanged {
    [[CSConfig sharedConfig] reload];
    dispatch_async(dispatch_get_main_queue(), ^{
        if (![CSConfig sharedConfig].enabled) {
            [self teardownWindows];
            return;
        }
        if (self.overlayVisible && self.containerVC) {
            [self.containerVC applyConfigurationAndReloadScenes:YES];
        }
    });
}

@end

// Keep hosted CarSplit scenes awake when keepAppsAwake is enabled
%hook FBScene
- (void)updateSettingsWithBlock:(void (^)(FBSMutableSceneSettings *settings))block {
    if (block && [CSConfig sharedConfig].enabled && [CSConfig sharedConfig].keepAppsAwake) {
        NSString *sid = [self respondsToSelector:@selector(identifier)] ? self.identifier : nil;
        if (sid && [[CSSceneHostManager sharedManager] isHostingSceneIdentifier:sid]) {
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
    %orig;
}
%end

static void CSHandlePrefsNotification(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    [[CSOvManager sharedInstance] handlePreferencesChanged];
}

static void CSHandleToggleNotification(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    [[CSOvManager sharedInstance] toggleOverlay];
}

static void CSScanConnectedScreens(void) {
    for (UIScreen *screen in [UIScreen screens]) {
        [[CSOvManager sharedInstance] attachToCarScreenIfNeeded:screen];
    }
}

%ctor {
    @autoreleasepool {
        NSString *bundleID = [NSBundle mainBundle].bundleIdentifier;
        // Run overlay controller inside SpringBoard (owns FBSceneManager & external displays)
        if (![bundleID isEqualToString:@"com.apple.springboard"]) {
            return;
        }

        NSLog(@"[CarSplit] Loaded into SpringBoard (rootless)");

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

        // Scan any CarPlay display already connected before respring
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            CSScanConnectedScreens();
        });
    }
}
