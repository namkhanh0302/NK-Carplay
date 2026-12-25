#ifndef CS_SCENE_HOST_MANAGER_H
#define CS_SCENE_HOST_MANAGER_H

#import <UIKit/UIKit.h>
#import "CSPrivateHeaders.h"

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString *const kCSHostsUpdatedNotification;

@interface CSSceneHostEntry : NSObject
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *sceneID;
@property (nonatomic, strong, nullable) FBScene *scene;
@property (nonatomic, strong, nullable) _UIScenePresenter *presenter;
@property (nonatomic, strong, nullable) UIView *presentationView;
@property (nonatomic, assign) uint32_t contextID;
@property (nonatomic, assign) CGRect lastFrame;
@property (nonatomic, copy, nullable) NSString *statusText;
@end

@interface CSSceneHostManager : NSObject

@property (nonatomic, strong, nullable) FBSDisplayConfiguration *targetDisplayConfig;
@property (nonatomic, assign, readonly) BOOL isClientMode;

+ (instancetype)sharedManager;

- (nullable FBSDisplayConfiguration *)findCarPlayDisplayConfiguration;
- (nullable NSString *)displayNameForBundleID:(NSString *)bundleID;

- (nullable UIView *)hostBundleID:(NSString *)bundleID
                     forPaneIndex:(NSUInteger)paneIndex
                            frame:(CGRect)frame
                 statusMessageOut:(NSString * _Nullable * _Nullable)statusOut;

// Server-side (SpringBoard) IPC handlers for CarSplit.app client
- (void)serverHandleHostBundleID:(NSString *)bundleID forPaneIndex:(NSUInteger)paneIndex size:(CGSize)size;
- (void)serverHandleResizePaneIndex:(NSUInteger)paneIndex size:(CGSize)size;
- (void)serverHandleClosePaneIndex:(NSUInteger)paneIndex;

- (void)updateFrame:(CGRect)frame forPaneIndex:(NSUInteger)paneIndex;
- (void)setForeground:(BOOL)foreground forPaneIndex:(NSUInteger)paneIndex;
- (void)detachPaneIndex:(NSUInteger)paneIndex destroyScene:(BOOL)destroyScene;
- (void)detachAllScenes:(BOOL)destroyScenes;
- (BOOL)isHostingSceneIdentifier:(NSString *)sceneIdentifier;

@end

NS_ASSUME_NONNULL_END

#endif
