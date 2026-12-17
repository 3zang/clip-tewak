#import "CilpHeaderButton.h"
#import "CilpClipboardImporter.h"
#import "CilpConfig.h"
#import "CilpManagerViewController.h"
#import "CilpToast.h"

#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static const NSInteger kCilpClipboardButtonTag = 19530;
static NSString * const kCilpClipboardButtonAccessibilityId = @"CilpClipboardButton";

// 参考项目 AWECommentAudioTweak 的入口标识。若参考插件同时安装，
// 本插件会紧挨着它的波形按钮左侧放置剪切板按钮。
static const NSInteger kCilpReferenceWaveformTag = 19529;
static NSString * const kCilpReferenceWaveformAccessibilityId = @"AWECAWaveformButton";

static NSString * const kCilpCloseButtonAccessibilityId = @"CommentPanelCloseButton";
static NSString * const kCilpMagnifyButtonAccessibilityId = @"CommentPanelMagnifyButton";
static NSString * const kCilpShrinkButtonAccessibilityId = @"CommentPanelShrinkButton";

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
@property (nonatomic, assign) NSUInteger cilp_singleTapGeneration;

- (void)cilp_applyChromeFromReference:(UIView * _Nullable)reference;
@end

@implementation CilpClipboardButton

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.tag = kCilpClipboardButtonTag;
        self.accessibilityIdentifier = kCilpClipboardButtonAccessibilityId;
        self.accessibilityLabel = @"剪切板";
        self.accessibilityHint = @"单击打开面板，双击导入剪贴板";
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
    UIView *reference = self.superview ? CilpFindHeaderChip(self.superview) : nil;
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

- (void)cilp_doubleTapped {
    [[CilpClipboardImporter sharedImporter]
        importCurrentClipboardWithCompletion:^(BOOL success, NSString *message) {
            (void)success;
            [CilpToast showMessage:message];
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

void CilpSetupHeaderButton(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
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
