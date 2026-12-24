#ifndef CS_THERMAL_MANAGER_H
#define CS_THERMAL_MANAGER_H

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@protocol CSThermalManagerDelegate <NSObject>
- (void)thermalStateDidChange:(NSProcessInfoThermalState)state statusText:(NSString *)statusText;
@end

@interface CSThermalManager : NSObject

@property (nonatomic, weak, nullable) id<CSThermalManagerDelegate> delegate;
@property (nonatomic, assign, readonly) NSProcessInfoThermalState currentState;
@property (nonatomic, assign, readonly) BOOL ecoThrottlingActive;
@property (nonatomic, assign, readonly) BOOL phoneScreenDimmed;

+ (instancetype)sharedManager;

- (void)startMonitoring;
- (void)stopMonitoring;

- (void)applyPhoneScreenDimmingIfEnabled:(BOOL)overlayVisible;
- (void)restorePhoneScreenBrightnessIfNeeded;

- (BOOL)shouldKeepPaneAwake:(NSUInteger)paneIndex
              activeVisible:(BOOL)activeVisible
              maximizedPane:(NSInteger)maximizedPane;

- (UIColor *)indicatorColorForCurrentState;
- (NSString *)shortLabelForCurrentState;
- (NSString *)descriptionForState:(NSProcessInfoThermalState)state;

@end

NS_ASSUME_NONNULL_END

#endif
