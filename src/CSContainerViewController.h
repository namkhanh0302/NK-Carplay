#ifndef CS_CONTAINER_VIEW_CONTROLLER_H
#define CS_CONTAINER_VIEW_CONTROLLER_H

#import <UIKit/UIKit.h>
#import "CSVoiceCommandManager.h"

NS_ASSUME_NONNULL_BEGIN

@interface CSContainerViewController : UIViewController

@property (nonatomic, copy, nullable) void (^onRequestHide)(void);
@property (nonatomic, copy, nullable) void (^onRequestShow)(void);

- (void)applyConfigurationAndReloadScenes:(BOOL)reloadScenes;
- (void)executeVoiceCommand:(CSVoiceCommand *)command;
- (void)showToast:(NSString *)message duration:(NSTimeInterval)duration;
- (void)shutdownScenes;

@end

NS_ASSUME_NONNULL_END

#endif
