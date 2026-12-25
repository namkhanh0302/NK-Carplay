#import "CSAppDelegate.h"
#import "../src/CSPaths.h"
#import "../src/CSConfig.h"
#import "../src/CSThermalManager.h"
#import "../src/CSAudioFocusManager.h"
#import "../src/CSVoiceCommandManager.h"
#import "../src/CSContainerViewController.h"
#import <notify.h>

static NSString *const kCSToggleNotify = @"com.carsplit.tweak/toggleOverlay";

@interface CSAppDelegate ()
@property (nonatomic, strong) CSContainerViewController *containerVC;
@end

@implementation CSAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = [UIColor blackColor];

    [[CSThermalManager sharedManager] startMonitoring];
    [[CSAudioFocusManager sharedManager] applySpringBoardSessionPolicy];

    self.containerVC = [[CSContainerViewController alloc] init];
    __weak typeof(self) weakSelf = self;
    self.containerVC.onRequestHide = ^{
        // Ask SpringBoard to hide overlay if active, and minimize CarSplit.app back to CarPlay Home
        notify_post([kCSToggleNotify UTF8String]);
        UIApplication *app = [UIApplication sharedApplication];
        SEL suspendSel = NSSelectorFromString(@"suspend");
        if ([app respondsToSelector:suspendSel]) {
            ((void (*)(id, SEL))[app methodForSelector:suspendSel])(app, suspendSel);
        }
    };
    self.containerVC.onRequestShow = ^{
        [weakSelf.containerVC applyConfigurationAndReloadScenes:YES];
    };

    self.window.rootViewController = self.containerVC;
    [self.window makeKeyAndVisible];

    [[CSThermalManager sharedManager] applyPhoneScreenDimmingIfEnabled:YES];

    return YES;
}

- (void)applicationWillTerminate:(UIApplication *)application {
    [[CSThermalManager sharedManager] stopMonitoring];
    [self.containerVC shutdownScenes];
}

- (BOOL)application:(UIApplication *)app openURL:(NSURL *)url options:(NSDictionary<UIApplicationOpenURLOptionsKey,id> *)options {
    if (![[url.scheme lowercaseString] isEqualToString:@"carsplit"]) return NO;

    NSString *host = url.host.lowercaseString ?: @"";
    NSURLComponents *components = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    NSMutableDictionary *params = [NSMutableDictionary dictionary];
    for (NSURLQueryItem *item in components.queryItems) {
        if (item.name && item.value) {
            params[item.name.lowercaseString] = item.value;
        }
    }

    if ([host isEqualToString:@"toggle"] || host.length == 0) {
        notify_post([kCSToggleNotify UTF8String]);
        return YES;
    }

    NSMutableDictionary *cmd = [params mutableCopy];
    cmd[@"action"] = host;

    CSVoiceCommand *parsed = [[CSVoiceCommandManager sharedManager] commandFromURLDictionary:cmd];
    if (parsed && self.containerVC) {
        [self.containerVC executeVoiceCommand:parsed];
        return YES;
    }
    return NO;
}

@end
