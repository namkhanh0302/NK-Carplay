#ifndef CS_LAYOUT_ENGINE_H
#define CS_LAYOUT_ENGINE_H

#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import "CSConfig.h"

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, CSSplitterAxis) {
    CSSplitterAxisVertical = 0,
    CSSplitterAxisHorizontal = 1,
    CSSplitterAxisCross = 2, // Center crosshair for 2x2 grid
};

@interface CSSplitterSpec : NSObject
@property (nonatomic, assign) NSInteger splitterID;
@property (nonatomic, assign) CSSplitterAxis axis;
@property (nonatomic, assign) CGRect frame;
@end

@interface CSLayoutEngine : NSObject

@property (nonatomic, assign) CGFloat gap;

- (NSArray<NSValue *> *)paneFramesForBounds:(CGRect)bounds
                                       mode:(CSLayoutMode)mode
                                     splitX:(CGFloat)splitX
                                     splitY:(CGFloat)splitY
                           thirdColumnSplit:(CGFloat)thirdColumnSplit
                              maximizedPane:(NSInteger)maximizedPane;

- (NSArray<CSSplitterSpec *> *)splitterSpecsForBounds:(CGRect)bounds
                                                 mode:(CSLayoutMode)mode
                                               splitX:(CGFloat)splitX
                                               splitY:(CGFloat)splitY
                                     thirdColumnSplit:(CGFloat)thirdColumnSplit
                                        maximizedPane:(NSInteger)maximizedPane;

@end

NS_ASSUME_NONNULL_END

#endif
