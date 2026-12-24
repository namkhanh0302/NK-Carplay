#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import "../src/CSPaths.h"

// Audio focus mode mirrored from prefs (0 = Standard, 1 = MixAll, 2 = NavDucking)
static NSInteger gAudioMode = 2;

static void CSReloadAudioMode(void) {
    NSDictionary *dict = [NSDictionary dictionaryWithContentsOfFile:CSPrefsFilePath()];
    if (dict && dict[@"audioFocusMode"] != nil) {
        gAudioMode = [dict[@"audioFocusMode"] integerValue];
    } else {
        gAudioMode = 2;
    }
}

static BOOL CSIsNavBundle(NSString *bundleID) {
    if (!bundleID.length) return NO;
    NSString *lower = bundleID.lowercaseString;
    return [lower containsString:@"maps"] ||
           [lower containsString:@"waze"] ||
           [lower containsString:@"vietmap"] ||
           [lower containsString:@"gofa"] ||
           [lower containsString:@"sygic"];
}

static AVAudioSessionCategoryOptions CSAdjustedOptions(AVAudioSessionCategoryOptions options) {
    if (gAudioMode == 0) return options;
    AVAudioSessionCategoryOptions outOpts = (options | AVAudioSessionCategoryOptionMixWithOthers);
    NSString *bid = [NSBundle mainBundle].bundleIdentifier;
    if (gAudioMode == 2 && CSIsNavBundle(bid)) {
        outOpts |= AVAudioSessionCategoryOptionDuckOthers;
    }
    return outOpts;
}

static void CSHandleAudioPrefsChanged(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    CSReloadAudioMode();
}

%hook AVAudioSession

- (BOOL)setCategory:(AVAudioSessionCategory)category
        withOptions:(AVAudioSessionCategoryOptions)options
              error:(NSError **)outError {
    if ([category isEqualToString:AVAudioSessionCategoryPlayback] ||
        [category isEqualToString:AVAudioSessionCategoryPlayAndRecord]) {
        options = CSAdjustedOptions(options);
    }
    return %orig(category, options, outError);
}

- (BOOL)setCategory:(AVAudioSessionCategory)category
               mode:(AVAudioSessionMode)mode
            options:(AVAudioSessionCategoryOptions)options
              error:(NSError **)outError {
    if ([category isEqualToString:AVAudioSessionCategoryPlayback] ||
        [category isEqualToString:AVAudioSessionCategoryPlayAndRecord]) {
        options = CSAdjustedOptions(options);
    }
    return %orig(category, mode, options, outError);
}

%end

%ctor {
    @autoreleasepool {
        CSReloadAudioMode();
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            NULL,
            CSHandleAudioPrefsChanged,
            CFSTR("com.carsplit.tweak/prefsChanged"),
            NULL,
            CFNotificationSuspensionBehaviorDeliverImmediately
        );
    }
}
