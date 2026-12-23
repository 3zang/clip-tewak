#import "CilpManagerViewController.h"
#import "CilpAPIClient.h"
#import "CilpConfig.h"
#import "CilpLocalStore.h"
#import "CilpTheme.h"
#import "CilpToast.h"
#import "CilpClipboardImporter.h"
#import "CilpSettingsViewController.h"

static NSString * const kCilpClipboardCellIdentifier = @"CilpClipboardCell";

@interface CilpManagerViewController () <UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, copy) NSArray<NSString *> *items;
@property (nonatomic, copy, nullable) NSString *listErrorMessage;
@property (nonatomic, assign) BOOL loadingList;
@property (nonatomic, assign) NSUInteger listRequestSequence;

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIRefreshControl *refreshControl;
@property (nonatomic, strong) UIView *stateContainer;
@property (nonatomic, strong) UIStackView *stateStack;
@property (nonatomic, strong) UIActivityIndicatorView *stateSpinner;
@property (nonatomic, strong) UILabel *stateLabel;
@property (nonatomic, strong) UIBarButtonItem *settingsButtonItem;
@property (nonatomic, strong) UIBarButtonItem *importButtonItem;
@property (nonatomic, strong) UIBarButtonItem *closeButtonItem;
@property (nonatomic, strong) UIView *topCoverView;
@property (nonatomic, strong) CAGradientLayer *topGradientLayer;
@property (nonatomic, strong) CAGradientLayer *topBlurMaskLayer;
@property (nonatomic, strong) CALayer *panelBlurBackdropLayer;
@property (nonatomic, strong) UIView *panelBlurTintView;

- (void)closePanelWithCompletion:(nullable void (^)(void))completion;

@end

static UIView *CilpFindEditableView(UIView *view, Class targetClass, NSUInteger depth) {
    if (!view || depth > 32) return nil;
    if (view.hidden || view.alpha <= 0.01 || !view.userInteractionEnabled || view.window == nil) {
        return nil;
    }
    if ([view isKindOfClass:targetClass]) {
        return view;
    }
    for (UIView *subview in view.subviews) {
        UIView *found = CilpFindEditableView(subview, targetClass, depth + 1);
        if (found) return found;
    }
    return nil;
}

static UIView *CilpFindKeyboardTargetInView(UIView *view) {
    UITextView *textView = (UITextView *)CilpFindEditableView(view, [UITextView class], 0);
    if (textView && textView.editable) {
        return textView;
    }

    UITextField *textField = (UITextField *)CilpFindEditableView(view, [UITextField class], 0);
    if (textField && textField.enabled) {
        return textField;
    }
    return nil;
}

static UIView *CilpFindKeyboardTargetInViewController(UIViewController *controller) {
    if (!controller || !controller.isViewLoaded) return nil;
    return CilpFindKeyboardTargetInView(controller.view);
}

// 自动粘贴的目标：优先用 presenter 内的输入框，
// 找不到再退到当前窗口里找，避免输入框挂在 presenter 之外时粘贴落空。
static UIView *CilpFindAutoPasteTarget(UIViewController *controller) {
    UIView *target = CilpFindKeyboardTargetInViewController(controller);
    if (target) return target;

    NSMutableArray<UIWindow *> *windows = [NSMutableArray array];
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (window.isKeyWindow) {
                [windows insertObject:window atIndex:0];
            } else {
                [windows addObject:window];
            }
        }
    }
    for (UIWindow *window in windows) {
        target = CilpFindKeyboardTargetInView(window);
        if (target) return target;
    }
    return nil;
}

static NSString *CilpTextOfEditableView(UIView *view) {
    if ([view isKindOfClass:[UITextView class]]) {
        return ((UITextView *)view).text ?: @"";
    }
    if ([view isKindOfClass:[UITextField class]]) {
        return ((UITextField *)view).text ?: @"";
    }
    return nil;
}

static NSString *CilpSelectedTextOfEditableView(UIView *view) {
    if ([view isKindOfClass:[UITextView class]]) {
        UITextView *textView = (UITextView *)view;
        NSRange range = textView.selectedRange;
        NSString *text = textView.text ?: @"";
        if (range.location != NSNotFound && NSMaxRange(range) <= text.length) {
            return [text substringWithRange:range];
        }
        return @"";
    }
    if ([view isKindOfClass:[UITextField class]]) {
        UITextField *textField = (UITextField *)view;
        UITextRange *range = textField.selectedTextRange;
        if (range) {
            return [textField textInRange:range] ?: @"";
        }
    }
    return @"";
}

static void CilpMoveCursorToStart(UIView *view) {
    // 宿主输入框可能是包着 UITextView 的自定义视图，递归找真正的文本控件。
    if ([view isKindOfClass:[UITextView class]]) {
        ((UITextView *)view).selectedRange = NSMakeRange(0, 0);
        return;
    }
    if ([view isKindOfClass:[UITextField class]]) {
        UITextField *field = (UITextField *)view;
        UITextPosition *start = field.beginningOfDocument;
        field.selectedTextRange = [field textRangeFromPosition:start toPosition:start];
        return;
    }
    for (UIView *subview in view.subviews) {
        CilpMoveCursorToStart(subview);
    }
}

static void CilpMoveCursorToStartRepeatedly(UIView *view) {
    // 宿主常在文本变更回调里异步把光标重置到末尾，延时多设几次压过它。
    CilpMoveCursorToStart(view);
    for (NSNumber *delay in @[@0.08, @0.2, @0.45]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
                                     (int64_t)(delay.doubleValue * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            CilpMoveCursorToStart(view);
        });
    }
}

static BOOL CilpInsertTextIntoEditableView(UIView *view, NSString *text, BOOL activateKeyboard) {
    if (!view || text.length == 0) return NO;
    if (activateKeyboard && !view.isFirstResponder && ![view becomeFirstResponder]) return NO;

    NSString *before = CilpTextOfEditableView(view);
    NSString *selectedBefore = CilpSelectedTextOfEditableView(view);
    // 选中的原文恰好与要粘贴的文本相同：替换后全文不变也算成功，不能再补插一次造成重复。
    BOOL unchangedMeansReplaced = [selectedBefore isEqualToString:text];

    // 先走键盘输入路径 insertText:，在光标处插入并正常触发宿主的文本变更回调。
    if ([view conformsToProtocol:@protocol(UIKeyInput)]) {
        [(id<UIKeyInput>)view insertText:text];
        NSString *after = CilpTextOfEditableView(view);
        if (!after || ![after isEqualToString:before] || unchangedMeansReplaced) {
            if ([CilpConfig sharedConfig].cursorToStartAfterPaste) {
                CilpMoveCursorToStartRepeatedly(view);
            }
            return YES;
        }
    }

    // insertText: 被宿主拦截时，再退到真正的粘贴动作（剪贴板里已是这段文本）；
    // 静默插入不走粘贴动作，避免在未激活输入框时触发菜单等副作用。
    if (activateKeyboard &&
        [view respondsToSelector:@selector(paste:)] &&
        [view canPerformAction:@selector(paste:) withSender:nil]) {
        [view paste:nil];
        NSString *after = CilpTextOfEditableView(view);
        if (!after || ![after isEqualToString:before]) {
            if ([CilpConfig sharedConfig].cursorToStartAfterPaste) {
                CilpMoveCursorToStartRepeatedly(view);
            }
            return YES;
        }
    }
    return NO;
}

static BOOL CilpPasteTextIntoEditableView(UIView *view, NSString *text) {
    return CilpInsertTextIntoEditableView(view, text, YES);
}

// MARK: - 自动发送

// 发送按钮没有统一的类名，只能按标题/无障碍标签/标识识别，再用与输入框的位置关系收窄，
// 避免点到页面上其它「发送」入口（如分享面板的发送给朋友）。
static NSInteger CilpSendCandidateScore(UIView *view) {
    NSString *identifier = view.accessibilityIdentifier ?: @"";
    if ([identifier hasPrefix:@"Cilp"]) return -1;
    if ([view isKindOfClass:[UIControl class]] && !((UIControl *)view).enabled) return -1;

    NSString *label = view.accessibilityLabel ?: @"";
    NSString *title = @"";
    if ([view isKindOfClass:[UIButton class]]) {
        title = [(UIButton *)view titleForState:UIControlStateNormal] ?: @"";
    }
    if ([label containsString:@"发送给"] || [title containsString:@"发送给"]) return -1;

    if ([label isEqualToString:@"发送"] || [title isEqualToString:@"发送"] ||
        [label isEqualToString:@"Send"] || [title isEqualToString:@"Send"]) {
        return 100;
    }
    if ([label hasPrefix:@"发送"] || [title hasPrefix:@"发送"]) return 80;
    NSString *lowerIdentifier = identifier.lowercaseString;
    if ([lowerIdentifier containsString:@"send"]) return 70;
    if ([label containsString:@"发送"] || [title containsString:@"发送"]) return 60;
    return -1;
}

static void CilpCollectSendCandidates(UIView *view,
                                      UIView *input,
                                      CGRect inputFrame,
                                      NSUInteger depth,
                                      NSInteger bonus,
                                      BOOL checkGeometry,
                                      NSMutableArray<NSDictionary *> *candidates) {
    if (!view || depth > 32 || view == input) return;
    if (view.hidden || view.alpha <= 0.01 || CGRectIsEmpty(view.bounds)) return;
    if (checkGeometry && view.window == nil) return;

    NSInteger score = CilpSendCandidateScore(view);
    if (score >= 0) {
        BOOL geometryOK = YES;
        CGFloat verticalDistance = 0;
        if (checkGeometry) {
            CGRect frame = [view convertRect:view.bounds toView:nil];
            verticalDistance = fabs(CGRectGetMidY(frame) - CGRectGetMidY(inputFrame));
            // 发送按钮通常与输入框同栏、在输入框右侧；离太远或在左侧的多半不是它。
            geometryOK = CGRectIntersectsRect(frame, view.window.bounds) &&
                         verticalDistance <= 100.0 &&
                         CGRectGetMidX(frame) >= CGRectGetMidX(inputFrame) - 20.0 &&
                         frame.size.width >= 18.0 && frame.size.height >= 18.0;
        }
        if (geometryOK) {
            [candidates addObject:@{
                @"view": view,
                @"score": @(score + bonus - (NSInteger)(verticalDistance / 4.0)),
            }];
            return; // 候选内部的子视图不再重复收集
        }
    }
    for (UIView *subview in view.subviews) {
        CilpCollectSendCandidates(subview, input, inputFrame, depth + 1,
                                  bonus, checkGeometry, candidates);
    }
}

static UIView *CilpFindSendButton(UIViewController *controller, UIView *input) {
    if (!input) return nil;
    CGRect inputFrame = [input convertRect:input.bounds toView:nil];
    NSMutableArray<NSDictionary *> *candidates = [NSMutableArray array];

    // 输入框的键盘附件栏最可信，其次 presenter 页面，最后当前窗口。
    UIView *accessory = nil;
    if ([input isKindOfClass:[UITextView class]]) {
        accessory = ((UITextView *)input).inputAccessoryView;
    } else if ([input isKindOfClass:[UITextField class]]) {
        accessory = ((UITextField *)input).inputAccessoryView;
    }
    if (accessory) {
        CilpCollectSendCandidates(accessory, input, inputFrame, 0, 30, NO, candidates);
    }
    if (controller && controller.isViewLoaded) {
        CilpCollectSendCandidates(controller.view, input, inputFrame, 0, 20, YES, candidates);
    }
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (controller && window == controller.view.window) continue;
            CilpCollectSendCandidates(window, input, inputFrame, 0,
                                      window.isKeyWindow ? 10 : 0, YES, candidates);
        }
    }

    UIView *best = nil;
    NSInteger bestScore = NSIntegerMin;
    for (NSDictionary *candidate in candidates) {
        NSInteger score = [candidate[@"score"] integerValue];
        if (score > bestScore) {
            bestScore = score;
            best = candidate[@"view"];
        }
    }
    return best;
}

static BOOL CilpTapSendCandidate(UIView *view) {
    UIView *current = view;
    for (NSUInteger i = 0; i < 5 && current; i++) {
        if ([current isKindOfClass:[UIControl class]] && ((UIControl *)current).enabled) {
            [(UIControl *)current sendActionsForControlEvents:UIControlEventTouchUpInside];
            return YES;
        }
        current = current.superview;
    }
    return [view accessibilityActivate];
}

static void CilpVerifyAutoSend(UIView *input,
                               NSString *textBeforeSend,
                               BOOL dismissKeyboardAfterSend) {
    __weak UIView *weakInput = input;
    if (dismissKeyboardAfterSend) {
        // 发送延迟为 0 时是即点即发，发送成功后不该再把键盘和输入框弹出来：
        // 发送动作可能赶在键盘动画完成前，宿主随后又把输入框激活。
        // 只要确认输入已清空（发送被接受），就分几次收起键盘，兜住迟到的弹出；
        // 没清空说明可能没发出去，不收键盘，留给用户确认。
        void (^dismissIfSent)(void) = ^{
            UIView *strongInput = weakInput;
            if (!strongInput) return;
            NSString *now = CilpTextOfEditableView(strongInput);
            if (!now || now.length == 0 ||
                ![now isEqualToString:textBeforeSend]) {
                [strongInput resignFirstResponder];
                [strongInput.window endEditing:YES];
            }
        };
        // 先立即检查一次：发送处理多半同步清空输入，能赶在键盘完全弹起前收回去；
        // 后面再密排几次兜住异步清空和迟到的弹出。
        dismissIfSent();
        for (NSNumber *interval in @[@0.05, @0.12, @0.25, @0.5]) {
            dispatch_after(
                dispatch_time(DISPATCH_TIME_NOW,
                              (int64_t)(interval.doubleValue * NSEC_PER_SEC)),
                dispatch_get_main_queue(), dismissIfSent);
        }
    }
    dispatch_after(
        dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)),
        dispatch_get_main_queue(), ^{
            UIView *strongInput = weakInput;
            NSString *now = strongInput ? CilpTextOfEditableView(strongInput) : nil;
            if (!now || now.length == 0 || ![now isEqualToString:textBeforeSend]) {
                // 发送成功不弹提示，只有没确认发出时才提醒。
            } else {
                // 已点过发送但输入框没清空，不再重复点击以免发两遍。
                [CilpToast showMessage:@"已尝试自动发送，请确认是否发出"];
            }
        });
}

static void CilpAutoSendComment(UIViewController *controller,
                                UIView *input,
                                NSUInteger attempt,
                                BOOL dismissKeyboardAfterSend) {
    NSString *textBeforeSend = CilpTextOfEditableView(input) ?: @"";
    NSString *trimmed = [textBeforeSend stringByTrimmingCharactersInSet:
        [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) return;

    UIView *sendButton = CilpFindSendButton(controller, input);
    if (sendButton && CilpTapSendCandidate(sendButton)) {
        CilpVerifyAutoSend(input, textBeforeSend, dismissKeyboardAfterSend);
        return;
    }

    // 粘贴后发送按钮可能才出现/才可用，短暂重试；一旦点过就不再点，避免重复发送。
    // 发送延迟为 0 时重试更密，尽量缩短键盘露脸的时间。
    NSUInteger maxAttempt = dismissKeyboardAfterSend ? 16 : 8;
    if (attempt >= maxAttempt) {
        if ([input isKindOfClass:[UITextView class]] &&
            ((UITextView *)input).returnKeyType == UIReturnKeySend) {
            [(UITextView *)input insertText:@"\n"];
            CilpVerifyAutoSend(input, textBeforeSend, dismissKeyboardAfterSend);
            return;
        }
        [CilpToast showMessage:@"未找到发送按钮，请手动发送"];
        return;
    }
    NSTimeInterval retryInterval = dismissKeyboardAfterSend ? 0.08 : 0.25;
    dispatch_after(
        dispatch_time(DISPATCH_TIME_NOW, (int64_t)(retryInterval * NSEC_PER_SEC)),
        dispatch_get_main_queue(), ^{
            CilpAutoSendComment(controller, input, attempt + 1, dismissKeyboardAfterSend);
        });
}

static void CilpAutoPasteText(UIViewController *controller,
                              NSString *text,
                              BOOL autoSend,
                              NSUInteger attempt) {
    // 粘贴完成到自动发送的发送延迟由设置加减调节控制（0–8 秒，步进 0.5 秒，默认 0.5 秒）；
    // 延迟为 0 时走静默快路径且发送成功后收起键盘；大于 0 时正常弹出。
    NSTimeInterval delay = autoSend ? [CilpConfig sharedConfig].autoSendDelay : 0.0;
    BOOL zeroDelayAutoSend = autoSend && delay <= 0.0;

    UIView *target = CilpFindAutoPasteTarget(controller);

    if (zeroDelayAutoSend && target && !target.isFirstResponder &&
        CilpInsertTextIntoEditableView(target, text, NO)) {
        // 静默快路径：不激活输入框就把文本插进去并直接点发送，键盘和输入框根本不弹，
        // 没有一闪而过。文本已插入，后续任何分支都不能再粘贴一次造成重复。
        NSString *textBeforeSend = CilpTextOfEditableView(target) ?: @"";
        UIView *sendButton = CilpFindSendButton(controller, target);
        if (sendButton && CilpTapSendCandidate(sendButton)) {
            CilpVerifyAutoSend(target, textBeforeSend, YES);
            return;
        }
        // 折叠状态下找不到发送按钮：只能激活输入框让它出现，再走自动发送重试，
        // 发送成功后立即收起键盘，把露脸时间压到最短。
        [target becomeFirstResponder];
        CilpAutoSendComment(controller, target, 0, YES);
        return;
    }

    if (target && CilpPasteTextIntoEditableView(target, text)) {
        if (autoSend) {
            dispatch_after(
                dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)),
                dispatch_get_main_queue(), ^{
                    CilpAutoSendComment(controller, target, 0, zeroDelayAutoSend);
                });
        }
        return;
    }
    // 面板关闭、键盘弹出期间输入框可能还没就绪，短暂重试几次再放弃。
    if (attempt >= 6) {
        [CilpToast showMessage:@"自动粘贴失败，已复制到剪贴板"];
        return;
    }
    NSTimeInterval retryInterval = zeroDelayAutoSend ? 0.08 : 0.25;
    dispatch_after(
        dispatch_time(DISPATCH_TIME_NOW, (int64_t)(retryInterval * NSEC_PER_SEC)),
        dispatch_get_main_queue(), ^{
            CilpAutoPasteText(controller, text, autoSend, attempt + 1);
        });
}

@implementation CilpManagerViewController

- (void)viewDidLoad {
    [super viewDidLoad];

    self.items = @[];
    [self buildInterface];
    [self configureNavigationItems];
    [self refreshActionButtonsVisibility];
    [self registerNotifications];
    [self applyTheme];
    [self applyListTitleVisibility];
    [self applyListTopSpacing];
    [self refreshActionButtonsVisibility];
    [self reloadListClearingItems:YES forceRefresh:NO];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self cilp_applyPanelBlur];
    [self applyListTitleVisibility];
    [self applyListTopSpacing];
    [self refreshActionButtonsVisibility];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self refreshActionButtonsVisibility];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.topGradientLayer) {
        self.topGradientLayer.frame = self.topCoverView.bounds;
    }
    if (self.topBlurMaskLayer) {
        self.topBlurMaskLayer.frame = self.topCoverView.bounds;
    }
    if (self.panelBlurBackdropLayer) {
        UIView *hostView = self.navigationController.view ?: self.view;
        self.panelBlurBackdropLayer.frame = hostView.bounds;
    }
}

#pragma mark - 界面搭建

- (void)buildInterface {
    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 56.0;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleSingleLine;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.tableView.accessibilityIdentifier = @"CilpClipboardList";
    if (@available(iOS 15.0, *)) {
        self.tableView.sectionHeaderTopPadding = 0.0;
    }
    [self.tableView registerClass:[UITableViewCell class]
           forCellReuseIdentifier:kCilpClipboardCellIdentifier];
    [self.view addSubview:self.tableView];

    UIView *topCoverView = [[UIView alloc] initWithFrame:CGRectZero];
    topCoverView.translatesAutoresizingMaskIntoConstraints = NO;
    topCoverView.backgroundColor = [UIColor clearColor];
    topCoverView.userInteractionEnabled = NO;
    topCoverView.hidden = YES;
    topCoverView.accessibilityElementsHidden = YES;

    UIColor *coverBackgroundColor = [CilpTheme backgroundForDarkTheme:[CilpConfig sharedConfig].darkTheme];
    CAGradientLayer *topGradientLayer = [CAGradientLayer layer];
    topGradientLayer.colors = @[
        (id)[coverBackgroundColor colorWithAlphaComponent:0.96].CGColor,
        (id)[coverBackgroundColor colorWithAlphaComponent:0.0].CGColor,
    ];
    topGradientLayer.locations = @[@0.0, @1.0];
    topGradientLayer.startPoint = CGPointMake(0.5, 0.0);
    topGradientLayer.endPoint = CGPointMake(0.5, 1.0);
    [topCoverView.layer insertSublayer:topGradientLayer atIndex:0];
    self.topGradientLayer = topGradientLayer;

    UIBlurEffect *blurEffect = [UIBlurEffect effectWithStyle:
        [CilpConfig sharedConfig].darkTheme ? UIBlurEffectStyleDark : UIBlurEffectStyleLight];
    UIVisualEffectView *topBlurView = [[UIVisualEffectView alloc] initWithEffect:blurEffect];
    topBlurView.translatesAutoresizingMaskIntoConstraints = NO;
    topBlurView.userInteractionEnabled = NO;
    topBlurView.alpha = 0.12;
    topBlurView.layer.masksToBounds = YES;
    [topCoverView addSubview:topBlurView];

    CAGradientLayer *blurMask = [CAGradientLayer layer];
    blurMask.colors = @[(id)[UIColor whiteColor].CGColor, (id)[UIColor clearColor].CGColor];
    blurMask.locations = @[@0.0, @1.0];
    blurMask.startPoint = CGPointMake(0.5, 0.0);
    blurMask.endPoint = CGPointMake(0.5, 1.0);
    topBlurView.layer.mask = blurMask;
    self.topBlurMaskLayer = blurMask;

    [NSLayoutConstraint activateConstraints:@[
        [topBlurView.topAnchor constraintEqualToAnchor:topCoverView.topAnchor],
        [topBlurView.leadingAnchor constraintEqualToAnchor:topCoverView.leadingAnchor],
        [topBlurView.trailingAnchor constraintEqualToAnchor:topCoverView.trailingAnchor],
        [topBlurView.bottomAnchor constraintEqualToAnchor:topCoverView.bottomAnchor],
    ]];

    self.topCoverView = topCoverView;
    [self.view addSubview:topCoverView];

    self.refreshControl = [[UIRefreshControl alloc] init];
    [self.refreshControl addTarget:self
                            action:@selector(handleRefresh)
                  forControlEvents:UIControlEventValueChanged];
    [self.tableView addSubview:self.refreshControl];
    self.tableView.refreshControl = self.refreshControl;

    UIView *stateContainer = [[UIView alloc] initWithFrame:CGRectZero];
    stateContainer.backgroundColor = [UIColor clearColor];
    self.stateContainer = stateContainer;

    self.stateSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    self.stateSpinner.hidesWhenStopped = YES;
    self.stateSpinner.translatesAutoresizingMaskIntoConstraints = NO;

    self.stateLabel = [[UILabel alloc] init];
    self.stateLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.stateLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightRegular];
    self.stateLabel.textAlignment = NSTextAlignmentCenter;
    self.stateLabel.numberOfLines = 0;

    self.stateStack = [[UIStackView alloc] initWithArrangedSubviews:@[self.stateSpinner, self.stateLabel]];
    self.stateStack.translatesAutoresizingMaskIntoConstraints = NO;
    self.stateStack.axis = UILayoutConstraintAxisVertical;
    self.stateStack.alignment = UIStackViewAlignmentCenter;
    self.stateStack.spacing = 12.0;
    [stateContainer addSubview:self.stateStack];
    [self.tableView addSubview:stateContainer];
    self.tableView.backgroundView = stateContainer;

    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [self.topCoverView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.topCoverView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.topCoverView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.topCoverView.heightAnchor constraintEqualToConstant:24.0],

        [self.stateStack.centerXAnchor constraintEqualToAnchor:stateContainer.centerXAnchor],
        [self.stateStack.centerYAnchor constraintEqualToAnchor:stateContainer.centerYAnchor],
        [self.stateStack.leadingAnchor constraintGreaterThanOrEqualToAnchor:stateContainer.leadingAnchor constant:24.0],
        [self.stateStack.trailingAnchor constraintLessThanOrEqualToAnchor:stateContainer.trailingAnchor constant:-24.0],
    ]];
}

- (void)configureNavigationItems {
    UIImage *settingsImage = [[UIImage systemImageNamed:@"gearshape"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    UIBarButtonItem *settingsButton = [[UIBarButtonItem alloc] initWithImage:settingsImage
                                                                       style:UIBarButtonItemStylePlain
                                                                      target:self
                                                                      action:@selector(handleSettingsButton)];
    settingsButton.accessibilityLabel = @"设置";
    settingsButton.accessibilityIdentifier = @"CilpSettingsButton";
    self.settingsButtonItem = settingsButton;

    UIImage *importImage = [[UIImage systemImageNamed:@"text.badge.plus"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    UIBarButtonItem *importButton = [[UIBarButtonItem alloc] initWithImage:importImage
                                                                     style:UIBarButtonItemStylePlain
                                                                    target:self
                                                                    action:@selector(handleImportButton)];
    importButton.accessibilityLabel = @"导入剪贴板";
    importButton.accessibilityIdentifier = @"CilpImportButton";
    self.importButtonItem = importButton;

    self.navigationItem.leftBarButtonItems = @[settingsButton, importButton];

    UIImage *closeImage = [[UIImage systemImageNamed:@"xmark"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    UIBarButtonItem *closeButton = [[UIBarButtonItem alloc] initWithImage:closeImage
                                                                    style:UIBarButtonItemStylePlain
                                                                   target:self
                                                                   action:@selector(closePanel)];
    closeButton.accessibilityLabel = @"关闭";
    closeButton.accessibilityIdentifier = @"CilpCloseButton";
    self.closeButtonItem = closeButton;
    self.navigationItem.rightBarButtonItem = closeButton;
}

- (UISheetPresentationController *)cilp_sheetPresentationController {
    if (@available(iOS 15.0, *)) {
        UISheetPresentationController *sheet =
            self.navigationController.sheetPresentationController ?: self.sheetPresentationController;
        return sheet;
    }
    return nil;
}

- (BOOL)sheetIsExpanded {
    if (@available(iOS 15.0, *)) {
        UISheetPresentationController *sheet = [self cilp_sheetPresentationController];
        if (sheet) {
            return [sheet.selectedDetentIdentifier isEqualToString:UISheetPresentationControllerDetentIdentifierLarge];
        }
    }
    return YES;
}

- (void)refreshActionButtonsVisibility {
    BOOL hidden = [CilpConfig sharedConfig].hideActionButtons && ![self sheetIsExpanded];
    self.navigationItem.leftBarButtonItems = hidden ? @[] : @[self.settingsButtonItem, self.importButtonItem];
    self.navigationItem.rightBarButtonItem = hidden ? nil : self.closeButtonItem;
}

- (BOOL)shouldHideNavigationBar {
    return [CilpConfig sharedConfig].hideListTitle && ![self sheetIsExpanded];
}

- (void)applyNavigationBarVisibilityForCurrentDetent {
    BOOL shouldHide = [self shouldHideNavigationBar];

    if (self.topCoverView) {
        self.topCoverView.hidden = !shouldHide;
        [self.view bringSubviewToFront:self.topCoverView];
    }

    if (!self.navigationController) return;

    BOOL changed = self.navigationController.navigationBarHidden != shouldHide;
    self.navigationController.navigationBarHidden = shouldHide;
    if (changed) {
        [self.navigationController.view setNeedsLayout];
        [self.navigationController.view layoutIfNeeded];
    }
}

- (void)sheetPresentationControllerDidChangeSelectedDetentIdentifier:(UISheetPresentationController *)sheetPresentationController API_AVAILABLE(ios(15.0)) {
    (void)sheetPresentationController;
    [self applyListTitleVisibility];
    [self refreshActionButtonsVisibility];
    [self applyListTopSpacing];
}

- (void)registerNotifications {
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(configDidChange:)
                                                 name:CilpConfigDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(localStoreDidChange:)
                                                 name:CilpLocalStoreDidChangeNotification
                                               object:nil];
}

#pragma mark - 数据加载

- (BOOL)isCloudMode {
    return [CilpConfig sharedConfig].cloudEnabled;
}

- (void)reloadList {
    [self reloadListClearingItems:NO forceRefresh:NO];
}

- (void)reloadListClearingItems:(BOOL)clearItems {
    [self reloadListClearingItems:clearItems forceRefresh:NO];
}

- (void)reloadListClearingItems:(BOOL)clearItems
                   forceRefresh:(BOOL)forceRefresh {
    NSUInteger requestSequence = ++self.listRequestSequence;
    CilpConfig *config = [CilpConfig sharedConfig];

    if (!config.hideListTitle) {
        self.navigationItem.title = config.cloudEnabled ? @"云端剪切板" : @"本地剪切板";
    }
    self.refreshControl.enabled = config.cloudEnabled;

    if (!config.cloudEnabled) {
        self.loadingList = NO;
        self.listErrorMessage = nil;
        self.items = [[CilpLocalStore sharedStore] items];
        [self.refreshControl endRefreshing];
        [self updateInterface];
        return;
    }

    if (config.serverURLString.length == 0) {
        self.loadingList = NO;
        self.listErrorMessage = @"请先在设置中填写服务器地址";
        self.items = @[];
        [self.refreshControl endRefreshing];
        [self updateInterface];
        return;
    }

    if (clearItems) {
        self.items = @[];
    }
    self.loadingList = YES;
    self.listErrorMessage = nil;
    [self updateInterface];

    __weak CilpManagerViewController *weakSelf = self;
    [[CilpAPIClient sharedClient] fetchListForcingRefresh:forceRefresh completion:^(NSArray<NSString *> *items, NSError *error) {
        CilpManagerViewController *strongSelf = weakSelf;
        if (!strongSelf || requestSequence != strongSelf.listRequestSequence) return;

        strongSelf.loadingList = NO;
        [strongSelf.refreshControl endRefreshing];

        if (error) {
            if (strongSelf.items.count > 0) {
                [CilpToast showMessage:[NSString stringWithFormat:@"刷新失败：%@", error.localizedDescription]];
            } else {
                strongSelf.listErrorMessage = error.localizedDescription ?: @"云端列表加载失败";
            }
        } else {
            strongSelf.listErrorMessage = nil;
            strongSelf.items = items ?: @[];
        }

        [strongSelf updateInterface];
    }];
}

- (void)updateInterface {
    self.navigationItem.title = [CilpConfig sharedConfig].hideListTitle
        ? nil
        : ([self isCloudMode] ? @"云端剪切板" : @"本地剪切板");
    [self.tableView reloadData];

    BOOL hasItems = self.items.count > 0;
    self.stateContainer.hidden = hasItems;
    if (hasItems) {
        [self.stateSpinner stopAnimating];
        return;
    }

    if (self.loadingList) {
        self.stateLabel.text = @"正在加载云端剪切板…";
        [self.stateSpinner startAnimating];
    } else if (self.listErrorMessage.length > 0) {
        self.stateLabel.text = [NSString stringWithFormat:@"无法加载云端剪切板\n%@\n下拉刷新重试", self.listErrorMessage];
        [self.stateSpinner stopAnimating];
    } else if ([self isCloudMode]) {
        self.stateLabel.text = @"云端暂无剪切板记录\n点击左上角导入或双击入口图标";
        [self.stateSpinner stopAnimating];
    } else {
        self.stateLabel.text = @"本地暂无剪切板记录\n点击左上角导入或双击入口图标";
        [self.stateSpinner stopAnimating];
    }
}

#pragma mark - 操作

- (void)handleRefresh {
    [self reloadListClearingItems:NO forceRefresh:YES];
}

- (void)handleSettingsButton {
    CilpSettingsViewController *settings = [[CilpSettingsViewController alloc] init];
    if (self.navigationController) {
        self.navigationController.navigationBarHidden = NO;
        [self.navigationController pushViewController:settings animated:YES];
    } else {
        [self presentViewController:settings animated:YES completion:nil];
    }
}

- (void)handleImportButton {
    __weak CilpManagerViewController *weakSelf = self;
    [[CilpClipboardImporter sharedImporter] importCurrentClipboardWithCompletion:^(BOOL success, NSString *message) {
        [CilpToast showMessage:message];

        CilpManagerViewController *strongSelf = weakSelf;
        if (success && strongSelf && [CilpConfig sharedConfig].cloudEnabled) {
            [strongSelf reloadListClearingItems:NO forceRefresh:YES];
        }
    }];
}

- (void)closePanelWithCompletion:(nullable void (^)(void))completion {
    UIViewController *presentingController =
        self.navigationController.presentingViewController ?: self.presentingViewController;
    UIViewController *controllerToDismiss =
        self.navigationController.presentingViewController
            ? self.navigationController
            : self;

    if (!presentingController) {
        if (completion) completion();
        return;
    }
    [controllerToDismiss dismissViewControllerAnimated:YES completion:completion];
}

- (void)closePanel {
    [self closePanelWithCompletion:nil];
}

- (void)configDidChange:(NSNotification *)notification {
    (void)notification;
    if (![NSThread isMainThread]) {
        __weak CilpManagerViewController *weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf configDidChange:nil];
        });
        return;
    }

    [self applyTheme];
    [self applyListTitleVisibility];
    [self applyListTopSpacing];
    [self refreshActionButtonsVisibility];
    [self reloadListClearingItems:YES forceRefresh:NO];
}

- (void)localStoreDidChange:(NSNotification *)notification {
    (void)notification;
    if (![NSThread isMainThread]) {
        __weak CilpManagerViewController *weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf localStoreDidChange:nil];
        });
        return;
    }

    if (![self isCloudMode]) {
        [self reloadListClearingItems:NO forceRefresh:NO];
    }
}

#pragma mark - 主题

- (void)applyListTitleVisibility {
    BOOL hideTitle = [CilpConfig sharedConfig].hideListTitle && ![self sheetIsExpanded];
    if (!hideTitle) {
        self.navigationItem.title = [self isCloudMode] ? @"云端剪切板" : @"本地剪切板";
    } else {
        self.navigationItem.title = nil;
    }
    [self applyNavigationBarVisibilityForCurrentDetent];
}

- (void)applyListTopSpacing {
    CilpConfig *config = [CilpConfig sharedConfig];
    CGFloat spacing = config.listTopSpacing;

    // 半屏隐藏标题/按钮时，列表顶部使用固定间距，不受“列表顶部间距”配置影响。
    // 顶部渐变遮罩会让文本从该位置开始渐渐隐藏，而不是突然截断。
    if (config.hideListTitle && ![self sheetIsExpanded]) {
        spacing = -8.0;
    }

    self.tableView.contentInset = UIEdgeInsetsMake(spacing, 0.0, 0.0, 0.0);
    self.tableView.scrollIndicatorInsets = self.tableView.contentInset;
}

- (void)applyTheme {
    BOOL darkTheme = [CilpConfig sharedConfig].darkTheme;

    [CilpTheme applyToViewController:self darkTheme:darkTheme];
    UIColor *coverBackgroundColor = [CilpTheme backgroundForDarkTheme:darkTheme];
    self.topCoverView.backgroundColor = [UIColor clearColor];
    self.topGradientLayer.colors = @[
        (id)[coverBackgroundColor colorWithAlphaComponent:0.96].CGColor,
        (id)[coverBackgroundColor colorWithAlphaComponent:0.0].CGColor,
    ];
    for (UIView *subview in self.topCoverView.subviews) {
        if ([subview isKindOfClass:[UIVisualEffectView class]]) {
            UIVisualEffectView *blurView = (UIVisualEffectView *)subview;
            blurView.effect = [UIBlurEffect effectWithStyle:
                darkTheme ? UIBlurEffectStyleDark : UIBlurEffectStyleLight];
            blurView.alpha = 0.12;
        }
    }
    self.tableView.backgroundColor = [CilpTheme backgroundForDarkTheme:darkTheme];
    self.tableView.separatorColor = [CilpTheme separatorForDarkTheme:darkTheme];
    self.tableView.indicatorStyle = darkTheme ? UIScrollViewIndicatorStyleWhite : UIScrollViewIndicatorStyleBlack;
    self.refreshControl.tintColor = [CilpTheme secondaryTextForDarkTheme:darkTheme];
    self.stateLabel.textColor = [CilpTheme secondaryTextForDarkTheme:darkTheme];
    self.stateSpinner.color = [CilpTheme accentForDarkTheme:darkTheme];
    [self cilp_applyPanelBlur];
    [self.tableView reloadData];
}

// 高斯模糊与透明度：都为 0 时禁用（不透明主题背景）。
// 模糊只作用于面板背景（含文本列表背景色），文字本身保持清晰；
// 透明度单独控制面板背景有多透，可与模糊叠加，也可单独使用。
- (void)cilp_applyPanelBlur {
    CilpConfig *config = [CilpConfig sharedConfig];
    CGFloat radius = config.blurRadius;
    CGFloat opacity = 1.0 - config.panelTransparency / 100.0;
    BOOL darkTheme = config.darkTheme;
    UIView *hostView = self.navigationController.view ?: self.view;

    if (radius <= 0.0 && opacity >= 1.0) {
        [self.panelBlurBackdropLayer removeFromSuperlayer];
        self.panelBlurBackdropLayer = nil;
        [self.panelBlurTintView removeFromSuperview];
        self.panelBlurTintView = nil;
        return;
    }

    if (!self.panelBlurTintView) {
        UIView *tintView = [[UIView alloc] initWithFrame:hostView.bounds];
        tintView.translatesAutoresizingMaskIntoConstraints = NO;
        tintView.userInteractionEnabled = NO;
        [hostView insertSubview:tintView atIndex:0];
        [NSLayoutConstraint activateConstraints:@[
            [tintView.topAnchor constraintEqualToAnchor:hostView.topAnchor],
            [tintView.leadingAnchor constraintEqualToAnchor:hostView.leadingAnchor],
            [tintView.trailingAnchor constraintEqualToAnchor:hostView.trailingAnchor],
            [tintView.bottomAnchor constraintEqualToAnchor:hostView.bottomAnchor],
        ]];
        self.panelBlurTintView = tintView;
    }
    CGFloat tintAlpha = (radius > 0.0 ? 0.45 : 1.0) * opacity;
    self.panelBlurTintView.backgroundColor =
        [[CilpTheme backgroundForDarkTheme:darkTheme] colorWithAlphaComponent:tintAlpha];

    if (radius <= 0.0) {
        [self.panelBlurBackdropLayer removeFromSuperlayer];
        self.panelBlurBackdropLayer = nil;
    } else if (!self.panelBlurBackdropLayer) {
        Class backdropClass = NSClassFromString(@"CABackdropLayer");
        if (!backdropClass) return;
        CALayer *backdropLayer = [backdropClass layer];
        backdropLayer.frame = hostView.bounds;
        @try {
            [backdropLayer setValue:@YES forKey:@"windowServerAware"];
        } @catch (__unused NSException *exception) {
        }
        [hostView.layer insertSublayer:backdropLayer
                                 below:self.panelBlurTintView.layer];
        self.panelBlurBackdropLayer = backdropLayer;
    }
    self.panelBlurBackdropLayer.frame = hostView.bounds;

    Class filterClass = NSClassFromString(@"CAFilter");
    if (filterClass) {
        id blurFilter = [filterClass filterWithName:@"gaussianBlur"];
        [blurFilter setValue:@(radius) forKey:@"inputRadius"];
        self.panelBlurBackdropLayer.filters = @[blurFilter];
    }

    // 背景改透明，让毛玻璃透出来；条目卡片在 cellForRow 里同步半透明。
    self.view.backgroundColor = [UIColor clearColor];
    self.tableView.backgroundColor = [UIColor clearColor];
    self.navigationController.view.backgroundColor = [UIColor clearColor];
    UINavigationBarAppearance *appearance = [[UINavigationBarAppearance alloc] init];
    [appearance configureWithTransparentBackground];
    appearance.shadowColor = [UIColor clearColor];
    appearance.titleTextAttributes = @{
        NSForegroundColorAttributeName: [CilpTheme primaryTextForDarkTheme:darkTheme]
    };
    appearance.largeTitleTextAttributes = @{
        NSForegroundColorAttributeName: [CilpTheme primaryTextForDarkTheme:darkTheme]
    };
    UINavigationBar *bar = self.navigationController.navigationBar;
    bar.standardAppearance = appearance;
    bar.scrollEdgeAppearance = appearance;
    bar.compactAppearance = appearance;
    bar.translucent = YES;
}

#pragma mark - UITableViewDataSource / UITableViewDelegate

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    return (NSInteger)self.items.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kCilpClipboardCellIdentifier
                                                            forIndexPath:indexPath];
    BOOL darkTheme = [CilpConfig sharedConfig].darkTheme;
    NSString *text = indexPath.row < (NSInteger)self.items.count ? self.items[(NSUInteger)indexPath.row] : @"";

    cell.textLabel.text = text;
    cell.textLabel.numberOfLines = 2;
    cell.textLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    cell.textLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightRegular];
    cell.textLabel.textColor = [CilpTheme primaryTextForDarkTheme:darkTheme];
    UIColor *surfaceColor = [CilpTheme surfaceForDarkTheme:darkTheme];
    CilpConfig *config = [CilpConfig sharedConfig];
    CGFloat opacity = 1.0 - config.panelTransparency / 100.0;
    if (config.blurRadius > 0.0 || opacity < 1.0) {
        // 列表背景色跟随模糊/透明度，文字保持清晰。
        CGFloat surfaceAlpha = (config.blurRadius > 0.0 ? 0.55 : 1.0) * opacity;
        surfaceColor = [surfaceColor colorWithAlphaComponent:surfaceAlpha];
    }
    cell.backgroundColor = surfaceColor;
    cell.contentView.backgroundColor = surfaceColor;
    cell.separatorInset = UIEdgeInsetsMake(0.0, 16.0, 0.0, 16.0);
    cell.accessibilityLabel = [NSString stringWithFormat:@"复制：%@", text];

    UIView *selectedBackground = [[UIView alloc] init];
    selectedBackground.backgroundColor = [CilpTheme fieldBackgroundForDarkTheme:darkTheme];
    cell.selectedBackgroundView = selectedBackground;

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.row >= (NSInteger)self.items.count) {
        [tableView deselectRowAtIndexPath:indexPath animated:YES];
        return;
    }

    NSString *text = self.items[(NSUInteger)indexPath.row];
    [UIPasteboard generalPasteboard].string = text;
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    // 选中条目给一个轻微震动反馈，确认已选上。
    UIImpactFeedbackGenerator *selectionGenerator =
        [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [selectionGenerator prepare];
    [selectionGenerator impactOccurredWithIntensity:0.6];

    CilpConfig *config = [CilpConfig sharedConfig];
    BOOL shouldAutoSend = config.autoSendAfterPaste;
    // 自动发送包含自动粘贴，自动粘贴包含关闭浮窗 + 唤出键盘；
    // 两个开关都关时只复制，浮窗保持打开。
    BOOL shouldAutoPaste = config.autoPasteAfterCopy || shouldAutoSend;

    if (shouldAutoPaste) {
        UIViewController *presenter =
            self.navigationController.presentingViewController ?: self.presentingViewController;

        // 发送延迟为 0 时面板一关就立刻粘贴发送，不再多等，避免键盘一闪而过。
        NSTimeInterval startDelay =
            (shouldAutoSend && config.autoSendDelay <= 0.0) ? 0.05 : 0.3;
        [self closePanelWithCompletion:^{
            dispatch_after(
                dispatch_time(DISPATCH_TIME_NOW, (int64_t)(startDelay * NSEC_PER_SEC)),
                dispatch_get_main_queue(), ^{
                    CilpAutoPasteText(presenter, text, shouldAutoSend, 0);
                });
        }];
    }
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView
    trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)tableView;
    if (indexPath.row >= (NSInteger)self.items.count) return nil;

    __weak CilpManagerViewController *weakSelf = self;
    UIContextualAction *deleteAction = [UIContextualAction
        contextualActionWithStyle:UIContextualActionStyleDestructive
                            title:@"删除"
                          handler:^(UIContextualAction *action, UIView *sourceView, void (^completionHandler)(BOOL)) {
        (void)action;
        (void)sourceView;
        CilpManagerViewController *strongSelf = weakSelf;
        if (!strongSelf || indexPath.row >= (NSInteger)strongSelf.items.count) {
            completionHandler(NO);
            return;
        }

        UIImpactFeedbackGenerator *generator =
            [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
        [generator prepare];

        if (![strongSelf isCloudMode]) {
            BOOL removed = [[CilpLocalStore sharedStore] removeTextAtIndex:(NSUInteger)indexPath.row];
            if (removed) {
                [strongSelf.tableView performBatchUpdates:^{
                    NSMutableArray<NSString *> *items = [strongSelf.items mutableCopy];
                    if (indexPath.row < (NSInteger)items.count) [items removeObjectAtIndex:(NSUInteger)indexPath.row];
                    strongSelf.items = [items copy];
                    [strongSelf.tableView deleteRowsAtIndexPaths:@[indexPath]
                                               withRowAnimation:UITableViewRowAnimationFade];
                } completion:^(BOOL finished) {
                    (void)finished;
                    [strongSelf updateInterface];
                }];
                [generator impactOccurred];
                [CilpToast showMessage:@"已删除"];
            }
            completionHandler(removed);
            return;
        }

        NSUInteger index = (NSUInteger)indexPath.row;
        [[CilpAPIClient sharedClient] deleteItemAtIndex:index
                                            completion:^(NSInteger statusCode, NSString *message, NSError *error) {
            (void)statusCode;
            CilpManagerViewController *current = weakSelf;
            if (!current) {
                completionHandler(NO);
                return;
            }
            if (error) {
                [CilpToast showMessage:error.localizedDescription ?: @"删除失败"];
                completionHandler(NO);
                return;
            }

            [current.tableView performBatchUpdates:^{
                NSMutableArray<NSString *> *items = [current.items mutableCopy];
                if (index < items.count) {
                    [items removeObjectAtIndex:index];
                    current.items = [items copy];
                    [current.tableView deleteRowsAtIndexPaths:@[indexPath]
                                            withRowAnimation:UITableViewRowAnimationFade];
                }
            } completion:^(BOOL finished) {
                (void)finished;
                [current updateInterface];
            }];
            [generator impactOccurred];
            [CilpToast showMessage:message.length > 0 ? message : @"已删除"];
            completionHandler(YES);
        }];
    }];
    deleteAction.backgroundColor = [CilpTheme destructiveColor];
    deleteAction.image = [[UIImage systemImageNamed:@"trash"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];

    return [UISwipeActionsConfiguration configurationWithActions:@[deleteAction]];
}

@end
