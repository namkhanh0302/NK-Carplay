#ifndef CS_CONFIG_H
#define CS_CONFIG_H

#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString *const kCSPrefsDomain;
FOUNDATION_EXPORT NSString *const kCSPrefsChangedNotification;
FOUNDATION_EXPORT NSString *const kCSOpenOverlayNotification;

typedef NS_ENUM(NSInteger, CSLayoutMode) {
    CSLayoutModeSingle = 0,         // 1 full-screen pane
    CSLayoutModeTwoSideBySide = 1,  // 2 panes: Left | Right (adjustable splitX)
    CSLayoutModeThreeLeftBig = 2,   // 3 panes: Left (big) | Top-Right / Bottom-Right
    CSLayoutModeThreeRightBig = 3,  // 3 panes: Top-Left / Bottom-Left | Right (big)
    CSLayoutModeThreeColumns = 4,   // 3 vertical columns
    CSLayoutModeFourGrid = 5,       // 4 panes: 2x2 grid (adjustable splitX & splitY)
};

@interface CSConfig : NSObject

@property (nonatomic, assign) BOOL enabled;
@property (nonatomic, assign) BOOL keepAppsAwake;
@property (nonatomic, assign) BOOL showDockBar;
@property (nonatomic, assign) BOOL autoOpenOnCarPlayConnect;
@property (nonatomic, assign) BOOL dimPhoneScreenWhenActive;
@property (nonatomic, assign) CSLayoutMode layoutMode;

// Normalized split ratios (0.20 .. 0.80)
@property (nonatomic, assign) CGFloat splitX;
@property (nonatomic, assign) CGFloat splitY;
@property (nonatomic, assign) CGFloat thirdColumnSplit; // For 3-column mode (ratio of pane 1..2)

// Assigned bundle IDs for up to 4 panes (slot 0..3)
@property (nonatomic, strong) NSMutableArray<NSString *> *paneBundleIDs;

// Favorite apps shown first in the CarPlay picker dock
@property (nonatomic, strong) NSArray<NSString *> *favoriteBundleIDs;

// Optional hidden/blacklisted bundle prefixes
@property (nonatomic, strong) NSArray<NSString *> *excludedBundleIDs;

+ (instancetype)sharedConfig;
- (void)reload;
- (void)save;

- (NSUInteger)paneCountForMode:(CSLayoutMode)mode;
- (nullable NSString *)bundleIDForPaneIndex:(NSUInteger)index;
- (void)setBundleID:(nullable NSString *)bundleID forPaneIndex:(NSUInteger)index;

+ (NSString *)displayNameForLayoutMode:(CSLayoutMode)mode;

@end

NS_ASSUME_NONNULL_END

#endif
