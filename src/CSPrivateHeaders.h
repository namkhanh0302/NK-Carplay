#ifndef CS_PRIVATE_HEADERS_H
#define CS_PRIVATE_HEADERS_H

#import <UIKit/UIKit.h>

/*
 * Minimal forward declarations for iOS 15-16 private FrontBoard / SpringBoard APIs.
 * IMPORTANT: Private selectors can differ slightly between iOS 15.x and 16.x builds.
 * Call sites in CSSceneHostManager.m and Tweak.x guard optional selectors with
 * respondsToSelector: and NSClassFromString(...) so missing symbols degrade safely
 * instead of crashing SpringBoard / CarPlayApp.
 */

@interface FBSDisplayIdentity : NSObject <NSCopying>
@property (nonatomic, readonly, getter=isCarDisplay) BOOL carDisplay;
@property (nonatomic, readonly, getter=isMainDisplay) BOOL mainDisplay;
@property (nonatomic, readonly, getter=isExternal) BOOL external;
@property (nonatomic, readonly) NSInteger type;
@end

@interface FBSDisplayConfiguration : NSObject
@property (nonatomic, readonly, strong) FBSDisplayIdentity *identity;
@property (nonatomic, readonly) CGRect bounds;
@property (nonatomic, readonly) CGFloat scale;
@end

@interface FBSSceneIdentity : NSObject
+ (instancetype)identityForIdentifier:(NSString *)identifier;
@property (nonatomic, copy, readonly) NSString *identifier;
@end

@interface FBSSceneSettings : NSObject <NSCopying, NSMutableCopying>
@property (nonatomic, readonly) CGRect frame;
@property (nonatomic, readonly) UIInterfaceOrientation interfaceOrientation;
@property (nonatomic, readonly, getter=isForeground) BOOL foreground;
@end

@interface FBSMutableSceneSettings : FBSSceneSettings
@property (nonatomic, assign) CGRect frame;
@property (nonatomic, assign) UIInterfaceOrientation interfaceOrientation;
@property (nonatomic, assign, getter=isForeground) BOOL foreground;
@property (nonatomic, assign, getter=isOccluded) BOOL occluded;
@property (nonatomic, assign) CGFloat level;
@property (nonatomic, strong) FBSDisplayConfiguration *displayConfiguration;
@end

@interface FBSSceneDefinition : NSObject
@property (nonatomic, copy) FBSSceneIdentity *identity;
@property (nonatomic, strong) id clientIdentity;
@property (nonatomic, strong) id specification;
@end

@interface FBSSceneClientIdentity : NSObject
+ (instancetype)identityForBundleID:(NSString *)bundleID;
@end

@interface UIApplicationSceneSpecification : NSObject
+ (instancetype)specification;
@end

@interface FBSSceneParameters : NSObject
+ (instancetype)parametersForSpecification:(id)spec;
@property (nonatomic, copy) FBSSceneSettings *settings;
@end

@interface FBScene : NSObject
@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, readonly) id uiPresentationManager;
- (void)updateSettingsWithBlock:(void (^)(FBSMutableSceneSettings *settings))block;
- (void)invalidate;
@end

@interface _UIScenePresenter : NSObject
@property (nonatomic, readonly, strong) UIView *presentationView;
- (void)activate;
- (void)deactivate;
- (void)invalidate;
- (void)modifyPresentationContext:(void (^)(id context))block;
@end

@interface _UIScenePresentationManager : NSObject
- (_UIScenePresenter *)createPresenterWithIdentifier:(NSString *)identifier;
- (_UIScenePresenter *)createPresenterWithIdentifier:(NSString *)identifier priority:(NSInteger)priority;
@end

@interface FBSceneManager : NSObject
+ (instancetype)sharedInstance;
- (FBScene *)sceneWithIdentifier:(NSString *)identifier;
- (FBScene *)createSceneWithDefinition:(FBSSceneDefinition *)definition initialParameters:(FBSSceneParameters *)params;
- (void)destroyScene:(NSString *)identifier withTransitionContext:(id)context;
@end

@interface FBProcessManager : NSObject
+ (instancetype)sharedInstance;
- (id)processForPID:(pid_t)pid;
- (NSArray *)processesForBundleIdentifier:(NSString *)bundleID;
@end

@interface FBDisplayManager : NSObject
+ (instancetype)sharedInstance;
@property (nonatomic, readonly, copy) NSSet<FBSDisplayConfiguration *> *connectedConfigurations;
@end

@interface LSApplicationProxy : NSObject
@property (nonatomic, readonly) NSString *applicationIdentifier;
@property (nonatomic, readonly) NSString *localizedName;
@property (nonatomic, readonly) NSString *applicationType;
@property (nonatomic, readonly) NSArray<NSString *> *appTags;
+ (instancetype)applicationProxyForIdentifier:(NSString *)identifier;
@end

@interface LSApplicationWorkspace : NSObject
+ (instancetype)defaultWorkspace;
- (NSArray<LSApplicationProxy *> *)allInstalledApplications;
- (BOOL)openApplicationWithBundleID:(NSString *)bundleID;
@end

@interface UIImage (CSPrivateIcon)
+ (UIImage *)_applicationIconImageForBundleIdentifier:(NSString *)bundleID format:(int)format scale:(CGFloat)scale;
@end

@interface UIWindow (CSPrivateWindow)
- (void)_setSecure:(BOOL)secure;
@end

@interface SBApplication : NSObject
@property (nonatomic, readonly, copy) NSString *bundleIdentifier;
@property (nonatomic, readonly, copy) NSString *displayName;
@end

@interface SBApplicationController : NSObject
+ (instancetype)sharedInstance;
- (SBApplication *)applicationWithBundleIdentifier:(NSString *)bundleID;
@end

@interface UIApplication (CSPrivateCarPlay)
- (void)launchApplicationWithIdentifier:(NSString *)identifier suspended:(BOOL)suspended;
@end

@interface BKSDisplayBrightness : NSObject
@end

#endif
