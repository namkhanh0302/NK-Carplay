#import "CSSceneHostManager.h"
#import "CSConfig.h"
#import "CSPaths.h"
#import <notify.h>

NSString *const kCSHostsUpdatedNotification = @"com.carsplit.tweak/hostsUpdated";

@interface CSRemoteLayerHostView : UIView
@property (nonatomic, strong, nullable) CALayerHost *layerHost;
@property (nonatomic, assign) uint32_t contextID;
@property (nonatomic, assign) CGSize sceneSize;
- (void)applyContextID:(uint32_t)contextID sceneSize:(CGSize)sceneSize;
@end

@implementation CSRemoteLayerHostView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor blackColor];
        self.clipsToBounds = YES;
        Class hostClass = NSClassFromString(@"CALayerHost");
        if (hostClass) {
            _layerHost = [[hostClass alloc] init];
            if ([_layerHost respondsToSelector:@selector(setInheritsSecurity:)]) {
                _layerHost.inheritsSecurity = YES;
            }
            if ([_layerHost respondsToSelector:@selector(setRendersAsynchronously:)]) {
                _layerHost.rendersAsynchronously = YES;
            }
            [self.layer addSublayer:_layerHost];
        }
    }
    return self;
}

- (void)applyContextID:(uint32_t)contextID sceneSize:(CGSize)sceneSize {
    _contextID = contextID;
    _sceneSize = sceneSize;
    if (_layerHost && contextID != 0) {
        _layerHost.contextId = contextID;
    }
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (!_layerHost) return;
    CGSize boundsSize = self.bounds.size;
    if (boundsSize.width <= 0 || boundsSize.height <= 0) return;

    if (_sceneSize.width > 0 && _sceneSize.height > 0 &&
        (!CGSizeEqualToSize(_sceneSize, boundsSize))) {
        CGFloat sx = boundsSize.width / _sceneSize.width;
        CGFloat sy = boundsSize.height / _sceneSize.height;
        CGFloat s = MIN(sx, sy);
        _layerHost.bounds = CGRectMake(0, 0, _sceneSize.width, _sceneSize.height);
        _layerHost.position = CGPointMake(boundsSize.width * 0.5, boundsSize.height * 0.5);
        _layerHost.transform = CATransform3DMakeScale(s, s, 1.0);
    } else {
        _layerHost.transform = CATransform3DIdentity;
        _layerHost.frame = self.bounds;
    }
}

@end

@implementation CSSceneHostEntry
@end

@interface CSSceneHostManager ()
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, CSSceneHostEntry *> *entriesByPane;
@property (nonatomic, assign, readwrite) BOOL isClientMode;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSDate *> *lastResizeSent;
@end

static void CSHandleHostsUpdatedDarwin(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    CSSceneHostManager *mgr = (__bridge CSSceneHostManager *)observer;
    dispatch_async(dispatch_get_main_queue(), ^{
        [mgr performSelector:@selector(clientRefreshFromHostState)];
    });
}

@implementation CSSceneHostManager

+ (instancetype)sharedManager {
    static CSSceneHostManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[CSSceneHostManager alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _entriesByPane = [NSMutableDictionary dictionary];
        _lastResizeSent = [NSMutableDictionary dictionary];
        NSString *bid = [NSBundle mainBundle].bundleIdentifier;
        _isClientMode = ![bid isEqualToString:@"com.apple.springboard"];
        if (_isClientMode) {
            CFNotificationCenterAddObserver(
                CFNotificationCenterGetDarwinNotifyCenter(),
                (__bridge const void *)self,
                CSHandleHostsUpdatedDarwin,
                (__bridge CFStringRef)kCSHostsUpdatedNotification,
                NULL,
                CFNotificationSuspensionBehaviorDeliverImmediately
            );
        }
    }
    return self;
}

- (nullable FBSDisplayConfiguration *)findCarPlayDisplayConfiguration {
    Class dmClass = NSClassFromString(@"FBDisplayManager");
    if (!dmClass || ![dmClass respondsToSelector:@selector(sharedInstance)]) {
        return nil;
    }
    FBDisplayManager *dm = [dmClass sharedInstance];
    if (![dm respondsToSelector:@selector(connectedConfigurations)]) {
        return nil;
    }

    for (FBSDisplayConfiguration *cfg in [dm connectedConfigurations]) {
        FBSDisplayIdentity *identity = cfg.identity;
        if (!identity) continue;
        if ([identity respondsToSelector:@selector(isCarDisplay)] && identity.isCarDisplay) {
            return cfg;
        }
        if ([identity respondsToSelector:@selector(isExternal)] && identity.isExternal &&
            [identity respondsToSelector:@selector(isMainDisplay)] && !identity.isMainDisplay) {
            return cfg;
        }
    }
    return nil;
}

- (nullable NSString *)displayNameForBundleID:(NSString *)bundleID {
    if (!bundleID.length) return nil;
    Class proxyClass = NSClassFromString(@"LSApplicationProxy");
    if (proxyClass && [proxyClass respondsToSelector:@selector(applicationProxyForIdentifier:)]) {
        LSApplicationProxy *proxy = [proxyClass applicationProxyForIdentifier:bundleID];
        if (proxy && proxy.localizedName.length > 0) {
            return proxy.localizedName;
        }
    }
    return bundleID;
}

- (BOOL)isHostingSceneIdentifier:(NSString *)sceneIdentifier {
    if (!sceneIdentifier.length) return NO;
    return [sceneIdentifier hasPrefix:@"com.carsplit.pane."];
}

#pragma mark - Client Mode (CarSplit.app -> SpringBoard IPC + CALayerHost)

- (void)sendIPCCommand:(NSDictionary *)dict {
    NSString *path = CSCommandFilePath();
    NSString *dir = [path stringByDeletingLastPathComponent];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    [dict writeToFile:path atomically:YES];
    notify_post([kCSCommandNotification UTF8String]);
}

- (void)clientRefreshFromHostState {
    if (!self.isClientMode) return;
    NSDictionary *state = [NSDictionary dictionaryWithContentsOfFile:CSHostStateFilePath()];
    if (![state isKindOfClass:[NSDictionary class]]) return;

    for (NSNumber *paneKey in self.entriesByPane.allKeys) {
        CSSceneHostEntry *entry = self.entriesByPane[paneKey];
        NSDictionary *info = state[paneKey.stringValue];
        if (![info isKindOfClass:[NSDictionary class]]) continue;
        uint32_t ctxID = [info[@"contextID"] unsignedIntValue];
        CGFloat w = [info[@"width"] doubleValue];
        CGFloat h = [info[@"height"] doubleValue];
        entry.contextID = ctxID;
        entry.statusText = info[@"status"];
        if ([entry.presentationView isKindOfClass:[CSRemoteLayerHostView class]]) {
            CSRemoteLayerHostView *hostView = (CSRemoteLayerHostView *)entry.presentationView;
            [hostView applyContextID:ctxID sceneSize:CGSizeMake(w, h)];
        }
    }
}

#pragma mark - Server Mode (SpringBoard FBSceneManager)

- (void)publishServerHostState {
    if (self.isClientMode) return;
    NSMutableDictionary *state = [NSMutableDictionary dictionary];
    for (NSNumber *paneKey in self.entriesByPane.allKeys) {
        CSSceneHostEntry *entry = self.entriesByPane[paneKey];
        uint32_t ctxID = [self extractContextIDFromScene:entry.scene];
        entry.contextID = ctxID;
        state[paneKey.stringValue] = @{
            @"bundleID": entry.bundleID ?: @"",
            @"contextID": @(ctxID),
            @"width": @(MAX(120.0, CGRectGetWidth(entry.lastFrame))),
            @"height": @(MAX(100.0, CGRectGetHeight(entry.lastFrame))),
            @"status": entry.statusText ?: (ctxID != 0 ? @"ok" : @"waiting_context"),
        };
    }
    NSString *path = CSHostStateFilePath();
    NSString *dir = [path stringByDeletingLastPathComponent];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    [state writeToFile:path atomically:YES];
    notify_post([kCSHostsUpdatedNotification UTF8String]);
}

- (uint32_t)extractContextIDFromScene:(nullable FBScene *)scene {
    if (!scene || ![scene respondsToSelector:@selector(layerManager)]) return 0;
    FBSceneLayerManager *lm = scene.layerManager;
    if (!lm || ![lm respondsToSelector:@selector(layers)]) return 0;
    for (FBSceneLayer *layer in lm.layers) {
        if ([layer respondsToSelector:@selector(contextID)] && layer.contextID != 0) {
            return layer.contextID;
        }
    }
    return 0;
}

- (void)scheduleContextRetryForPane:(NSUInteger)paneIndex attempt:(NSInteger)attempt {
    if (attempt > 6) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CSSceneHostEntry *entry = self.entriesByPane[@(paneIndex)];
        if (!entry || !entry.scene) return;
        uint32_t ctxID = [self extractContextIDFromScene:entry.scene];
        if (ctxID != 0 && ctxID != entry.contextID) {
            [self publishServerHostState];
        } else if (ctxID == 0) {
            [self scheduleContextRetryForPane:paneIndex attempt:attempt + 1];
        }
    });
}

- (void)ensureApplicationProcessLaunched:(NSString *)bundleID {
    if (!bundleID.length) return;
    Class wsClass = NSClassFromString(@"LSApplicationWorkspace");
    UIApplication *app = [UIApplication sharedApplication];
    if ([app respondsToSelector:@selector(launchApplicationWithIdentifier:suspended:)]) {
        [app launchApplicationWithIdentifier:bundleID suspended:YES];
    } else if (wsClass && [wsClass respondsToSelector:@selector(defaultWorkspace)]) {
        LSApplicationWorkspace *ws = [wsClass defaultWorkspace];
        if ([ws respondsToSelector:@selector(openApplicationWithBundleID:)]) {
            [ws openApplicationWithBundleID:bundleID];
        }
    }
}

- (nullable FBScene *)createOrReuseSceneForBundleID:(NSString *)bundleID
                                            sceneID:(NSString *)sceneID
                                              frame:(CGRect)frame
                                      displayConfig:(FBSDisplayConfiguration *)displayConfig {
    Class smClass = NSClassFromString(@"FBSceneManager");
    if (!smClass || ![smClass respondsToSelector:@selector(sharedInstance)]) {
        return nil;
    }
    FBSceneManager *sm = [smClass sharedInstance];

    if ([sm respondsToSelector:@selector(sceneWithIdentifier:)]) {
        FBScene *existing = [sm sceneWithIdentifier:sceneID];
        if (existing) {
            [self applySettingsToScene:existing frame:frame displayConfig:displayConfig foreground:YES];
            return existing;
        }
    }

    Class defClass = NSClassFromString(@"FBSSceneDefinition");
    Class idClass = NSClassFromString(@"FBSSceneIdentity");
    Class clientClass = NSClassFromString(@"FBSSceneClientIdentity");
    Class specClass = NSClassFromString(@"UIApplicationSceneSpecification");
    Class paramsClass = NSClassFromString(@"FBSSceneParameters");

    if (!defClass || !idClass || !clientClass || !specClass || !paramsClass) {
        return nil;
    }
    if (![sm respondsToSelector:@selector(createSceneWithDefinition:initialParameters:)]) {
        return nil;
    }

    FBSSceneDefinition *definition = [[defClass alloc] init];
    definition.identity = [idClass identityForIdentifier:sceneID];
    definition.clientIdentity = [clientClass identityForBundleID:bundleID];
    definition.specification = [specClass specification];

    FBSSceneParameters *params = [paramsClass parametersForSpecification:definition.specification];
    FBSMutableSceneSettings *settings = [params.settings mutableCopy];
    if (settings) {
        settings.frame = CGRectMake(0, 0, MAX(120.0, CGRectGetWidth(frame)), MAX(100.0, CGRectGetHeight(frame)));
        settings.interfaceOrientation = UIInterfaceOrientationLandscapeRight;
        settings.foreground = YES;
        if ([settings respondsToSelector:@selector(setOccluded:)]) {
            settings.occluded = NO;
        }
        if (displayConfig && [settings respondsToSelector:@selector(setDisplayConfiguration:)]) {
            settings.displayConfiguration = displayConfig;
        }
        params.settings = settings;
    }

    @try {
        return [sm createSceneWithDefinition:definition initialParameters:params];
    } @catch (NSException *ex) {
        NSLog(@"[CarSplit] createSceneWithDefinition failed for %@: %@", bundleID, ex);
        return nil;
    }
}

- (void)applySettingsToScene:(FBScene *)scene
                       frame:(CGRect)frame
               displayConfig:(nullable FBSDisplayConfiguration *)displayConfig
                  foreground:(BOOL)foreground {
    if (!scene || ![scene respondsToSelector:@selector(updateSettingsWithBlock:)]) return;
    CGRect targetFrame = CGRectMake(0, 0, MAX(120.0, CGRectGetWidth(frame)), MAX(100.0, CGRectGetHeight(frame)));
    @try {
        [scene updateSettingsWithBlock:^(FBSMutableSceneSettings *settings) {
            settings.frame = targetFrame;
            settings.foreground = foreground;
            if ([settings respondsToSelector:@selector(setOccluded:)]) {
                settings.occluded = !foreground;
            }
            settings.interfaceOrientation = (targetFrame.size.width >= targetFrame.size.height)
                ? UIInterfaceOrientationLandscapeRight
                : UIInterfaceOrientationPortrait;
            if (displayConfig && [settings respondsToSelector:@selector(setDisplayConfiguration:)]) {
                settings.displayConfiguration = displayConfig;
            }
        }];
    } @catch (NSException *ex) {
        NSLog(@"[CarSplit] updateSettingsWithBlock failed: %@", ex);
    }
}

- (nullable UIView *)hostBundleID:(NSString *)bundleID
                     forPaneIndex:(NSUInteger)paneIndex
                            frame:(CGRect)frame
                 statusMessageOut:(NSString * _Nullable * _Nullable)statusOut {
    if (!bundleID.length) {
        if (statusOut) *statusOut = @"Chưa chọn ứng dụng";
        return nil;
    }

    if (self.isClientMode) {
        CSRemoteLayerHostView *hostView = [[CSRemoteLayerHostView alloc] initWithFrame:frame];
        CSSceneHostEntry *entry = [CSSceneHostEntry new];
        entry.bundleID = bundleID;
        entry.sceneID = [NSString stringWithFormat:@"com.carsplit.pane.%lu.%@", (unsigned long)paneIndex, bundleID];
        entry.presentationView = hostView;
        entry.lastFrame = frame;
        self.entriesByPane[@(paneIndex)] = entry;

        CGFloat w = MAX(120.0, CGRectGetWidth(frame));
        CGFloat h = MAX(100.0, CGRectGetHeight(frame));
        [self sendIPCCommand:@{
            @"action": @"hostPane",
            @"pane": @(paneIndex),
            @"bundle": bundleID,
            @"width": @(w),
            @"height": @(h),
        }];
        return hostView;
    }

    [self detachPaneIndex:paneIndex destroyScene:YES];
    [self ensureApplicationProcessLaunched:bundleID];

    FBSDisplayConfiguration *displayConfig = self.targetDisplayConfig ?: [self findCarPlayDisplayConfiguration];
    NSString *sceneID = [NSString stringWithFormat:@"com.carsplit.pane.%lu.%@", (unsigned long)paneIndex, bundleID];

    FBScene *scene = [self createOrReuseSceneForBundleID:bundleID
                                                 sceneID:sceneID
                                                   frame:frame
                                           displayConfig:displayConfig];
    if (!scene) {
        if (statusOut) {
            *statusOut = [NSString stringWithFormat:@"Không tạo được FBScene cho %@\n(Kiểm tra hook iOS/SpringBoard)", bundleID];
        }
        return nil;
    }

    _UIScenePresentationManager *pm = [scene respondsToSelector:@selector(uiPresentationManager)]
        ? scene.uiPresentationManager
        : nil;
    _UIScenePresenter *presenter = nil;
    if (pm) {
        NSString *presenterID = [NSString stringWithFormat:@"com.carsplit.presenter.%lu", (unsigned long)paneIndex];
        if ([pm respondsToSelector:@selector(createPresenterWithIdentifier:priority:)]) {
            presenter = [pm createPresenterWithIdentifier:presenterID priority:1];
        } else if ([pm respondsToSelector:@selector(createPresenterWithIdentifier:)]) {
            presenter = [pm createPresenterWithIdentifier:presenterID];
        }
    }

    UIView *presentationView = nil;
    if (presenter) {
        if ([presenter respondsToSelector:@selector(activate)]) {
            [presenter activate];
        }
        if ([presenter respondsToSelector:@selector(presentationView)]) {
            presentationView = presenter.presentationView;
        }
    }

    CSSceneHostEntry *entry = [CSSceneHostEntry new];
    entry.bundleID = bundleID;
    entry.sceneID = sceneID;
    entry.scene = scene;
    entry.presenter = presenter;
    entry.presentationView = presentationView;
    entry.lastFrame = frame;
    entry.contextID = [self extractContextIDFromScene:scene];
    self.entriesByPane[@(paneIndex)] = entry;

    [self publishServerHostState];
    if (entry.contextID == 0) {
        [self scheduleContextRetryForPane:paneIndex attempt:0];
    }

    if (!presentationView && statusOut) {
        *statusOut = [NSString stringWithFormat:@"Đã tạo scene cho %@ nhưng thiếu presentationView", bundleID];
    }

    return presentationView;
}

- (void)serverHandleHostBundleID:(NSString *)bundleID forPaneIndex:(NSUInteger)paneIndex size:(CGSize)size {
    if (self.isClientMode) return;
    CGRect frame = CGRectMake(0, 0, MAX(120.0, size.width), MAX(100.0, size.height));
    NSString *statusMsg = nil;
    [self hostBundleID:bundleID forPaneIndex:paneIndex frame:frame statusMessageOut:&statusMsg];
    if (statusMsg.length > 0) {
        CSSceneHostEntry *entry = self.entriesByPane[@(paneIndex)] ?: [CSSceneHostEntry new];
        entry.bundleID = bundleID;
        entry.statusText = statusMsg;
        self.entriesByPane[@(paneIndex)] = entry;
        [self publishServerHostState];
    }
}

- (void)serverHandleResizePaneIndex:(NSUInteger)paneIndex size:(CGSize)size {
    if (self.isClientMode) return;
    CGRect frame = CGRectMake(0, 0, MAX(120.0, size.width), MAX(100.0, size.height));
    [self updateFrame:frame forPaneIndex:paneIndex];
    [self publishServerHostState];
}

- (void)serverHandleClosePaneIndex:(NSUInteger)paneIndex {
    if (self.isClientMode) return;
    [self detachPaneIndex:paneIndex destroyScene:YES];
    [self publishServerHostState];
}

- (void)updateFrame:(CGRect)frame forPaneIndex:(NSUInteger)paneIndex {
    CSSceneHostEntry *entry = self.entriesByPane[@(paneIndex)];
    if (!entry) return;
    if (CGSizeEqualToSize(entry.lastFrame.size, frame.size)) return;
    entry.lastFrame = frame;

    if (self.isClientMode) {
        NSDate *last = self.lastResizeSent[@(paneIndex)];
        if (last && [[NSDate date] timeIntervalSinceDate:last] < 0.12) {
            return;
        }
        self.lastResizeSent[@(paneIndex)] = [NSDate date];
        [self sendIPCCommand:@{
            @"action": @"resizePane",
            @"pane": @(paneIndex),
            @"width": @(MAX(120.0, CGRectGetWidth(frame))),
            @"height": @(MAX(100.0, CGRectGetHeight(frame))),
        }];
        return;
    }

    if (!entry.scene) return;
    BOOL keepAwake = [CSConfig sharedConfig].keepAppsAwake;
    FBSDisplayConfiguration *displayConfig = self.targetDisplayConfig ?: [self findCarPlayDisplayConfiguration];
    [self applySettingsToScene:entry.scene frame:frame displayConfig:displayConfig foreground:keepAwake];
}

- (void)setForeground:(BOOL)foreground forPaneIndex:(NSUInteger)paneIndex {
    if (self.isClientMode) return;
    CSSceneHostEntry *entry = self.entriesByPane[@(paneIndex)];
    if (!entry || !entry.scene) return;
    FBSDisplayConfiguration *displayConfig = self.targetDisplayConfig ?: [self findCarPlayDisplayConfiguration];
    [self applySettingsToScene:entry.scene frame:entry.lastFrame displayConfig:displayConfig foreground:foreground];
}

- (void)detachPaneIndex:(NSUInteger)paneIndex destroyScene:(BOOL)destroyScene {
    CSSceneHostEntry *entry = self.entriesByPane[@(paneIndex)];
    if (!entry) return;

    if (self.isClientMode) {
        if (entry.presentationView) {
            [entry.presentationView removeFromSuperview];
        }
        [self.entriesByPane removeObjectForKey:@(paneIndex)];
        if (destroyScene) {
            [self sendIPCCommand:@{
                @"action": @"closePane",
                @"pane": @(paneIndex),
            }];
        }
        return;
    }

    if (entry.presenter) {
        if ([entry.presenter respondsToSelector:@selector(deactivate)]) {
            [entry.presenter deactivate];
        }
        if ([entry.presenter respondsToSelector:@selector(invalidate)]) {
            [entry.presenter invalidate];
        }
    }
    if (entry.presentationView) {
        [entry.presentationView removeFromSuperview];
    }
    if (destroyScene && entry.sceneID.length) {
        Class smClass = NSClassFromString(@"FBSceneManager");
        FBSceneManager *sm = (smClass && [smClass respondsToSelector:@selector(sharedInstance)]) ? [smClass sharedInstance] : nil;
        if (sm && [sm respondsToSelector:@selector(destroyScene:withTransitionContext:)]) {
            @try {
                [sm destroyScene:entry.sceneID withTransitionContext:nil];
            } @catch (NSException *ex) {
                NSLog(@"[CarSplit] destroyScene failed: %@", ex);
            }
        }
    }

    [self.entriesByPane removeObjectForKey:@(paneIndex)];
}

- (void)detachAllScenes:(BOOL)destroyScenes {
    NSArray<NSNumber *> *keys = [self.entriesByPane.allKeys copy];
    for (NSNumber *k in keys) {
        [self detachPaneIndex:k.unsignedIntegerValue destroyScene:destroyScenes];
    }
}

@end
