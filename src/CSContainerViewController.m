#import "CSContainerViewController.h"
#import "CSConfig.h"
#import "CSLayoutEngine.h"
#import "CSPaneView.h"
#import "CSAppPickerView.h"
#import "CSSceneHostManager.h"
#import "CSAudioFocusManager.h"
#import "CSThermalManager.h"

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

@interface CSContainerViewController () <CSPaneViewDelegate, CSAppPickerViewDelegate, CSVoiceCommandManagerDelegate, CSThermalManagerDelegate>
@property (nonatomic, strong) CSLayoutEngine *layoutEngine;
@property (nonatomic, strong) UIView *contentAreaView;
@property (nonatomic, strong) UIView *dockBarView;
@property (nonatomic, strong) NSMutableArray<CSPaneView *> *paneViews;
@property (nonatomic, strong) NSMutableArray<CSSplitterHandleView *> *splitterViews;
@property (nonatomic, strong) NSMutableArray<UIButton *> *modeButtons;
@property (nonatomic, strong) UIButton *voiceButton;
@property (nonatomic, strong) UIButton *audioButton;
@property (nonatomic, strong) UIButton *thermalButton;
@property (nonatomic, strong) UIButton *resetSplitButton;
@property (nonatomic, strong) UIButton *hideButton;
@property (nonatomic, strong) CSAppPickerView *appPickerView;
@property (nonatomic, strong) UILabel *toastLabel;
@property (nonatomic, strong) NSTimer *toastTimer;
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

    [CSVoiceCommandManager sharedManager].delegate = self;
    [CSThermalManager sharedManager].delegate = self;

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

    _toastLabel = [[UILabel alloc] init];
    _toastLabel.backgroundColor = [UIColor colorWithWhite:0.05 alpha:0.92];
    _toastLabel.textColor = [UIColor whiteColor];
    _toastLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
    _toastLabel.textAlignment = NSTextAlignmentCenter;
    _toastLabel.numberOfLines = 2;
    _toastLabel.layer.cornerRadius = 12.0;
    _toastLabel.layer.borderWidth = 1.0;
    _toastLabel.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.22].CGColor;
    _toastLabel.clipsToBounds = YES;
    _toastLabel.hidden = YES;
    [self.view addSubview:_toastLabel];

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
        btn.layer.cornerRadius = 8.0;
        btn.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightBold];
        [btn addTarget:self action:@selector(handleLayoutButton:) forControlEvents:UIControlEventTouchUpInside];
        [_dockBarView addSubview:btn];
        [_modeButtons addObject:btn];
    }

    _voiceButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_voiceButton setTitle:@"Mic" forState:UIControlStateNormal];
    UIImage *micImg = [UIImage systemImageNamed:@"mic.fill"];
    if (micImg) {
        [_voiceButton setImage:micImg forState:UIControlStateNormal];
        [_voiceButton setTitle:@"" forState:UIControlStateNormal];
    }
    _voiceButton.tintColor = [UIColor whiteColor];
    _voiceButton.backgroundColor = [UIColor colorWithRed:0.16 green:0.56 blue:0.98 alpha:0.9];
    _voiceButton.layer.cornerRadius = 8.0;
    [_voiceButton addTarget:self action:@selector(handleVoiceTap) forControlEvents:UIControlEventTouchUpInside];
    [_dockBarView addSubview:_voiceButton];

    _audioButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_audioButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _audioButton.backgroundColor = [UIColor colorWithRed:0.35 green:0.32 blue:0.86 alpha:0.9];
    _audioButton.layer.cornerRadius = 8.0;
    _audioButton.titleLabel.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightBold];
    [_audioButton addTarget:self action:@selector(handleAudioCycleTap) forControlEvents:UIControlEventTouchUpInside];
    [_dockBarView addSubview:_audioButton];

    _thermalButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_thermalButton setTitleColor:[UIColor blackColor] forState:UIControlStateNormal];
    _thermalButton.layer.cornerRadius = 8.0;
    _thermalButton.titleLabel.font = [UIFont systemFontOfSize:10.0 weight:UIFontWeightBold];
    [_thermalButton addTarget:self action:@selector(handleThermalTap) forControlEvents:UIControlEventTouchUpInside];
    [_dockBarView addSubview:_thermalButton];

    _resetSplitButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_resetSplitButton setTitle:@"◫" forState:UIControlStateNormal];
    [_resetSplitButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _resetSplitButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14];
    _resetSplitButton.layer.cornerRadius = 8.0;
    [_resetSplitButton addTarget:self action:@selector(handleResetSplits) forControlEvents:UIControlEventTouchUpInside];
    [_dockBarView addSubview:_resetSplitButton];

    _hideButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_hideButton setTitle:@"Ẩn" forState:UIControlStateNormal];
    [_hideButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _hideButton.backgroundColor = [UIColor colorWithRed:0.82 green:0.24 blue:0.24 alpha:0.9];
    _hideButton.layer.cornerRadius = 8.0;
    _hideButton.titleLabel.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightSemibold];
    [_hideButton addTarget:self action:@selector(handleHideTap) forControlEvents:UIControlEventTouchUpInside];
    [_dockBarView addSubview:_hideButton];

    [self refreshDockBadges];
}

- (void)refreshDockBadges {
    CSConfig *config = [CSConfig sharedConfig];
    NSString *audioLabel = [CSConfig shortNameForAudioFocusMode:config.audioFocusMode];
    [_audioButton setTitle:audioLabel forState:UIControlStateNormal];

    CSThermalManager *tm = [CSThermalManager sharedManager];
    _thermalButton.backgroundColor = [tm indicatorColorForCurrentState];
    [_thermalButton setTitle:(tm.phoneScreenDimmed ? @"Eco" : [tm shortLabelForCurrentState]) forState:UIControlStateNormal];

    BOOL listening = [CSVoiceCommandManager sharedManager].listening;
    _voiceButton.backgroundColor = listening
        ? [UIColor systemRedColor]
        : [UIColor colorWithRed:0.16 green:0.56 blue:0.98 alpha:0.9];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self relayoutPanesAndSplitters];
}

- (void)relayoutPanesAndSplitters {
    CSConfig *config = [CSConfig sharedConfig];
    CSThermalManager *tm = [CSThermalManager sharedManager];
    CGRect bounds = self.view.bounds;
    CGFloat W = CGRectGetWidth(bounds);
    CGFloat H = CGRectGetHeight(bounds);
    CGFloat pad = 6.0;

    BOOL showDock = config.showDockBar && !self.dockCollapsed;
    CGFloat dockW = showDock ? 58.0 : 0.0;
    _dockBarView.hidden = !showDock;
    _expandDockButton.hidden = showDock || !config.showDockBar;

    if (showDock) {
        _dockBarView.frame = CGRectMake(0, 0, dockW, H);
        NSArray<UIView *> *allDockItems = [self.modeButtons arrayByAddingObjectsFromArray:@[
            _voiceButton, _audioButton, _thermalButton, _resetSplitButton, _hideButton
        ]];
        NSUInteger count = allDockItems.count;
        CGFloat topPad = 6.0;
        CGFloat gap = 4.0;
        CGFloat btnH = MIN(34.0, MAX(22.0, (H - topPad * 2.0 - gap * (count - 1)) / (CGFloat)count));
        CGFloat y = topPad;
        for (UIView *item in allDockItems) {
            item.frame = CGRectMake(5.0, y, dockW - 10.0, btnH);
            y += btnH + gap;
        }

        for (UIButton *btn in self.modeButtons) {
            BOOL active = (btn.tag == config.layoutMode);
            btn.backgroundColor = active
                ? [UIColor colorWithRed:0.12 green:0.49 blue:0.98 alpha:1.0]
                : [UIColor colorWithWhite:1.0 alpha:0.12];
            [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        }
        [self refreshDockBadges];
    } else {
        _expandDockButton.frame = CGRectMake(8.0, H - 46.0, 38.0, 38.0);
    }

    _contentAreaView.frame = CGRectMake(dockW + pad, pad, MAX(100.0, W - dockW - 2.0 * pad), MAX(100.0, H - 2.0 * pad));
    _appPickerView.frame = self.view.bounds;

    CGFloat toastW = MIN(420.0, MAX(220.0, CGRectGetWidth(_contentAreaView.bounds) * 0.72));
    _toastLabel.frame = CGRectMake(dockW + (W - dockW - toastW) * 0.5, H - 56.0, toastW, 44.0);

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
                [host setForeground:[tm shouldKeepPaneAwake:i activeVisible:YES maximizedPane:self.maximizedPaneIndex]
                       forPaneIndex:i];
            } else {
                pane.hidden = YES;
                pane.maximized = NO;
                [host setForeground:NO forPaneIndex:i];
            }
        } else if (i < activeCount && i < frames.count) {
            pane.hidden = NO;
            pane.maximized = NO;
            pane.frame = [frames[i] CGRectValue];
            [pane layoutIfNeeded];
            [host updateFrame:pane.sceneContainerView.bounds forPaneIndex:i];
            [host setForeground:[tm shouldKeepPaneAwake:i activeVisible:YES maximizedPane:-1]
                   forPaneIndex:i];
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

- (void)showToast:(NSString *)message duration:(NSTimeInterval)duration {
    if (!message.length) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        [self.toastTimer invalidate];
        self.toastLabel.text = [NSString stringWithFormat:@"  %@  ", message];
        self.toastLabel.hidden = NO;
        [self.view bringSubviewToFront:self.toastLabel];

        self.toastTimer = [NSTimer scheduledTimerWithTimeInterval:MAX(1.2, duration)
                                                           target:self
                                                         selector:@selector(hideToast)
                                                         userInfo:nil
                                                          repeats:NO];
    });
}

- (void)hideToast {
    [self.toastTimer invalidate];
    self.toastTimer = nil;
    self.toastLabel.hidden = YES;
}

- (void)handleLayoutButton:(UIButton *)sender {
    CSConfig *config = [CSConfig sharedConfig];
    config.layoutMode = (CSLayoutMode)sender.tag;
    self.maximizedPaneIndex = -1;
    [config save];
    [self applyConfigurationAndReloadScenes:YES];
    [self showToast:[CSConfig displayNameForLayoutMode:config.layoutMode] duration:1.8];
}

- (void)handleVoiceTap {
    [[CSVoiceCommandManager sharedManager] toggleListening];
}

- (void)handleAudioCycleTap {
    CSAudioFocusMode mode = [[CSAudioFocusManager sharedManager] cycleAudioFocusMode];
    [self refreshDockBadges];
    [self showToast:[NSString stringWithFormat:@"Âm thanh: %@", [CSConfig displayNameForAudioFocusMode:mode]] duration:2.4];
}

- (void)handleThermalTap {
    CSConfig *config = [CSConfig sharedConfig];
    config.dimPhoneScreenWhenActive = !config.dimPhoneScreenWhenActive;
    [config save];
    [[CSThermalManager sharedManager] applyPhoneScreenDimmingIfEnabled:YES];
    [self refreshDockBadges];
    NSString *msg = config.dimPhoneScreenWhenActive
        ? [NSString stringWithFormat:@"Tối ưu nhiệt: BẬT (đã hạ sáng iPhone) • %@", [[CSThermalManager sharedManager] descriptionForState:[CSThermalManager sharedManager].currentState]]
        : @"Tối ưu nhiệt: Đã khôi phục độ sáng màn hình iPhone";
    [self showToast:msg duration:2.8];
}

- (void)handleResetSplits {
    CSConfig *config = [CSConfig sharedConfig];
    config.splitX = 0.5;
    config.splitY = 0.5;
    config.thirdColumnSplit = 0.66;
    self.maximizedPaneIndex = -1;
    [config save];
    [self relayoutPanesAndSplitters];
    [self showToast:@"Đã đặt lại tỉ lệ mặc định" duration:1.6];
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
    [[CSVoiceCommandManager sharedManager] stopListening];
    [[CSSceneHostManager sharedManager] detachAllScenes:YES];
    for (CSPaneView *pane in self.paneViews) {
        [pane attachHostedView:nil];
    }
}

#pragma mark - Voice & Shortcut Command Execution

- (void)executeVoiceCommand:(CSVoiceCommand *)command {
    if (!command) return;
    CSConfig *config = [CSConfig sharedConfig];

    switch (command.type) {
        case CSVoiceActionSetLayout: {
            config.layoutMode = command.layoutMode;
            self.maximizedPaneIndex = -1;
            [config save];
            [self applyConfigurationAndReloadScenes:YES];
            break;
        }
        case CSVoiceActionOpenAppInPane: {
            NSUInteger target = (command.paneIndex >= 0 && command.paneIndex < 4) ? (NSUInteger)command.paneIndex : 0;
            if (target >= [config paneCountForMode:config.layoutMode]) {
                config.layoutMode = (target >= 3) ? CSLayoutModeFourGrid : (target == 2 ? CSLayoutModeThreeLeftBig : CSLayoutModeTwoSideBySide);
                [config save];
                [self applyConfigurationAndReloadScenes:YES];
            }
            if (command.bundleID.length > 0) {
                [config setBundleID:command.bundleID forPaneIndex:target];
                [self loadBundleID:command.bundleID intoPane:self.paneViews[target]];
            }
            break;
        }
        case CSVoiceActionMaximizePane: {
            NSUInteger target = (command.paneIndex >= 0 && command.paneIndex < 4) ? (NSUInteger)command.paneIndex : 0;
            self.maximizedPaneIndex = (NSInteger)target;
            [self relayoutPanesAndSplitters];
            break;
        }
        case CSVoiceActionRestoreLayout: {
            self.maximizedPaneIndex = -1;
            [self relayoutPanesAndSplitters];
            break;
        }
        case CSVoiceActionClosePane: {
            NSUInteger target = (command.paneIndex >= 0 && command.paneIndex < 4) ? (NSUInteger)command.paneIndex : 0;
            [self paneViewDidRequestClose:self.paneViews[target]];
            break;
        }
        case CSVoiceActionReloadPane: {
            NSUInteger target = (command.paneIndex >= 0 && command.paneIndex < 4) ? (NSUInteger)command.paneIndex : 0;
            [self paneViewDidRequestReload:self.paneViews[target]];
            break;
        }
        case CSVoiceActionResetSplits: {
            [self handleResetSplits];
            break;
        }
        case CSVoiceActionHideOverlay: {
            [self handleHideTap];
            break;
        }
        case CSVoiceActionShowOverlay: {
            if (self.onRequestShow) self.onRequestShow();
            break;
        }
        case CSVoiceActionSetAudioMode: {
            config.audioFocusMode = command.audioMode;
            [config save];
            [[CSAudioFocusManager sharedManager] applySpringBoardSessionPolicy];
            [self refreshDockBadges];
            break;
        }
        case CSVoiceActionToggleDimPhone: {
            [self handleThermalTap];
            return;
        }
        case CSVoiceActionNone:
            break;
    }

    if (command.feedbackMessage.length > 0) {
        [self showToast:command.feedbackMessage duration:2.8];
    }
}

#pragma mark - CSVoiceCommandManagerDelegate

- (void)voiceManagerDidUpdateListening:(BOOL)listening {
    [self refreshDockBadges];
    if (listening) {
        [self showToast:@"Đang nghe lệnh tiếng Việt... (VD: \"chia 4 ô\", \"mở YouTube ô 2\")" duration:6.0];
    }
}

- (void)voiceManagerDidUpdateTranscript:(NSString *)transcript {
    if (transcript.length > 0) {
        [self showToast:[NSString stringWithFormat:@"Nghe: \"%@\"", transcript] duration:4.0];
    }
}

- (void)voiceManagerDidRecognizeCommand:(CSVoiceCommand *)command {
    [self executeVoiceCommand:command];
}

- (void)voiceManagerDidFailWithMessage:(NSString *)message {
    [self refreshDockBadges];
    [self showToast:message duration:3.0];
}

#pragma mark - CSThermalManagerDelegate

- (void)thermalStateDidChange:(NSProcessInfoThermalState)state statusText:(NSString *)statusText {
    [self refreshDockBadges];
    [[CSThermalManager sharedManager] applyPhoneScreenDimmingIfEnabled:!self.view.hidden];
    [self relayoutPanesAndSplitters];
    if (state == NSProcessInfoThermalStateSerious || state == NSProcessInfoThermalStateCritical) {
        [self showToast:statusText duration:4.5];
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
