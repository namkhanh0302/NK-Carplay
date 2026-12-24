#ifndef CS_AUDIO_FOCUS_MANAGER_H
#define CS_AUDIO_FOCUS_MANAGER_H

#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import "CSConfig.h"

NS_ASSUME_NONNULL_BEGIN

@interface CSAudioFocusManager : NSObject

+ (instancetype)sharedManager;

- (AVAudioSessionCategoryOptions)effectiveOptionsForOriginal:(AVAudioSessionCategoryOptions)options
                                                    bundleID:(nullable NSString *)bundleID
                                                        mode:(CSAudioFocusMode)mode;
- (void)applySpringBoardSessionPolicy;
- (CSAudioFocusMode)cycleAudioFocusMode;
- (BOOL)isNavigationBundleID:(nullable NSString *)bundleID;

@end

NS_ASSUME_NONNULL_END

#endif
