#import "CSSceneHostManager.h"
#import "CSConfig.h"

@implementation CSSceneHostEntry
@end

@interface CSSceneHostManager ()
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, CSSceneHostEntry *> *entriesByPane;
@end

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
        settings.frame = frame;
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

    // Tear down any previous scene on this pane
    [self detachPaneIndex:paneIndex destroyScene:YES];

    // Kick off app launch in background so client process exists for FrontBoard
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
    self.entriesByPane[@(paneIndex)] = entry;

    if (!presentationView && statusOut) {
        *statusOut = [NSString stringWithFormat:@"Đã tạo scene cho %@ nhưng thiếu presentationView\n(Cần xác nhận selector trên iOS hiện tại)", bundleID];
    }

    return presentationView;
}

- (void)updateFrame:(CGRect)frame forPaneIndex:(NSUInteger)paneIndex {
    CSSceneHostEntry *entry = self.entriesByPane[@(paneIndex)];
    if (!entry || !entry.scene) return;
    if (CGSizeEqualToSize(entry.lastFrame.size, frame.size)) return;

    entry.lastFrame = frame;
    BOOL keepAwake = [CSConfig sharedConfig].keepAppsAwake;
    FBSDisplayConfiguration *displayConfig = self.targetDisplayConfig ?: [self findCarPlayDisplayConfiguration];
    [self applySettingsToScene:entry.scene frame:frame displayConfig:displayConfig foreground:keepAwake];
}

- (void)setForeground:(BOOL)foreground forPaneIndex:(NSUInteger)paneIndex {
    CSSceneHostEntry *entry = self.entriesByPane[@(paneIndex)];
    if (!entry || !entry.scene) return;
    FBSDisplayConfiguration *displayConfig = self.targetDisplayConfig ?: [self findCarPlayDisplayConfiguration];
    [self applySettingsToScene:entry.scene frame:entry.lastFrame displayConfig:displayConfig foreground:foreground];
}

- (void)detachPaneIndex:(NSUInteger)paneIndex destroyScene:(BOOL)destroyScene {
    CSSceneHostEntry *entry = self.entriesByPane[@(paneIndex)];
    if (!entry) return;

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
