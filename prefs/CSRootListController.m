#import "CSRootListController.h"
#import <Preferences/PSSpecifier.h>
#import <rootless.h>
#import <notify.h>
#import <spawn.h>

static NSString *const kCSPrefsChangedNotify = @"com.carsplit.tweak/prefsChanged";
static NSString *const kCSToggleOverlayNotify = @"com.carsplit.tweak/toggleOverlay";

@implementation CSRootListController

- (NSString *)prefsPath {
    return ROOT_PATH_NS(@"/var/mobile/Library/Preferences/com.carsplit.tweak.plist");
}

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (id)readPreferenceValue:(PSSpecifier *)specifier {
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:[self prefsPath]];
    NSString *key = [specifier propertyForKey:@"key"];
    id value = prefs[key];
    return value ?: [specifier propertyForKey:@"default"];
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    NSString *path = [self prefsPath];
    NSMutableDictionary *prefs = [[NSDictionary dictionaryWithContentsOfFile:path] mutableCopy] ?: [NSMutableDictionary dictionary];
    NSString *key = [specifier propertyForKey:@"key"];
    if (key) {
        if (value) {
            prefs[key] = value;
        } else {
            [prefs removeObjectForKey:key];
        }
    }
    NSString *dir = [path stringByDeletingLastPathComponent];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    [prefs writeToFile:path atomically:YES];
    notify_post([kCSPrefsChangedNotify UTF8String]);
}

- (void)toggleOverlayNow {
    notify_post([kCSToggleOverlayNotify UTF8String]);
}

- (void)resetLayoutDefaults {
    NSString *path = [self prefsPath];
    NSMutableDictionary *prefs = [[NSDictionary dictionaryWithContentsOfFile:path] mutableCopy] ?: [NSMutableDictionary dictionary];
    prefs[@"layoutMode"] = @(1);
    prefs[@"splitX"] = @(0.5);
    prefs[@"splitY"] = @(0.5);
    prefs[@"thirdColumnSplit"] = @(0.66);
    [prefs writeToFile:path atomically:YES];
    notify_post([kCSPrefsChangedNotify UTF8String]);
    [self reloadSpecifiers];
}

- (void)respringDevice {
    pid_t pid;
    const char *args[] = { ROOT_PATH("/usr/bin/killall"), "-9", "SpringBoard", NULL };
    posix_spawn(&pid, args[0], NULL, NULL, (char *const *)args, NULL);
}

@end
