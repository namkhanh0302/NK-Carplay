#import "CSConfig.h"
#import "CSPaths.h"
#import <math.h>

NSString *const kCSPrefsDomain = @"com.carsplit.tweak";
NSString *const kCSPrefsChangedNotification = @"com.carsplit.tweak/prefsChanged";
NSString *const kCSOpenOverlayNotification = @"com.carsplit.tweak/toggleOverlay";
NSString *const kCSCommandNotification = @"com.carsplit.tweak/executeCommand";
NSString *const kCSCommandFilePathKey = @"/var/mobile/Library/Preferences/com.carsplit.tweak.cmd.plist";

static CGFloat CSClampRatio(CGFloat value) {
    if (isnan(value) || value <= 0.0) return 0.5;
    if (value < 0.2) return 0.2;
    if (value > 0.8) return 0.8;
    return value;
}

@implementation CSConfig

+ (instancetype)sharedConfig {
    static CSConfig *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[CSConfig alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _paneBundleIDs = [NSMutableArray arrayWithObjects:@"", @"", @"", @"", nil];
        [self reload];
    }
    return self;
}

- (NSString *)prefsFilePath {
    return CSPrefsFilePath();
}

- (void)reload {
    NSDictionary *dict = [NSDictionary dictionaryWithContentsOfFile:[self prefsFilePath]];
    if (!dict) {
        dict = @{};
    }

    _enabled = dict[@"enabled"] ? [dict[@"enabled"] boolValue] : YES;
    _keepAppsAwake = dict[@"keepAppsAwake"] ? [dict[@"keepAppsAwake"] boolValue] : YES;
    _showDockBar = dict[@"showDockBar"] ? [dict[@"showDockBar"] boolValue] : YES;
    _autoOpenOnCarPlayConnect = dict[@"autoOpenOnCarPlayConnect"] ? [dict[@"autoOpenOnCarPlayConnect"] boolValue] : NO;
    _dimPhoneScreenWhenActive = dict[@"dimPhoneScreenWhenActive"] ? [dict[@"dimPhoneScreenWhenActive"] boolValue] : YES;
    _dimmedBrightnessLevel = dict[@"dimmedBrightnessLevel"]
        ? MIN(MAX([dict[@"dimmedBrightnessLevel"] doubleValue], 0.02), 0.50)
        : 0.08;
    _autoThermalProtection = dict[@"autoThermalProtection"] ? [dict[@"autoThermalProtection"] boolValue] : YES;
    _voiceCommandsEnabled = dict[@"voiceCommandsEnabled"] ? [dict[@"voiceCommandsEnabled"] boolValue] : YES;

    NSInteger audioMode = dict[@"audioFocusMode"] ? [dict[@"audioFocusMode"] integerValue] : CSAudioFocusModeNavDucking;
    if (audioMode < CSAudioFocusModeStandard || audioMode > CSAudioFocusModeNavDucking) {
        audioMode = CSAudioFocusModeNavDucking;
    }
    _audioFocusMode = (CSAudioFocusMode)audioMode;

    NSInteger mode = dict[@"layoutMode"] ? [dict[@"layoutMode"] integerValue] : CSLayoutModeTwoSideBySide;
    if (mode < CSLayoutModeSingle || mode > CSLayoutModeFourGrid) {
        mode = CSLayoutModeTwoSideBySide;
    }
    _layoutMode = (CSLayoutMode)mode;

    _splitX = dict[@"splitX"] ? CSClampRatio([dict[@"splitX"] doubleValue]) : 0.5;
    _splitY = dict[@"splitY"] ? CSClampRatio([dict[@"splitY"] doubleValue]) : 0.5;
    _thirdColumnSplit = dict[@"thirdColumnSplit"] ? CSClampRatio([dict[@"thirdColumnSplit"] doubleValue]) : 0.66;

    NSArray *savedPanes = [dict[@"paneBundleIDs"] isKindOfClass:[NSArray class]] ? dict[@"paneBundleIDs"] : nil;
    [_paneBundleIDs removeAllObjects];
    for (NSUInteger i = 0; i < 4; i++) {
        NSString *bid = (savedPanes && i < savedPanes.count && [savedPanes[i] isKindOfClass:[NSString class]])
            ? savedPanes[i]
            : @"";
        [_paneBundleIDs addObject:bid];
    }

    if ([dict[@"favoriteBundleIDs"] isKindOfClass:[NSArray class]]) {
        _favoriteBundleIDs = dict[@"favoriteBundleIDs"];
    } else {
        _favoriteBundleIDs = @[
            @"com.google.Maps",
            @"com.apple.Maps",
            @"com.vietmap.s2",
            @"com.google.ios.youtube",
            @"com.spotify.client",
            @"com.apple.Music",
            @"com.waze.iphone",
            @"vn.com.vng.zingalo",
        ];
    }

    if ([dict[@"excludedBundleIDs"] isKindOfClass:[NSArray class]]) {
        _excludedBundleIDs = dict[@"excludedBundleIDs"];
    } else {
        _excludedBundleIDs = @[
            @"com.apple.springboard",
            @"com.apple.CarPlayApp",
            @"com.carsplit.app",
        ];
    }

    if ([dict[@"audioFocusApps"] isKindOfClass:[NSArray class]]) {
        _audioFocusApps = dict[@"audioFocusApps"];
    } else {
        _audioFocusApps = @[
            @"com.google.Maps",
            @"com.apple.Maps",
            @"com.waze.iphone",
            @"com.vietmap.s2",
            @"com.google.ios.youtube",
            @"com.spotify.client",
            @"com.apple.Music",
            @"com.zing.mp3",
            @"com.nct.NhacCuaTui",
        ];
    }
}

- (void)save {
    NSMutableDictionary *dict = [[NSDictionary dictionaryWithContentsOfFile:[self prefsFilePath]] mutableCopy];
    if (!dict) {
        dict = [NSMutableDictionary dictionary];
    }

    dict[@"enabled"] = @(self.enabled);
    dict[@"keepAppsAwake"] = @(self.keepAppsAwake);
    dict[@"showDockBar"] = @(self.showDockBar);
    dict[@"autoOpenOnCarPlayConnect"] = @(self.autoOpenOnCarPlayConnect);
    dict[@"dimPhoneScreenWhenActive"] = @(self.dimPhoneScreenWhenActive);
    dict[@"dimmedBrightnessLevel"] = @(self.dimmedBrightnessLevel);
    dict[@"autoThermalProtection"] = @(self.autoThermalProtection);
    dict[@"voiceCommandsEnabled"] = @(self.voiceCommandsEnabled);
    dict[@"audioFocusMode"] = @(self.audioFocusMode);
    dict[@"layoutMode"] = @(self.layoutMode);
    dict[@"splitX"] = @(CSClampRatio(self.splitX));
    dict[@"splitY"] = @(CSClampRatio(self.splitY));
    dict[@"thirdColumnSplit"] = @(CSClampRatio(self.thirdColumnSplit));
    dict[@"paneBundleIDs"] = [self.paneBundleIDs copy];
    dict[@"favoriteBundleIDs"] = self.favoriteBundleIDs ?: @[];
    dict[@"excludedBundleIDs"] = self.excludedBundleIDs ?: @[];
    dict[@"audioFocusApps"] = self.audioFocusApps ?: @[];

    NSString *path = [self prefsFilePath];
    NSString *dir = [path stringByDeletingLastPathComponent];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    [dict writeToFile:path atomically:YES];
}

- (NSUInteger)paneCountForMode:(CSLayoutMode)mode {
    switch (mode) {
        case CSLayoutModeSingle:        return 1;
        case CSLayoutModeTwoSideBySide: return 2;
        case CSLayoutModeThreeLeftBig:  return 3;
        case CSLayoutModeThreeRightBig: return 3;
        case CSLayoutModeThreeColumns:  return 3;
        case CSLayoutModeFourGrid:      return 4;
    }
    return 2;
}

- (nullable NSString *)bundleIDForPaneIndex:(NSUInteger)index {
    if (index >= self.paneBundleIDs.count) return nil;
    NSString *bid = self.paneBundleIDs[index];
    return bid.length > 0 ? bid : nil;
}

- (void)setBundleID:(nullable NSString *)bundleID forPaneIndex:(NSUInteger)index {
    if (index >= self.paneBundleIDs.count) return;
    self.paneBundleIDs[index] = bundleID ?: @"";
    [self save];
}

+ (NSString *)displayNameForLayoutMode:(CSLayoutMode)mode {
    switch (mode) {
        case CSLayoutModeSingle:        return @"1 ô (Toàn màn hình)";
        case CSLayoutModeTwoSideBySide: return @"2 ô (Trái | Phải)";
        case CSLayoutModeThreeLeftBig:  return @"3 ô (1 Lớn Trái | 2 Phải)";
        case CSLayoutModeThreeRightBig: return @"3 ô (2 Trái | 1 Lớn Phải)";
        case CSLayoutModeThreeColumns:  return @"3 ô (3 Cột dọc)";
        case CSLayoutModeFourGrid:      return @"4 ô (Lưới 2×2)";
    }
    return @"2 ô";
}

+ (NSString *)shortNameForAudioFocusMode:(CSAudioFocusMode)mode {
    switch (mode) {
        case CSAudioFocusModeStandard:   return @"Std";
        case CSAudioFocusModeMixAll:     return @"Mix";
        case CSAudioFocusModeNavDucking: return @"Duck";
    }
    return @"Std";
}

+ (NSString *)displayNameForAudioFocusMode:(CSAudioFocusMode)mode {
    switch (mode) {
        case CSAudioFocusModeStandard:   return @"Mặc định iOS";
        case CSAudioFocusModeMixAll:     return @"Trộn âm thanh (Phát song song)";
        case CSAudioFocusModeNavDucking: return @"Chỉ đường ưu tiên (Tự giảm nhạc)";
    }
    return @"Mặc định iOS";
}

@end
