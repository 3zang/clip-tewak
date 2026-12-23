#import "CilpVoiceReplacer.h"
#import "CilpConfig.h"
#import "CilpFishClient.h"
#import "CilpToast.h"
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>

static const void *kCilpSendInterceptKey = &kCilpSendInterceptKey;

@interface CilpVoiceReplacer ()
@property (nonatomic, copy, nullable) NSString *armedAudioPath;
@property (nonatomic, strong, nullable) NSDate *armedAt;
@property (nonatomic, assign) BOOL synthesizing;
@property (nonatomic, assign) BOOL hooksInstalled;
@property (nonatomic, weak, nullable) UIView *lastInputView;
@property (nonatomic, weak, nullable) UIButton *renamedSendButton;
@property (nonatomic, weak, nullable) id audioIconElement;
@property (nonatomic, strong) NSMutableArray<NSString *> *autoSteps;
@property (nonatomic, copy, nullable) NSString *autoSnapshot;
@property (nonatomic, weak, nullable) id audioInputElement;
@end

@implementation CilpVoiceReplacer

+ (instancetype)shared {
    static CilpVoiceReplacer *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[self alloc] init];
        instance.autoSteps = [NSMutableArray array];
    });
    return instance;
}

+ (void)setup {
    [[self shared] installHooksIfNeeded];
    [[self shared] startPrefixMonitor];
}

#pragma mark - 待命替换

- (BOOL)isArmed {
    if (self.armedAudioPath.length == 0 || !self.armedAt) return NO;
    if ([[NSDate date] timeIntervalSinceDate:self.armedAt] > 120.0) {
        [self disarm];
        return NO;
    }
    return [[NSFileManager defaultManager] fileExistsAtPath:self.armedAudioPath];
}

- (void)armReplacementAudioAtPath:(NSString *)path {
    self.armedAudioPath = path;
    self.armedAt = [NSDate date];
}

- (void)disarm {
    self.armedAudioPath = nil;
    self.armedAt = nil;
}

/// 把待命音频覆盖到抖音录音文件上。返回是否替换成功。
- (BOOL)replaceAudioAtPath:(NSString *)targetPath {
    if (!self.isArmed || targetPath.length == 0) return NO;
    if ([targetPath isEqualToString:self.armedAudioPath]) return YES;
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm removeItemAtPath:targetPath error:nil];
    return [fm copyItemAtPath:self.armedAudioPath toPath:targetPath error:nil];
}

- (NSString *)diagnosticText {
    CilpConfig *config = [CilpConfig sharedConfig];
    return [[[NSString stringWithFormat:
        @"语音合成诊断\n启用：%@\nAPI Key：%@\n反代：%@\n模型：%@\n音色：%@ (%@)\n前缀正则：%@\n自动发送：%@\n待命替换：%@\n"
         "录音控制类：%@\n上传管理类：%@\n预览气泡类：%@",
        config.voiceEnabled ? @"是" : @"否",
        config.fishAPIKey.length ? @"已填写" : @"未填写",
        config.fishBaseURLString,
        config.fishModel,
        config.fishVoiceName.length ? config.fishVoiceName : @"未选择",
        config.fishVoiceID.length ? config.fishVoiceID : @"无",
        config.voicePrefixPattern,
        config.voiceAutoRecord ? @"是" : @"否",
        self.isArmed ? @"是" : @"否",
        NSClassFromString(@"AWECommentAudioRecorderController") ? @"找到" : @"未找到",
        NSClassFromString(@"AWECommentAudioUploadManager") ? @"找到" : @"未找到",
        NSClassFromString(@"AWECommentInputViewSwiftImpl.CommentInputAudioInputElement")
            ? @"找到" : @"未找到"]
        stringByAppendingFormat:@"\n麦克风元素：%@\n自动发送步骤：%@",
        self.audioIconElement ? @"已捕获" : @"未捕获",
        self.autoSteps.count ? [self.autoSteps componentsJoinedByString:@" → "] : @"无"]
        stringByAppendingFormat:@"\n界面快照（底部按钮/标签）：\n%@",
        self.autoSnapshot.length ? self.autoSnapshot : @"无"];
}

#pragma mark - Hook 安装（运行时替换实现，类不存在就跳过）

static void CilpSwizzle(Class cls, SEL selector, IMP newIMP, IMP *originalIMP) {
    if (!cls) return;
    Method method = class_getInstanceMethod(cls, selector);
    if (!method) return;
    *originalIMP = method_getImplementation(method);
    method_setImplementation(method, newIMP);
}

static void (*orig_audioRecorderDidFinish)(id, SEL, id, BOOL, id);
static void hook_audioRecorderDidFinish(id self, SEL _cmd, id recorder, BOOL success, id error) {
    orig_audioRecorderDidFinish(self, _cmd, recorder, success, error);
    if (!success) return;
    CilpVoiceReplacer *replacer = [CilpVoiceReplacer shared];
    if (!replacer.isArmed) return;
    NSString *path = nil;
    @try { path = [self valueForKey:@"audioFilePath"]; } @catch (__unused NSException *e) {}
    if (![path isKindOfClass:[NSString class]] || path.length == 0) {
        @try {
            id rec = [self valueForKey:@"recorder"];
            NSURL *url = [rec valueForKey:@"url"];
            path = url.path;
        } @catch (__unused NSException *e) {}
    }
    if (path.length > 0) [replacer replaceAudioAtPath:path];
}

static void (*orig_setAudioFilePath)(id, SEL, NSString *);
static void hook_setAudioFilePath(id self, SEL _cmd, NSString *path) {
    orig_setAudioFilePath(self, _cmd, path);
    if (path.length == 0) return;
    CilpVoiceReplacer *replacer = [CilpVoiceReplacer shared];
    if (replacer.isArmed &&
        [[NSFileManager defaultManager] fileExistsAtPath:path]) {
        [replacer replaceAudioAtPath:path];
    }
}

static void CilpReplaceBeforeUpload(id filePath) {
    if (![filePath isKindOfClass:[NSString class]]) return;
    CilpVoiceReplacer *replacer = [CilpVoiceReplacer shared];
    if (!replacer.isArmed) return;
    if ([[NSFileManager defaultManager] fileExistsAtPath:filePath] &&
        [replacer replaceAudioAtPath:filePath]) {
        // 上传前已替换完成，这次待命用完即解除，避免影响下一条语音。
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [replacer disarm];
        });
    }
}

static void (*orig_startUpload)(id, SEL, id);
static void hook_startUpload(id self, SEL _cmd, id filePath) {
    CilpReplaceBeforeUpload(filePath);
    orig_startUpload(self, _cmd, filePath);
}

static void (*orig_uploadCompletion)(id, SEL, id, id);
static void hook_uploadCompletion(id self, SEL _cmd, id filePath, id completion) {
    CilpReplaceBeforeUpload(filePath);
    orig_uploadCompletion(self, _cmd, filePath, completion);
}

static void (*orig_uploadAuthCompletion)(id, SEL, id, id, id);
static void hook_uploadAuthCompletion(id self, SEL _cmd, id filePath, id auth, id completion) {
    CilpReplaceBeforeUpload(filePath);
    orig_uploadAuthCompletion(self, _cmd, filePath, auth, completion);
}

static void (*orig_audioIconViewDidLoad)(id, SEL);
static void hook_audioIconViewDidLoad(id self, SEL _cmd) {
    orig_audioIconViewDidLoad(self, _cmd);
    [CilpVoiceReplacer shared].audioIconElement = self;
}

static void (*orig_handleAudioButton)(id, SEL);
static void hook_handleAudioButton(id self, SEL _cmd) {
    [CilpVoiceReplacer shared].audioIconElement = self;
    orig_handleAudioButton(self, _cmd);
}

static void (*orig_audioInputViewDidLoad)(id, SEL);
static void hook_audioInputViewDidLoad(id self, SEL _cmd) {
    orig_audioInputViewDidLoad(self, _cmd);
    [CilpVoiceReplacer shared].audioInputElement = self;
}

static void (*orig_generatePreviewBubble)(id, SEL, id);
static void hook_generatePreviewBubble(id self, SEL _cmd, id recordedModel) {
    CilpVoiceReplacer *replacer = [CilpVoiceReplacer shared];
    if (recordedModel && replacer.isArmed) {
        NSString *audioPath = nil;
        @try { audioPath = [recordedModel valueForKey:@"audioFilePath"]; }
        @catch (__unused NSException *e) {}
        if ([audioPath isKindOfClass:[NSString class]] && audioPath.length > 0 &&
            [[NSFileManager defaultManager] fileExistsAtPath:audioPath] &&
            [replacer replaceAudioAtPath:audioPath]) {
            NSTimeInterval duration = [CilpFishClient audioDurationAtPath:audioPath];
            if (duration > 0) {
                @try {
                    [recordedModel setValue:@((long long)(duration * 1000))
                                     forKey:@"duration"];
                } @catch (__unused NSException *e) {}
            }
        }
    }
    orig_generatePreviewBubble(self, _cmd, recordedModel);
}

- (void)installHooksIfNeeded {
    if (self.hooksInstalled) return;
    self.hooksInstalled = YES;

    Class recorderController = NSClassFromString(@"AWECommentAudioRecorderController");
    CilpSwizzle(recorderController,
                @selector(audioRecorderDidFinishRecording:success:error:),
                (IMP)hook_audioRecorderDidFinish, (IMP *)&orig_audioRecorderDidFinish);
    CilpSwizzle(recorderController, @selector(setAudioFilePath:),
                (IMP)hook_setAudioFilePath, (IMP *)&orig_setAudioFilePath);

    Class uploadManager = NSClassFromString(@"AWECommentAudioUploadManager");
    CilpSwizzle(uploadManager, @selector(startUploadAudioWithFilePath:),
                (IMP)hook_startUpload, (IMP *)&orig_startUpload);
    CilpSwizzle(uploadManager, @selector(uploadAudioWithFilePath:completion:),
                (IMP)hook_uploadCompletion, (IMP *)&orig_uploadCompletion);
    CilpSwizzle(uploadManager,
                @selector(uploadAudioWithFilePath:authCompletion:completion:),
                (IMP)hook_uploadAuthCompletion, (IMP *)&orig_uploadAuthCompletion);

    Class audioIconElement =
        NSClassFromString(@"AWECommentInputViewSwiftImpl.CommentAudioIconElement");
    CilpSwizzle(audioIconElement, @selector(viewDidLoad),
                (IMP)hook_audioIconViewDidLoad, (IMP *)&orig_audioIconViewDidLoad);
    CilpSwizzle(audioIconElement, @selector(handleAudioButton),
                (IMP)hook_handleAudioButton, (IMP *)&orig_handleAudioButton);

    Class inputElement =
        NSClassFromString(@"AWECommentInputViewSwiftImpl.CommentInputAudioInputElement");
    CilpSwizzle(inputElement, @selector(viewDidLoad),
                (IMP)hook_audioInputViewDidLoad, (IMP *)&orig_audioInputViewDidLoad);
    CilpSwizzle(inputElement,
                @selector(generateAudioPreviewBubbleWithRecordedModel:),
                (IMP)hook_generatePreviewBubble, (IMP *)&orig_generatePreviewBubble);
}

#pragma mark - 输入框前缀监听

- (void)startPrefixMonitor {
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self
               selector:@selector(inputTextDidChange:)
                   name:UITextViewTextDidChangeNotification
                 object:nil];
    [center addObserver:self
               selector:@selector(inputTextDidChange:)
                   name:UITextFieldTextDidChangeNotification
                 object:nil];
}

/// 是不是我们自己面板里的输入框（设置页/语音页），是就跳过。
- (BOOL)isOurOwnInput:(UIView *)view {
    UIResponder *responder = view;
    while (responder) {
        if ([NSStringFromClass([responder class]) hasPrefix:@"Cilp"]) return YES;
        responder = responder.nextResponder;
    }
    return NO;
}

- (NSString *)textOfInput:(UIView *)view {
    if ([view isKindOfClass:[UITextView class]]) return ((UITextView *)view).text;
    if ([view isKindOfClass:[UITextField class]]) return ((UITextField *)view).text;
    return nil;
}

/// 前缀正则匹配成功时返回去掉前缀后的正文，否则 nil。
- (nullable NSString *)voiceTextFromInputText:(NSString *)text {
    CilpConfig *config = [CilpConfig sharedConfig];
    if (!config.voiceEnabled || text.length == 0) return nil;
    NSError *error = nil;
    NSRegularExpression *regex =
        [NSRegularExpression regularExpressionWithPattern:config.voicePrefixPattern
                                                  options:0
                                                    error:&error];
    if (!regex) return nil;
    NSTextCheckingResult *match =
        [regex firstMatchInString:text options:0 range:NSMakeRange(0, text.length)];
    if (!match || match.range.location != 0 || match.range.length == 0) return nil;
    NSString *rest = [text substringFromIndex:NSMaxRange(match.range)];
    rest = [rest stringByTrimmingCharactersInSet:
            [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    return rest.length > 0 ? rest : nil;
}

/// 只看前缀是否匹配（正文可为空），用于发送按钮改名。
- (BOOL)prefixMatchesInputText:(NSString *)text {
    CilpConfig *config = [CilpConfig sharedConfig];
    if (!config.voiceEnabled || text.length == 0) return NO;
    NSRegularExpression *regex =
        [NSRegularExpression regularExpressionWithPattern:config.voicePrefixPattern
                                                  options:0
                                                    error:nil];
    if (!regex) return NO;
    NSTextCheckingResult *match =
        [regex firstMatchInString:text options:0 range:NSMakeRange(0, text.length)];
    return match && match.range.location == 0 && match.range.length > 0;
}

- (void)inputTextDidChange:(NSNotification *)notification {
    UIView *input = notification.object;
    if (![input isKindOfClass:[UIView class]] || !input.window) return;
    if ([self isOurOwnInput:input]) return;
    NSString *text = [self textOfInput:input];
    if ([self prefixMatchesInputText:text]) {
        self.lastInputView = input;
        [self attachSendInterceptNearInput:input];
        [self renameSendButtonNearInput:input toSynthesize:YES];
    } else if (self.renamedSendButton) {
        [self renameSendButtonNearInput:input toSynthesize:NO];
    }
}

/// 前缀匹配时右下角发送按钮文字变「合成」，不匹配时恢复「发送」。
- (void)renameSendButtonNearInput:(UIView *)input toSynthesize:(BOOL)toSynthesize {
    if (!toSynthesize) {
        UIButton *button = self.renamedSendButton;
        if (button && [button.currentTitle isEqualToString:@"合成"]) {
            [button setTitle:@"发送" forState:UIControlStateNormal];
            if ([button.accessibilityLabel isEqualToString:@"合成"]) {
                button.accessibilityLabel = @"发送";
            }
        }
        self.renamedSendButton = nil;
        return;
    }
    UIButton *button = [self sendButtonNearInput:input];
    if (!button) {
        // 发送按钮可能还没出现，稍后再试两次。
        __weak CilpVoiceReplacer *weakSelf = self;
        __weak UIView *weakInput = input;
        for (NSNumber *delay in @[@0.3, @0.8]) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
                                         (int64_t)(delay.doubleValue * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                CilpVoiceReplacer *strongSelf = weakSelf;
                UIView *strongInput = weakInput;
                if (!strongSelf || !strongInput || strongSelf.renamedSendButton) return;
                if ([strongSelf prefixMatchesInputText:
                        [strongSelf textOfInput:strongInput]]) {
                    [strongSelf renameSendButtonNearInput:strongInput toSynthesize:YES];
                }
            });
        }
        return;
    }
    if ([button.currentTitle isEqualToString:@"发送"]) {
        [button setTitle:@"合成" forState:UIControlStateNormal];
    }
    if ([button.accessibilityLabel isEqualToString:@"发送"]) {
        button.accessibilityLabel = @"合成";
    }
    self.renamedSendButton = button;
}

#pragma mark - 找按钮

- (void)collectButtonsInView:(UIView *)view
                        into:(NSMutableArray<UIButton *> *)buttons
                       depth:(NSUInteger)depth {
    if (depth > 24 || view.hidden || view.alpha <= 0.01) return;
    if ([view isKindOfClass:[UIButton class]]) {
        [buttons addObject:(UIButton *)view];
    }
    for (UIView *subview in view.subviews) {
        [self collectButtonsInView:subview into:buttons depth:depth + 1];
    }
}

- (NSArray<UIButton *> *)allVisibleButtons {
    NSMutableArray<UIButton *> *buttons = [NSMutableArray array];
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (window.hidden) continue;
            [self collectButtonsInView:window into:buttons depth:0];
        }
    }
    return buttons;
}

- (NSString *)buttonText:(UIButton *)button {
    NSMutableString *text = [NSMutableString string];
    if (button.currentTitle.length) [text appendString:button.currentTitle];
    if (button.accessibilityLabel.length) [text appendString:button.accessibilityLabel];
    return text;
}

/// 输入框附近的「发送」按钮（和自动发送同一套启发式：标题/无障碍标签 + 几何位置）。
- (nullable UIButton *)sendButtonNearInput:(UIView *)input {
    CGRect inputFrame = [input convertRect:input.bounds toView:nil];
    UIButton *best = nil;
    NSInteger bestScore = 0;
    for (UIButton *button in [self allVisibleButtons]) {
        if (!button.enabled || !button.window) continue;
        if ([self isOurOwnInput:button]) continue;
        NSString *title = button.currentTitle ?: @"";
        NSString *label = button.accessibilityLabel ?: @"";
        NSInteger score = 0;
        if ([title isEqualToString:@"发送"] || [label isEqualToString:@"发送"] ||
            [title isEqualToString:@"合成"] || [label isEqualToString:@"合成"]) score = 100;
        else if ([title hasPrefix:@"发送"] || [label hasPrefix:@"发送"]) score = 80;
        else if ([title containsString:@"发送"] || [label containsString:@"发送"]) score = 60;
        if (score == 0) continue;
        if ([title hasPrefix:@"发送给"] || [label hasPrefix:@"发送给"]) continue;
        CGRect frame = [button convertRect:button.bounds toView:nil];
        if (frame.size.width < 18 || frame.size.height < 18) continue;
        if (fabs(CGRectGetMidY(frame) - CGRectGetMidY(inputFrame)) > 120) continue;
        if (CGRectGetMidX(frame) < CGRectGetMidX(inputFrame) - 20) continue;
        if (score > bestScore) {
            bestScore = score;
            best = button;
        }
    }
    return best;
}

- (void)attachSendInterceptNearInput:(UIView *)input {
    UIButton *sendButton = [self sendButtonNearInput:input];
    if (!sendButton) return;
    if (objc_getAssociatedObject(sendButton, kCilpSendInterceptKey)) return;
    objc_setAssociatedObject(sendButton, kCilpSendInterceptKey, @YES,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UITapGestureRecognizer *tap =
        [[UITapGestureRecognizer alloc] initWithTarget:self
                                                action:@selector(sendButtonIntercepted:)];
    tap.cancelsTouchesInView = YES;
    [sendButton addGestureRecognizer:tap];
}

#pragma mark - 前缀触发合成发送

- (void)sendButtonIntercepted:(UITapGestureRecognizer *)gesture {
    UIView *input = self.lastInputView;
    NSString *voiceText = [self voiceTextFromInputText:[self textOfInput:input]];
    if (!voiceText) {
        // 前缀已不匹配，放行原来的发送。
        UIButton *button = (UIButton *)gesture.view;
        [button sendActionsForControlEvents:UIControlEventTouchUpInside];
        return;
    }
    if (self.synthesizing) {
        [CilpToast showMessage:@"语音正在合成，请稍等"];
        return;
    }
    CilpConfig *config = [CilpConfig sharedConfig];
    if (config.fishAPIKey.length == 0) {
        [CilpToast showMessage:@"请先在语音合成里填写 fish.audio API Key"];
        return;
    }
    self.synthesizing = YES;
    [CilpToast showMessage:@"正在合成语音…"];
    __weak CilpVoiceReplacer *weakSelf = self;
    [[CilpFishClient sharedClient] synthesizeText:voiceText
                                       completion:^(NSString *audioPath,
                                                    NSTimeInterval duration,
                                                    NSError *error) {
        CilpVoiceReplacer *strongSelf = weakSelf;
        strongSelf.synthesizing = NO;
        if (error || audioPath.length == 0) {
            [CilpToast showMessage:error.localizedDescription ?: @"语音合成失败"];
            return;
        }
        [strongSelf armReplacementAudioAtPath:audioPath];
        // 清空输入框，避免前缀文本被当成文字评论发出去。
        UIView *currentInput = strongSelf.lastInputView;
        if ([currentInput isKindOfClass:[UITextView class]]) {
            ((UITextView *)currentInput).text = @"";
        } else if ([currentInput isKindOfClass:[UITextField class]]) {
            ((UITextField *)currentInput).text = @"";
        }
        [currentInput resignFirstResponder];
        [strongSelf renameSendButtonNearInput:currentInput toSynthesize:NO];
        // 合成后默认自动录音；开关只控制录完是否自动点发送。
        // 等键盘收起动画结束再打开录音界面，避免被收起动画打断。
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [strongSelf attemptAutoRecordSend];
        });
    }];
}

/// 合成后自动走完录音发送，不需要人工介入：
/// 调用捕获到的麦克风元素打开录音界面 → 按住录音控件约 1.5 秒 → 松开 →
/// 点预览里的发送。任一步找不到控件会记录到诊断并提示，替换保持待命。
- (void)attemptAutoRecordSend {
    [self.autoSteps removeAllObjects];
    [self.autoSteps addObject:@"合成完成"];
    if (![self openVoiceRecordingUI] && ![self openVoiceRecordingUIByScanning]) {
        [self.autoSteps addObject:@"没找到麦克风入口"];
        self.autoSnapshot = [self bottomAreaSnapshot];
        [CilpToast showMessage:@"语音已合成，点麦克风录一小段即可发送"];
        return;
    }
    [self waitForRecordControlAttempts:14 retriedMic:NO];
}

- (BOOL)elementIsOnScreen:(id)element {
    if (!element) return NO;
    UIView *view = nil;
    @try { view = [element valueForKey:@"view"]; } @catch (__unused NSException *e) {}
    return [view isKindOfClass:[UIView class]] && view.window != nil && !view.hidden;
}

- (BOOL)openVoiceRecordingUI {
    id element = self.audioIconElement;
    if (element && [element respondsToSelector:@selector(handleAudioButton)]) {
        [self.autoSteps addObject:@"调用麦克风元素"];
        ((void (*)(id, SEL))objc_msgSend)(element, @selector(handleAudioButton));
        return YES;
    }
    UIButton *micButton = [self buttonMatchingKeywords:@[@"语音", @"麦克风", @"录音"]
                                           nearInput:self.lastInputView];
    if (!micButton) micButton = [self iconButtonLeftOfInput:self.lastInputView];
    if (!micButton) return NO;
    [self.autoSteps addObject:@"点击麦克风按钮"];
    [micButton sendActionsForControlEvents:UIControlEventTouchUpInside];
    return YES;
}

/// 扫描当前界面，找类名含 Audio 的视图，沿响应链找能 handleAudioButton 的元素。
- (BOOL)openVoiceRecordingUIByScanning {
    NSMutableArray<UIView *> *stack = [NSMutableArray array];
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (!window.hidden) [stack addObject:window];
        }
    }
    NSUInteger scanned = 0;
    while (stack.count > 0 && scanned < 4000) {
        UIView *view = stack.lastObject;
        [stack removeLastObject];
        scanned += 1;
        NSString *className = NSStringFromClass([view class]);
        if ([className containsString:@"Audio"] &&
            ![self isOurOwnInput:view]) {
            UIResponder *responder = view;
            while (responder) {
                if ([responder respondsToSelector:@selector(handleAudioButton)] &&
                    ![responder isKindOfClass:[UIView class]]) {
                    self.audioIconElement = responder;
                    [self.autoSteps addObject:@"扫描到麦克风元素"];
                    ((void (*)(id, SEL))objc_msgSend)(responder,
                                                      @selector(handleAudioButton));
                    return YES;
                }
                responder = responder.nextResponder;
            }
        }
        [stack addObjectsFromArray:view.subviews];
    }
    UIButton *micButton = [self iconButtonLeftOfInput:self.lastInputView];
    if (micButton) {
        [self.autoSteps addObject:@"点击麦克风图标按钮"];
        [micButton sendActionsForControlEvents:UIControlEventTouchUpInside];
        return YES;
    }
    return NO;
}

/// 输入框同一行左侧的图标按钮（麦克风通常没文字）。
- (nullable UIButton *)iconButtonLeftOfInput:(nullable UIView *)input {
    if (!input) return nil;
    CGRect inputFrame = [input convertRect:input.bounds toView:nil];
    UIButton *best = nil;
    CGFloat bestDistance = CGFLOAT_MAX;
    for (UIButton *button in [self allVisibleButtons]) {
        if (!button.enabled || !button.window) continue;
        if ([self isOurOwnInput:button]) continue;
        if (button.currentTitle.length > 0) continue;
        CGRect frame = [button convertRect:button.bounds toView:nil];
        if (frame.size.width < 24 || frame.size.width > 64 ||
            frame.size.height < 24 || frame.size.height > 64) continue;
        if (fabs(CGRectGetMidY(frame) - CGRectGetMidY(inputFrame)) > 40) continue;
        if (CGRectGetMaxX(frame) > CGRectGetMinX(inputFrame) + 8) continue;
        CGFloat distance = CGRectGetMinX(inputFrame) - CGRectGetMidX(frame);
        if (distance < bestDistance) {
            bestDistance = distance;
            best = button;
        }
    }
    return best;
}

- (void)waitForRecordControlAttempts:(NSInteger)attempts retriedMic:(BOOL)retriedMic {
    UIView *recordView = [self recordPressView];
    if (recordView) {
        [self.autoSteps addObject:[NSString stringWithFormat:@"按住录音(%@)",
                                   NSStringFromClass([recordView class])]];
        [self pressDownView:recordView];
        __weak CilpVoiceReplacer *weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [weakSelf pressUpView:recordView];
            [weakSelf.autoSteps addObject:@"松开录音"];
            [weakSelf waitForPreviewSendAttempts:10 recordView:recordView
                                     tappedAgain:NO];
        });
        return;
    }
    if (!retriedMic && attempts == 7) {
        // 过半还没出现录音区：换一种找法——扫描界面找当前麦克风元素/图标按钮。
        retriedMic = YES;
        [self.autoSteps addObject:@"重试打开录音界面"];
        if (![self openVoiceRecordingUIByScanning]) {
            [self openVoiceRecordingUI];
        }
    }
    if (attempts <= 0) {
        [self.autoSteps addObject:@"没找到录音控件"];
        self.autoSnapshot = [self bottomAreaSnapshot];
        [CilpToast showMessage:@"语音已合成，按住录音一小段即可发送"];
        return;
    }
    __weak CilpVoiceReplacer *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [weakSelf waitForRecordControlAttempts:attempts - 1 retriedMic:retriedMic];
    });
}

- (void)pressDownView:(UIView *)view {
    if ([view isKindOfClass:[UIControl class]]) {
        [(UIControl *)view sendActionsForControlEvents:UIControlEventTouchDown];
    }
    [view touchesBegan:[NSSet set] withEvent:nil];
    for (UIGestureRecognizer *gesture in view.gestureRecognizers) {
        if ([gesture isKindOfClass:[UILongPressGestureRecognizer class]]) {
            [gesture setValue:@(UIGestureRecognizerStateBegan) forKey:@"state"];
        }
    }
}

- (void)pressUpView:(UIView *)view {
    if ([view isKindOfClass:[UIControl class]]) {
        [(UIControl *)view sendActionsForControlEvents:UIControlEventTouchUpInside];
    }
    [view touchesEnded:[NSSet set] withEvent:nil];
    for (UIGestureRecognizer *gesture in view.gestureRecognizers) {
        if ([gesture isKindOfClass:[UILongPressGestureRecognizer class]]) {
            [gesture setValue:@(UIGestureRecognizerStateEnded) forKey:@"state"];
        }
    }
}

- (void)waitForPreviewSendAttempts:(NSInteger)attempts
                        recordView:(nullable UIView *)recordView
                       tappedAgain:(BOOL)tappedAgain {
    UIButton *sendButton = [self buttonMatchingKeywords:@[@"发送"] nearInput:nil];
    if (sendButton && sendButton != self.renamedSendButton) {
        if (![CilpConfig sharedConfig].voiceAutoRecord) {
            [self.autoSteps addObject:@"停在预览等手动发送"];
            [CilpToast showMessage:@"语音已合成，确认后点发送"];
            return;
        }
        [self.autoSteps addObject:@"点击预览发送"];
        [sendButton sendActionsForControlEvents:UIControlEventTouchUpInside];
        return;
    }
    if (attempts <= 0) {
        if (!tappedAgain && recordView) {
            [self.autoSteps addObject:@"再点录音结束"];
            [self pressDownView:recordView];
            __weak CilpVoiceReplacer *weakSelf = self;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                [weakSelf pressUpView:recordView];
                [weakSelf waitForPreviewSendAttempts:8 recordView:recordView
                                         tappedAgain:YES];
            });
            return;
        }
        [self.autoSteps addObject:@"没找到预览发送"];
        self.autoSnapshot = [self bottomAreaSnapshot];
        [CilpToast showMessage:@"语音已合成，在预览里点发送即可"];
        return;
    }
    __weak CilpVoiceReplacer *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [weakSelf waitForPreviewSendAttempts:attempts - 1
                                  recordView:recordView
                                 tappedAgain:tappedAgain];
    });
}

/// 录音按压区：优先按钮文字，其次含录音文字标签的可按祖先（含普通 UIView+手势），
/// 再其次语音输入元素的视图，最后底部大面积可按区域。
- (nullable UIView *)recordPressView {
    NSArray<NSString *> *keywords =
        @[@"按住说话", @"长按录音", @"按住录音", @"松开结束", @"点击录音",
          @"按住", @"长按", @"说话"];
    for (UIButton *button in [self allVisibleButtons]) {
        if (!button.enabled || !button.window) continue;
        if ([self isOurOwnInput:button]) continue;
        NSString *text = [self buttonText:button];
        for (NSString *keyword in keywords) {
            if ([text containsString:keyword]) return button;
        }
    }
    NSMutableArray<UILabel *> *labels = [NSMutableArray array];
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (!window.hidden) [self collectLabelsInView:window into:labels depth:0];
        }
    }
    for (UILabel *label in labels) {
        if (!label.window || label.hidden) continue;
        BOOL matched = NO;
        for (NSString *keyword in keywords) {
            if ([label.text containsString:keyword]) { matched = YES; break; }
        }
        if (!matched) continue;
        UIView *view = label;
        UIView *fallback = label.superview;
        while (view) {
            if ([self isOurOwnInput:view]) break;
            if ([view isKindOfClass:[UIControl class]] ||
                view.gestureRecognizers.count > 0) {
                return view;
            }
            view = view.superview;
        }
        if (fallback && ![self isOurOwnInput:fallback]) return fallback;
    }
    // 语音输入元素的视图（录音面板通常挂在它下面）
    id element = self.audioInputElement;
    if (element && [element respondsToSelector:@selector(view)]) {
        UIView *elementView = nil;
        @try { elementView = [element valueForKey:@"view"]; } @catch (__unused NSException *e) {}
        if ([elementView isKindOfClass:[UIView class]] && elementView.window &&
            !elementView.hidden && elementView.bounds.size.height > 30) {
            NSMutableArray<UIButton *> *buttons = [NSMutableArray array];
            [self collectButtonsInView:elementView into:buttons depth:0];
            for (UIButton *button in buttons) {
                if (button.enabled) return button;
            }
            return elementView;
        }
    }
    return nil;
}

/// 失败时冻结底部界面结构，方便定位录音控件真实形态。
- (NSString *)bottomAreaSnapshot {
    NSMutableArray<NSString *> *lines = [NSMutableArray array];
    for (UIButton *button in [self allVisibleButtons]) {
        if (!button.window || [self isOurOwnInput:button]) continue;
        CGRect frame = [button convertRect:button.bounds toView:nil];
        CGFloat screenHeight = button.window.bounds.size.height;
        if (CGRectGetMidY(frame) < screenHeight * 0.45) continue;
        [lines addObject:[NSString stringWithFormat:@"按钮 %@ 标题=%@ 标签=%@ (%.0f,%.0f %.0fx%.0f)",
                          NSStringFromClass([button class]),
                          button.currentTitle ?: @"", button.accessibilityLabel ?: @"",
                          frame.origin.x, frame.origin.y,
                          frame.size.width, frame.size.height]];
        if (lines.count >= 30) break;
    }
    NSMutableArray<UILabel *> *labels = [NSMutableArray array];
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (!window.hidden) [self collectLabelsInView:window into:labels depth:0];
        }
    }
    for (UILabel *label in labels) {
        if (!label.window || label.hidden || label.text.length == 0) continue;
        if ([self isOurOwnInput:label]) continue;
        CGRect frame = [label convertRect:label.bounds toView:nil];
        CGFloat screenHeight = label.window.bounds.size.height;
        if (CGRectGetMidY(frame) < screenHeight * 0.45) continue;
        [lines addObject:[NSString stringWithFormat:@"标签 %@ 文字=%@ 父=%@ (%.0f,%.0f %.0fx%.0f)",
                          NSStringFromClass([label class]), label.text,
                          NSStringFromClass([label.superview class]),
                          frame.origin.x, frame.origin.y,
                          frame.size.width, frame.size.height]];
        if (lines.count >= 50) break;
    }
    return [lines componentsJoinedByString:@"\n"];
}

- (void)collectLabelsInView:(UIView *)view
                       into:(NSMutableArray<UILabel *> *)labels
                      depth:(NSUInteger)depth {
    if (depth > 24 || view.hidden || view.alpha <= 0.01) return;
    if ([view isKindOfClass:[UILabel class]]) [labels addObject:(UILabel *)view];
    for (UIView *subview in view.subviews) {
        [self collectLabelsInView:subview into:labels depth:depth + 1];
    }
}

- (nullable UIButton *)buttonMatchingKeywords:(NSArray<NSString *> *)keywords
                                    nearInput:(nullable UIView *)input {
    CGRect inputFrame = input ? [input convertRect:input.bounds toView:nil] : CGRectZero;
    for (UIButton *button in [self allVisibleButtons]) {
        if (!button.enabled || !button.window) continue;
        if ([self isOurOwnInput:button]) continue;
        NSString *text = [self buttonText:button];
        BOOL matched = NO;
        for (NSString *keyword in keywords) {
            if ([text containsString:keyword]) { matched = YES; break; }
        }
        if (!matched) continue;
        CGRect frame = [button convertRect:button.bounds toView:nil];
        if (frame.size.width < 18 || frame.size.height < 18) continue;
        if (input && fabs(CGRectGetMidY(frame) - CGRectGetMidY(inputFrame)) > 160) continue;
        return button;
    }
    return nil;
}

@end
