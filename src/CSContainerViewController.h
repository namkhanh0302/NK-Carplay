#ifndef CS_CONTAINER_VIEW_CONTROLLER_H
#define CS_CONTAINER_VIEW_CONTROLLER_H

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface CSContainerViewController : UIViewController

@property (nonatomic, copy, nullable) void (^onRequestHide)(void);

- (void)applyConfigurationAndReloadScenes:(BOOL)reloadScenes;
- (void)shutdownScenes;

@end

NS_ASSUME_NONNULL_END

#endif
