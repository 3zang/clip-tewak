#import "CilpHeaderButton.h"
#import "CilpClipboardImporter.h"
#import "CilpConfig.h"
#import "CilpManagerViewController.h"
#import "CilpVoiceViewController.h"
#import "CilpToast.h"

#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static const NSInteger kCilpClipboardButtonTag = 19530;
static NSString * const kCilpClipboardButtonAccessibilityId = @"CilpClipboardButton";

// 参考项目 AWECommentAudioTweak 的入口标识。若参考插件同时安装，
// 本插件会紧挨着它的波形按钮左侧放置剪切板按钮。
static const NSInteger kCilpReferenceWaveformTag = 19529;
static NSString * const kCilpReferenceWaveformAccessibilityId = @"AWECAWaveformButton";

static NSString * const kCilpExpandButtonAccessibilityId = @"CilpReplacedExpandButton";
static NSString * const kCilpCloseButtonAccessibilityId = @"CommentPanelCloseButton";
static NSString * const kCilpMagnifyButtonAccessibilityId = @"CommentPanelMagnifyButton";
static NSString * const kCilpShrinkButtonAccessibilityId = @"CommentPanelShrinkButton";

static char kCilpReplacedNativeExpandKey;
static char kCilpReplacedNativeExpandHiddenKey;
static char kCilpReplacementButtonKey;
static char kCilpReplacementOverlayButtonKey;
static char kCilpReplacementTargetButtonKey;

static void CilpAttachClipboardButtonOnView(UIView * _Nullable root);
static void CilpAttachClipboardButtonOnAllWindows(void);
static Class CilpInteractionButtonClass(void);

static BOOL CilpColorIsFaint(UIColor *color) {
    if (!color) return YES;

    CGFloat r = 0.0, g = 0.0, b = 0.0, a = 0.0, w = 0.0;
    if ([color getRed:&r green:&g blue:&b alpha:&a]) return a < 0.25;
    if ([color getWhite:&w alpha:&a]) return a < 0.25;
    return YES;
}

static CGFloat CilpColorLuminance(UIColor *color) {
    if (!color) return 1.0;

    CGFloat r = 0.0, g = 0.0, b = 0.0, a = 1.0, w = 1.0;
    if ([color getRed:&r green:&g blue:&b alpha:&a]) {
        return 0.2126 * r + 0.7152 * g + 0.0722 * b;
    }
    if ([color getWhite:&w alpha:&a]) return w;
    return 1.0;
}

static UIColor *CilpResolvedColor(UIColor *color, UIView *view) {
    if (!color || !view) return color;
    if (@available(iOS 13.0, *)) {
        return [color resolvedColorWithTraitCollection:view.traitCollection];
    }
    return color;
}

static BOOL CilpViewLooksDark(UIView *view) {
    for (UIView *current = view; current; current = current.superview) {
        UIColor *background = CilpResolvedColor(current.backgroundColor, current);
        if (CilpColorIsFaint(background)) continue;
        return CilpColorLuminance(background) < 0.55;
    }
    return NO;
}

#pragma mark - 视图查找

static UIView *CilpFindViewByAccessibilityId(UIView *root, NSString *accessibilityId, NSInteger depth) {
    if (!root || accessibilityId.length == 0 || depth > 24) return nil;
    if ([root.accessibilityIdentifier isEqualToString:accessibilityId]) return root;

    for (UIView *subview in root.subviews) {
        UIView *found = CilpFindViewByAccessibilityId(subview, accessibilityId, depth + 1);
        if (found) return found;
    }
    return nil;
}

static void CilpEnumerateViews(UIView *root, NSInteger depth, void (^visitor)(UIView *view)) {
    if (!root || !visitor || depth > 24) return;
    visitor(root);
    for (UIView *subview in root.subviews) {
        CilpEnumerateViews(subview, depth + 1, visitor);
    }
}

static void CilpRestoreOneReplacedNativeExpandButton(UIView *view) {
    if (![objc_getAssociatedObject(view, &kCilpReplacedNativeExpandKey) boolValue]) return;

    NSNumber *nativeWasHidden = objc_getAssociatedObject(view, &kCilpReplacedNativeExpandHiddenKey);
    view.hidden = nativeWasHidden ? nativeWasHidden.boolValue : NO;
    view.alpha = 1.0;
    view.userInteractionEnabled = YES;

    objc_setAssociatedObject(view, &kCilpReplacedNativeExpandKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(view, &kCilpReplacedNativeExpandHiddenKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(view, &kCilpReplacementOverlayButtonKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void CilpRestoreReplacedNativeExpandButton(UIView *root) {
    CilpEnumerateViews(root, 0, ^(UIView *view) {
        CilpRestoreOneReplacedNativeExpandButton(view);
    });
}

static void CilpRestoreReplacedNativeExpandButtonsExcept(UIView *root, NSArray<UIView *> *keepButtons) {
    CilpEnumerateViews(root, 0, ^(UIView *view) {
        if ([keepButtons containsObject:view]) return;
        CilpRestoreOneReplacedNativeExpandButton(view);
    });
}

// 参考项目 AWECommentAudioTweak 不按 class 猜按钮：
// 它通过 accessibilityIdentifier 区分 CommentPanelCloseButton /
// CommentPanelMagnifyButton / CommentPanelShrinkButton。三者都是
// AWECommentSwiftBizUI.CommentInteractionBaseButton，class 相同。
// 半屏展开按钮是 CommentPanelMagnifyButton，全屏收起按钮是
// CommentPanelShrinkButton，关闭按钮是 CommentPanelCloseButton。
static BOOL CilpViewIsVisibleForReplacement(UIView *view) {
    if (!view || !view.superview || view.hidden || view.alpha <= 0.01) return NO;
    if (![view isKindOfClass:[UIControl class]]) return NO;
    return view.bounds.size.width >= 12.0 && view.bounds.size.height >= 12.0;
}

static NSArray<UIView *> *CilpReplacementTargets(UIView *root) {
    NSMutableArray<UIView *> *buttons = [NSMutableArray array];
    CilpEnumerateViews(root, 0, ^(UIView *view) {
        if (![view.accessibilityIdentifier isEqualToString:kCilpMagnifyButtonAccessibilityId]) return;
        BOOL managed = [objc_getAssociatedObject(view, &kCilpReplacedNativeExpandKey) boolValue];
        if (managed || CilpViewIsVisibleForReplacement(view)) {
            [buttons addObject:view];
        }
    });
    return buttons;
}

static UIView * _Nullable CilpVisibleShrinkButton(UIView *root) {
    UIView *shrinkButton = CilpFindViewByAccessibilityId(root, kCilpShrinkButtonAccessibilityId, 0);
    return CilpViewIsVisibleForReplacement(shrinkButton) ? shrinkButton : nil;
}

static Class CilpInteractionButtonClass(void) {
    static Class buttonClass;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        buttonClass = NSClassFromString(@"AWECommentSwiftBizUI.CommentInteractionBaseButton");
    });
    return buttonClass;
}

static void CilpFindRightmostChip(UIView *node,
                                 UIView *root,
                                 Class buttonClass,
                                 NSInteger depth,
                                 UIView * _Nullable * _Nonnull bestView,
                                 CGFloat * _Nonnull bestX) {
    if (!node || depth > 24) return;

    if (buttonClass && [node isKindOfClass:buttonClass] && !node.hidden) {
        CGFloat width = node.bounds.size.width;
        if (width >= 20.0 && width <= 36.0) {
            CGRect frame = [node convertRect:node.bounds toView:root];
            if (frame.origin.x > *bestX) {
                *bestX = frame.origin.x;
                *bestView = node;
            }
        }
    }

    for (UIView *subview in node.subviews) {
        CilpFindRightmostChip(subview, root, buttonClass, depth + 1, bestView, bestX);
    }
}

static UIView * _Nullable CilpFindHeaderChip(UIView *root) {
    UIView *chip = CilpFindViewByAccessibilityId(root, kCilpCloseButtonAccessibilityId, 0);
    if (chip) return chip;

    chip = CilpFindViewByAccessibilityId(root, kCilpMagnifyButtonAccessibilityId, 0);
    if (chip) return chip;

    chip = CilpFindViewByAccessibilityId(root, kCilpShrinkButtonAccessibilityId, 0);
    if (chip) return chip;

    Class buttonClass = CilpInteractionButtonClass();
    if (!buttonClass) return nil;

    UIView *bestView = nil;
    CGFloat bestX = -1.0;
    CilpFindRightmostChip(root, root, buttonClass, 0, &bestView, &bestX);
    return bestView;
}

static UIImageView * _Nullable CilpFirstImageView(UIView *view) {
    if (!view) return nil;
    if ([view isKindOfClass:[UIImageView class]] && view.bounds.size.width > 1.0) {
        return (UIImageView *)view;
    }

    for (UIView *subview in view.subviews) {
        UIImageView *found = CilpFirstImageView(subview);
        if (found) return found;
    }
    return nil;
}

static UIViewController * _Nullable CilpTopViewControllerFromView(UIView *view) {
    UIResponder *responder = view;
    UIViewController *viewController = nil;

    while (responder) {
        if ([responder isKindOfClass:[UIViewController class]]) {
            viewController = (UIViewController *)responder;
            break;
        }
        responder = responder.nextResponder;
    }

    if (!viewController) return nil;

    while (viewController.presentedViewController &&
           !viewController.presentedViewController.isBeingDismissed) {
        viewController = viewController.presentedViewController;
    }
    return viewController;
}

#pragma mark - 剪切板按钮

@interface CilpClipboardButton : UIButton

@property (nonatomic, assign) BOOL cilp_pendingSingleTap;
@property (nonatomic, assign) BOOL cilp_secondTapInProgress;
@property (nonatomic, assign) BOOL cilp_longPressConsumed;
@property (nonatomic, assign) NSUInteger cilp_singleTapGeneration;
@property (nonatomic, assign) NSUInteger cilp_iconAnimationGeneration;

- (void)cilp_applyChromeFromReference:(UIView * _Nullable)reference;
@end

@implementation CilpClipboardButton

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.tag = kCilpClipboardButtonTag;
        self.accessibilityIdentifier = kCilpClipboardButtonAccessibilityId;
        self.accessibilityLabel = @"剪切板";
        self.accessibilityHint = @"单击打开面板，双击导入剪贴板，长按选择音色";
        self.clipsToBounds = YES;
        self.userInteractionEnabled = YES;
        self.contentMode = UIViewContentModeScaleAspectFit;
        // 不等待系统完整的双击超时：单击延迟 0.18 秒确认没有第二击后立即响应。
        [self addTarget:self
                 action:@selector(cilp_handleTouchDown)
       forControlEvents:UIControlEventTouchDown];
        [self addTarget:self
                 action:@selector(cilp_handleTouchUpInside)
       forControlEvents:UIControlEventTouchUpInside];
        UILongPressGestureRecognizer *longPress =
            [[UILongPressGestureRecognizer alloc] initWithTarget:self
                                                          action:@selector(cilp_longPressed:)];
        longPress.minimumPressDuration = 0.45;
        [self addGestureRecognizer:longPress];
        [self addTarget:self
                 action:@selector(cilp_handleTouchCancelled)
       forControlEvents:UIControlEventTouchCancel | UIControlEventTouchUpOutside];
        [self cilp_applyChromeFromReference:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(cilp_configDidChange:)
                                                 name:CilpConfigDidChangeNotification
                                               object:nil];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)cilp_configDidChange:(NSNotification *)notification {
    (void)notification;
    UIView *superview = self.superview;
    if (superview) CilpAttachClipboardButtonOnView(superview);

    if ([CilpConfig sharedConfig].replaceExpandButton) return;
    UIView *reference = superview ? CilpFindHeaderChip(superview) : nil;
    [self cilp_applyChromeFromReference:reference];
}

- (void)traitCollectionDidChange:(UITraitCollection * _Nullable)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];

    if (previousTraitCollection &&
        self.traitCollection.userInterfaceStyle == previousTraitCollection.userInterfaceStyle) {
        return;
    }

    UIView *reference = self.superview ? CilpFindHeaderChip(self.superview) : nil;
    [self cilp_applyChromeFromReference:reference];
}

- (void)cilp_applyChromeFromReference:(UIView * _Nullable)reference {
    UIView *appearanceSource = reference ?: self.superview ?: self;
    BOOL dark = CilpViewLooksDark(appearanceSource);

    UIColor *fill = dark
        ? [UIColor colorWithWhite:1.0 alpha:0.08]
        : [UIColor colorWithRed:22.0 / 255.0 green:24.0 / 255.0 blue:35.0 / 255.0 alpha:0.05];
    UIColor *tint = dark ? [UIColor colorWithWhite:1.0 alpha:1.0] : [UIColor colorWithWhite:0.0 alpha:1.0];
    CGFloat cornerRadius = self.bounds.size.height > 1.0 ? self.bounds.size.height / 2.0 : 12.0;
    CGFloat iconPointSize = 14.0;

    if (reference) {
        UIColor *referenceFill = CilpResolvedColor(reference.backgroundColor, reference);
        if (referenceFill && !CilpColorIsFaint(referenceFill)) {
            fill = reference.backgroundColor;
        } else if (reference.backgroundColor) {
            fill = reference.backgroundColor;
        }

        if (reference.layer.cornerRadius > 0.5) {
            cornerRadius = reference.layer.cornerRadius;
        }

        UIImageView *imageView = CilpFirstImageView(reference);
        if (imageView.bounds.size.width > 1.0 && imageView.bounds.size.height > 1.0) {
            CGFloat measured = MIN(imageView.bounds.size.width, imageView.bounds.size.height);
            iconPointSize = MAX(12.0, MIN(measured, 20.0));
        }

        dark = CilpViewLooksDark(reference.superview ?: reference);
        tint = dark ? [UIColor colorWithWhite:1.0 alpha:1.0] : [UIColor colorWithWhite:0.0 alpha:1.0];
    }

    self.backgroundColor = fill;
    self.layer.cornerRadius = cornerRadius;
    self.layer.cornerCurve = kCACornerCurveContinuous;

    UIImageSymbolConfiguration *configuration =
        [UIImageSymbolConfiguration configurationWithPointSize:iconPointSize
                                                        weight:UIImageSymbolWeightRegular];
    NSString *configuredIcon = [CilpConfig sharedConfig].triggerIconName;
    UIImage *image = configuredIcon.length > 0
        ? [UIImage systemImageNamed:configuredIcon withConfiguration:configuration]
        : nil;
    if (!image) {
        image = [UIImage systemImageNamed:@"text.append" withConfiguration:configuration];
    }
    if (!image) {
        image = [UIImage systemImageNamed:@"doc.on.clipboard" withConfiguration:configuration];
    }
    image = [image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    [self setImage:image forState:UIControlStateNormal];

    self.tintColor = tint;
    self.imageView.tintColor = tint;
    self.imageView.contentMode = UIViewContentModeScaleAspectFit;
}

- (void)cilp_handleTouchDown {
    if (self.cilp_pendingSingleTap) {
        self.cilp_pendingSingleTap = NO;
        self.cilp_singleTapGeneration += 1;
        self.cilp_secondTapInProgress = YES;
        return;
    }
    self.cilp_secondTapInProgress = NO;
}

- (void)cilp_handleTouchUpInside {
    if (self.cilp_longPressConsumed) {
        self.cilp_longPressConsumed = NO;
        return;
    }
    if (self.cilp_secondTapInProgress) {
        self.cilp_secondTapInProgress = NO;
        [self cilp_doubleTapped];
        return;
    }

    self.cilp_pendingSingleTap = YES;
    NSUInteger generation = ++self.cilp_singleTapGeneration;
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.18 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        CilpClipboardButton *strongSelf = weakSelf;
        if (!strongSelf || !strongSelf.cilp_pendingSingleTap ||
            strongSelf.cilp_singleTapGeneration != generation) {
            return;
        }
        strongSelf.cilp_pendingSingleTap = NO;
        [strongSelf cilp_tapped];
    });
}

- (void)cilp_handleTouchCancelled {
    self.cilp_secondTapInProgress = NO;
}

// 长按入口直接选择音色；长按触发后吞掉这次触摸的单击，避免松手又打开面板。
- (void)cilp_longPressed:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateBegan) return;
    self.cilp_pendingSingleTap = NO;
    self.cilp_singleTapGeneration += 1;
    self.cilp_secondTapInProgress = NO;
    self.cilp_longPressConsumed = YES;
    UIImpactFeedbackGenerator *generator =
        [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [generator impactOccurred];
    UIViewController *presenter = CilpTopViewControllerFromView(self);
    [CilpVoiceViewController presentVoicePickerFromViewController:presenter];
}

// 双击图标的动画：图标弹性放大回弹，先给一个即时反馈；导入成功后再短暂变成对勾。
- (void)cilp_playDoubleTapAnimation {
    if (UIAccessibilityIsReduceMotionEnabled()) return;
    UIView *iconView = self.imageView;
    if (!iconView) return;

    [iconView.layer removeAnimationForKey:@"cilpDoubleTapPop"];
    CAKeyframeAnimation *pop = [CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];
    pop.values = @[@1.0, @1.35, @0.88, @1.08, @1.0];
    pop.keyTimes = @[@0.0, @0.32, @0.58, @0.8, @1.0];
    pop.duration = 0.45;
    pop.timingFunctions = @[
        [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut],
        [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut],
        [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut],
        [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut],
    ];
    [iconView.layer addAnimation:pop forKey:@"cilpDoubleTapPop"];
}

- (void)cilp_showImportSuccessIcon {
    UIImage *originalImage = [self imageForState:UIControlStateNormal];
    UIImageSymbolConfiguration *configuration =
        [UIImageSymbolConfiguration configurationWithPointSize:14.0
                                                        weight:UIImageSymbolWeightSemibold];
    UIImage *checkmark = [[UIImage systemImageNamed:@"checkmark.circle.fill"
                                  withConfiguration:configuration]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    if (!checkmark) return;

    NSUInteger generation = ++self.cilp_iconAnimationGeneration;
    [self setImage:checkmark forState:UIControlStateNormal];
    [self cilp_playDoubleTapAnimation];

    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.9 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        CilpClipboardButton *strongSelf = weakSelf;
        if (!strongSelf || strongSelf.cilp_iconAnimationGeneration != generation) return;
        [strongSelf setImage:originalImage forState:UIControlStateNormal];
    });
}

- (void)cilp_doubleTapped {
    [self cilp_playDoubleTapAnimation];
    __weak typeof(self) weakSelf = self;
    [[CilpClipboardImporter sharedImporter]
        importCurrentClipboardWithCompletion:^(BOOL success, NSString *message) {
            if (success) {
                // 上传成功只保留图标动画和触感反馈，不再弹提示；
                // 只有失败时才显示提示，免得出错了没动静。
                [weakSelf cilp_showImportSuccessIcon];
            } else {
                [CilpToast showMessage:message];
            }
        }];
}

- (void)cilp_tapped {
    UIViewController *presenter = CilpTopViewControllerFromView(self);
    if (!presenter) return;

    CilpManagerViewController *manager = [[CilpManagerViewController alloc] init];
    UINavigationController *navigationController =
        [[UINavigationController alloc] initWithRootViewController:manager];
    navigationController.modalPresentationStyle = UIModalPresentationPageSheet;
    if (@available(iOS 15.0, *)) {
        UISheetPresentationController *sheet = navigationController.sheetPresentationController;
        if (sheet) {
            sheet.detents = @[
                [UISheetPresentationControllerDetent mediumDetent],
                [UISheetPresentationControllerDetent largeDetent],
            ];
            sheet.selectedDetentIdentifier = UISheetPresentationControllerDetentIdentifierMedium;
            sheet.prefersGrabberVisible = YES;
            sheet.prefersScrollingExpandsWhenScrolledToEdge = YES;
            sheet.delegate = manager;
        }
    }
    navigationController.overrideUserInterfaceStyle =
        [CilpConfig sharedConfig].darkTheme
            ? UIUserInterfaceStyleDark
            : UIUserInterfaceStyleLight;

    [presenter presentViewController:navigationController animated:YES completion:nil];
}

@end

#pragma mark - 顶栏布局

static CilpClipboardButton * _Nullable CilpExistingClipboardButton(UIView *root) {
    if (!root) return nil;

    UIView *view = CilpFindViewByAccessibilityId(root, kCilpClipboardButtonAccessibilityId, 0);
    if ([view isKindOfClass:[CilpClipboardButton class]]) {
        return (CilpClipboardButton *)view;
    }

    UIView *tagged = [root viewWithTag:kCilpClipboardButtonTag];
    if ([tagged isKindOfClass:[CilpClipboardButton class]]) {
        return (CilpClipboardButton *)tagged;
    }
    return nil;
}

static CilpClipboardButton * _Nullable CilpReplacementClipboardButton(UIView *root) {
    __block CilpClipboardButton *found = nil;
    CilpEnumerateViews(root, 0, ^(UIView *view) {
        if (found || ![view isKindOfClass:[CilpClipboardButton class]]) return;
        BOOL marked = [objc_getAssociatedObject(view, &kCilpReplacementButtonKey) boolValue];
        BOOL legacy = [view.accessibilityIdentifier isEqualToString:kCilpExpandButtonAccessibilityId];
        if (marked || legacy) found = (CilpClipboardButton *)view;
    });
    return found;
}

static void CilpUnmarkReplacementButton(CilpClipboardButton *button) {
    if (!button) return;
    objc_setAssociatedObject(button, &kCilpReplacementButtonKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if ([button.accessibilityIdentifier isEqualToString:kCilpExpandButtonAccessibilityId]) {
        button.accessibilityIdentifier = kCilpClipboardButtonAccessibilityId;
    }
}

static CilpClipboardButton * _Nullable CilpReplacementButtonForNativeButton(UIView *nativeButton) {
    id button = objc_getAssociatedObject(nativeButton, &kCilpReplacementOverlayButtonKey);
    return [button isKindOfClass:[CilpClipboardButton class]] ? (CilpClipboardButton *)button : nil;
}

static void CilpRemoveAllReplacementButtons(UIView *root, NSArray<UIView *> * _Nullable keepButtons) {
    CilpEnumerateViews(root, 0, ^(UIView *view) {
        if (![view isKindOfClass:[CilpClipboardButton class]]) return;

        BOOL marked = [objc_getAssociatedObject(view, &kCilpReplacementButtonKey) boolValue];
        BOOL legacy = [view.accessibilityIdentifier isEqualToString:kCilpExpandButtonAccessibilityId];
        if (!marked && !legacy) return;
        if ([keepButtons containsObject:view]) return;

        UIView *target = objc_getAssociatedObject(view, &kCilpReplacementTargetButtonKey);
        if (target) {
            objc_setAssociatedObject(target, &kCilpReplacementOverlayButtonKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(view, &kCilpReplacementTargetButtonKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        objc_setAssociatedObject(view, &kCilpReplacementButtonKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (legacy) view.accessibilityIdentifier = kCilpClipboardButtonAccessibilityId;
        [view removeFromSuperview];
    });
}

static CilpClipboardButton * _Nullable CilpReusableReplacementButton(UIView *root,
                                                                     UIView *host,
                                                                     UIView *nativeButton) {
    CilpClipboardButton *overlay = CilpReplacementButtonForNativeButton(nativeButton);
    if (overlay) return overlay;

    __block CilpClipboardButton *unclaimed = nil;
    CilpEnumerateViews(root, 0, ^(UIView *view) {
        if (unclaimed || ![view isKindOfClass:[CilpClipboardButton class]]) return;
        BOOL marked = [objc_getAssociatedObject(view, &kCilpReplacementButtonKey) boolValue];
        BOOL legacy = [view.accessibilityIdentifier isEqualToString:kCilpExpandButtonAccessibilityId];
        if (!marked && !legacy) return;
        UIView *target = objc_getAssociatedObject(view, &kCilpReplacementTargetButtonKey);
        if (target && target != nativeButton) return;
        unclaimed = (CilpClipboardButton *)view;
    });
    if (unclaimed) return unclaimed;

    CilpClipboardButton *existing = CilpExistingClipboardButton(host);
    if (!existing) existing = CilpExistingClipboardButton(root);
    if (existing && objc_getAssociatedObject(existing, &kCilpReplacementTargetButtonKey)) return nil;
    return existing;
}

static UIView * _Nullable CilpExistingReferenceWaveformButton(UIView *root) {
    if (!root) return nil;

    UIView *view = CilpFindViewByAccessibilityId(root, kCilpReferenceWaveformAccessibilityId, 0);
    if (view) return view;

    return [root viewWithTag:kCilpReferenceWaveformTag];
}

static CGRect CilpFrameInHost(UIView *view, UIView *host) {
    if (!view || !host) return CGRectMake(0.0, 8.0, 24.0, 24.0);

    CGRect frame = [view convertRect:view.bounds toView:host];
    if (frame.size.width < 8.0 || frame.size.height < 8.0) {
        frame.size = CGSizeMake(24.0, 24.0);
        if (frame.origin.y < 1.0) frame.origin.y = 8.0;
    }
    return frame;
}

static void CilpAttachClipboardButtonOnView(UIView * _Nullable root) {
    if (!root) return;

    BOOL replaceExpandButton = [CilpConfig sharedConfig].replaceExpandButton;
    if (!replaceExpandButton) {
        CilpRestoreReplacedNativeExpandButton(root);
        CilpRemoveAllReplacementButtons(root, nil);
    }

    if (replaceExpandButton) {
        NSArray<UIView *> *nativeButtons = CilpVisibleShrinkButton(root)
            ? @[]
            : CilpReplacementTargets(root);

        if (nativeButtons.count == 0) {
            CilpRestoreReplacedNativeExpandButton(root);
            CilpRemoveAllReplacementButtons(root, nil);
            return;
        }

        CilpRestoreReplacedNativeExpandButtonsExcept(root, nativeButtons);

        NSMutableArray<UIView *> *keepButtons = [NSMutableArray array];
        for (UIView *nativeExpandButton in nativeButtons) {
            UIView *host = nativeExpandButton.superview ?: root;
            CilpClipboardButton *button = CilpReusableReplacementButton(root, host, nativeExpandButton);
            if (!button) button = [[CilpClipboardButton alloc] initWithFrame:CGRectZero];
            if (button.superview != host) {
                [button removeFromSuperview];
                [host addSubview:button];
            }

            button.frame = [nativeExpandButton convertRect:nativeExpandButton.bounds toView:host];
            button.autoresizingMask = nativeExpandButton.autoresizingMask;
            button.hidden = NO;
            button.alpha = 1.0;
            button.userInteractionEnabled = YES;
            button.accessibilityIdentifier = kCilpClipboardButtonAccessibilityId;
            button.layer.zPosition = 999.0;

            objc_setAssociatedObject(button, &kCilpReplacementButtonKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(button, &kCilpReplacementTargetButtonKey,
                                     nativeExpandButton, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(nativeExpandButton, &kCilpReplacementOverlayButtonKey,
                                     button, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

            [button cilp_applyChromeFromReference:nativeExpandButton];
            [host bringSubviewToFront:button];

            if (![objc_getAssociatedObject(nativeExpandButton, &kCilpReplacedNativeExpandKey) boolValue]) {
                objc_setAssociatedObject(nativeExpandButton, &kCilpReplacedNativeExpandKey,
                                         @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                objc_setAssociatedObject(nativeExpandButton, &kCilpReplacedNativeExpandHiddenKey,
                                         @(nativeExpandButton.hidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }

            // 只隐藏真正的半屏展开按钮；关闭/收起按钮保持原生行为。
            nativeExpandButton.hidden = YES;
            nativeExpandButton.alpha = 1.0;
            nativeExpandButton.userInteractionEnabled = NO;

            [keepButtons addObject:button];
        }

        CilpRemoveAllReplacementButtons(root, keepButtons);
        return;
    }

    CilpClipboardButton *replacement = CilpReplacementClipboardButton(root);
    if (replacement) CilpUnmarkReplacementButton(replacement);

    UIView *closeButton = CilpFindViewByAccessibilityId(root, kCilpCloseButtonAccessibilityId, 0);
    UIView *magnifyButton = CilpFindViewByAccessibilityId(root, kCilpMagnifyButtonAccessibilityId, 0);
    UIView *shrinkButton = CilpFindViewByAccessibilityId(root, kCilpShrinkButtonAccessibilityId, 0);
    UIView *chip = closeButton ?: magnifyButton ?: shrinkButton;
    if (!chip) chip = CilpFindHeaderChip(root);
    if (!chip) return;

    UIView *host = chip.superview ?: root;
    UIView *referenceWaveform = CilpExistingReferenceWaveformButton(host);
    if (!referenceWaveform) referenceWaveform = CilpExistingReferenceWaveformButton(root);
    if (referenceWaveform.superview) host = referenceWaveform.superview;

    CilpClipboardButton *button = CilpExistingClipboardButton(host);
    if (!button) button = CilpExistingClipboardButton(root);
    if (!button) {
        button = [[CilpClipboardButton alloc] initWithFrame:CGRectMake(0.0, 8.0, 24.0, 24.0)];
        [host addSubview:button];
    } else if (button.superview != host) {
        [button removeFromSuperview];
        [host addSubview:button];
    }

    UIView *nativeLeftChip = nil;
    if (magnifyButton && !magnifyButton.hidden) {
        nativeLeftChip = magnifyButton;
    } else if (shrinkButton && !shrinkButton.hidden) {
        nativeLeftChip = shrinkButton;
    } else if (magnifyButton) {
        nativeLeftChip = magnifyButton;
    } else if (shrinkButton) {
        nativeLeftChip = shrinkButton;
    } else {
        nativeLeftChip = closeButton;
    }
    if (!nativeLeftChip) nativeLeftChip = chip;

    CGFloat stride = 44.0;
    if (closeButton && nativeLeftChip != closeButton) {
        CGRect closeFrame = CilpFrameInHost(closeButton, host);
        CGRect leftFrame = CilpFrameInHost(nativeLeftChip, host);
        CGFloat nativeStride = closeFrame.origin.x - leftFrame.origin.x;
        if (nativeStride >= 28.0 && nativeStride <= 64.0) {
            stride = nativeStride;
        }
    }
    stride += [CilpConfig sharedConfig].headerButtonSpacing;
    if (stride < 18.0) stride = 18.0;
    if (stride > 80.0) stride = 80.0;

    UIView *anchor = nil;
    if (referenceWaveform && !referenceWaveform.hidden && referenceWaveform.alpha > 0.01) {
        anchor = referenceWaveform;
    } else {
        anchor = nativeLeftChip;
    }

    CGRect anchorFrame = CilpFrameInHost(anchor, host);
    CGFloat x = anchorFrame.origin.x - stride;
    if (x < 8.0) x = 8.0;

    button.hidden = NO;
    button.alpha = 1.0;
    button.userInteractionEnabled = YES;
    button.frame = CGRectMake(x, anchorFrame.origin.y, anchorFrame.size.width, anchorFrame.size.height);
    button.layer.zPosition = 999.0;
    [button cilp_applyChromeFromReference:chip];
    [host bringSubviewToFront:button];
}

static UIView * _Nullable CilpRootFromObject(id object) {
    if ([object isKindOfClass:[UIViewController class]]) {
        return ((UIViewController *)object).view;
    }
    if ([object isKindOfClass:[UIView class]]) {
        return (UIView *)object;
    }
    if ([object respondsToSelector:@selector(view)]) {
        id view = [object view];
        if ([view isKindOfClass:[UIView class]]) return (UIView *)view;
    }
    return nil;
}

#pragma mark - 动态 Hook

static BOOL CilpSwizzle(Class cls,
                        SEL selector,
                        IMP newImplementation,
                        const char *fallbackTypes,
                        IMP *originalImplementation) {
    if (!cls || !selector || !newImplementation || !originalImplementation) return NO;
    *originalImplementation = NULL;

    Method method = class_getInstanceMethod(cls, selector);
    if (!method) {
        if (!fallbackTypes) return NO;
        BOOL added = class_addMethod(cls, selector, newImplementation, fallbackTypes);
        if (added) *originalImplementation = NULL;
        return added;
    }

    const char *types = method_getTypeEncoding(method);
    IMP original = method_getImplementation(method);
    if (class_addMethod(cls, selector, newImplementation, types ?: fallbackTypes)) {
        *originalImplementation = original;
        return YES;
    }

    *originalImplementation = method_setImplementation(method, newImplementation);
    return *originalImplementation != NULL;
}

static void (*CilpOriginalInnerLayout)(id, SEL);
static void CilpHookInnerLayout(id self, SEL _cmd) {
    if (CilpOriginalInnerLayout) CilpOriginalInnerLayout(self, _cmd);
    CilpAttachClipboardButtonOnView(CilpRootFromObject(self));
}

static void (*CilpOriginalInnerAppear)(id, SEL, BOOL);
static void CilpHookInnerAppear(id self, SEL _cmd, BOOL animated) {
    if (CilpOriginalInnerAppear) CilpOriginalInnerAppear(self, _cmd, animated);

    UIView *root = CilpRootFromObject(self);
    CilpAttachClipboardButtonOnView(root);

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        CilpAttachClipboardButtonOnView(root);
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        CilpAttachClipboardButtonOnView(root);
    });
}

static void (*CilpOriginalSetupViewHolder)(id, SEL);
static void CilpHookSetupViewHolder(id self, SEL _cmd) {
    if (CilpOriginalSetupViewHolder) CilpOriginalSetupViewHolder(self, _cmd);
    dispatch_async(dispatch_get_main_queue(), ^{
        CilpAttachClipboardButtonOnView(CilpRootFromObject(self));
    });
}

static void (*CilpOriginalEnterFullScreen)(id, SEL);
static void CilpHookEnterFullScreen(id self, SEL _cmd) {
    if (CilpOriginalEnterFullScreen) CilpOriginalEnterFullScreen(self, _cmd);
    dispatch_async(dispatch_get_main_queue(), ^{
        CilpAttachClipboardButtonOnView(CilpRootFromObject(self));
    });
}

static void (*CilpOriginalExitFullScreen)(id, SEL);
static void CilpHookExitFullScreen(id self, SEL _cmd) {
    if (CilpOriginalExitFullScreen) CilpOriginalExitFullScreen(self, _cmd);
    dispatch_async(dispatch_get_main_queue(), ^{
        CilpAttachClipboardButtonOnView(CilpRootFromObject(self));
    });
}

static void (*CilpOriginalContainerAppear)(id, SEL, BOOL);
static void CilpHookContainerAppear(id self, SEL _cmd, BOOL animated) {
    if (CilpOriginalContainerAppear) CilpOriginalContainerAppear(self, _cmd, animated);

    UIView *root = CilpRootFromObject(self);
    CilpAttachClipboardButtonOnView(root);

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        CilpAttachClipboardButtonOnView(root);
    });
}

static id CilpConfigObserverToken = nil;

static NSArray<UIWindow *> *CilpAllWindows(void) {
    NSMutableArray<UIWindow *> *windows = [NSMutableArray array];

    if (@available(iOS 15.0, *)) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (![scene isKindOfClass:[UIWindowScene class]]) continue;
            UIWindowScene *windowScene = (UIWindowScene *)scene;
            if (windowScene.activationState != UISceneActivationStateForegroundActive) continue;
            [windows addObjectsFromArray:windowScene.windows];
        }
    } else {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        [windows addObjectsFromArray:[UIApplication sharedApplication].windows];
#pragma clang diagnostic pop
    }

    return windows;
}

static void CilpAttachClipboardButtonOnAllWindows(void) {
    // 设置变更时原生按钮可能还没完成一轮 layout，连续补几次布局回调，避免只切换一半。
    for (UIWindow *window in CilpAllWindows()) {
        CilpAttachClipboardButtonOnView(window);
    }
}

static void CilpInstallConfigObserver(void) {
    if (CilpConfigObserverToken) return;
    CilpConfigObserverToken = [[NSNotificationCenter defaultCenter]
        addObserverForName:CilpConfigDidChangeNotification
                    object:nil
                     queue:[NSOperationQueue mainQueue]
                usingBlock:^(NSNotification *note) {
                    (void)note;
                    CilpAttachClipboardButtonOnAllWindows();
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)),
                                   dispatch_get_main_queue(), ^{
                        CilpAttachClipboardButtonOnAllWindows();
                    });
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)),
                                   dispatch_get_main_queue(), ^{
                        CilpAttachClipboardButtonOnAllWindows();
                    });
                }];
}

void CilpSetupHeaderButton(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        CilpInstallConfigObserver();
        Class innerViewController =
            NSClassFromString(@"AWECommentPanelContainerSwiftImpl.CommentContainerInnerViewController");
        if (innerViewController) {
            CilpSwizzle(innerViewController,
                        @selector(viewDidLayoutSubviews),
                        (IMP)CilpHookInnerLayout,
                        "v@:",
                        (IMP *)&CilpOriginalInnerLayout);
            CilpSwizzle(innerViewController,
                        @selector(viewDidAppear:),
                        (IMP)CilpHookInnerAppear,
                        "v@:B",
                        (IMP *)&CilpOriginalInnerAppear);
        }

        Class innerViewHolder =
            NSClassFromString(@"AWECommentPanelContainerSwiftImpl.CommentContainerInnerViewHolder");
        if (innerViewHolder) {
            CilpSwizzle(innerViewHolder,
                        @selector(setupViewHolder),
                        (IMP)CilpHookSetupViewHolder,
                        "v@:",
                        (IMP *)&CilpOriginalSetupViewHolder);
            CilpSwizzle(innerViewHolder,
                        @selector(enterFullScreen),
                        (IMP)CilpHookEnterFullScreen,
                        "v@:",
                        (IMP *)&CilpOriginalEnterFullScreen);
            CilpSwizzle(innerViewHolder,
                        @selector(exitFullScreen),
                        (IMP)CilpHookExitFullScreen,
                        "v@:",
                        (IMP *)&CilpOriginalExitFullScreen);
        }

        Class commentContainerViewController = NSClassFromString(@"AWECommentContainerViewController");
        if (commentContainerViewController) {
            CilpSwizzle(commentContainerViewController,
                        @selector(viewDidAppear:),
                        (IMP)CilpHookContainerAppear,
                        "v@:B",
                        (IMP *)&CilpOriginalContainerAppear);
        }
    });
}
