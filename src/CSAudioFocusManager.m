#import "CSAudioFocusManager.h"

@implementation CSAudioFocusManager

+ (instancetype)sharedManager {
    static CSAudioFocusManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[CSAudioFocusManager alloc] init];
    });
    return instance;
}

- (BOOL)isNavigationBundleID:(nullable NSString *)bundleID {
    if (!bundleID.length) return NO;
    NSString *lower = bundleID.lowercaseString;
    return [lower containsString:@"maps"] ||
           [lower containsString:@"waze"] ||
           [lower containsString:@"vietmap"] ||
           [lower containsString:@"gofa"] ||
           [lower containsString:@"sygic"] ||
           [lower containsString:@"tomtom"] ||
           [lower containsString:@"here"];
}

- (AVAudioSessionCategoryOptions)effectiveOptionsForOriginal:(AVAudioSessionCategoryOptions)options
                                                    bundleID:(nullable NSString *)bundleID
                                                        mode:(CSAudioFocusMode)mode {
    if (mode == CSAudioFocusModeStandard) {
        return options;
    }

    if (mode == CSAudioFocusModeMixAll) {
        return (options | AVAudioSessionCategoryOptionMixWithOthers);
    }

    // CSAudioFocusModeNavDucking
    if ([self isNavigationBundleID:bundleID]) {
        return (options | AVAudioSessionCategoryOptionMixWithOthers | AVAudioSessionCategoryOptionDuckOthers);
    }
    return (options | AVAudioSessionCategoryOptionMixWithOthers);
}

- (void)applySpringBoardSessionPolicy {
    CSAudioFocusMode mode = [CSConfig sharedConfig].audioFocusMode;
    if (mode == CSAudioFocusModeStandard) return;

    AVAudioSession *session = [AVAudioSession sharedInstance];
    NSError *err = nil;
    AVAudioSessionCategoryOptions opts = AVAudioSessionCategoryOptionMixWithOthers;
    if (mode == CSAudioFocusModeNavDucking) {
        opts |= AVAudioSessionCategoryOptionDuckOthers;
    }
    [session setCategory:AVAudioSessionCategoryPlayback
             withOptions:opts
                   error:&err];
    if (err) {
        NSLog(@"[CarSplit][Audio] setCategory warning: %@", err.localizedDescription);
    }
}

- (CSAudioFocusMode)cycleAudioFocusMode {
    CSConfig *config = [CSConfig sharedConfig];
    NSInteger next = ((NSInteger)config.audioFocusMode + 1) % 3;
    config.audioFocusMode = (CSAudioFocusMode)next;
    [config save];
    [self applySpringBoardSessionPolicy];
    return config.audioFocusMode;
}

@end
