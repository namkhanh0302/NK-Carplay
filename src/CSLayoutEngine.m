#import "CSLayoutEngine.h"
#import <UIKit/UIKit.h>

static const CGFloat kCSSplitterThickness = 14.0;

@implementation CSSplitterSpec
@end

@implementation CSLayoutEngine

- (instancetype)init {
    self = [super init];
    if (self) {
        _gap = 6.0;
    }
    return self;
}

- (CGFloat)clamp:(CGFloat)value {
    if (isnan(value)) return 0.5;
    return MIN(MAX(value, 0.22), 0.78);
}

- (NSArray<NSValue *> *)paneFramesForBounds:(CGRect)bounds
                                       mode:(CSLayoutMode)mode
                                     splitX:(CGFloat)splitX
                                     splitY:(CGFloat)splitY
                           thirdColumnSplit:(CGFloat)thirdColumnSplit
                              maximizedPane:(NSInteger)maximizedPane {
    CGFloat W = CGRectGetWidth(bounds);
    CGFloat H = CGRectGetHeight(bounds);
    CGFloat ox = CGRectGetMinX(bounds);
    CGFloat oy = CGRectGetMinY(bounds);
    CGFloat g = self.gap;

    CGFloat rx = [self clamp:splitX];
    CGFloat ry = [self clamp:splitY];
    CGFloat rt = MIN(MAX(thirdColumnSplit, MAX(rx + 0.16, 0.40)), 0.84);

    if (maximizedPane >= 0 && mode != CSLayoutModeSingle) {
        return @[[NSValue valueWithCGRect:bounds]];
    }

    switch (mode) {
        case CSLayoutModeSingle: {
            return @[[NSValue valueWithCGRect:bounds]];
        }

        case CSLayoutModeTwoSideBySide: {
            CGFloat leftW = floor((W - g) * rx);
            CGFloat rightW = W - g - leftW;
            CGRect r0 = CGRectMake(ox, oy, leftW, H);
            CGRect r1 = CGRectMake(ox + leftW + g, oy, rightW, H);
            return @[
                [NSValue valueWithCGRect:r0],
                [NSValue valueWithCGRect:r1],
            ];
        }

        case CSLayoutModeThreeLeftBig: {
            CGFloat leftW = floor((W - g) * rx);
            CGFloat rightW = W - g - leftW;
            CGFloat topH = floor((H - g) * ry);
            CGFloat botH = H - g - topH;
            CGRect r0 = CGRectMake(ox, oy, leftW, H);
            CGRect r1 = CGRectMake(ox + leftW + g, oy, rightW, topH);
            CGRect r2 = CGRectMake(ox + leftW + g, oy + topH + g, rightW, botH);
            return @[
                [NSValue valueWithCGRect:r0],
                [NSValue valueWithCGRect:r1],
                [NSValue valueWithCGRect:r2],
            ];
        }

        case CSLayoutModeThreeRightBig: {
            CGFloat leftW = floor((W - g) * rx);
            CGFloat rightW = W - g - leftW;
            CGFloat topH = floor((H - g) * ry);
            CGFloat botH = H - g - topH;
            CGRect r0 = CGRectMake(ox, oy, leftW, topH);
            CGRect r1 = CGRectMake(ox, oy + topH + g, leftW, botH);
            CGRect r2 = CGRectMake(ox + leftW + g, oy, rightW, H);
            return @[
                [NSValue valueWithCGRect:r0],
                [NSValue valueWithCGRect:r1],
                [NSValue valueWithCGRect:r2],
            ];
        }

        case CSLayoutModeThreeColumns: {
            CGFloat usableW = W - 2.0 * g;
            CGFloat w0 = floor(usableW * MIN(rx, rt - 0.16));
            CGFloat x1 = ox + w0 + g;
            CGFloat w1 = floor(usableW * (rt - (w0 / MAX(usableW, 1.0))));
            CGFloat w2 = MAX(60.0, W - w0 - w1 - 2.0 * g);
            CGRect r0 = CGRectMake(ox, oy, w0, H);
            CGRect r1 = CGRectMake(x1, oy, w1, H);
            CGRect r2 = CGRectMake(x1 + w1 + g, oy, w2, H);
            return @[
                [NSValue valueWithCGRect:r0],
                [NSValue valueWithCGRect:r1],
                [NSValue valueWithCGRect:r2],
            ];
        }

        case CSLayoutModeFourGrid: {
            CGFloat leftW = floor((W - g) * rx);
            CGFloat rightW = W - g - leftW;
            CGFloat topH = floor((H - g) * ry);
            CGFloat botH = H - g - topH;
            CGRect r0 = CGRectMake(ox, oy, leftW, topH);
            CGRect r1 = CGRectMake(ox + leftW + g, oy, rightW, topH);
            CGRect r2 = CGRectMake(ox, oy + topH + g, leftW, botH);
            CGRect r3 = CGRectMake(ox + leftW + g, oy + topH + g, rightW, botH);
            return @[
                [NSValue valueWithCGRect:r0],
                [NSValue valueWithCGRect:r1],
                [NSValue valueWithCGRect:r2],
                [NSValue valueWithCGRect:r3],
            ];
        }
    }
    return @[[NSValue valueWithCGRect:bounds]];
}

- (NSArray<CSSplitterSpec *> *)splitterSpecsForBounds:(CGRect)bounds
                                                 mode:(CSLayoutMode)mode
                                               splitX:(CGFloat)splitX
                                               splitY:(CGFloat)splitY
                                     thirdColumnSplit:(CGFloat)thirdColumnSplit
                                        maximizedPane:(NSInteger)maximizedPane {
    if (maximizedPane >= 0 || mode == CSLayoutModeSingle) {
        return @[];
    }

    NSMutableArray<CSSplitterSpec *> *specs = [NSMutableArray array];
    NSArray<NSValue *> *frames = [self paneFramesForBounds:bounds
                                                      mode:mode
                                                    splitX:splitX
                                                    splitY:splitY
                                          thirdColumnSplit:thirdColumnSplit
                                             maximizedPane:-1];
    CGFloat g = self.gap;
    CGFloat t = kCSSplitterThickness;

    if (mode == CSLayoutModeTwoSideBySide && frames.count == 2) {
        CGRect r0 = [frames[0] CGRectValue];
        CSSplitterSpec *vx = [CSSplitterSpec new];
        vx.splitterID = 1;
        vx.axis = CSSplitterAxisVertical;
        vx.frame = CGRectMake(CGRectGetMaxX(r0) + g * 0.5 - t * 0.5, CGRectGetMinY(bounds), t, CGRectGetHeight(bounds));
        [specs addObject:vx];
    } else if (mode == CSLayoutModeThreeLeftBig && frames.count == 3) {
        CGRect r0 = [frames[0] CGRectValue];
        CGRect r1 = [frames[1] CGRectValue];

        CSSplitterSpec *vx = [CSSplitterSpec new];
        vx.splitterID = 1;
        vx.axis = CSSplitterAxisVertical;
        vx.frame = CGRectMake(CGRectGetMaxX(r0) + g * 0.5 - t * 0.5, CGRectGetMinY(bounds), t, CGRectGetHeight(bounds));
        [specs addObject:vx];

        CSSplitterSpec *hy = [CSSplitterSpec new];
        hy.splitterID = 2;
        hy.axis = CSSplitterAxisHorizontal;
        hy.frame = CGRectMake(CGRectGetMinX(r1), CGRectGetMaxY(r1) + g * 0.5 - t * 0.5, CGRectGetWidth(r1), t);
        [specs addObject:hy];
    } else if (mode == CSLayoutModeThreeRightBig && frames.count == 3) {
        CGRect r0 = [frames[0] CGRectValue];

        CSSplitterSpec *vx = [CSSplitterSpec new];
        vx.splitterID = 1;
        vx.axis = CSSplitterAxisVertical;
        vx.frame = CGRectMake(CGRectGetMaxX(r0) + g * 0.5 - t * 0.5, CGRectGetMinY(bounds), t, CGRectGetHeight(bounds));
        [specs addObject:vx];

        CSSplitterSpec *hy = [CSSplitterSpec new];
        hy.splitterID = 2;
        hy.axis = CSSplitterAxisHorizontal;
        hy.frame = CGRectMake(CGRectGetMinX(r0), CGRectGetMaxY(r0) + g * 0.5 - t * 0.5, CGRectGetWidth(r0), t);
        [specs addObject:hy];
    } else if (mode == CSLayoutModeThreeColumns && frames.count == 3) {
        CGRect r0 = [frames[0] CGRectValue];
        CGRect r1 = [frames[1] CGRectValue];

        CSSplitterSpec *v1 = [CSSplitterSpec new];
        v1.splitterID = 1;
        v1.axis = CSSplitterAxisVertical;
        v1.frame = CGRectMake(CGRectGetMaxX(r0) + g * 0.5 - t * 0.5, CGRectGetMinY(bounds), t, CGRectGetHeight(bounds));
        [specs addObject:v1];

        CSSplitterSpec *v2 = [CSSplitterSpec new];
        v2.splitterID = 3;
        v2.axis = CSSplitterAxisVertical;
        v2.frame = CGRectMake(CGRectGetMaxX(r1) + g * 0.5 - t * 0.5, CGRectGetMinY(bounds), t, CGRectGetHeight(bounds));
        [specs addObject:v2];
    } else if (mode == CSLayoutModeFourGrid && frames.count == 4) {
        CGRect r0 = [frames[0] CGRectValue];
        CGFloat cx = CGRectGetMaxX(r0) + g * 0.5;
        CGFloat cy = CGRectGetMaxY(r0) + g * 0.5;

        CSSplitterSpec *vx = [CSSplitterSpec new];
        vx.splitterID = 1;
        vx.axis = CSSplitterAxisVertical;
        vx.frame = CGRectMake(cx - t * 0.5, CGRectGetMinY(bounds), t, CGRectGetHeight(bounds));
        [specs addObject:vx];

        CSSplitterSpec *hy = [CSSplitterSpec new];
        hy.splitterID = 2;
        hy.axis = CSSplitterAxisHorizontal;
        hy.frame = CGRectMake(CGRectGetMinX(bounds), cy - t * 0.5, CGRectGetWidth(bounds), t);
        [specs addObject:hy];

        CSSplitterSpec *cross = [CSSplitterSpec new];
        cross.splitterID = 4;
        cross.axis = CSSplitterAxisCross;
        cross.frame = CGRectMake(cx - 20.0, cy - 20.0, 40.0, 40.0);
        [specs addObject:cross];
    }

    return specs;
}

@end
