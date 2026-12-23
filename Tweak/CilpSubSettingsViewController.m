#import "CilpSubSettingsViewController.h"
#import "CilpConfig.h"
#import "CilpTheme.h"
#import "CilpToast.h"
#import <objc/message.h>
#import <objc/runtime.h>

static const void *kCilpSubStepperActionKey = &kCilpSubStepperActionKey;

#pragma mark - 共用小控件

@interface CilpSubSettingsBaseViewController ()
@property (nonatomic, strong, nullable) NSTimer *repeatTimer;
@property (nonatomic, copy, nullable) NSString *repeatActionName;
@property (nonatomic, assign) NSUInteger repeatCount;
@end

@implementation CilpSubSettingsBaseViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.scrollView = [[UIScrollView alloc] init];
    self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    self.scrollView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:self.scrollView];
    self.contentStack = [[UIStackView alloc] init];
    self.contentStack.translatesAutoresizingMaskIntoConstraints = NO;
    self.contentStack.axis = UILayoutConstraintAxisVertical;
    self.contentStack.spacing = 16;
    [self.scrollView addSubview:self.contentStack];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.scrollView.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.contentStack.topAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.topAnchor constant:16],
        [self.contentStack.leadingAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.leadingAnchor constant:16],
        [self.contentStack.trailingAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.trailingAnchor constant:-16],
        [self.contentStack.bottomAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.bottomAnchor constant:-24],
    ]];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.navigationController.navigationBarHidden = NO;
    [self applyTheme];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self saveSilently];
}

- (void)saveSilently {}

- (UIView *)cardWithRows:(NSArray<UIView *> *)rows {
    UIView *card = [[UIView alloc] init];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.layer.cornerRadius = 12.0;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.clipsToBounds = YES;
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:rows];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    [card addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:card.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
    ]];
    return card;
}

- (UILabel *)labelWithText:(NSString *)text size:(CGFloat)size weight:(UIFontWeight)weight {
    UILabel *label = [[UILabel alloc] init];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.text = text;
    label.font = [UIFont systemFontOfSize:size weight:weight];
    label.numberOfLines = 0;
    return label;
}

- (UIView *)switchRowWithTitle:(NSString *)title toggle:(UISwitch *)toggle {
    UIView *row = [[UIView alloc] init];
    row.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *label = [self labelWithText:title size:15 weight:UIFontWeightRegular];
    toggle.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:label];
    [row addSubview:toggle];
    [NSLayoutConstraint activateConstraints:@[
        [row.heightAnchor constraintGreaterThanOrEqualToConstant:52],
        [label.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:16],
        [label.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [label.trailingAnchor constraintLessThanOrEqualToAnchor:toggle.leadingAnchor constant:-12],
        [toggle.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-16],
        [toggle.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
    ]];
    return row;
}

- (UITextField *)makeFieldWithPlaceholder:(NSString *)placeholder {
    UITextField *field = [[UITextField alloc] init];
    field.translatesAutoresizingMaskIntoConstraints = NO;
    field.placeholder = placeholder;
    field.borderStyle = UITextBorderStyleNone;
    field.layer.cornerRadius = 8.0;
    field.layer.cornerCurve = kCACornerCurveContinuous;
    field.font = [UIFont systemFontOfSize:15.0];
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.clearButtonMode = UITextFieldViewModeWhileEditing;
    field.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 1)];
    field.leftViewMode = UITextFieldViewModeAlways;
    [field addTarget:self action:@selector(saveSilently)
        forControlEvents:UIControlEventEditingDidEnd];
    return field;
}

- (UIView *)fieldGroupWithTitle:(NSString *)title field:(UITextField *)field {
    UIView *group = [[UIView alloc] init];
    group.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *label = [self labelWithText:title size:13 weight:UIFontWeightMedium];
    [group addSubview:label];
    [group addSubview:field];
    [NSLayoutConstraint activateConstraints:@[
        [label.topAnchor constraintEqualToAnchor:group.topAnchor constant:12],
        [label.leadingAnchor constraintEqualToAnchor:group.leadingAnchor constant:16],
        [label.trailingAnchor constraintEqualToAnchor:group.trailingAnchor constant:-16],
        [field.topAnchor constraintEqualToAnchor:label.bottomAnchor constant:6],
        [field.leadingAnchor constraintEqualToAnchor:group.leadingAnchor constant:16],
        [field.trailingAnchor constraintEqualToAnchor:group.trailingAnchor constant:-16],
        [field.heightAnchor constraintEqualToConstant:40],
        [field.bottomAnchor constraintEqualToAnchor:group.bottomAnchor constant:-12],
    ]];
    return group;
}

- (UIButton *)stepperButtonWithIcon:(NSString *)icon action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    [button setImage:[[UIImage systemImageNamed:icon]
                      imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]
            forState:UIControlStateNormal];
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    // 长按连发（和主设置一致：短按单步，按住加速，松手停）
    objc_setAssociatedObject(button, kCilpSubStepperActionKey,
                             NSStringFromSelector(action),
                             OBJC_ASSOCIATION_COPY_NONATOMIC);
    UILongPressGestureRecognizer *longPress =
        [[UILongPressGestureRecognizer alloc] initWithTarget:self
                                                      action:@selector(stepperLongPressed:)];
    longPress.minimumPressDuration = 0.35;
    [button addGestureRecognizer:longPress];
    return button;
}

- (void)stepperLongPressed:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state == UIGestureRecognizerStateBegan) {
        NSString *actionName =
            objc_getAssociatedObject(gesture.view, kCilpSubStepperActionKey);
        if (!actionName) return;
        self.repeatActionName = actionName;
        self.repeatCount = 0;
        [self fireRepeatAction];
        [self scheduleRepeatWithInterval:0.12];
    } else if (gesture.state == UIGestureRecognizerStateEnded ||
               gesture.state == UIGestureRecognizerStateCancelled ||
               gesture.state == UIGestureRecognizerStateFailed) {
        [self.repeatTimer invalidate];
        self.repeatTimer = nil;
        self.repeatActionName = nil;
    }
}

- (void)fireRepeatAction {
    if (!self.repeatActionName) return;
    SEL selector = NSSelectorFromString(self.repeatActionName);
    if ([self respondsToSelector:selector]) {
        ((void (*)(id, SEL))objc_msgSend)(self, selector);
    }
}

- (void)scheduleRepeatWithInterval:(NSTimeInterval)interval {
    [self.repeatTimer invalidate];
    __weak CilpSubSettingsBaseViewController *weakSelf = self;
    self.repeatTimer =
        [NSTimer scheduledTimerWithTimeInterval:interval repeats:NO
                                          block:^(NSTimer *timer) {
        CilpSubSettingsBaseViewController *strongSelf = weakSelf;
        if (!strongSelf || !strongSelf.repeatActionName) return;
        strongSelf.repeatCount += 1;
        [strongSelf fireRepeatAction];
        NSTimeInterval next = strongSelf.repeatCount >= 30 ? 0.03
                            : strongSelf.repeatCount >= 10 ? 0.06 : 0.12;
        [strongSelf scheduleRepeatWithInterval:next];
    }];
}

- (UIView *)stepperRowWithTitle:(NSString *)title
                    minusButton:(UIButton *)minusButton
                     valueLabel:(UILabel *)valueLabel
                     plusButton:(UIButton *)plusButton {
    UIView *row = [[UIView alloc] init];
    row.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *label = [self labelWithText:title size:15 weight:UIFontWeightRegular];
    valueLabel.translatesAutoresizingMaskIntoConstraints = NO;
    valueLabel.textAlignment = NSTextAlignmentCenter;
    valueLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    [row addSubview:label];
    [row addSubview:minusButton];
    [row addSubview:valueLabel];
    [row addSubview:plusButton];
    [NSLayoutConstraint activateConstraints:@[
        [row.heightAnchor constraintGreaterThanOrEqualToConstant:52],
        [label.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:16],
        [label.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [plusButton.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-16],
        [plusButton.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [plusButton.widthAnchor constraintEqualToConstant:36],
        [plusButton.heightAnchor constraintEqualToConstant:36],
        [valueLabel.trailingAnchor constraintEqualToAnchor:plusButton.leadingAnchor constant:-4],
        [valueLabel.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [valueLabel.widthAnchor constraintEqualToConstant:52],
        [minusButton.trailingAnchor constraintEqualToAnchor:valueLabel.leadingAnchor constant:-4],
        [minusButton.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [minusButton.widthAnchor constraintEqualToConstant:36],
        [minusButton.heightAnchor constraintEqualToConstant:36],
        [label.trailingAnchor constraintLessThanOrEqualToAnchor:minusButton.leadingAnchor constant:-12],
    ]];
    return row;
}

- (UILabel *)hintLabelWithText:(NSString *)text {
    return [self labelWithText:text size:13 weight:UIFontWeightRegular];
}

- (void)applyTheme {
    BOOL dark = [CilpConfig sharedConfig].darkTheme;
    [CilpTheme applyToViewController:self darkTheme:dark];
    UIColor *surface = [CilpTheme surfaceForDarkTheme:dark];
    UIColor *field = [CilpTheme fieldBackgroundForDarkTheme:dark];
    UIColor *primary = [CilpTheme primaryTextForDarkTheme:dark];
    UIColor *secondary = [CilpTheme secondaryTextForDarkTheme:dark];
    for (UIView *view in self.contentStack.arrangedSubviews) {
        if ([view isKindOfClass:[UILabel class]]) {
            ((UILabel *)view).textColor = secondary;
        } else {
            view.backgroundColor = surface;
        }
    }
    [self paintView:self.contentStack
            primary:primary field:field accent:[CilpTheme accentForDarkTheme:dark]];
}

- (void)paintView:(UIView *)view
          primary:(UIColor *)primary
            field:(UIColor *)field
           accent:(UIColor *)accent {
    if ([view isKindOfClass:[UITextField class]]) {
        ((UITextField *)view).backgroundColor = field;
        ((UITextField *)view).textColor = primary;
    } else if ([view isKindOfClass:[UILabel class]] &&
               view.superview != self.contentStack) {
        ((UILabel *)view).textColor = primary;
    } else if ([view isKindOfClass:[UIButton class]]) {
        ((UIButton *)view).tintColor = primary;
    }
    for (UIView *subview in view.subviews) {
        [self paintView:subview primary:primary field:field accent:accent];
    }
}

@end

#pragma mark - 云端配置

@interface CilpCloudSettingsViewController ()
@property (nonatomic, strong) UISwitch *cloudSwitch;
@property (nonatomic, strong) UITextField *serverField;
@property (nonatomic, strong) UITextField *headerNameField;
@property (nonatomic, strong) UITextField *headerValueField;
@property (nonatomic, strong) UIView *headerNameGroup;
@property (nonatomic, strong) UIView *headerValueGroup;
@property (nonatomic, strong) UIButton *expandButton;
@property (nonatomic, assign) BOOL headerExpanded;
@property (nonatomic, assign) BOOL loaded;
@end

@implementation CilpCloudSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"云端配置";

    self.cloudSwitch = [[UISwitch alloc] init];
    self.cloudSwitch.accessibilityLabel = @"启用云端";
    [self.cloudSwitch addTarget:self action:@selector(cloudSwitchChanged)
               forControlEvents:UIControlEventValueChanged];
    [self.contentStack addArrangedSubview:[self cardWithRows:@[
        [self switchRowWithTitle:@"启用云端" toggle:self.cloudSwitch],
    ]]];
    [self.contentStack addArrangedSubview:
        [self hintLabelWithText:@"关闭时使用本地存储；开启后使用云端列表并上传到云端。"]];

    self.serverField = [self makeFieldWithPlaceholder:@"https://example.com"];
    self.serverField.keyboardType = UIKeyboardTypeURL;
    self.headerNameField = [self makeFieldWithPlaceholder:@"Header Key 名称"];
    self.headerValueField = [self makeFieldWithPlaceholder:@"Header Key 值"];
    self.headerNameGroup = [self fieldGroupWithTitle:@"Header Key 名称"
                                               field:self.headerNameField];
    self.headerValueGroup = [self fieldGroupWithTitle:@"Header Key 值"
                                                field:self.headerValueField];
    self.headerNameGroup.hidden = YES;
    self.headerValueGroup.hidden = YES;

    // 服务器地址标题右侧的展开胶囊（Header 参数默认折叠）
    UIView *serverGroup = [self fieldGroupWithTitle:@"服务器地址" field:self.serverField];
    self.expandButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.expandButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.expandButton addTarget:self action:@selector(toggleHeaderFields)
                forControlEvents:UIControlEventTouchUpInside];
    [serverGroup addSubview:self.expandButton];
    [NSLayoutConstraint activateConstraints:@[
        [self.expandButton.trailingAnchor constraintEqualToAnchor:serverGroup.trailingAnchor constant:-16],
        [self.expandButton.topAnchor constraintEqualToAnchor:serverGroup.topAnchor constant:6],
    ]];
    [self updateExpandButton];

    [self.contentStack addArrangedSubview:[self cardWithRows:@[
        serverGroup, self.headerNameGroup, self.headerValueGroup,
    ]]];
    [self.contentStack addArrangedSubview:
        [self hintLabelWithText:@"启用云端后填写；Header 参数默认折叠，点「展开」填写，名称和值可同时留空。修改会自动保存。"]];

    CilpConfig *config = [CilpConfig sharedConfig];
    self.cloudSwitch.on = config.cloudEnabled;
    self.serverField.text = config.serverURLString;
    self.headerNameField.text = config.headerName;
    self.headerValueField.text = config.headerValue;
    self.loaded = YES;
    [self applyTheme];
}

- (void)cloudSwitchChanged {
    [self saveSilently];
}

- (void)updateExpandButton {
    UIButtonConfiguration *configuration = [UIButtonConfiguration plainButtonConfiguration];
    configuration.title = self.headerExpanded ? @"收起" : @"展开";
    UIImageSymbolConfiguration *symbol =
        [UIImageSymbolConfiguration configurationWithPointSize:10
                                                        weight:UIImageSymbolWeightSemibold];
    configuration.image = [UIImage systemImageNamed:
        self.headerExpanded ? @"chevron.up" : @"chevron.down"
                                  withConfiguration:symbol];
    configuration.imagePlacement = NSDirectionalRectEdgeTrailing;
    configuration.imagePadding = 4.0;
    configuration.contentInsets = NSDirectionalEdgeInsetsMake(5, 10, 5, 10);
    configuration.baseForegroundColor = [UIColor systemBlueColor];
    configuration.background.backgroundColor =
        [[UIColor systemBlueColor] colorWithAlphaComponent:0.12];
    configuration.background.cornerRadius = 14.0;
    self.expandButton.configuration = configuration;
}

- (void)toggleHeaderFields {
    self.headerExpanded = !self.headerExpanded;
    if (!self.headerExpanded &&
        (self.headerNameField.isFirstResponder || self.headerValueField.isFirstResponder)) {
        [self.view endEditing:YES];
    }
    [self updateExpandButton];
    [UIView animateWithDuration:0.25 animations:^{
        self.headerNameGroup.hidden = !self.headerExpanded;
        self.headerValueGroup.hidden = !self.headerExpanded;
        [self.view layoutIfNeeded];
    }];
}

- (void)saveSilently {
    if (!self.loaded) return;
    NSString *name = [self.headerNameField.text stringByTrimmingCharactersInSet:
                      [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *value = [self.headerValueField.text stringByTrimmingCharactersInSet:
                       [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ((name.length > 0) != (value.length > 0)) {
        [CilpToast showMessage:@"Header Key 名称和值需要同时填写，或都留空"];
        return;
    }
    if (name.length > 0 && ![CilpConfig isValidHeaderName:name]) {
        [CilpToast showMessage:@"Header Key 名称包含无效字符"];
        return;
    }
    [[CilpConfig sharedConfig] saveCloudEnabled:self.cloudSwitch.isOn
                                serverURLString:self.serverField.text
                                     headerName:name
                                    headerValue:value];
}

@end

#pragma mark - 布局设置

@interface CilpLayoutSettingsViewController ()
@property (nonatomic, strong) UITextField *triggerIconField;
@property (nonatomic, strong) UILabel *listTopSpacingLabel;
@property (nonatomic, strong) UILabel *headerButtonSpacingLabel;
@property (nonatomic, assign) BOOL loaded;
@end

@implementation CilpLayoutSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"布局设置";

    self.triggerIconField = [self makeFieldWithPlaceholder:@"text.append"];
    UIView *iconGroup = [self fieldGroupWithTitle:@"入口图标" field:self.triggerIconField];
    [self.contentStack addArrangedSubview:[self cardWithRows:@[iconGroup]]];
    [self.contentStack addArrangedSubview:
        [self hintLabelWithText:@"输入 SF Symbol 7 图标名称；清空或填写无效名称时使用默认值。"]];

    self.listTopSpacingLabel = [[UILabel alloc] init];
    self.headerButtonSpacingLabel = [[UILabel alloc] init];
    UIButton *listMinus = [self stepperButtonWithIcon:@"minus"
                                               action:@selector(decreaseListTopSpacing)];
    UIButton *listPlus = [self stepperButtonWithIcon:@"plus"
                                              action:@selector(increaseListTopSpacing)];
    UIButton *spacingMinus = [self stepperButtonWithIcon:@"minus"
                                                  action:@selector(decreaseHeaderButtonSpacing)];
    UIButton *spacingPlus = [self stepperButtonWithIcon:@"plus"
                                                 action:@selector(increaseHeaderButtonSpacing)];
    UIView *listRow = [self stepperRowWithTitle:@"列表顶部间距"
                                    minusButton:listMinus
                                     valueLabel:self.listTopSpacingLabel
                                     plusButton:listPlus];
    UIView *spacingRow = [self stepperRowWithTitle:@"入口图标间距"
                                       minusButton:spacingMinus
                                        valueLabel:self.headerButtonSpacingLabel
                                        plusButton:spacingPlus];
    [self.contentStack addArrangedSubview:[self cardWithRows:@[listRow, spacingRow]]];
    [self.contentStack addArrangedSubview:
        [self hintLabelWithText:@"列表顶部间距范围 -24 到 40，默认 8；入口图标间距范围 -24 到 24，默认 -3。加减支持长按连发，修改会自动保存。"]];

    CilpConfig *config = [CilpConfig sharedConfig];
    self.triggerIconField.text = config.triggerIconName;
    self.listTopSpacingLabel.text =
        [NSString stringWithFormat:@"%.0f", config.listTopSpacing];
    self.headerButtonSpacingLabel.text =
        [NSString stringWithFormat:@"%.0f", config.headerButtonSpacing];
    self.loaded = YES;
    [self applyTheme];
}

- (void)adjustLabel:(UILabel *)label delta:(CGFloat)delta min:(CGFloat)min max:(CGFloat)max {
    CGFloat value = label.text.doubleValue + delta;
    value = MAX(min, MIN(max, value));
    label.text = [NSString stringWithFormat:@"%.0f", value];
    [self saveSilently];
}

- (void)decreaseListTopSpacing {
    [self adjustLabel:self.listTopSpacingLabel delta:-1 min:-24 max:40];
}
- (void)increaseListTopSpacing {
    [self adjustLabel:self.listTopSpacingLabel delta:1 min:-24 max:40];
}
- (void)decreaseHeaderButtonSpacing {
    [self adjustLabel:self.headerButtonSpacingLabel delta:-1 min:-24 max:24];
}
- (void)increaseHeaderButtonSpacing {
    [self adjustLabel:self.headerButtonSpacingLabel delta:1 min:-24 max:24];
}

- (void)saveSilently {
    if (!self.loaded) return;
    [[CilpConfig sharedConfig]
        saveLayoutTriggerIconName:self.triggerIconField.text
                   listTopSpacing:self.listTopSpacingLabel.text.doubleValue
              headerButtonSpacing:self.headerButtonSpacingLabel.text.doubleValue];
}

@end
