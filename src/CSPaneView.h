#ifndef CS_PANE_VIEW_H
#define CS_PANE_VIEW_H

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@class CSPaneView;

@protocol CSPaneViewDelegate <NSObject>
- (void)paneViewDidRequestPickApp:(CSPaneView *)paneView;
- (void)paneViewDidRequestToggleMaximize:(CSPaneView *)paneView;
- (void)paneViewDidRequestReload:(CSPaneView *)paneView;
- (void)paneViewDidRequestClose:(CSPaneView *)paneView;
@end

@interface CSPaneView : UIView

@property (nonatomic, assign, readonly) NSUInteger paneIndex;
@property (nonatomic, copy, nullable) NSString *bundleID;
@property (nonatomic, copy, nullable) NSString *appName;
@property (nonatomic, assign) BOOL maximized;
@property (nonatomic, assign) BOOL compactHeader;
@property (nonatomic, weak, nullable) id<CSPaneViewDelegate> delegate;
@property (nonatomic, strong, readonly) UIView *sceneContainerView;

- (instancetype)initWithPaneIndex:(NSUInteger)paneIndex;
- (void)attachHostedView:(nullable UIView *)hostedView;
- (void)showStatusMessage:(nullable NSString *)message;

@end

NS_ASSUME_NONNULL_END

#endif
