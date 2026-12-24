#ifndef CS_VOICE_COMMAND_MANAGER_H
#define CS_VOICE_COMMAND_MANAGER_H

#import <Foundation/Foundation.h>
#import "CSConfig.h"

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, CSVoiceActionType) {
    CSVoiceActionNone = 0,
    CSVoiceActionSetLayout,
    CSVoiceActionOpenAppInPane,
    CSVoiceActionMaximizePane,
    CSVoiceActionRestoreLayout,
    CSVoiceActionClosePane,
    CSVoiceActionReloadPane,
    CSVoiceActionResetSplits,
    CSVoiceActionHideOverlay,
    CSVoiceActionShowOverlay,
    CSVoiceActionSetAudioMode,
    CSVoiceActionToggleDimPhone,
};

@interface CSVoiceCommand : NSObject
@property (nonatomic, assign) CSVoiceActionType type;
@property (nonatomic, assign) NSInteger paneIndex; // 0..3 or -1 if unspecified
@property (nonatomic, assign) CSLayoutMode layoutMode;
@property (nonatomic, assign) CSAudioFocusMode audioMode;
@property (nonatomic, copy, nullable) NSString *bundleID;
@property (nonatomic, copy) NSString *feedbackMessage;
@end

@protocol CSVoiceCommandManagerDelegate <NSObject>
- (void)voiceManagerDidUpdateListening:(BOOL)listening;
- (void)voiceManagerDidUpdateTranscript:(NSString *)transcript;
- (void)voiceManagerDidRecognizeCommand:(CSVoiceCommand *)command;
- (void)voiceManagerDidFailWithMessage:(NSString *)message;
@end

@interface CSVoiceCommandManager : NSObject

@property (nonatomic, weak, nullable) id<CSVoiceCommandManagerDelegate> delegate;
@property (nonatomic, assign, readonly) BOOL listening;

+ (instancetype)sharedManager;

- (void)toggleListening;
- (void)startListening;
- (void)stopListening;

- (CSVoiceCommand *)parseVietnameseTranscript:(NSString *)transcript;
- (nullable CSVoiceCommand *)commandFromURLDictionary:(NSDictionary *)dict;

@end

NS_ASSUME_NONNULL_END

#endif
