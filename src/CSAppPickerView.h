#ifndef CS_APP_PICKER_VIEW_H
#define CS_APP_PICKER_VIEW_H

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface CSAppInfo : NSObject
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic, strong, nullable) UIImage *icon;
@property (nonatomic, assign) BOOL isFavorite;
@end

@class CSAppPickerView;

@protocol CSAppPickerViewDelegate <NSObject>
- (void)appPicker:(CSAppPickerView *)picker didSelectApp:(CSAppInfo *)appInfo forPaneIndex:(NSUInteger)paneIndex;
- (void)appPickerDidCancel:(CSAppPickerView *)picker;
@end

@interface CSAppPickerView : UIView

@property (nonatomic, assign) NSUInteger targetPaneIndex;
@property (nonatomic, weak, nullable) id<CSAppPickerViewDelegate> delegate;

- (void)reloadInstalledApps;

@end

NS_ASSUME_NONNULL_END

#endif
