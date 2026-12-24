#import "CSAppDelegate.h"
#import "../src/CSPaths.h"
#import <notify.h>

static NSString *const kCSToggleNotify = @"com.carsplit.tweak/toggleOverlay";
static NSString *const kCSCommandNotify = @"com.carsplit.tweak/executeCommand";
static NSString *const kCSCmdRelativePath = @"/var/mobile/Library/Preferences/com.carsplit.tweak.cmd.plist";

@implementation CSAppDelegate

- (void)postCommandDictionary:(NSDictionary *)dict {
    NSString *path = CS_ROOT_PATH_NS(kCSCmdRelativePath);
    NSString *dir = [path stringByDeletingLastPathComponent];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    [dict writeToFile:path atomically:YES];
    notify_post([kCSCommandNotify UTF8String]);
}

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = [UIColor colorWithWhite:0.06 alpha:1.0];

    UIViewController *vc = [[UIViewController alloc] init];
    vc.view.backgroundColor = self.window.backgroundColor;

    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 14.0;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [vc.view addSubview:stack];

    UILabel *title = [[UILabel alloc] init];
    title.text = @"CarSplit";
    title.textColor = [UIColor whiteColor];
    title.font = [UIFont systemFontOfSize:30.0 weight:UIFontWeightBold];
    title.textAlignment = NSTextAlignmentCenter;
    [stack addArrangedSubview:title];

    UILabel *subtitle = [[UILabel alloc] init];
    subtitle.text = [NSString stringWithFormat:@"Chia 2–4 ô trên CarPlay • Chế độ: %@\nHỗ trợ URL Scheme / Siri Shortcuts: carsplit://", CS_SCHEME_NAME];
    subtitle.textColor = [UIColor colorWithWhite:0.75 alpha:1.0];
    subtitle.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
    subtitle.textAlignment = NSTextAlignmentCenter;
    subtitle.numberOfLines = 0;
    [stack addArrangedSubview:subtitle];

    UIButton *toggleBtn = [self makeButton:@"Bật / Ẩn CarSplit trên CarPlay"
                                     color:[UIColor colorWithRed:0.12 green:0.49 blue:0.98 alpha:1.0]
                                    action:@selector(handleToggle)];
    [stack addArrangedSubview:toggleBtn];

    UIButton *twoBtn = [self makeButton:@"Chia 2 ô (Trái | Phải)"
                                  color:[UIColor colorWithWhite:0.20 alpha:1.0]
                                 action:@selector(handleTwoPanes)];
    [stack addArrangedSubview:twoBtn];

    UIButton *fourBtn = [self makeButton:@"Chia 4 ô (Lưới 2×2)"
                                   color:[UIColor colorWithWhite:0.20 alpha:1.0]
                                  action:@selector(handleFourPanes)];
    [stack addArrangedSubview:fourBtn];

    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:vc.view.leadingAnchor constant:28.0],
        [stack.trailingAnchor constraintEqualToAnchor:vc.view.trailingAnchor constant:-28.0],
        [stack.centerYAnchor constraintEqualToAnchor:vc.view.centerYAnchor],
    ]];

    self.window.rootViewController = vc;
    [self.window makeKeyAndVisible];

    // If launched with URL, let openURL handle it without overriding
    if (!launchOptions[UIApplicationLaunchOptionsURLKey]) {
        notify_post([kCSToggleNotify UTF8String]);
    }
    return YES;
}

- (UIButton *)makeButton:(NSString *)title color:(UIColor *)color action:(SEL)action {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    [btn setTitle:title forState:UIControlStateNormal];
    [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    btn.backgroundColor = color;
    btn.layer.cornerRadius = 12.0;
    btn.titleLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightSemibold];
    [btn.heightAnchor constraintEqualToConstant:50.0].active = YES;
    [btn addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)handleToggle {
    notify_post([kCSToggleNotify UTF8String]);
}

- (void)handleTwoPanes {
    [self postCommandDictionary:@{@"action": @"layout", @"mode": @(1)}];
}

- (void)handleFourPanes {
    [self postCommandDictionary:@{@"action": @"layout", @"mode": @(5)}];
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
    [self postCommandDictionary:cmd];
    return YES;
}

@end
