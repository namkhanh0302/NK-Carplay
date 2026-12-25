#import "CSAppPickerView.h"
#import "CSConfig.h"
#import "CSPrivateHeaders.h"

@implementation CSAppInfo
@end

@interface CSAppPickerCell : UICollectionViewCell
@property (nonatomic, strong) UIImageView *iconView;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *favBadge;
@end

@implementation CSAppPickerCell

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.contentView.backgroundColor = [UIColor colorWithWhite:0.16 alpha:0.95];
        self.contentView.layer.cornerRadius = 12.0;

        _iconView = [[UIImageView alloc] init];
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        _iconView.layer.cornerRadius = 11.0;
        _iconView.clipsToBounds = YES;
        [self.contentView addSubview:_iconView];

        _nameLabel = [[UILabel alloc] init];
        _nameLabel.textColor = [UIColor whiteColor];
        _nameLabel.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightMedium];
        _nameLabel.textAlignment = NSTextAlignmentCenter;
        _nameLabel.numberOfLines = 2;
        [self.contentView addSubview:_nameLabel];

        _favBadge = [[UILabel alloc] init];
        _favBadge.text = @"★";
        _favBadge.textColor = [UIColor systemYellowColor];
        _favBadge.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightBold];
        _favBadge.textAlignment = NSTextAlignmentCenter;
        _favBadge.hidden = YES;
        [self.contentView addSubview:_favBadge];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat W = CGRectGetWidth(self.contentView.bounds);
    CGFloat iconSize = 46.0;
    _iconView.frame = CGRectMake((W - iconSize) * 0.5, 10.0, iconSize, iconSize);
    _nameLabel.frame = CGRectMake(4.0, 60.0, W - 8.0, 30.0);
    _favBadge.frame = CGRectMake(W - 20.0, 4.0, 16.0, 16.0);
}

@end

@interface CSAppPickerView () <UICollectionViewDataSource, UICollectionViewDelegate>
@property (nonatomic, strong) UIVisualEffectView *blurView;
@property (nonatomic, strong) UILabel *headerLabel;
@property (nonatomic, strong) UIButton *closeButton;
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) NSArray<CSAppInfo *> *apps;
@end

@implementation CSAppPickerView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.65];

        UIBlurEffect *blur = [UIBlurEffect effectWithStyle:UIBlurEffectStyleDark];
        _blurView = [[UIVisualEffectView alloc] initWithEffect:blur];
        _blurView.layer.cornerRadius = 16.0;
        _blurView.clipsToBounds = YES;
        [self addSubview:_blurView];

        _headerLabel = [[UILabel alloc] init];
        _headerLabel.text = @"Chọn ứng dụng";
        _headerLabel.textColor = [UIColor whiteColor];
        _headerLabel.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightBold];
        [_blurView.contentView addSubview:_headerLabel];

        _closeButton = [UIButton buttonWithType:UIButtonTypeSystem];
        [_closeButton setTitle:@"Đóng" forState:UIControlStateNormal];
        [_closeButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        _closeButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.16];
        _closeButton.layer.cornerRadius = 9.0;
        _closeButton.titleLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightSemibold];
        [_closeButton addTarget:self action:@selector(handleCancel) forControlEvents:UIControlEventTouchUpInside];
        [_blurView.contentView addSubview:_closeButton];

        UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
        layout.itemSize = CGSizeMake(94.0, 96.0);
        layout.minimumInteritemSpacing = 10.0;
        layout.minimumLineSpacing = 10.0;
        layout.sectionInset = UIEdgeInsetsMake(8.0, 12.0, 16.0, 12.0);

        _collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
        _collectionView.backgroundColor = [UIColor clearColor];
        _collectionView.dataSource = self;
        _collectionView.delegate = self;
        [_collectionView registerClass:[CSAppPickerCell class] forCellWithReuseIdentifier:@"CSAppPickerCell"];
        [_blurView.contentView addSubview:_collectionView];

        [self reloadInstalledApps];
    }
    return self;
}

- (void)setTargetPaneIndex:(NSUInteger)targetPaneIndex {
    _targetPaneIndex = targetPaneIndex;
    _headerLabel.text = [NSString stringWithFormat:@"Chọn ứng dụng cho Ô %lu", (unsigned long)(targetPaneIndex + 1)];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat insetX = MAX(16.0, CGRectGetWidth(self.bounds) * 0.06);
    CGFloat insetY = MAX(14.0, CGRectGetHeight(self.bounds) * 0.08);
    _blurView.frame = CGRectInset(self.bounds, insetX, insetY);

    CGFloat W = CGRectGetWidth(_blurView.bounds);
    CGFloat H = CGRectGetHeight(_blurView.bounds);
    _headerLabel.frame = CGRectMake(16.0, 12.0, W - 110.0, 32.0);
    _closeButton.frame = CGRectMake(W - 86.0, 10.0, 72.0, 34.0);
    _collectionView.frame = CGRectMake(0, 50.0, W, MAX(0, H - 54.0));
}

- (void)reloadInstalledApps {
    CSConfig *config = [CSConfig sharedConfig];
    NSSet<NSString *> *favorites = [NSSet setWithArray:config.favoriteBundleIDs ?: @[]];
    NSSet<NSString *> *excluded = [NSSet setWithArray:config.excludedBundleIDs ?: @[]];

    NSMutableArray<CSAppInfo *> *result = [NSMutableArray array];
    NSMutableSet<NSString *> *seenBundleIDs = [NSMutableSet set];

    @try {
        Class wsClass = NSClassFromString(@"LSApplicationWorkspace");
        if (wsClass && [wsClass respondsToSelector:@selector(defaultWorkspace)]) {
            LSApplicationWorkspace *ws = [wsClass defaultWorkspace];
            if (ws && [ws respondsToSelector:@selector(allInstalledApplications)]) {
                NSArray<LSApplicationProxy *> *proxies = [ws allInstalledApplications];
                for (LSApplicationProxy *proxy in proxies) {
                    @try {
                        NSString *bid = [proxy respondsToSelector:@selector(applicationIdentifier)] ? proxy.applicationIdentifier : nil;
                        if (![bid isKindOfClass:[NSString class]] || !bid.length || [excluded containsObject:bid]) continue;
                        if ([seenBundleIDs containsObject:bid]) continue;

                        if ([proxy respondsToSelector:@selector(appTags)]) {
                            id tags = proxy.appTags;
                            if ([tags isKindOfClass:[NSArray class]] && [tags containsObject:@"hidden"]) continue;
                        }

                        NSString *appType = [proxy respondsToSelector:@selector(applicationType)] ? proxy.applicationType : @"";
                        BOOL isUser = [appType isKindOfClass:[NSString class]] && [appType isEqualToString:@"User"];
                        BOOL isFav = [favorites containsObject:bid];
                        BOOL isAllowedSys = [bid isEqualToString:@"com.apple.Maps"] ||
                                            [bid isEqualToString:@"com.apple.Music"] ||
                                            [bid isEqualToString:@"com.apple.mobilesafari"] ||
                                            [bid isEqualToString:@"com.apple.podcasts"] ||
                                            [bid isEqualToString:@"com.apple.mobilephone"];
                        if (!isUser && !isFav && !isAllowedSys) continue;

                        CSAppInfo *info = [CSAppInfo new];
                        info.bundleID = bid;
                        NSString *locName = [proxy respondsToSelector:@selector(localizedName)] ? proxy.localizedName : nil;
                        info.displayName = ([locName isKindOfClass:[NSString class]] && locName.length > 0) ? locName : bid;
                        info.isFavorite = isFav;
                        [seenBundleIDs addObject:bid];
                        [result addObject:info];
                    } @catch (NSException *innerEx) {
                        NSLog(@"[CarSplit][Picker] Skip proxy: %@", innerEx);
                    }
                }
            }
        }
    } @catch (NSException *ex) {
        NSLog(@"[CarSplit][Picker] allInstalledApplications failed: %@", ex);
    }

    // Fallback presets if LaunchServices returned nothing on this iOS build
    if (result.count == 0) {
        NSArray<NSArray<NSString *> *> *presets = @[
            @[@"com.google.Maps", @"Google Maps"],
            @[@"com.apple.Maps", @"Apple Maps"],
            @[@"com.vietmap.s2", @"Vietmap"],
            @[@"com.waze.iphone", @"Waze"],
            @[@"com.google.ios.youtube", @"YouTube"],
            @[@"com.spotify.client", @"Spotify"],
            @[@"com.apple.Music", @"Apple Music"],
            @[@"com.zing.mp3", @"Zing MP3"],
            @[@"com.apple.mobilesafari", @"Safari"],
            @[@"vn.com.vng.zingalo", @"Zalo"],
            @[@"com.apple.podcasts", @"Podcasts"],
            @[@"com.apple.mobilephone", @"Điện thoại"],
        ];
        for (NSArray<NSString *> *pair in presets) {
            CSAppInfo *info = [CSAppInfo new];
            info.bundleID = pair[0];
            info.displayName = pair[1];
            info.isFavorite = [favorites containsObject:pair[0]];
            [result addObject:info];
        }
    }

    [result sortUsingComparator:^NSComparisonResult(CSAppInfo *a, CSAppInfo *b) {
        if (a.isFavorite != b.isFavorite) {
            return a.isFavorite ? NSOrderedAscending : NSOrderedDescending;
        }
        return [a.displayName localizedCaseInsensitiveCompare:b.displayName];
    }];

    self.apps = result;
    [self.collectionView reloadData];
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return self.apps.count;
}

- (__kindof UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    CSAppPickerCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"CSAppPickerCell" forIndexPath:indexPath];
    CSAppInfo *info = self.apps[indexPath.item];
    cell.nameLabel.text = info.displayName;
    if (!info.icon && [UIImage respondsToSelector:@selector(_applicationIconImageForBundleIdentifier:format:scale:)]) {
        @try {
            info.icon = [UIImage _applicationIconImageForBundleIdentifier:info.bundleID format:2 scale:2.0];
        } @catch (NSException *ex) {
            info.icon = nil;
        }
    }
    cell.iconView.image = info.icon;
    cell.favBadge.hidden = !info.isFavorite;
    return cell;
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    CSAppInfo *info = self.apps[indexPath.item];
    [self.delegate appPicker:self didSelectApp:info forPaneIndex:self.targetPaneIndex];
}

- (void)handleCancel {
    [self.delegate appPickerDidCancel:self];
}

@end
