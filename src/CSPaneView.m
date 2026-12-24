#import "CSPaneView.h"

@interface CSPaneView ()
@property (nonatomic, assign, readwrite) NSUInteger paneIndex;
@property (nonatomic, strong, readwrite) UIView *sceneContainerView;
@property (nonatomic, strong) UIView *headerBar;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *maxButton;
@property (nonatomic, strong) UIButton *pickButton;
@property (nonatomic, strong) UIButton *reloadButton;
@property (nonatomic, strong) UIButton *closeButton;
@property (nonatomic, strong) UIView *emptyStateView;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIButton *chooseAppCTA;
@property (nonatomic, weak, nullable) UIView *currentHostedView;
@end

@implementation CSPaneView

- (instancetype)initWithPaneIndex:(NSUInteger)paneIndex {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        _paneIndex = paneIndex;
        self.backgroundColor = [UIColor colorWithWhite:0.08 alpha:1.0];
        self.layer.cornerRadius = 12.0;
        self.layer.borderWidth = 1.0;
        self.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.14].CGColor;
        self.clipsToBounds = YES;

        [self setupSceneContainer];
        [self setupEmptyState];
        [self setupHeaderBar];
    }
    return self;
}

- (void)setupSceneContainer {
    _sceneContainerView = [[UIView alloc] initWithFrame:self.bounds];
    _sceneContainerView.backgroundColor = [UIColor blackColor];
    _sceneContainerView.clipsToBounds = YES;
    [self addSubview:_sceneContainerView];
}

- (void)setupEmptyState {
    _emptyStateView = [[UIView alloc] initWithFrame:self.bounds];
    _emptyStateView.backgroundColor = [UIColor colorWithWhite:0.10 alpha:1.0];

    _statusLabel = [[UILabel alloc] init];
    _statusLabel.text = [NSString stringWithFormat:@"Ô %lu trống", (unsigned long)(self.paneIndex + 1)];
    _statusLabel.textColor = [UIColor colorWithWhite:0.78 alpha:1.0];
    _statusLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightMedium];
    _statusLabel.textAlignment = NSTextAlignmentCenter;
    _statusLabel.numberOfLines = 3;
    [_emptyStateView addSubview:_statusLabel];

    _chooseAppCTA = [UIButton buttonWithType:UIButtonTypeSystem];
    [_chooseAppCTA setTitle:@"+ Chọn ứng dụng" forState:UIControlStateNormal];
    [_chooseAppCTA setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _chooseAppCTA.backgroundColor = [UIColor colorWithRed:0.12 green:0.49 blue:0.98 alpha:1.0];
    _chooseAppCTA.titleLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightSemibold];
    _chooseAppCTA.layer.cornerRadius = 10.0;
    [_chooseAppCTA addTarget:self action:@selector(handlePickTap) forControlEvents:UIControlEventTouchUpInside];
    [_emptyStateView addSubview:_chooseAppCTA];

    [self addSubview:_emptyStateView];
}

- (UIButton *)makeHeaderButtonWithSystemImage:(NSString *)symbol fallback:(NSString *)fallback action:(SEL)action {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.tintColor = [UIColor whiteColor];
    btn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
    btn.layer.cornerRadius = 7.0;
    UIImage *img = [UIImage systemImageNamed:symbol];
    if (img) {
        [btn setImage:img forState:UIControlStateNormal];
    } else {
        [btn setTitle:fallback forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightBold];
    }
    [btn addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)setupHeaderBar {
    _headerBar = [[UIView alloc] init];
    _headerBar.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.72];

    _titleLabel = [[UILabel alloc] init];
    _titleLabel.text = [NSString stringWithFormat:@"Ô %lu", (unsigned long)(self.paneIndex + 1)];
    _titleLabel.textColor = [UIColor whiteColor];
    _titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
    _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [_headerBar addSubview:_titleLabel];

    _pickButton = [self makeHeaderButtonWithSystemImage:@"square.grid.2x2" fallback:@"App" action:@selector(handlePickTap)];
    _reloadButton = [self makeHeaderButtonWithSystemImage:@"arrow.clockwise" fallback:@"↻" action:@selector(handleReloadTap)];
    _maxButton = [self makeHeaderButtonWithSystemImage:@"arrow.up.left.and.arrow.down.right" fallback:@"⤢" action:@selector(handleMaximizeTap)];
    _closeButton = [self makeHeaderButtonWithSystemImage:@"xmark" fallback:@"×" action:@selector(handleCloseTap)];

    [_headerBar addSubview:_pickButton];
    [_headerBar addSubview:_reloadButton];
    [_headerBar addSubview:_maxButton];
    [_headerBar addSubview:_closeButton];

    [self addSubview:_headerBar];
}

- (void)layoutSubviews {
    [super layoutSubviews];

    CGFloat W = CGRectGetWidth(self.bounds);
    CGFloat H = CGRectGetHeight(self.bounds);
    CGFloat headerH = self.compactHeader ? 26.0 : 32.0;

    _headerBar.frame = CGRectMake(0, 0, W, headerH);
    _sceneContainerView.frame = CGRectMake(0, headerH, W, MAX(0, H - headerH));
    _emptyStateView.frame = _sceneContainerView.frame;

    if (self.currentHostedView) {
        self.currentHostedView.frame = _sceneContainerView.bounds;
    }

    CGFloat btnSize = headerH - 6.0;
    CGFloat spacing = 4.0;
    CGFloat rightEdge = W - 6.0;

    _closeButton.frame = CGRectMake(rightEdge - btnSize, 3.0, btnSize, btnSize);
    rightEdge -= (btnSize + spacing);

    _maxButton.frame = CGRectMake(rightEdge - btnSize, 3.0, btnSize, btnSize);
    rightEdge -= (btnSize + spacing);

    _reloadButton.frame = CGRectMake(rightEdge - btnSize, 3.0, btnSize, btnSize);
    rightEdge -= (btnSize + spacing);

    _pickButton.frame = CGRectMake(rightEdge - btnSize, 3.0, btnSize, btnSize);
    rightEdge -= (btnSize + 8.0);

    _titleLabel.frame = CGRectMake(10.0, 0, MAX(20.0, rightEdge - 10.0), headerH);

    // Center empty state controls
    CGFloat ew = CGRectGetWidth(_emptyStateView.bounds);
    CGFloat eh = CGRectGetHeight(_emptyStateView.bounds);
    _statusLabel.frame = CGRectMake(12.0, eh * 0.5 - 48.0, MAX(40.0, ew - 24.0), 48.0);
    CGFloat ctaW = MIN(164.0, MAX(110.0, ew - 24.0));
    _chooseAppCTA.frame = CGRectMake((ew - ctaW) * 0.5, eh * 0.5 + 8.0, ctaW, 38.0);
}

- (void)setAppName:(NSString *)appName {
    _appName = [appName copy];
    if (_appName.length > 0) {
        _titleLabel.text = _appName;
    } else if (self.bundleID.length > 0) {
        _titleLabel.text = self.bundleID;
    } else {
        _titleLabel.text = [NSString stringWithFormat:@"Ô %lu", (unsigned long)(self.paneIndex + 1)];
    }
}

- (void)setMaximized:(BOOL)maximized {
    _maximized = maximized;
    NSString *symbol = maximized ? @"arrow.down.right.and.arrow.up.left" : @"arrow.up.left.and.arrow.down.right";
    UIImage *img = [UIImage systemImageNamed:symbol];
    if (img) {
        [_maxButton setImage:img forState:UIControlStateNormal];
    }
}

- (void)attachHostedView:(nullable UIView *)hostedView {
    if (self.currentHostedView && self.currentHostedView != hostedView) {
        [self.currentHostedView removeFromSuperview];
    }
    self.currentHostedView = hostedView;
    if (hostedView) {
        hostedView.frame = _sceneContainerView.bounds;
        hostedView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [_sceneContainerView addSubview:hostedView];
        _emptyStateView.hidden = YES;
        _sceneContainerView.hidden = NO;
    } else {
        _emptyStateView.hidden = NO;
        _sceneContainerView.hidden = YES;
    }
}

- (void)showStatusMessage:(nullable NSString *)message {
    if (message.length > 0) {
        _statusLabel.text = message;
    } else {
        _statusLabel.text = [NSString stringWithFormat:@"Ô %lu trống", (unsigned long)(self.paneIndex + 1)];
    }
}

- (void)handlePickTap {
    [self.delegate paneViewDidRequestPickApp:self];
}

- (void)handleMaximizeTap {
    [self.delegate paneViewDidRequestToggleMaximize:self];
}

- (void)handleReloadTap {
    [self.delegate paneViewDidRequestReload:self];
}

- (void)handleCloseTap {
    [self.delegate paneViewDidRequestClose:self];
}

@end
