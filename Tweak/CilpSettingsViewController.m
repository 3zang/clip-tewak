#import "CilpSettingsViewController.h"
#import "CilpConfig.h"
#import "CilpAPIClient.h"
#import "CilpTheme.h"
#import "CilpToast.h"
#import "CilpVoiceViewController.h"
#import "CilpSubSettingsViewController.h"
#import <objc/message.h>
#import <objc/runtime.h>

static const void *kCilpStepperActionNameKey = &kCilpStepperActionNameKey;

static UILabel *CilpSettingsLabel(NSString *text, UIFont *font) {
    UILabel *label = [[UILabel alloc] init];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.text = text;
    label.font = font;
    label.numberOfLines = 0;
    label.minimumScaleFactor = 0.8;
    label.adjustsFontSizeToFitWidth = YES;
    return label;
}

static UIImage *CilpGitHubIcon(void) {
    static UIImage *icon;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSString *base64 =
        @"iVBORw0KGgoAAAANSUhEUgAAAEIAAABCCAYAAADjVADoAAAGJUlEQVR42t2be2wUVRTGfzttEWxt0GqpIlgsCBHrq0hotIoSJfio"
        @"wRcxRmNQg0Sx4CM+IBrjK0FQ/5BooCrRRCUhWjQiVokQrI9iQRClVh4SiC2lKNa21NqHf9yzdTLO7M6dmd2d8Us2m3bn3rnzzb3n"
        @"nO/cc2NkBgaQC+TJB6BDPp1Af7oHFEvDPfKAcmAycAZQAhQD2Q7X9wK/ALuBJqAe+EpIihwRhcB1QCVwDpDls78+YBvwAfAe0Bp2"
        @"IqYCc4BLZPqnAv3ABmC5fIeKiOnA/fL204nvgBeBTzJNxFjgOaCCzGIT8IjYFU/I8tHuAeAVYAyZx2nAbbIc64GBdMyIIiGgnHDi"
        @"S2AucDCVRFwArAQKCDfagNuBb1OxNC4H3gTyCT+OBWYCPwB7giRiprirIUQHOcC1wF6gMYilcZnMhGyiiV7gVuBzP0ScD6yWqRZl"
        @"dAHXA1u9EFEArBcv8X9AMzAN+E3HRsSAaqA0Sef1YjuapK+iNAm5+JT/BqgB1gIjk3iz44AJwPt2Pzqt+7vENiTDMkt4Owq4RVzX"
        @"8BQRcFBe0rvAIYsGeSpJ22nAncAKN0vjZKDOhV3olxC7y4H9ecDdDp6mVxRkO9At/xsm5J3kINg6RVdUm9pYw/0vXBDZCVwItCQj"
        @"YrnI52RoFLWZCGOAZ0zTeIcso5YEYbABnAKMB84CpgjZC62Dt3mpuyThkwxrRCU7ElEGfORyiq6XZRAmbALGubz2KqDBzL4Z8zVu"
        @"ejSkbtItqqzTMI6JEkbrhLFhDK3d4grgTDsiZnuQvmGCIS5UB7OtRBwDXKPZSYlY+LBgoodZWinPPkjEdA+qslvcZJhElu42QL4s"
        @"kUEiZni48cNuJW6asAWVNtTFDLP73I5KwbtFGF1n/HlqXUgDM1qBsw3xu4WaN1wcUmE14GFshcA4A5ik2bAOtdkSVnwqEaYOJhli"
        @"/XWwNgKSW3eMJYaIFR3UR4CIzZrXjzVQG7I62BMBInQ3eooNzfihR2Rs2HFEN54w+Lc+wQ36iQb6NK/PNVzq9ziGkr5UnB8M07w+"
        @"z/DwlvMiQISuXOgzNDU8wKkRIEJXhR41PBi/0yNAhO4YOwzgV81GZREgQneMzQZwQLNRRchJiKGy1Do4YHiIy0sJR3GIE6YAIzTb"
        @"7DI8Cqg7QkyEl7Fti6HSbd9rNuyWJbI/ZCSUSj5CN9YpNVDbZo2aDYcCz4csuBoCvOBhTDuBQ/FU3WcebjwVeCxEBnIJepkpzM8e"
        @"J+JjjwOYByzK8MzIAV4CbvLYfh2WB6hDP0kTx0bgwQzYjAlCwrke2/8cDwfM9RG5wMUODb6WPES+g6ApRtU5Hi+d/5liAsajNoUX"
        @"ozaMvWIZksQxz4jhqE3RXJskR4WIsxxUCc7jwAkOnQ+gah03oLbpt3uQxXZqsgy4CLiUYEqdO1ClUe3YrO0nUMWaVtSiaq3b5O/R"
        @"qNqq0S5u+Beqsu1DYKkHA1iBKkAJ2g69DDxtvpkZJ6LORtjtYLUCs8TdgNoGqHWp/btk2emG817jgmRolwh0sJ7KWhbQhqpKsUMh"
        @"8I6QFTc0bneWVnogAQn0alJgY5ZgKSqzK9GpThBgFQHPmv5eIVM+GVb7GPSagEn4EXjD+k87InqA+xIYuErgPJNhnIsqN3LKdHmJ"
        @"XLG49aDwN3CvfP/HIDmhCnjU4bcaVKGY1YVeKb49W/IcmyXG6Pb5AI0EU6X3JOpkATpExIDXsd8p7xM31pSmwKkB/fSb3RKb4/Rj"
        @"onNXAxJC77D5LUuCkXSVDw34bL8FWJDogmQH0DqAm7Hf3SpFFX0WpoEIP+7zJ1QJQ5cfIuLG7gbsM1mTJXpckGDqZmWQiJ3AjcDv"
        @"Qd6gAHg7SXi7H9iHKj3MRVXxHgau9knEVulLB/Wo4wl/uLlY5wzGYdQBlqXybYdR8jHjSAZmxFsiynrcNtA9pNolccNCDZcYxEFY"
        @"t310iNt/SIcEP4N8DVXp3hAiIjaismarUsm0HXbL2q8i8dHCVB2NjmMv6ljELI96JpBBDsgbKBcJ3+wQfPlFn0N2ab6o2nWEDDli"
        @"SFcJKS3APQH0u0j62ge8KlFtFMoTBnMbIwPsbwR6tRxa+AeH6Sse1TUYgAAAAABJRU5ErkJggg==";
        NSData *data = [[NSData alloc] initWithBase64EncodedString:base64
                                                            options:NSDataBase64DecodingIgnoreUnknownCharacters];
        UIImage *image = data ? [UIImage imageWithData:data scale:3.0] : nil;
        if (!image) {
            image = [UIImage systemImageNamed:@"chevron.left.forwardslash.chevron.right"];
        }
        icon = [image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    });
    return icon;
}

@interface CilpSettingsViewController () <UITextFieldDelegate, UIGestureRecognizerDelegate>

@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIStackView *contentStack;

@property (nonatomic, strong) UISwitch *autoPasteSwitch;
@property (nonatomic, strong) UISwitch *autoSendSwitch;
@property (nonatomic, strong) UISwitch *cursorToStartSwitch;
@property (nonatomic, assign) NSTimeInterval autoSendDelayValue;
@property (nonatomic, strong) UILabel *autoSendDelayValueLabel;
@property (nonatomic, strong) UIButton *autoSendDelayMinusButton;
@property (nonatomic, strong) UIButton *autoSendDelayPlusButton;
@property (nonatomic, strong) UISwitch *darkThemeSwitch;
@property (nonatomic, assign) CGFloat blurRadiusValue;
@property (nonatomic, strong) UILabel *blurRadiusValueLabel;
@property (nonatomic, strong) UIButton *blurRadiusMinusButton;
@property (nonatomic, strong) UIButton *blurRadiusPlusButton;
@property (nonatomic, assign) CGFloat panelTransparencyValue;
@property (nonatomic, strong) UILabel *panelTransparencyValueLabel;
@property (nonatomic, strong) UIButton *panelTransparencyMinusButton;
@property (nonatomic, strong) UIButton *panelTransparencyPlusButton;
@property (nonatomic, strong) UISwitch *hideActionButtonsSwitch;
@property (nonatomic, strong) UISwitch *hideListTitleSwitch;
@property (nonatomic, strong) UISwitch *replaceExpandButtonSwitch;
@property (nonatomic, strong, nullable) UIBarButtonItem *saveButtonItem;
@property (nonatomic, strong, nullable) UIButton *githubButton;
@property (nonatomic, strong, nullable) UIButton *telegramButton;
@property (nonatomic, strong, nullable) UILabel *cloudMenuDetailLabel;

@property (nonatomic, strong, nullable) NSTimer *stepperRepeatTimer;
@property (nonatomic, copy, nullable) NSString *stepperRepeatActionName;
@property (nonatomic, assign) NSUInteger stepperRepeatCount;
@property (nonatomic, strong) NSMutableArray<UIView *> *surfaceViews;
@property (nonatomic, strong) NSMutableArray<UILabel *> *primaryLabels;
@property (nonatomic, strong) NSMutableArray<UILabel *> *secondaryLabels;
@property (nonatomic, strong) NSMutableArray<UITextField *> *textFields;
@property (nonatomic, strong) NSMutableArray<UIView *> *separators;
@property (nonatomic, strong, nullable) UIToolbar *keyboardToolbar;

@end

@implementation CilpSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];

    self.title = @"设置";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    UIImage *saveImage = [[UIImage systemImageNamed:@"checkmark"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    UIBarButtonItem *saveButton = [[UIBarButtonItem alloc] initWithImage:saveImage
                                                                    style:UIBarButtonItemStyleDone
                                                                   target:self
                                                                   action:@selector(cilp_saveButtonTapped)];
    saveButton.accessibilityLabel = @"保存";
    saveButton.accessibilityIdentifier = @"CilpSaveButton";
    self.saveButtonItem = saveButton;
    self.navigationItem.rightBarButtonItem = saveButton;

    self.surfaceViews = [NSMutableArray array];
    self.primaryLabels = [NSMutableArray array];
    self.secondaryLabels = [NSMutableArray array];
    self.textFields = [NSMutableArray array];
    self.separators = [NSMutableArray array];

    [self cilp_buildInterface];
    [self cilp_loadConfiguration];
    [self cilp_registerForKeyboardNotifications];
    [self cilp_applyThemeForDarkTheme:[CilpConfig sharedConfig].darkTheme];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self
                                                                          action:@selector(cilp_backgroundTapped)];
    tap.cancelsTouchesInView = NO;
    tap.delegate = self;
    [self.view addGestureRecognizer:tap];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self cilp_applyThemeForDarkTheme:[CilpConfig sharedConfig].darkTheme];
    self.cloudMenuDetailLabel.text =
        [CilpConfig sharedConfig].cloudEnabled ? @"已启用" : @"本地";
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

#pragma mark - 界面

- (void)cilp_buildInterface {
    self.scrollView = [[UIScrollView alloc] init];
    self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    self.scrollView.alwaysBounceVertical = YES;
    self.scrollView.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    self.scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentAlways;
    [self.view addSubview:self.scrollView];

    self.contentStack = [[UIStackView alloc] init];
    self.contentStack.translatesAutoresizingMaskIntoConstraints = NO;
    self.contentStack.axis = UILayoutConstraintAxisVertical;
    self.contentStack.alignment = UIStackViewAlignmentFill;
    self.contentStack.spacing = 16.0;
    [self.scrollView addSubview:self.contentStack];

    UILayoutGuide *safeArea = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.scrollView.topAnchor constraintEqualToAnchor:safeArea.topAnchor],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:safeArea.leadingAnchor],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:safeArea.trailingAnchor],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.contentStack.topAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.topAnchor constant:16.0],
        [self.contentStack.leadingAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.leadingAnchor constant:16.0],
        [self.contentStack.trailingAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.trailingAnchor constant:-16.0],
        [self.contentStack.bottomAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.bottomAnchor constant:-24.0],
    ]];

    [self cilp_addSectionTitle:@"语音"];

    // 顶部一级菜单：语音合成（点击进入二级配置页）
    UIView *voiceMenuCard = [self cilp_makeCard];
    UIView *voiceMenuRow = [[UIView alloc] init];
    voiceMenuRow.translatesAutoresizingMaskIntoConstraints = NO;
    voiceMenuRow.accessibilityIdentifier = @"CilpVoiceMenuRow";
    UIImageView *voiceIcon = [[UIImageView alloc]
        initWithImage:[UIImage systemImageNamed:@"waveform"]];
    voiceIcon.translatesAutoresizingMaskIntoConstraints = NO;
    voiceIcon.tintColor = [CilpTheme accentForDarkTheme:[CilpConfig sharedConfig].darkTheme];
    UILabel *voiceMenuTitle = CilpSettingsLabel(@"语音合成",
        [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium]);
    [self.primaryLabels addObject:voiceMenuTitle];
    UILabel *voiceMenuDetail = CilpSettingsLabel(@"fish.audio",
        [UIFont systemFontOfSize:13.0]);
    voiceMenuDetail.textAlignment = NSTextAlignmentRight;
    [self.secondaryLabels addObject:voiceMenuDetail];
    UIImageView *voiceChevron = [[UIImageView alloc]
        initWithImage:[UIImage systemImageNamed:@"chevron.right"]];
    voiceChevron.translatesAutoresizingMaskIntoConstraints = NO;
    voiceChevron.tintColor = [CilpTheme secondaryTextForDarkTheme:[CilpConfig sharedConfig].darkTheme];
    [voiceMenuRow addSubview:voiceIcon];
    [voiceMenuRow addSubview:voiceMenuTitle];
    [voiceMenuRow addSubview:voiceMenuDetail];
    [voiceMenuRow addSubview:voiceChevron];
    [NSLayoutConstraint activateConstraints:@[
        [voiceMenuRow.heightAnchor constraintGreaterThanOrEqualToConstant:52.0],
        [voiceIcon.leadingAnchor constraintEqualToAnchor:voiceMenuRow.leadingAnchor constant:16.0],
        [voiceIcon.centerYAnchor constraintEqualToAnchor:voiceMenuRow.centerYAnchor],
        [voiceIcon.widthAnchor constraintEqualToConstant:22.0],
        [voiceMenuTitle.leadingAnchor constraintEqualToAnchor:voiceIcon.trailingAnchor constant:10.0],
        [voiceMenuTitle.centerYAnchor constraintEqualToAnchor:voiceMenuRow.centerYAnchor],
        [voiceMenuDetail.leadingAnchor constraintGreaterThanOrEqualToAnchor:voiceMenuTitle.trailingAnchor constant:12.0],
        [voiceMenuDetail.trailingAnchor constraintEqualToAnchor:voiceChevron.leadingAnchor constant:-6.0],
        [voiceMenuDetail.centerYAnchor constraintEqualToAnchor:voiceMenuRow.centerYAnchor],
        [voiceChevron.trailingAnchor constraintEqualToAnchor:voiceMenuRow.trailingAnchor constant:-16.0],
        [voiceChevron.centerYAnchor constraintEqualToAnchor:voiceMenuRow.centerYAnchor],
        [voiceChevron.widthAnchor constraintEqualToConstant:12.0],
    ]];
    UITapGestureRecognizer *voiceMenuTap =
        [[UITapGestureRecognizer alloc] initWithTarget:self
                                                action:@selector(cilp_openVoiceSettings)];
    [voiceMenuRow addGestureRecognizer:voiceMenuTap];
    [self cilp_addSingleView:voiceMenuRow toCard:voiceMenuCard];
    [self.contentStack addArrangedSubview:voiceMenuCard];

    [self cilp_addSectionTitle:@"行为与外观"];

    self.autoPasteSwitch = [[UISwitch alloc] init];
    self.autoPasteSwitch.accessibilityLabel = @"自动粘贴";

    self.autoSendSwitch = [[UISwitch alloc] init];
    self.autoSendSwitch.accessibilityLabel = @"自动发送";

    self.cursorToStartSwitch = [[UISwitch alloc] init];
    self.cursorToStartSwitch.accessibilityLabel = @"粘贴后光标到首位";
    [self.cursorToStartSwitch addTarget:self
                                 action:@selector(cilp_cursorToStartSwitchChanged)
                       forControlEvents:UIControlEventValueChanged];

    self.darkThemeSwitch = [[UISwitch alloc] init];
    self.darkThemeSwitch.accessibilityLabel = @"深色主题";
    [self.darkThemeSwitch addTarget:self
                             action:@selector(cilp_darkThemeSwitchChanged)
                   forControlEvents:UIControlEventValueChanged];

    self.hideActionButtonsSwitch = [[UISwitch alloc] init];
    self.hideActionButtonsSwitch.accessibilityLabel = @"隐藏操作按钮";

    self.hideListTitleSwitch = [[UISwitch alloc] init];
    self.hideListTitleSwitch.accessibilityLabel = @"隐藏顶部标题";

    self.replaceExpandButtonSwitch = [[UISwitch alloc] init];
    self.replaceExpandButtonSwitch.accessibilityLabel = @"替换展开按钮";

    UIView *autoPasteRow = [self cilp_makeSwitchRowWithTitle:@"自动粘贴" toggle:self.autoPasteSwitch];
    UIView *cursorToStartRow = [self cilp_makeSwitchRowWithTitle:@"粘贴后光标到首位"
                                                          toggle:self.cursorToStartSwitch];
    UIView *autoSendRow = [self cilp_makeSwitchRowWithTitle:@"自动发送" toggle:self.autoSendSwitch];
    UIView *autoSendDelayRow = [self cilp_makeAutoSendDelayRow];
    UIView *darkThemeRow = [self cilp_makeSwitchRowWithTitle:@"深色主题" toggle:self.darkThemeSwitch];
    UIView *blurRadiusRow = [self cilp_makeBlurRadiusRow];
    UIView *panelTransparencyRow = [self cilp_makePanelTransparencyRow];
    UIView *hideButtonsRow = [self cilp_makeSwitchRowWithTitle:@"隐藏操作按钮" toggle:self.hideActionButtonsSwitch];
    UIView *hideTitleRow = [self cilp_makeSwitchRowWithTitle:@"隐藏顶部标题" toggle:self.hideListTitleSwitch];
    UIView *replaceExpandButtonRow = [self cilp_makeSwitchRowWithTitle:@"替换展开按钮"
                                                               toggle:self.replaceExpandButtonSwitch];
    UIView *separator2 = [self cilp_makeSeparator];
    UIView *separator3 = [self cilp_makeSeparator];
    UIView *separator4 = [self cilp_makeSeparator];
    UIView *separator5 = [self cilp_makeSeparator];
    UIView *separator7 = [self cilp_makeSeparator];
    UIView *separator8 = [self cilp_makeSeparator];
    UIView *separator9 = [self cilp_makeSeparator];
    UIView *separator10 = [self cilp_makeSeparator];
    UIView *separator11 = [self cilp_makeSeparator];

    UIStackView *behaviorStack = [[UIStackView alloc] initWithArrangedSubviews:@[
        autoPasteRow,
        separator11,
        cursorToStartRow,
        separator7,
        autoSendRow,
        separator8,
        autoSendDelayRow,
        separator2,
        darkThemeRow,
        separator9,
        blurRadiusRow,
        separator10,
        panelTransparencyRow,
        separator3,
        hideButtonsRow,
        separator4,
        hideTitleRow,
        separator5,
        replaceExpandButtonRow,
    ]];
    behaviorStack.translatesAutoresizingMaskIntoConstraints = NO;
    behaviorStack.axis = UILayoutConstraintAxisVertical;
    behaviorStack.spacing = 0.0;

    UIView *behaviorCard = [self cilp_makeCard];
    [behaviorCard addSubview:behaviorStack];
    [NSLayoutConstraint activateConstraints:@[
        [behaviorStack.topAnchor constraintEqualToAnchor:behaviorCard.topAnchor],
        [behaviorStack.bottomAnchor constraintEqualToAnchor:behaviorCard.bottomAnchor],
        [behaviorStack.leadingAnchor constraintEqualToAnchor:behaviorCard.leadingAnchor],
        [behaviorStack.trailingAnchor constraintEqualToAnchor:behaviorCard.trailingAnchor],
    ]];
    [self.contentStack addArrangedSubview:behaviorCard];
    [self cilp_addFooter:@"开启自动粘贴后，复制条目会自动关闭浮窗、唤出键盘并把文本粘贴到输入框光标处；开启自动发送后，粘贴完成会自动点击发送按钮发出该评论（包含自动粘贴），发送延迟可调 0–8 秒；高斯模糊为 0 时禁用，调大后剪切板背景（含文本列表背景色）呈毛玻璃效果，文字保持清晰；透明度为 0 时不透明，调大后整个面板背景越透；隐藏操作按钮仅在全屏时显示顶部按钮；隐藏顶部标题后列表紧贴小横条；替换展开按钮后原插件入口按钮将不再显示。"
               afterView:behaviorCard];

    [self cilp_addSectionTitle:@"布局"];
    UIView *layoutMenuCard = [self cilp_makeCard];
    [self cilp_addSingleView:[self cilp_makeMenuRowWithTitle:@"布局设置"
                                                        icon:@"slider.horizontal.3"
                                                      detail:nil
                                                      action:@selector(cilp_openLayoutSettings)]
                      toCard:layoutMenuCard];
    [self.contentStack addArrangedSubview:layoutMenuCard];

    [self cilp_addSectionTitle:@"云端"];
    UIView *cloudMenuCard = [self cilp_makeCard];
    UIView *cloudMenuRow = [self cilp_makeMenuRowWithTitle:@"云端配置"
                                                      icon:@"cloud"
                                                    detail:@"本地"
                                                    action:@selector(cilp_openCloudSettings)];
    [self cilp_addSingleView:cloudMenuRow toCard:cloudMenuCard];
    [self.contentStack addArrangedSubview:cloudMenuCard];

    UIView *githubContainer = [[UIView alloc] init];
    githubContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [githubContainer.heightAnchor constraintEqualToConstant:44.0].active = YES;

    UIButton *githubButton = [UIButton buttonWithType:UIButtonTypeSystem];
    githubButton.translatesAutoresizingMaskIntoConstraints = NO;
    UIButtonConfiguration *githubConfiguration = [UIButtonConfiguration plainButtonConfiguration];
    githubConfiguration.image = CilpGitHubIcon();
    githubConfiguration.title = @"GitHub";
    githubConfiguration.imagePadding = 6.0;
    githubConfiguration.contentInsets = NSDirectionalEdgeInsetsMake(8.0, 12.0, 8.0, 12.0);
    githubConfiguration.baseForegroundColor =
        [CilpTheme primaryTextForDarkTheme:[CilpConfig sharedConfig].darkTheme];
    githubConfiguration.titleTextAttributesTransformer =
        ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
            NSMutableDictionary<NSAttributedStringKey, id> *result = [incoming mutableCopy];
            result[NSFontAttributeName] = [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
            return result;
        };
    githubButton.configuration = githubConfiguration;
    githubButton.tintColor = githubConfiguration.baseForegroundColor;
    githubButton.accessibilityLabel = @"GitHub";
    githubButton.accessibilityIdentifier = @"CilpGitHubButton";
    [githubButton addTarget:self
                     action:@selector(cilp_openGitHub)
           forControlEvents:UIControlEventTouchUpInside];
    self.githubButton = githubButton;

    UIButton *telegramButton = [UIButton buttonWithType:UIButtonTypeSystem];
    telegramButton.translatesAutoresizingMaskIntoConstraints = NO;
    UIButtonConfiguration *telegramConfiguration =
        [UIButtonConfiguration plainButtonConfiguration];
    telegramConfiguration.image = [UIImage systemImageNamed:@"paperplane.fill"];
    telegramConfiguration.title = @"Telegram";
    telegramConfiguration.imagePadding = 6.0;
    telegramConfiguration.contentInsets = NSDirectionalEdgeInsetsMake(8.0, 12.0, 8.0, 12.0);
    telegramConfiguration.baseForegroundColor =
        [CilpTheme primaryTextForDarkTheme:[CilpConfig sharedConfig].darkTheme];
    telegramConfiguration.titleTextAttributesTransformer =
        ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
            NSMutableDictionary<NSAttributedStringKey, id> *result = [incoming mutableCopy];
            result[NSFontAttributeName] =
                [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
            return result;
        };
    telegramButton.configuration = telegramConfiguration;
    telegramButton.tintColor = telegramConfiguration.baseForegroundColor;
    telegramButton.accessibilityLabel = @"Telegram 频道";
    telegramButton.accessibilityIdentifier = @"CilpTelegramButton";
    [telegramButton addTarget:self
                       action:@selector(cilp_openTelegram)
             forControlEvents:UIControlEventTouchUpInside];
    self.telegramButton = telegramButton;

    UIStackView *linksStack = [[UIStackView alloc]
        initWithArrangedSubviews:@[githubButton, telegramButton]];
    linksStack.translatesAutoresizingMaskIntoConstraints = NO;
    linksStack.axis = UILayoutConstraintAxisHorizontal;
    linksStack.spacing = 8.0;
    linksStack.alignment = UIStackViewAlignmentCenter;
    [githubContainer addSubview:linksStack];
    [NSLayoutConstraint activateConstraints:@[
        [linksStack.centerXAnchor constraintEqualToAnchor:githubContainer.centerXAnchor],
        [linksStack.centerYAnchor constraintEqualToAnchor:githubContainer.centerYAnchor],
        [githubButton.heightAnchor constraintEqualToConstant:44.0],
        [telegramButton.heightAnchor constraintEqualToConstant:44.0],
    ]];
    [self.contentStack addArrangedSubview:githubContainer];
    [self.contentStack setCustomSpacing:8.0 afterView:githubContainer];
}

- (UILabel *)cilp_addSectionTitle:(NSString *)title {
    UILabel *label = CilpSettingsLabel(title, [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold]);
    [self.secondaryLabels addObject:label];
    [self.contentStack addArrangedSubview:label];
    [self.contentStack setCustomSpacing:8.0 afterView:label];
    return label;
}

- (UILabel *)cilp_addFooter:(NSString *)text afterView:(UIView *)view {
    UILabel *label = CilpSettingsLabel(text, [UIFont systemFontOfSize:12.0 weight:UIFontWeightRegular]);
    [self.secondaryLabels addObject:label];
    [self.contentStack addArrangedSubview:label];
    [self.contentStack setCustomSpacing:6.0 afterView:view];
    return label;
}

- (UIView *)cilp_makeCard {
    UIView *card = [[UIView alloc] init];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.layer.cornerRadius = 12.0;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.clipsToBounds = YES;
    [self.surfaceViews addObject:card];
    return card;
}

- (void)cilp_addSingleView:(UIView *)view toCard:(UIView *)card {
    [card addSubview:view];
    [NSLayoutConstraint activateConstraints:@[
        [view.topAnchor constraintEqualToAnchor:card.topAnchor],
        [view.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
        [view.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [view.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
    ]];
}

- (UIView *)cilp_makeSwitchRowWithTitle:(NSString *)title toggle:(UISwitch *)toggle {
    UIView *row = [[UIView alloc] init];
    row.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *label = CilpSettingsLabel(title, [UIFont systemFontOfSize:15.0 weight:UIFontWeightRegular]);
    [self.primaryLabels addObject:label];

    toggle.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:label];
    [row addSubview:toggle];

    [NSLayoutConstraint activateConstraints:@[
        [row.heightAnchor constraintGreaterThanOrEqualToConstant:52.0],
        [label.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:16.0],
        [label.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [label.trailingAnchor constraintLessThanOrEqualToAnchor:toggle.leadingAnchor constant:-12.0],
        [toggle.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-16.0],
        [toggle.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
    ]];

    return row;
}

// 与开关行一致的布局：左侧文本，右侧紧凑的加减调节，不占满整行。
- (UIView *)cilp_makeStepperRowWithTitle:(NSString *)title
                             minusButton:(UIButton *)minusButton
                              valueLabel:(UILabel *)valueLabel
                              plusButton:(UIButton *)plusButton {
    UIView *row = [[UIView alloc] init];
    row.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *label = CilpSettingsLabel(title, [UIFont systemFontOfSize:15.0 weight:UIFontWeightRegular]);
    [self.primaryLabels addObject:label];

    [row addSubview:label];
    [row addSubview:minusButton];
    [row addSubview:valueLabel];
    [row addSubview:plusButton];
    [self cilp_attachLongPressRepeatToButton:minusButton];
    [self cilp_attachLongPressRepeatToButton:plusButton];

    [NSLayoutConstraint activateConstraints:@[
        [row.heightAnchor constraintGreaterThanOrEqualToConstant:52.0],
        [label.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:16.0],
        [label.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [label.trailingAnchor constraintLessThanOrEqualToAnchor:minusButton.leadingAnchor constant:-12.0],
        [minusButton.widthAnchor constraintEqualToConstant:36.0],
        [minusButton.heightAnchor constraintEqualToConstant:36.0],
        [minusButton.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [minusButton.trailingAnchor constraintEqualToAnchor:valueLabel.leadingAnchor constant:-4.0],
        [valueLabel.widthAnchor constraintEqualToConstant:52.0],
        [valueLabel.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [valueLabel.trailingAnchor constraintEqualToAnchor:plusButton.leadingAnchor constant:-4.0],
        [plusButton.widthAnchor constraintEqualToConstant:36.0],
        [plusButton.heightAnchor constraintEqualToConstant:36.0],
        [plusButton.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-16.0],
        [plusButton.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
    ]];

    return row;
}

// 所有加减按钮支持长按快速加减：按住先慢后快连发，松手停止；
// 短按仍是原来的单步。长按手势会取消按钮的触摸，松手不会再多跳一步。
- (void)cilp_attachLongPressRepeatToButton:(UIButton *)button {
    NSArray<NSString *> *actions =
        [button actionsForTarget:self forControlEvent:UIControlEventTouchUpInside];
    if (actions.count == 0) return;
    objc_setAssociatedObject(button, kCilpStepperActionNameKey,
                             actions.firstObject, OBJC_ASSOCIATION_COPY_NONATOMIC);
    UILongPressGestureRecognizer *longPress =
        [[UILongPressGestureRecognizer alloc]
            initWithTarget:self
                    action:@selector(cilp_stepperLongPress:)];
    longPress.minimumPressDuration = 0.35;
    [button addGestureRecognizer:longPress];
}

- (void)cilp_performStepperActionNamed:(NSString *)actionName {
    if (actionName.length == 0) return;
    SEL action = NSSelectorFromString(actionName);
    if ([self respondsToSelector:action]) {
        ((void (*)(id, SEL))objc_msgSend)(self, action);
    }
}

- (void)cilp_stepperLongPress:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state == UIGestureRecognizerStateBegan) {
        NSString *actionName = objc_getAssociatedObject(gesture.view,
                                                        kCilpStepperActionNameKey);
        self.stepperRepeatActionName = actionName;
        self.stepperRepeatCount = 0;
        [self cilp_performStepperActionNamed:actionName];
        [self cilp_scheduleStepperRepeatWithInterval:0.12];
    } else if (gesture.state == UIGestureRecognizerStateEnded ||
               gesture.state == UIGestureRecognizerStateCancelled ||
               gesture.state == UIGestureRecognizerStateFailed) {
        [self.stepperRepeatTimer invalidate];
        self.stepperRepeatTimer = nil;
        self.stepperRepeatActionName = nil;
    }
}

- (void)cilp_scheduleStepperRepeatWithInterval:(NSTimeInterval)interval {
    [self.stepperRepeatTimer invalidate];
    __weak CilpSettingsViewController *weakSelf = self;
    self.stepperRepeatTimer =
        [NSTimer scheduledTimerWithTimeInterval:interval
                                        repeats:YES
                                          block:^(NSTimer *timer) {
        CilpSettingsViewController *strongSelf = weakSelf;
        if (!strongSelf || strongSelf.stepperRepeatActionName.length == 0) {
            [timer invalidate];
            return;
        }
        [strongSelf cilp_performStepperActionNamed:strongSelf.stepperRepeatActionName];
        strongSelf.stepperRepeatCount += 1;
        if (strongSelf.stepperRepeatCount == 10) {
            [strongSelf cilp_scheduleStepperRepeatWithInterval:0.06];
        } else if (strongSelf.stepperRepeatCount == 30) {
            [strongSelf cilp_scheduleStepperRepeatWithInterval:0.03];
        }
    }];
}

// 与开关行一致的布局：左侧文本，右侧紧凑输入框，不占满整行。
- (UIView *)cilp_makeFieldRowWithTitle:(NSString *)title field:(UITextField *)field {
    UIView *row = [[UIView alloc] init];
    row.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *label = CilpSettingsLabel(title, [UIFont systemFontOfSize:15.0 weight:UIFontWeightRegular]);
    [self.primaryLabels addObject:label];
    [self.textFields addObject:field];
    field.textAlignment = NSTextAlignmentRight;

    [row addSubview:label];
    [row addSubview:field];

    [NSLayoutConstraint activateConstraints:@[
        [row.heightAnchor constraintGreaterThanOrEqualToConstant:52.0],
        [label.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:16.0],
        [label.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [label.trailingAnchor constraintLessThanOrEqualToAnchor:field.leadingAnchor constant:-12.0],
        [field.widthAnchor constraintEqualToConstant:120.0],
        [field.heightAnchor constraintEqualToConstant:38.0],
        [field.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-16.0],
        [field.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
    ]];

    return row;
}

- (UIView *)cilp_makeAutoSendDelayRow {
    self.autoSendDelayValue = 0.5;
    self.autoSendDelayValueLabel = CilpSettingsLabel(@"0.5 秒",
        [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium]);
    self.autoSendDelayValueLabel.textAlignment = NSTextAlignmentCenter;
    self.autoSendDelayValueLabel.accessibilityLabel = @"发送延迟";
    [self.primaryLabels addObject:self.autoSendDelayValueLabel];

    self.autoSendDelayMinusButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.autoSendDelayMinusButton.translatesAutoresizingMaskIntoConstraints = NO;
    UIImage *minusImage = [[UIImage systemImageNamed:@"minus"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    [self.autoSendDelayMinusButton setImage:minusImage forState:UIControlStateNormal];
    [self.autoSendDelayMinusButton addTarget:self
                                      action:@selector(cilp_decreaseAutoSendDelay)
                            forControlEvents:UIControlEventTouchUpInside];
    self.autoSendDelayMinusButton.accessibilityLabel = @"减小发送延迟";

    self.autoSendDelayPlusButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.autoSendDelayPlusButton.translatesAutoresizingMaskIntoConstraints = NO;
    UIImage *plusImage = [[UIImage systemImageNamed:@"plus"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    [self.autoSendDelayPlusButton setImage:plusImage forState:UIControlStateNormal];
    [self.autoSendDelayPlusButton addTarget:self
                                     action:@selector(cilp_increaseAutoSendDelay)
                           forControlEvents:UIControlEventTouchUpInside];
    self.autoSendDelayPlusButton.accessibilityLabel = @"增大发送延迟";

    return [self cilp_makeStepperRowWithTitle:@"发送延迟"
                                  minusButton:self.autoSendDelayMinusButton
                                   valueLabel:self.autoSendDelayValueLabel
                                   plusButton:self.autoSendDelayPlusButton];
}

- (void)cilp_updateAutoSendDelayLabel {
    self.autoSendDelayValueLabel.text =
        [NSString stringWithFormat:@"%.1f 秒", self.autoSendDelayValue];
}

- (void)cilp_decreaseAutoSendDelay {
    self.autoSendDelayValue = MAX(0.0, self.autoSendDelayValue - 0.5);
    [self cilp_updateAutoSendDelayLabel];
}

- (void)cilp_increaseAutoSendDelay {
    self.autoSendDelayValue = MIN(8.0, self.autoSendDelayValue + 0.5);
    [self cilp_updateAutoSendDelayLabel];
}

- (UIView *)cilp_makeBlurRadiusRow {
    self.blurRadiusValue = 0.0;
    self.blurRadiusValueLabel = CilpSettingsLabel(@"0.0",
        [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium]);
    self.blurRadiusValueLabel.textAlignment = NSTextAlignmentCenter;
    self.blurRadiusValueLabel.accessibilityLabel = @"高斯模糊";
    [self.primaryLabels addObject:self.blurRadiusValueLabel];

    self.blurRadiusMinusButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.blurRadiusMinusButton.translatesAutoresizingMaskIntoConstraints = NO;
    UIImage *minusImage = [[UIImage systemImageNamed:@"minus"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    [self.blurRadiusMinusButton setImage:minusImage forState:UIControlStateNormal];
    [self.blurRadiusMinusButton addTarget:self
                                   action:@selector(cilp_decreaseBlurRadius)
                         forControlEvents:UIControlEventTouchUpInside];
    self.blurRadiusMinusButton.accessibilityLabel = @"减小高斯模糊";

    self.blurRadiusPlusButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.blurRadiusPlusButton.translatesAutoresizingMaskIntoConstraints = NO;
    UIImage *plusImage = [[UIImage systemImageNamed:@"plus"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    [self.blurRadiusPlusButton setImage:plusImage forState:UIControlStateNormal];
    [self.blurRadiusPlusButton addTarget:self
                                  action:@selector(cilp_increaseBlurRadius)
                        forControlEvents:UIControlEventTouchUpInside];
    self.blurRadiusPlusButton.accessibilityLabel = @"增大高斯模糊";

    return [self cilp_makeStepperRowWithTitle:@"高斯模糊"
                                  minusButton:self.blurRadiusMinusButton
                                   valueLabel:self.blurRadiusValueLabel
                                   plusButton:self.blurRadiusPlusButton];
}

- (void)cilp_updateBlurRadiusLabel {
    self.blurRadiusValueLabel.text =
        [NSString stringWithFormat:@"%.1f", self.blurRadiusValue];
}

- (void)cilp_decreaseBlurRadius {
    self.blurRadiusValue = MAX(0.0, round((self.blurRadiusValue - 0.1) * 10.0) / 10.0);
    [self cilp_updateBlurRadiusLabel];
}

- (void)cilp_increaseBlurRadius {
    self.blurRadiusValue = MIN(30.0, round((self.blurRadiusValue + 0.1) * 10.0) / 10.0);
    [self cilp_updateBlurRadiusLabel];
}

- (UIView *)cilp_makePanelTransparencyRow {
    self.panelTransparencyValue = 0.0;
    self.panelTransparencyValueLabel = CilpSettingsLabel(@"0%",
        [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium]);
    self.panelTransparencyValueLabel.textAlignment = NSTextAlignmentCenter;
    self.panelTransparencyValueLabel.accessibilityLabel = @"透明度";
    [self.primaryLabels addObject:self.panelTransparencyValueLabel];

    self.panelTransparencyMinusButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.panelTransparencyMinusButton.translatesAutoresizingMaskIntoConstraints = NO;
    UIImage *minusImage = [[UIImage systemImageNamed:@"minus"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    [self.panelTransparencyMinusButton setImage:minusImage forState:UIControlStateNormal];
    [self.panelTransparencyMinusButton addTarget:self
                                          action:@selector(cilp_decreasePanelTransparency)
                                forControlEvents:UIControlEventTouchUpInside];
    self.panelTransparencyMinusButton.accessibilityLabel = @"减小透明度";

    self.panelTransparencyPlusButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.panelTransparencyPlusButton.translatesAutoresizingMaskIntoConstraints = NO;
    UIImage *plusImage = [[UIImage systemImageNamed:@"plus"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    [self.panelTransparencyPlusButton setImage:plusImage forState:UIControlStateNormal];
    [self.panelTransparencyPlusButton addTarget:self
                                         action:@selector(cilp_increasePanelTransparency)
                               forControlEvents:UIControlEventTouchUpInside];
    self.panelTransparencyPlusButton.accessibilityLabel = @"增大透明度";

    return [self cilp_makeStepperRowWithTitle:@"透明度"
                                  minusButton:self.panelTransparencyMinusButton
                                   valueLabel:self.panelTransparencyValueLabel
                                   plusButton:self.panelTransparencyPlusButton];
}

- (void)cilp_updatePanelTransparencyLabel {
    self.panelTransparencyValueLabel.text =
        [NSString stringWithFormat:@"%.0f%%", self.panelTransparencyValue];
}

- (void)cilp_decreasePanelTransparency {
    self.panelTransparencyValue = MAX(0.0, self.panelTransparencyValue - 1.0);
    [self cilp_updatePanelTransparencyLabel];
}

- (void)cilp_increasePanelTransparency {
    self.panelTransparencyValue = MIN(100.0, self.panelTransparencyValue + 1.0);
    [self cilp_updatePanelTransparencyLabel];
}

- (UIView *)cilp_makeSeparator {
    UIView *separator = [[UIView alloc] init];
    separator.translatesAutoresizingMaskIntoConstraints = NO;
    [separator.heightAnchor constraintEqualToConstant:1.0].active = YES;
    [self.separators addObject:separator];
    return separator;
}

- (UITextField *)cilp_makeTextFieldWithAccessibilityLabel:(NSString *)accessibilityLabel
                                             keyboardType:(UIKeyboardType)keyboardType {
    UITextField *field = [[UITextField alloc] init];
    field.translatesAutoresizingMaskIntoConstraints = NO;
    field.borderStyle = UITextBorderStyleNone;
    field.layer.cornerRadius = 8.0;
    field.layer.cornerCurve = kCACornerCurveContinuous;
    field.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightRegular];
    field.clearButtonMode = UITextFieldViewModeWhileEditing;
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.spellCheckingType = UITextSpellCheckingTypeNo;
    field.smartQuotesType = UITextSmartQuotesTypeNo;
    field.smartDashesType = UITextSmartDashesTypeNo;
    field.keyboardType = keyboardType;
    field.delegate = self;
    field.accessibilityLabel = accessibilityLabel;
    field.leftView = [[UIView alloc] initWithFrame:CGRectMake(0.0, 0.0, 10.0, 1.0)];
    field.leftViewMode = UITextFieldViewModeAlways;
    field.inputAccessoryView = [self cilp_keyboardToolbar];
    return field;
}

- (UIToolbar *)cilp_keyboardToolbar {
    if (self.keyboardToolbar) return self.keyboardToolbar;

    UIToolbar *toolbar = [[UIToolbar alloc] initWithFrame:CGRectMake(0.0, 0.0, 0.0, 44.0)];
    UIBarButtonItem *flexible = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace
                                                                              target:nil
                                                                              action:nil];
    UIBarButtonItem *dismiss = [[UIBarButtonItem alloc] initWithTitle:@"收起"
                                                                style:UIBarButtonItemStylePlain
                                                               target:self
                                                               action:@selector(cilp_dismissKeyboard)];
    toolbar.items = @[flexible, dismiss];
    [toolbar sizeToFit];
    self.keyboardToolbar = toolbar;
    return toolbar;
}

#pragma mark - 配置

- (void)cilp_loadConfiguration {
    CilpConfig *config = [CilpConfig sharedConfig];
    self.cloudMenuDetailLabel.text = config.cloudEnabled ? @"已启用" : @"本地";
    self.autoPasteSwitch.on = config.autoPasteAfterCopy;
    self.cursorToStartSwitch.on = config.cursorToStartAfterPaste;
    self.autoSendSwitch.on = config.autoSendAfterPaste;
    self.autoSendDelayValue = config.autoSendDelay;
    [self cilp_updateAutoSendDelayLabel];
    self.darkThemeSwitch.on = config.darkTheme;
    self.blurRadiusValue = config.blurRadius;
    [self cilp_updateBlurRadiusLabel];
    self.panelTransparencyValue = config.panelTransparency;
    [self cilp_updatePanelTransparencyLabel];
    self.hideActionButtonsSwitch.on = config.hideActionButtons;
    self.hideListTitleSwitch.on = config.hideListTitle;
    self.replaceExpandButtonSwitch.on = config.replaceExpandButton;
}

- (void)cilp_cursorToStartSwitchChanged {
    [[CilpConfig sharedConfig]
        saveCursorToStartAfterPaste:self.cursorToStartSwitch.isOn];
}

- (void)cilp_darkThemeSwitchChanged {
    [self cilp_applyThemeForDarkTheme:self.darkThemeSwitch.isOn];
}

- (void)cilp_saveButtonTapped {
    [self.view endEditing:YES];
    CilpConfig *config = [CilpConfig sharedConfig];
    [[CilpConfig sharedConfig] saveWithCloudEnabled:config.cloudEnabled
                                    serverURLString:config.serverURLString
                                         headerName:config.headerName
                                        headerValue:config.headerValue
                               autoPasteAfterCopy:self.autoPasteSwitch.isOn
                               autoSendAfterPaste:self.autoSendSwitch.isOn
                                autoSendDelay:self.autoSendDelayValue
                                          darkTheme:self.darkThemeSwitch.isOn
                                         blurRadius:self.blurRadiusValue
                                panelTransparency:self.panelTransparencyValue
                                  triggerIconName:config.triggerIconName
                                hideActionButtons:self.hideActionButtonsSwitch.isOn
                                  listTopSpacing:config.listTopSpacing
                                  hideListTitle:self.hideListTitleSwitch.isOn
                             headerButtonSpacing:config.headerButtonSpacing
                             replaceExpandButton:self.replaceExpandButtonSwitch.isOn];
    [[CilpAPIClient sharedClient] invalidateListCache];
    [self cilp_applyThemeForDarkTheme:self.darkThemeSwitch.isOn];
    if (self.navigationController.viewControllers.count > 1) {
        [self.navigationController popViewControllerAnimated:YES];
    }
    [CilpToast showMessage:@"设置已保存"];
}

- (UIView *)cilp_makeMenuRowWithTitle:(NSString *)title
                                 icon:(NSString *)icon
                               detail:(NSString *)detail
                               action:(SEL)action {
    UIView *row = [[UIView alloc] init];
    row.translatesAutoresizingMaskIntoConstraints = NO;
    UIImageView *iconView = [[UIImageView alloc]
        initWithImage:[UIImage systemImageNamed:icon]];
    iconView.translatesAutoresizingMaskIntoConstraints = NO;
    iconView.tintColor =
        [CilpTheme accentForDarkTheme:[CilpConfig sharedConfig].darkTheme];
    UILabel *titleLabel = CilpSettingsLabel(title,
        [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium]);
    [self.primaryLabels addObject:titleLabel];
    UILabel *detailLabel = CilpSettingsLabel(detail ?: @"",
        [UIFont systemFontOfSize:13.0]);
    detailLabel.textAlignment = NSTextAlignmentRight;
    [self.secondaryLabels addObject:detailLabel];
    if ([title isEqualToString:@"云端配置"]) {
        self.cloudMenuDetailLabel = detailLabel;
    }
    UIImageView *chevron = [[UIImageView alloc]
        initWithImage:[UIImage systemImageNamed:@"chevron.right"]];
    chevron.translatesAutoresizingMaskIntoConstraints = NO;
    chevron.tintColor =
        [CilpTheme secondaryTextForDarkTheme:[CilpConfig sharedConfig].darkTheme];
    [row addSubview:iconView];
    [row addSubview:titleLabel];
    [row addSubview:detailLabel];
    [row addSubview:chevron];
    [NSLayoutConstraint activateConstraints:@[
        [row.heightAnchor constraintGreaterThanOrEqualToConstant:52.0],
        [iconView.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:16.0],
        [iconView.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [iconView.widthAnchor constraintEqualToConstant:22.0],
        [titleLabel.leadingAnchor constraintEqualToAnchor:iconView.trailingAnchor constant:10.0],
        [titleLabel.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [detailLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:titleLabel.trailingAnchor constant:12.0],
        [detailLabel.trailingAnchor constraintEqualToAnchor:chevron.leadingAnchor constant:-6.0],
        [detailLabel.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [chevron.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-16.0],
        [chevron.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [chevron.widthAnchor constraintEqualToConstant:12.0],
    ]];
    UITapGestureRecognizer *tap =
        [[UITapGestureRecognizer alloc] initWithTarget:self action:action];
    [row addGestureRecognizer:tap];
    return row;
}

- (void)cilp_openLayoutSettings {
    CilpLayoutSettingsViewController *layout =
        [[CilpLayoutSettingsViewController alloc] init];
    if (self.navigationController) {
        self.navigationController.navigationBarHidden = NO;
        [self.navigationController pushViewController:layout animated:YES];
    } else {
        [self presentViewController:layout animated:YES completion:nil];
    }
}

- (void)cilp_openCloudSettings {
    CilpCloudSettingsViewController *cloud =
        [[CilpCloudSettingsViewController alloc] init];
    if (self.navigationController) {
        self.navigationController.navigationBarHidden = NO;
        [self.navigationController pushViewController:cloud animated:YES];
    } else {
        [self presentViewController:cloud animated:YES completion:nil];
    }
}

- (void)cilp_openVoiceSettings {
    CilpVoiceViewController *voice = [[CilpVoiceViewController alloc] init];
    if (self.navigationController) {
        self.navigationController.navigationBarHidden = NO;
        [self.navigationController pushViewController:voice animated:YES];
    } else {
        [self presentViewController:voice animated:YES completion:nil];
    }
}

- (void)cilp_openTelegram {
    NSURL *url = [NSURL URLWithString:@"https://t.me/zang_daily/"];
    if (!url) return;
    [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
}

- (void)cilp_openGitHub {
    NSURL *url = [NSURL URLWithString:@"https://github.com/3zang/clip-tewak"];
    if (!url) return;
    [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
}

- (void)cilp_showAlertWithTitle:(NSString *)title message:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

#pragma mark - 主题

- (void)cilp_applyThemeForDarkTheme:(BOOL)darkTheme {
    [CilpTheme applyToViewController:self darkTheme:darkTheme];
    UIColor *primaryColor = [CilpTheme primaryTextForDarkTheme:darkTheme];
    self.navigationController.navigationBar.tintColor = primaryColor;
    self.saveButtonItem.tintColor = primaryColor;
    if (self.telegramButton) {
        self.telegramButton.tintColor = primaryColor;
        UIButtonConfiguration *telegramConfiguration = self.telegramButton.configuration;
        if (telegramConfiguration) {
            telegramConfiguration.baseForegroundColor = primaryColor;
            self.telegramButton.configuration = telegramConfiguration;
        }
    }
    if (self.githubButton) {
        self.githubButton.tintColor = primaryColor;
        UIButtonConfiguration *configuration = self.githubButton.configuration;
        if (configuration) {
            configuration.baseForegroundColor = primaryColor;
            self.githubButton.configuration = configuration;
        }
    }

    self.scrollView.backgroundColor = [CilpTheme backgroundForDarkTheme:darkTheme];
    self.contentStack.backgroundColor = [CilpTheme backgroundForDarkTheme:darkTheme];

    for (UIView *view in self.surfaceViews) {
        view.backgroundColor = [CilpTheme surfaceForDarkTheme:darkTheme];
    }
    for (UILabel *label in self.primaryLabels) {
        label.textColor = [CilpTheme primaryTextForDarkTheme:darkTheme];
    }
    for (UILabel *label in self.secondaryLabels) {
        label.textColor = [CilpTheme secondaryTextForDarkTheme:darkTheme];
    }
    for (UITextField *field in self.textFields) {
        field.backgroundColor = [CilpTheme fieldBackgroundForDarkTheme:darkTheme];
        field.textColor = [CilpTheme primaryTextForDarkTheme:darkTheme];
        field.tintColor = [CilpTheme accentForDarkTheme:darkTheme];
        field.keyboardAppearance = darkTheme ? UIKeyboardAppearanceDark : UIKeyboardAppearanceLight;
    }
    UIColor *buttonColor = [CilpTheme primaryTextForDarkTheme:darkTheme];
    self.autoSendDelayMinusButton.tintColor = buttonColor;
    self.autoSendDelayPlusButton.tintColor = buttonColor;
    for (UIView *separator in self.separators) {
        separator.backgroundColor = [CilpTheme separatorForDarkTheme:darkTheme];
    }

    if (self.keyboardToolbar) {
        self.keyboardToolbar.barStyle = darkTheme ? UIBarStyleBlack : UIBarStyleDefault;
        self.keyboardToolbar.barTintColor = [CilpTheme surfaceForDarkTheme:darkTheme];
        self.keyboardToolbar.tintColor = [CilpTheme accentForDarkTheme:darkTheme];
    }
}

#pragma mark - 键盘与交互

- (void)cilp_registerForKeyboardNotifications {
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self
               selector:@selector(cilp_handleKeyboardWillChangeFrame:)
                   name:UIKeyboardWillChangeFrameNotification
                 object:nil];
    [center addObserver:self
               selector:@selector(cilp_handleKeyboardWillHide:)
                   name:UIKeyboardWillHideNotification
                 object:nil];
}

- (void)cilp_handleKeyboardWillChangeFrame:(NSNotification *)notification {
    CGRect keyboardFrame = [notification.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    CGRect keyboardInView = [self.view convertRect:keyboardFrame fromView:nil];
    CGFloat overlap = MAX(0.0, CGRectGetMaxY(self.scrollView.frame) - CGRectGetMinY(keyboardInView));
    UIEdgeInsets insets = UIEdgeInsetsMake(0.0, 0.0, overlap, 0.0);
    self.scrollView.contentInset = insets;
    self.scrollView.scrollIndicatorInsets = insets;
}

- (void)cilp_handleKeyboardWillHide:(NSNotification *)notification {
    (void)notification;
    self.scrollView.contentInset = UIEdgeInsetsZero;
    self.scrollView.scrollIndicatorInsets = UIEdgeInsetsZero;
}

- (void)cilp_dismissKeyboard {
    [self.view endEditing:YES];
}

- (void)cilp_backgroundTapped {
    [self.view endEditing:YES];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    (void)gestureRecognizer;
    for (UIView *view = touch.view; view; view = view.superview) {
        if ([view isKindOfClass:[UIControl class]]) return NO;
    }
    return YES;
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

- (void)textFieldDidBeginEditing:(UITextField *)textField {
    __weak CilpSettingsViewController *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        __strong CilpSettingsViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        CGRect fieldRect = [textField convertRect:textField.bounds toView:strongSelf.scrollView];
        [strongSelf.scrollView scrollRectToVisible:CGRectInset(fieldRect, 0.0, -24.0) animated:YES];
    });
}

@end
