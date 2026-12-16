#import "CilpToast.h"
#import "CilpConfig.h"

static __weak UIView *sCilpCurrentToastView = nil;
static NSUInteger sCilpToastSequence = 0;

static UIWindow * _Nullable CilpTopWindow(void) {
    UIWindow *fallbackWindow = nil;

    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (scene.activationState != UISceneActivationStateForegroundActive) continue;
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;

        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (window.isKeyWindow) return window;
            if (!fallbackWindow && !window.hidden) fallbackWindow = window;
        }
    }
    return fallbackWindow;
}

@implementation CilpToast

+ (void)showMessage:(NSString *)message {
    if (![message isKindOfClass:[NSString class]] || message.length == 0) return;

    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showMessage:message];
        });
        return;
    }

    UIWindow *window = CilpTopWindow();
    if (!window) return;

    [sCilpCurrentToastView removeFromSuperview];
    sCilpToastSequence += 1;
    NSUInteger sequence = sCilpToastSequence;

    BOOL darkTheme = [CilpConfig sharedConfig].darkTheme;
    UIColor *backgroundColor = darkTheme
        ? [UIColor colorWithWhite:0.96 alpha:0.97]
        : [UIColor colorWithWhite:0.10 alpha:0.94];
    UIColor *textColor = darkTheme ? [UIColor colorWithWhite:0.08 alpha:1.0] : [UIColor whiteColor];

    UIView *toastView = [[UIView alloc] init];
    toastView.translatesAutoresizingMaskIntoConstraints = NO;
    toastView.backgroundColor = backgroundColor;
    toastView.layer.cornerRadius = 12.0;
    toastView.layer.cornerCurve = kCACornerCurveContinuous;
    toastView.layer.shadowColor = [UIColor blackColor].CGColor;
    toastView.layer.shadowOpacity = 0.22;
    toastView.layer.shadowRadius = 12.0;
    toastView.layer.shadowOffset = CGSizeMake(0.0, 4.0);
    toastView.userInteractionEnabled = NO;
    toastView.accessibilityLabel = message;

    UILabel *label = [[UILabel alloc] init];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.text = message;
    label.textColor = textColor;
    label.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightMedium];
    label.textAlignment = NSTextAlignmentCenter;
    label.numberOfLines = 0;
    [toastView addSubview:label];

    [NSLayoutConstraint activateConstraints:@[
        [label.topAnchor constraintEqualToAnchor:toastView.topAnchor constant:11.0],
        [label.bottomAnchor constraintEqualToAnchor:toastView.bottomAnchor constant:-11.0],
        [label.leadingAnchor constraintEqualToAnchor:toastView.leadingAnchor constant:16.0],
        [label.trailingAnchor constraintEqualToAnchor:toastView.trailingAnchor constant:-16.0],
    ]];

    [window addSubview:toastView];
    [NSLayoutConstraint activateConstraints:@[
        [toastView.centerXAnchor constraintEqualToAnchor:window.centerXAnchor],
        [toastView.bottomAnchor constraintEqualToAnchor:window.safeAreaLayoutGuide.bottomAnchor constant:-24.0],
        [toastView.leadingAnchor constraintGreaterThanOrEqualToAnchor:window.leadingAnchor constant:24.0],
        [toastView.trailingAnchor constraintLessThanOrEqualToAnchor:window.trailingAnchor constant:-24.0],
    ]];

    toastView.alpha = 0.0;
    toastView.transform = CGAffineTransformMakeTranslation(0.0, 10.0);
    [window layoutIfNeeded];

    sCilpCurrentToastView = toastView;
    [UIView animateWithDuration:0.2
                          delay:0.0
                        options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{
        toastView.alpha = 1.0;
        toastView.transform = CGAffineTransformIdentity;
    } completion:nil];

    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, message);

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.4 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (sequence != sCilpToastSequence) return;
        [UIView animateWithDuration:0.2
                              delay:0.0
                            options:UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionBeginFromCurrentState
                         animations:^{
            toastView.alpha = 0.0;
            toastView.transform = CGAffineTransformMakeTranslation(0.0, 8.0);
        } completion:^(BOOL finished) {
            [toastView removeFromSuperview];
        }];
    });
}

@end
