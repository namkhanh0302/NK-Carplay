#import "CSVoiceCommandManager.h"
#import "CSPrivateHeaders.h"
#import <Speech/Speech.h>
#import <AVFoundation/AVFoundation.h>

@implementation CSVoiceCommand
@end

@interface CSVoiceCommandManager ()
@property (nonatomic, assign, readwrite) BOOL listening;
@property (nonatomic, strong, nullable) SFSpeechRecognizer *recognizer;
@property (nonatomic, strong, nullable) AVAudioEngine *audioEngine;
@property (nonatomic, strong, nullable) SFSpeechAudioBufferRecognitionRequest *recognitionRequest;
@property (nonatomic, strong, nullable) SFSpeechRecognitionTask *recognitionTask;
@property (nonatomic, strong, nullable) NSTimer *silenceTimer;
@property (nonatomic, copy, nullable) NSString *lastTranscript;
@end

@implementation CSVoiceCommandManager

+ (instancetype)sharedManager {
    static CSVoiceCommandManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[CSVoiceCommandManager alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSLocale *viLocale = [NSLocale localeWithLocaleIdentifier:@"vi-VN"];
        _recognizer = [[SFSpeechRecognizer alloc] initWithLocale:viLocale];
        if (!_recognizer) {
            _recognizer = [[SFSpeechRecognizer alloc] init];
        }
        _audioEngine = [[AVAudioEngine alloc] init];
    }
    return self;
}

- (NSString *)normalizeVietnamese:(NSString *)input {
    if (!input.length) return @"";
    NSString *lower = input.lowercaseString;
    // Strip Vietnamese diacritics for resilient matching
    NSString *folded = [lower stringByFoldingWithOptions:NSDiacriticInsensitiveSearch
                                                  locale:[NSLocale localeWithLocaleIdentifier:@"vi-VN"]];
    folded = [folded stringByReplacingOccurrencesOfString:@"đ" withString:@"d"];
    folded = [folded stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    return folded;
}

- (NSInteger)extractPaneIndexFromNormalized:(NSString *)text {
    if ([text containsString:@"o 1"] || [text containsString:@"o mot"] || [text containsString:@"ben trai"] || [text containsString:@"so 1"]) return 0;
    if ([text containsString:@"o 2"] || [text containsString:@"o hai"] || [text containsString:@"ben phai"] || [text containsString:@"so 2"]) return 1;
    if ([text containsString:@"o 3"] || [text containsString:@"o ba"] || [text containsString:@"so 3"]) return 2;
    if ([text containsString:@"o 4"] || [text containsString:@"o bon"] || [text containsString:@"so 4"]) return 3;
    return -1;
}

- (nullable NSString *)resolveBundleIDFromNormalized:(NSString *)text {
    NSDictionary<NSString *, NSString *> *aliases = @{
        @"youtube":      @"com.google.ios.youtube",
        @"you tube":     @"com.google.ios.youtube",
        @"google map":   @"com.google.Maps",
        @"ban do google":@"com.google.Maps",
        @"apple map":    @"com.apple.Maps",
        @"ban do apple": @"com.apple.Maps",
        @"ban do":       @"com.google.Maps",
        @"vietmap":      @"com.vietmap.s2",
        @"viet map":     @"com.vietmap.s2",
        @"waze":         @"com.waze.iphone",
        @"spotify":      @"com.spotify.client",
        @"nhac apple":   @"com.apple.Music",
        @"apple music":  @"com.apple.Music",
        @"zing mp3":     @"com.zing.mp3",
        @"zing":         @"com.zing.mp3",
        @"nhac cua tui": @"com.nct.NhacCuaTui",
        @"safari":       @"com.apple.mobilesafari",
        @"trinh duyet":  @"com.apple.mobilesafari",
        @"zalo":         @"vn.com.vng.zingalo",
        @"dien thoai":   @"com.apple.mobilephone",
        @"podcast":      @"com.apple.podcasts",
    };

    for (NSString *key in aliases) {
        if ([text containsString:key]) {
            return aliases[key];
        }
    }

    // Dynamic fallback: scan installed app localized names
    Class wsClass = NSClassFromString(@"LSApplicationWorkspace");
    if (wsClass && [wsClass respondsToSelector:@selector(defaultWorkspace)]) {
        LSApplicationWorkspace *ws = [wsClass defaultWorkspace];
        if ([ws respondsToSelector:@selector(allInstalledApplications)]) {
            for (LSApplicationProxy *proxy in [ws allInstalledApplications]) {
                if (!proxy.localizedName.length || !proxy.applicationIdentifier.length) continue;
                NSString *normName = [self normalizeVietnamese:proxy.localizedName];
                if (normName.length >= 3 && [text containsString:normName]) {
                    return proxy.applicationIdentifier;
                }
            }
        }
    }
    return nil;
}

- (CSVoiceCommand *)parseVietnameseTranscript:(NSString *)transcript {
    NSString *norm = [self normalizeVietnamese:transcript];
    CSVoiceCommand *cmd = [CSVoiceCommand new];
    cmd.type = CSVoiceActionNone;
    cmd.paneIndex = [self extractPaneIndexFromNormalized:norm];

    // Hide / Show overlay
    if ([norm containsString:@"an split"] || [norm containsString:@"an man hinh"] ||
        [norm containsString:@"ve carplay"] || [norm containsString:@"tat split"]) {
        cmd.type = CSVoiceActionHideOverlay;
        cmd.feedbackMessage = @"Đã ẩn CarSplit";
        return cmd;
    }
    if ([norm containsString:@"hien split"] || [norm containsString:@"mo split"]) {
        cmd.type = CSVoiceActionShowOverlay;
        cmd.feedbackMessage = @"Đã mở CarSplit";
        return cmd;
    }

    // Audio Focus commands
    if ([norm containsString:@"tron am"] || [norm containsString:@"phat song song"] || [norm containsString:@"mix am"]) {
        cmd.type = CSVoiceActionSetAudioMode;
        cmd.audioMode = CSAudioFocusModeMixAll;
        cmd.feedbackMessage = @"Âm thanh: Trộn song song (Mix)";
        return cmd;
    }
    if ([norm containsString:@"chi duong uu tien"] || [norm containsString:@"giam nhac"] || [norm containsString:@"duck"]) {
        cmd.type = CSVoiceActionSetAudioMode;
        cmd.audioMode = CSAudioFocusModeNavDucking;
        cmd.feedbackMessage = @"Âm thanh: Chỉ đường ưu tiên (Duck)";
        return cmd;
    }
    if ([norm containsString:@"am thanh mac dinh"]) {
        cmd.type = CSVoiceActionSetAudioMode;
        cmd.audioMode = CSAudioFocusModeStandard;
        cmd.feedbackMessage = @"Âm thanh: Mặc định iOS";
        return cmd;
    }

    // Thermal / screen dimming
    if ([norm containsString:@"giam nhiet"] || [norm containsString:@"toi man hinh"] ||
        [norm containsString:@"tat man hinh"] || [norm containsString:@"tiet kiem pin"]) {
        cmd.type = CSVoiceActionToggleDimPhone;
        cmd.feedbackMessage = @"Đã bật/tắt giảm sáng iPhone tối ưu nhiệt";
        return cmd;
    }

    // Layout commands
    if ([norm containsString:@"chia 4"] || [norm containsString:@"bon o"] || [norm containsString:@"2x2"] || [norm containsString:@"luoi"]) {
        cmd.type = CSVoiceActionSetLayout;
        cmd.layoutMode = CSLayoutModeFourGrid;
        cmd.feedbackMessage = @"Đã chuyển sang 4 ô (2×2)";
        return cmd;
    }
    if ([norm containsString:@"ba cot"] || [norm containsString:@"3 cot"]) {
        cmd.type = CSVoiceActionSetLayout;
        cmd.layoutMode = CSLayoutModeThreeColumns;
        cmd.feedbackMessage = @"Đã chuyển sang 3 cột dọc";
        return cmd;
    }
    if ([norm containsString:@"3 o phai"] || [norm containsString:@"lon phai"]) {
        cmd.type = CSVoiceActionSetLayout;
        cmd.layoutMode = CSLayoutModeThreeRightBig;
        cmd.feedbackMessage = @"Đã chuyển sang 3 ô (Lớn phải)";
        return cmd;
    }
    if ([norm containsString:@"chia 3"] || [norm containsString:@"ba o"] || [norm containsString:@"lon trai"]) {
        cmd.type = CSVoiceActionSetLayout;
        cmd.layoutMode = CSLayoutModeThreeLeftBig;
        cmd.feedbackMessage = @"Đã chuyển sang 3 ô (Lớn trái)";
        return cmd;
    }
    if ([norm containsString:@"chia 2"] || [norm containsString:@"chia doi"] || [norm containsString:@"hai o"]) {
        cmd.type = CSVoiceActionSetLayout;
        cmd.layoutMode = CSLayoutModeTwoSideBySide;
        cmd.feedbackMessage = @"Đã chuyển sang 2 ô (Trái | Phải)";
        return cmd;
    }
    if ([norm containsString:@"chia 1"] || [norm containsString:@"mot o"] || [norm containsString:@"toan man hinh"]) {
        cmd.type = CSVoiceActionSetLayout;
        cmd.layoutMode = CSLayoutModeSingle;
        cmd.feedbackMessage = @"Đã chuyển sang 1 ô toàn màn hình";
        return cmd;
    }

    // Window actions
    if ([norm containsString:@"dat lai ti le"] || [norm containsString:@"can bang"]) {
        cmd.type = CSVoiceActionResetSplits;
        cmd.feedbackMessage = @"Đã đặt lại tỉ lệ mặc định";
        return cmd;
    }
    if ([norm containsString:@"thu nho"]) {
        cmd.type = CSVoiceActionRestoreLayout;
        cmd.feedbackMessage = @"Đã trở về bố cục chia ô";
        return cmd;
    }
    if ([norm containsString:@"phong to"]) {
        cmd.type = CSVoiceActionMaximizePane;
        cmd.paneIndex = (cmd.paneIndex >= 0) ? cmd.paneIndex : 0;
        cmd.feedbackMessage = [NSString stringWithFormat:@"Phóng to Ô %ld", (long)(cmd.paneIndex + 1)];
        return cmd;
    }
    if ([norm containsString:@"dong o"] || [norm containsString:@"tat o"]) {
        cmd.type = CSVoiceActionClosePane;
        cmd.paneIndex = (cmd.paneIndex >= 0) ? cmd.paneIndex : 0;
        cmd.feedbackMessage = [NSString stringWithFormat:@"Đã đóng Ô %ld", (long)(cmd.paneIndex + 1)];
        return cmd;
    }
    if ([norm containsString:@"tai lai"] || [norm containsString:@"lam moi"]) {
        cmd.type = CSVoiceActionReloadPane;
        cmd.paneIndex = (cmd.paneIndex >= 0) ? cmd.paneIndex : 0;
        cmd.feedbackMessage = [NSString stringWithFormat:@"Đang tải lại Ô %ld", (long)(cmd.paneIndex + 1)];
        return cmd;
    }

    // Open app into pane
    if ([norm containsString:@"mo "] || [norm containsString:@"chay "] || [norm containsString:@"bat "]) {
        NSString *bundleID = [self resolveBundleIDFromNormalized:norm];
        if (bundleID.length > 0) {
            cmd.type = CSVoiceActionOpenAppInPane;
            cmd.bundleID = bundleID;
            cmd.paneIndex = (cmd.paneIndex >= 0) ? cmd.paneIndex : 0;
            cmd.feedbackMessage = [NSString stringWithFormat:@"Đang mở %@ vào Ô %ld", bundleID, (long)(cmd.paneIndex + 1)];
            return cmd;
        }
    }

    cmd.feedbackMessage = [NSString stringWithFormat:@"Chưa hiểu lệnh: \"%@\"", transcript];
    return cmd;
}

- (nullable CSVoiceCommand *)commandFromURLDictionary:(NSDictionary *)dict {
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    NSString *action = [dict[@"action"] isKindOfClass:[NSString class]] ? dict[@"action"] : @"";
    CSVoiceCommand *cmd = [CSVoiceCommand new];
    cmd.paneIndex = dict[@"pane"] ? [dict[@"pane"] integerValue] : -1;

    if ([action isEqualToString:@"layout"]) {
        cmd.type = CSVoiceActionSetLayout;
        cmd.layoutMode = (CSLayoutMode)[dict[@"mode"] integerValue];
        cmd.feedbackMessage = [CSConfig displayNameForLayoutMode:cmd.layoutMode];
        return cmd;
    }
    if ([action isEqualToString:@"open"]) {
        NSString *bundle = dict[@"bundle"];
        if (![bundle isKindOfClass:[NSString class]] || !bundle.length) return nil;
        cmd.type = CSVoiceActionOpenAppInPane;
        cmd.bundleID = bundle;
        cmd.paneIndex = (cmd.paneIndex >= 0) ? cmd.paneIndex : 0;
        cmd.feedbackMessage = [NSString stringWithFormat:@"Mở %@ vào Ô %ld", bundle, (long)(cmd.paneIndex + 1)];
        return cmd;
    }
    if ([action isEqualToString:@"audio"]) {
        cmd.type = CSVoiceActionSetAudioMode;
        cmd.audioMode = (CSAudioFocusMode)[dict[@"mode"] integerValue];
        cmd.feedbackMessage = [CSConfig displayNameForAudioFocusMode:cmd.audioMode];
        return cmd;
    }
    if ([action isEqualToString:@"dim"]) {
        cmd.type = CSVoiceActionToggleDimPhone;
        cmd.feedbackMessage = @"Đổi chế độ tối màn hình iPhone";
        return cmd;
    }
    if ([action isEqualToString:@"show"]) {
        cmd.type = CSVoiceActionShowOverlay;
        cmd.feedbackMessage = @"Mở CarSplit";
        return cmd;
    }
    if ([action isEqualToString:@"hide"]) {
        cmd.type = CSVoiceActionHideOverlay;
        cmd.feedbackMessage = @"Ẩn CarSplit";
        return cmd;
    }
    if ([action isEqualToString:@"say"]) {
        NSString *text = dict[@"text"];
        if ([text isKindOfClass:[NSString class]] && text.length > 0) {
            return [self parseVietnameseTranscript:text];
        }
    }
    return nil;
}

- (void)toggleListening {
    if (self.listening) {
        [self stopListening];
    } else {
        [self startListening];
    }
}

- (void)startListening {
    if (![CSConfig sharedConfig].voiceCommandsEnabled) {
        [self notifyError:@"Đã tắt lệnh giọng nói trong Cài đặt"];
        return;
    }
    if (self.listening) return;

    [SFSpeechRecognizer requestAuthorization:^(SFSpeechRecognizerAuthorizationStatus status) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (status != SFSpeechRecognizerAuthorizationStatusAuthorized) {
                [self notifyError:@"Chưa được cấp quyền nhận diện giọng nói (SFSpeechRecognizer)"];
                return;
            }
            [self beginAudioRecognitionSession];
        });
    }];
}

- (void)beginAudioRecognitionSession {
    if (!self.recognizer || !self.recognizer.isAvailable) {
        [self notifyError:@"Bộ nhận diện tiếng Việt (vi-VN) chưa sẵn sàng"];
        return;
    }

    [self stopListening];

    AVAudioSession *session = [AVAudioSession sharedInstance];
    NSError *sessionErr = nil;
    [session setCategory:AVAudioSessionCategoryPlayAndRecord
                    mode:AVAudioSessionModeMeasurement
                 options:(AVAudioSessionCategoryOptionDuckOthers |
                          AVAudioSessionCategoryOptionDefaultToSpeaker |
                          AVAudioSessionCategoryOptionAllowBluetooth)
                   error:&sessionErr];
    [session setActive:YES withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation error:&sessionErr];

    self.recognitionRequest = [[SFSpeechAudioBufferRecognitionRequest alloc] init];
    self.recognitionRequest.shouldReportPartialResults = YES;
    self.lastTranscript = nil;

    AVAudioInputNode *inputNode = self.audioEngine.inputNode;
    AVAudioFormat *format = [inputNode outputFormatForBus:0];
    [inputNode removeTapOnBus:0];
    [inputNode installTapOnBus:0 bufferSize:1024 format:format block:^(AVAudioPCMBuffer *buffer, AVAudioTime *when) {
        [self.recognitionRequest appendAudioPCMBuffer:buffer];
    }];

    [self.audioEngine prepare];
    NSError *engineErr = nil;
    if (![self.audioEngine startAndReturnError:&engineErr]) {
        [self stopListening];
        [self notifyError:[NSString stringWithFormat:@"Lỗi microphone: %@", engineErr.localizedDescription]];
        return;
    }

    self.listening = YES;
    if ([self.delegate respondsToSelector:@selector(voiceManagerDidUpdateListening:)]) {
        [self.delegate voiceManagerDidUpdateListening:YES];
    }

    __weak typeof(self) weakSelf = self;
    self.recognitionTask = [self.recognizer recognitionTaskWithRequest:self.recognitionRequest
                                                         resultHandler:^(SFSpeechRecognitionResult *result, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;

        BOOL isFinal = NO;
        if (result) {
            NSString *text = result.bestTranscription.formattedString;
            strongSelf.lastTranscript = text;
            isFinal = result.isFinal;

            dispatch_async(dispatch_get_main_queue(), ^{
                if ([strongSelf.delegate respondsToSelector:@selector(voiceManagerDidUpdateTranscript:)]) {
                    [strongSelf.delegate voiceManagerDidUpdateTranscript:text];
                }
                [strongSelf resetSilenceTimer];
            });
        }

        if (error || isFinal) {
            NSString *finalText = strongSelf.lastTranscript;
            dispatch_async(dispatch_get_main_queue(), ^{
                [strongSelf stopListening];
                if (finalText.length > 0) {
                    CSVoiceCommand *cmd = [strongSelf parseVietnameseTranscript:finalText];
                    if ([strongSelf.delegate respondsToSelector:@selector(voiceManagerDidRecognizeCommand:)]) {
                        [strongSelf.delegate voiceManagerDidRecognizeCommand:cmd];
                    }
                } else if (error) {
                    [strongSelf notifyError:@"Không nghe rõ lệnh, thử lại nhé"];
                }
            });
        }
    }];

    [self resetSilenceTimer];
}

- (void)resetSilenceTimer {
    [self.silenceTimer invalidate];
    self.silenceTimer = [NSTimer scheduledTimerWithTimeInterval:2.2
                                                         target:self
                                                       selector:@selector(handleSilenceTimeout)
                                                       userInfo:nil
                                                        repeats:NO];
}

- (void)handleSilenceTimeout {
    if (self.recognitionRequest) {
        [self.recognitionRequest endAudio];
    }
}

- (void)stopListening {
    [self.silenceTimer invalidate];
    self.silenceTimer = nil;

    if (self.audioEngine.isRunning) {
        [self.audioEngine stop];
    }
    [self.audioEngine.inputNode removeTapOnBus:0];

    if (self.recognitionRequest) {
        [self.recognitionRequest endAudio];
        self.recognitionRequest = nil;
    }
    if (self.recognitionTask) {
        [self.recognitionTask cancel];
        self.recognitionTask = nil;
    }

    if (self.listening) {
        self.listening = NO;
        if ([self.delegate respondsToSelector:@selector(voiceManagerDidUpdateListening:)]) {
            [self.delegate voiceManagerDidUpdateListening:NO];
        }
    }
}

- (void)notifyError:(NSString *)message {
    NSLog(@"[CarSplit][Voice] %@", message);
    if ([self.delegate respondsToSelector:@selector(voiceManagerDidFailWithMessage:)]) {
        [self.delegate voiceManagerDidFailWithMessage:message];
    }
}

@end
