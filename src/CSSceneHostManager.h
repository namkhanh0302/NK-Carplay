#ifndef CS_SCENE_HOST_MANAGER_H
#define CS_SCENE_HOST_MANAGER_H

#import <UIKit/UIKit.h>
#import "CSPrivateHeaders.h"

NS_ASSUME_NONNULL_BEGIN

@interface CSSceneHostEntry : NSObject
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *sceneID;
@property (nonatomic, strong, nullable) FBScene *scene;
@property (nonatomic, strong, nullable) _UIScenePresenter *presenter;
@property (nonatomic, strong, nullable) UIView *presentationView;
@property (nonatomic, assign) CGRect lastFrame;
@end

@interface CSSceneHostManager : NSObject

@property (nonatomic, strong, nullable) FBSDisplayConfiguration *targetDisplayConfig;

+ (instancetype)sharedManager;

- (nullable FBSDisplayConfiguration *)findCarPlayDisplayConfiguration;
- (nullable NSString *)displayNameForBundleID:(NSString *)bundleID;

- (nullable UIView *)hostBundleID:(NSString *)bundleID
                     forPaneIndex:(NSUInteger)paneIndex
                            frame:(CGRect)frame
                  statusMessageOut:(NSString * _Nullable * _Nullable)statusOut;

- (void)updateFrame:(CGRect)frame forPaneIndex:(NSUInteger)paneIndex;
- (void)setForeground:(BOOL)foreground forPaneIndex:(NSUInteger)paneIndex;
- (void)detachPaneIndex:(NSUInteger)paneIndex destroyScene:(BOOL)destroyScene;
- (void)detachAllScenes:(BOOL)destroyScenes;
- (BOOL)isHostingSceneIdentifier:(NSString *)sceneIdentifier;

@end

NS_ASSUME_NONNULL_END

#endif
