#import "CSContainerViewController.h"
#import "CSConfig.h"
#import "CSLayoutEngine.h"
#import "CSPaneView.h"
#import "CSAppPickerView.h"
#import "CSSceneHostManager.h"

@interface CSSplitterHandleView : UIView
@property (nonatomic, assign) NSInteger splitterID;
@property (nonatomic, assign) CSSplitterAxis axis;
@property (nonatomic, strong) UIView *gripView;
@end

@implementation CSSplitterHandleView

- (instancetype)initWithAxis:(CSSplitterAxis)axis splitterID:(NSInteger)splitterID {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        _axis = axis;
        _splitterID = splitterID;
        self.backgroundColor = [UIColor clearColor];

        _gripView = [[UIView alloc] init];
        _gripView.backgroundColor = (axis == CSSplitterAxisCross)
            ? [UIColor colorWithRed:0.12 green:0.49 blue:0.98 alpha:0.95]
            : [UIColor colorWithWhite:1.0 alpha:0.35];
        _gripView.layer.cornerRadius = (axis == CSSplitterAxisCross) ? 14.0 : 2.5;
        if (axis == CSSplitterAxisCross) {
            _gripView.layer.borderWidth = 2.0;
            _gripView.layer.borderColor = [UIColor whiteColor].CGColor;
        }
        [self addSubview:_gripView];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat W = CGRectGetWidth(self.bounds);
    CGFloat H = CGRectGetHeight(self.bounds);
    if (self.axis == CSSplitterAxisVertical) {
        CGFloat gripH = MIN(56.0, H * 0.45);
        _gripView.frame = CGRectMake((W - 5.0) * 0.5, (H - gripH) * 0.5, 5.0, gripH);
    } else if (self.axis == CSSplitterAxisHorizontal) {
        CGFloat gripW = MIN(56.0, W * 0.45);
        _gripView.frame = CGRectMake((W - gripW) * 0.5, (H - 5.0) * 0.5, gripW, 5.0);
    } else {
        _gripView.frame = CGRectMake((W - 28.0) * 0.5, (H - 28.0) * 0.5, 28.0, 28.0);
    }
}

@end

@interface CSContainerViewController () <CSPaneViewDelegate, CSAppPickerViewDelegate>
@property (nonatomic, strong) CSLayoutEngine *layoutEngine;
@property (nonatomic, strong) UIView *contentAreaView;
@property (nonatomic, strong) UIView *dockBarView;
@property (nonatomic, strong) NSMutableArray<CSPaneView *> *paneViews;
@property (nonatomic, strong) NSMutableArray<CSSplitterHandleView *> *splitterViews;
@property (nonatomic, strong) NSMutableArray<UIButton *> *modeButtons;
@property (nonatomic, strong) UIButton *hideButton;
@property (nonatomic, strong) CSAppPickerView *appPickerView;
@property (nonatomic, assign) NSInteger maximizedPaneIndex;
@property (nonatomic, assign) BOOL dockCollapsed;
@property (nonatomic, strong) UIButton *expandDockButton;
@end

@implementation CSContainerViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithWhite:0.03 alpha:1.0];

    _layoutEngine = [[CSLayoutEngine alloc] init];
    _maximizedPaneIndex = -1;
    _paneViews = [NSMutableArray array];
    _splitterViews = [NSMutableArray array];
    _modeButtons = [NSMutableArray array];

    [self setupDockBar];

    _contentAreaView = [[UIView alloc] initWithFrame:CGRectZero];
    _contentAreaView.backgroundColor = [UIColor clearColor];
    [self.view addSubview:_contentAreaView];

    for (NSUInteger i = 0; i < 4; i++) {
        CSPaneView *pane = [[CSPaneView alloc] initWithPaneIndex:i];
        pane.delegate = self;
        [_contentAreaView addSubview:pane];
        [_paneViews addObject:pane];
    }

    _expandDockButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_expandDockButton setTitle:@"☰" forState:UIControlStateNormal];
    [_expandDockButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _expandDockButton.backgroundColor = [UIColor colorWithWhite:0.12 alpha:0.9];
    _expandDockButton.layer.cornerRadius = 10.0;
    _expandDockButton.hidden = YES;
    [_expandDockButton addTarget:self action:@selector(toggleDockCollapsed) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_expandDockButton];

    _appPickerView = [[CSAppPickerView alloc] initWithFrame:self.view.bounds];
    _appPickerView.delegate = self;
    _appPickerView.hidden = YES;
    [self.view addSubview:_appPickerView];

    [self applyConfigurationAndReloadScenes:YES];
}

- (void)setupDockBar {
    _dockBarView = [[UIView alloc] initWithFrame:CGRectZero];
    _dockBarView.backgroundColor = [UIColor colorWithWhite:0.09 alpha:0.98];
    _dockBarView.layer.borderWidth = 0.5;
    _dockBarView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.12].CGColor;
    [self.view addSubview:_dockBarView];

    NSArray<NSString *> *titles = @[@"1", @"2", @"3L", @"3R", @"3C", @"2×2"];
    for (NSInteger mode = 0; mode < titles.count; mode++) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
        [btn setTitle:titles[mode] forState:UIControlStateNormal];
        btn.tag = mode;
        btn.layer.cornerRadius = 9.0;
        btn.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightBold];
        [btn addTarget:self action:@selector(handleLayoutButton:) forControlEvents:UIControlEventTouchUpInside];
        [_dockBarView addSubview:btn];
        [_modeButtons addObject:btn];
    }

    UIButton *resetSplitBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [resetSplitBtn setTitle:@"◫" forState:UIControlStateNormal];
    [resetSplitBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    resetSplitBtn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14];
    resetSplitBtn.layer.cornerRadius = 9.0;
    resetSplitBtn.tag = 100;
    [resetSplitBtn addTarget:self action:@selector(handleResetSplits) forControlEvents:UIControlEventTouchUpInside];
    [_dockBarView addSubview:resetSplitBtn];

    _hideButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_hideButton setTitle:@"Ẩn" forState:UIControlStateNormal];
    [_hideButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _hideButton.backgroundColor = [UIColor colorWithRed:0.82 green:0.24 blue:0.24 alpha:0.9];
    _hideButton.layer.cornerRadius = 9.0;
    _hideButton.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
    [_hideButton addTarget:self action:@selector(handleHideTap) forControlEvents:UIControlEventTouchUpInside];
    [_dockBarView addSubview:_hideButton];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self relayoutPanesAndSplitters];
}

- (void)relayoutPanesAndSplitters {
    CSConfig *config = [CSConfig sharedConfig];
    CGRect bounds = self.view.bounds;
    CGFloat W = CGRectGetWidth(bounds);
    CGFloat H = CGRectGetHeight(bounds);
    CGFloat pad = 6.0;

    BOOL showDock = config.showDockBar && !self.dockCollapsed;
    CGFloat dockW = showDock ? 56.0 : 0.0;
    _dockBarView.hidden = !showDock;
    _expandDockButton.hidden = showDock || !config.showDockBar;

    if (showDock) {
        _dockBarView.frame = CGRectMake(0, 0, dockW, H);
        CGFloat btnH = MIN(42.0, (H - 80.0) / 7.0);
        CGFloat y = 10.0;
        for (UIButton *btn in self.modeButtons) {
            btn.frame = CGRectMake(6.0, y, dockW - 12.0, btnH);
            BOOL active = (btn.tag == config.layoutMode);
            btn.backgroundColor = active
                ? [UIColor colorWithRed:0.12 green:0.49 blue:0.98 alpha:1.0]
                : [UIColor colorWithWhite:1.0 alpha:0.12];
            [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
            y += btnH + 6.0;
        }
        UIButton *resetBtn = [_dockBarView viewWithTag:100];
        if (resetBtn) {
            resetBtn.frame = CGRectMake(6.0, H - 86.0, dockW - 12.0, 34.0);
        }
        _hideButton.frame = CGRectMake(6.0, H - 44.0, dockW - 12.0, 34.0);
    } else {
        _expandDockButton.frame = CGRectMake(8.0, H - 46.0, 38.0, 38.0);
    }

    _contentAreaView.frame = CGRectMake(dockW + pad, pad, MAX(100.0, W - dockW - 2.0 * pad), MAX(100.0, H - 2.0 * pad));
    _appPickerView.frame = self.view.bounds;

    NSUInteger activeCount = [config paneCountForMode:config.layoutMode];
    NSArray<NSValue *> *frames = [self.layoutEngine paneFramesForBounds:_contentAreaView.bounds
                                                                   mode:config.layoutMode
                                                                 splitX:config.splitX
                                                                 splitY:config.splitY
                                                       thirdColumnSplit:config.thirdColumnSplit
                                                          maximizedPane:self.maximizedPaneIndex];

    CSSceneHostManager *host = [CSSceneHostManager sharedManager];

    for (NSUInteger i = 0; i < self.paneViews.count; i++) {
        CSPaneView *pane = self.paneViews[i];
        pane.compactHeader = (activeCount >= 3 && self.maximizedPaneIndex < 0);

        if (self.maximizedPaneIndex >= 0) {
            if ((NSInteger)i == self.maximizedPaneIndex) {
                pane.hidden = NO;
                pane.maximized = YES;
                pane.frame = [frames.firstObject CGRectValue];
                [pane layoutIfNeeded];
                [host updateFrame:pane.sceneContainerView.bounds forPaneIndex:i];
                if (config.keepAppsAwake) [host setForeground:YES forPaneIndex:i];
            } else {
                pane.hidden = YES;
                pane.maximized = NO;
            }
        } else if (i < activeCount && i < frames.count) {
            pane.hidden = NO;
            pane.maximized = NO;
            pane.frame = [frames[i] CGRectValue];
            [pane layoutIfNeeded];
            [host updateFrame:pane.sceneContainerView.bounds forPaneIndex:i];
            if (config.keepAppsAwake) [host setForeground:YES forPaneIndex:i];
        } else {
            pane.hidden = YES;
            pane.maximized = NO;
        }
    }

    [self rebuildSplitters];
}

- (void)rebuildSplitters {
    for (CSSplitterHandleView *s in self.splitterViews) {
        [s removeFromSuperview];
    }
    [self.splitterViews removeAllObjects];

    CSConfig *config = [CSConfig sharedConfig];
    NSArray<CSSplitterSpec *> *specs = [self.layoutEngine splitterSpecsForBounds:_contentAreaView.bounds
                                                                              mode:config.layoutMode
                                                                            splitX:config.splitX
                                                                            splitY:config.splitY
                                                                  thirdColumnSplit:config.thirdColumnSplit
                                                                     maximizedPane:self.maximizedPaneIndex];

    for (CSSplitterSpec *spec in specs) {
        CSSplitterHandleView *handle = [[CSSplitterHandleView alloc] initWithAxis:spec.axis splitterID:spec.splitterID];
        handle.frame = spec.frame;
        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleSplitterPan:)];
        [handle addGestureRecognizer:pan];
        [_contentAreaView addSubview:handle];
        [self.splitterViews addObject:handle];
    }
}

- (void)handleSplitterPan:(UIPanGestureRecognizer *)pan {
    CSSplitterHandleView *handle = (CSSplitterHandleView *)pan.view;
    if (!handle) return;

    CSConfig *config = [CSConfig sharedConfig];
    CGPoint loc = [pan locationInView:_contentAreaView];
    CGFloat W = MAX(1.0, CGRectGetWidth(_contentAreaView.bounds));
    CGFloat H = MAX(1.0, CGRectGetHeight(_contentAreaView.bounds));

    CGFloat nx = MIN(MAX(loc.x / W, 0.22), 0.78);
    CGFloat ny = MIN(MAX(loc.y / H, 0.22), 0.78);

    if (handle.splitterID == 1) {
        config.splitX = nx;
    } else if (handle.splitterID == 2) {
        config.splitY = ny;
    } else if (handle.splitterID == 3) {
        config.thirdColumnSplit = MIN(MAX(nx, config.splitX + 0.16), 0.84);
    } else if (handle.splitterID == 4) {
        config.splitX = nx;
        config.splitY = ny;
    }

    [self relayoutPanesAndSplitters];

    if (pan.state == UIGestureRecognizerStateEnded || pan.state == UIGestureRecognizerStateCancelled) {
        [config save];
    }
}

- (void)applyConfigurationAndReloadScenes:(BOOL)reloadScenes {
    CSConfig *config = [CSConfig sharedConfig];
    NSUInteger activeCount = [config paneCountForMode:config.layoutMode];

    if (self.maximizedPaneIndex >= (NSInteger)activeCount) {
        self.maximizedPaneIndex = -1;
    }

    [self relayoutPanesAndSplitters];

    if (reloadScenes) {
        CSSceneHostManager *host = [CSSceneHostManager sharedManager];
        for (NSUInteger i = 0; i < 4; i++) {
            CSPaneView *pane = self.paneViews[i];
            if (i < activeCount) {
                NSString *bid = [config bundleIDForPaneIndex:i];
                if (bid.length > 0) {
                    [self loadBundleID:bid intoPane:pane];
                } else {
                    pane.bundleID = nil;
                    pane.appName = nil;
                    [pane attachHostedView:nil];
                    [pane showStatusMessage:nil];
                }
            } else {
                [host detachPaneIndex:i destroyScene:YES];
                [pane attachHostedView:nil];
            }
        }
    }
}

- (void)loadBundleID:(NSString *)bundleID intoPane:(CSPaneView *)pane {
    CSSceneHostManager *host = [CSSceneHostManager sharedManager];
    pane.bundleID = bundleID;
    pane.appName = [host displayNameForBundleID:bundleID];

    NSString *statusMsg = nil;
    UIView *hosted = [host hostBundleID:bundleID
                           forPaneIndex:pane.paneIndex
                                  frame:pane.sceneContainerView.bounds
                       statusMessageOut:&statusMsg];
    [pane attachHostedView:hosted];
    if (!hosted && statusMsg.length > 0) {
        [pane showStatusMessage:statusMsg];
    }
}

- (void)handleLayoutButton:(UIButton *)sender {
    CSConfig *config = [CSConfig sharedConfig];
    config.layoutMode = (CSLayoutMode)sender.tag;
    self.maximizedPaneIndex = -1;
    [config save];
    [self applyConfigurationAndReloadScenes:YES];
}

- (void)handleResetSplits {
    CSConfig *config = [CSConfig sharedConfig];
    config.splitX = 0.5;
    config.splitY = 0.5;
    config.thirdColumnSplit = 0.66;
    self.maximizedPaneIndex = -1;
    [config save];
    [self relayoutPanesAndSplitters];
}

- (void)toggleDockCollapsed {
    self.dockCollapsed = !self.dockCollapsed;
    [self relayoutPanesAndSplitters];
}

- (void)handleHideTap {
    if (self.onRequestHide) {
        self.onRequestHide();
    }
}

- (void)shutdownScenes {
    [[CSSceneHostManager sharedManager] detachAllScenes:YES];
    for (CSPaneView *pane in self.paneViews) {
        [pane attachHostedView:nil];
    }
}

#pragma mark - CSPaneViewDelegate

- (void)paneViewDidRequestPickApp:(CSPaneView *)paneView {
    self.appPickerView.targetPaneIndex = paneView.paneIndex;
    [self.appPickerView reloadInstalledApps];
    self.appPickerView.hidden = NO;
    [self.view bringSubviewToFront:self.appPickerView];
}

- (void)paneViewDidRequestToggleMaximize:(CSPaneView *)paneView {
    if (self.maximizedPaneIndex == (NSInteger)paneView.paneIndex) {
        self.maximizedPaneIndex = -1;
    } else {
        self.maximizedPaneIndex = (NSInteger)paneView.paneIndex;
    }
    [self relayoutPanesAndSplitters];
}

- (void)paneViewDidRequestReload:(CSPaneView *)paneView {
    if (paneView.bundleID.length > 0) {
        [self loadBundleID:paneView.bundleID intoPane:paneView];
    }
}

- (void)paneViewDidRequestClose:(CSPaneView *)paneView {
    [[CSSceneHostManager sharedManager] detachPaneIndex:paneView.paneIndex destroyScene:YES];
    [[CSConfig sharedConfig] setBundleID:nil forPaneIndex:paneView.paneIndex];
    paneView.bundleID = nil;
    paneView.appName = nil;
    [paneView attachHostedView:nil];
    [paneView showStatusMessage:nil];
    if (self.maximizedPaneIndex == (NSInteger)paneView.paneIndex) {
        self.maximizedPaneIndex = -1;
        [self relayoutPanesAndSplitters];
    }
}

#pragma mark - CSAppPickerViewDelegate

- (void)appPicker:(CSAppPickerView *)picker didSelectApp:(CSAppInfo *)appInfo forPaneIndex:(NSUInteger)paneIndex {
    picker.hidden = YES;
    if (paneIndex >= self.paneViews.count) return;
    [[CSConfig sharedConfig] setBundleID:appInfo.bundleID forPaneIndex:paneIndex];
    CSPaneView *pane = self.paneViews[paneIndex];
    [self loadBundleID:appInfo.bundleID intoPane:pane];
}

- (void)appPickerDidCancel:(CSAppPickerView *)picker {
    picker.hidden = YES;
}

@end
