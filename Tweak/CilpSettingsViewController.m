#import "CilpSettingsViewController.h"
#import "CilpConfig.h"
#import "CilpAPIClient.h"
#import "CilpTheme.h"
#import "CilpToast.h"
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
        @"iVBORw0KGgoAAAANSUhEUgAAAEIAAABCCAYAAADjVADoAAAAAXNSR0IArs4c6QAAADhlWElmTU0AKgAAAAgAAYdpAAQAAAAB"
        @"AAAAGgAAAAAAAqACAAQAAAABAAAAQqADAAQAAAABAAAAQgAAAADLZaMtAAAKCUlEQVR4Ad1cB3AUxxJtLSIIMBkkEUwQIpkc"
        @"RRYFBgRFKIwJxpgMhaHqAwLqg3EiY/wtLPQ/8AlWfcAYMMKFDBgQWRgMFiATyiAyIofC5Hzut8Vtre72brfvTqer/6rEzu3M"
        @"9PT0Tuju6SHIxiA/4/Xr1/To0SN6+PCh+ofmCxYsqP4VKFCAFEXxM0dEwdndIjp7YP9++u3gQco4fZrOnj1LFy5coJcvXxo2"
        @"HRwcTBUqVKCIiAiKrFKFmjRuTFFNm6pCMqzgo5dB2TEibt68SUlJSZS8YQOlp6fTq1evvGI3V65cVKdOHerStSv16NGDSpUq"
        @"5RU9o8o+FcSuXbvov4sW0e7duwnDPzuAaRMdHU3Dhg9Xn75qwyeC2LJlC8V984369X3FmBU6devWpTFjx1KHDh2sFHdbxitB"
        @"nDlzhiZPmkR79+5120h2Z7Zs2ZJmzZ6triuetuWRIDDn4+LiKP7bb+nFixeetu3Terlz56Z/jBlDY/gPa4oUYkFcv36dPh45"
        @"kvbzThCIaNqsGS1YsIBCQ0NF7IkEcejQIRo0cCDduXNH1Ii/CxcvUYISExOpYcOGlpu2rLmkbNtGvXv1CnghoOd3bt+mXu+/"
        @"TykpKb4VxPr162kgj4QnT55YJpzTBcHrwAED6Cfm3QpMp8aOHTtowEcfudQErTSSk2Wgqf5v+XJq06aNWzbcCuLI4cP0Xs+e"
        @"9OTxY7dEAj0zJH9+WrduHdWrV88lqy4FgQWxXdu2hF3i/wHh4eGUsn07FStWzLA7hoKAQfphv36EaeEOjdkg6tS5M127elU1"
        @"qtKPHiV/GbMY8o0aNaIGvDOU4F3i+5Ur6TQbde7Qlj/s8hUrKCgoyKmYofW5ePFiUyGA0sejRmVRby9fvqwyhK3r3r17To35"
        @"4gX0g6FDh1KfPn2oRMmSGknYIJ99+qn22yixnUfEkiVLaNiwYU7ZTiPi2rVr1KJ5c3pssi6g4QxWsfPz/HPEgwcPKGH+fFq4"
        @"cCE9f/7cMZvwNWFBvlWoEIXky6fmP+ZV/i8W3q1btwwNNvgpxrJdMYSFkO9NHT1hqPstW7TQvzJMg07qvn0UFhaWJd9JEMPZ"
        @"qoP5bIaq1aoRrE13OH/+PE355BPKxR2PatKE3qlZk6qwjwFMGA1P0ILVepWn2qlTp+j48eP024EDqrCnz5jhxLy+bUzJyMqV"
        @"VYeP/r1Rumu3brSIrWQ9sgjicFoadeY5bwWYbyt4XgYSWrHxlZGRYYmljRs3Uv0GDbSyWTTLuHnztAyzREhIiFkRv+cbTVNX"
        @"TMxjg1EPTRAnTpwgqNFWYbaGWKXjy3ISnrZt3UonT57UmtcE8d2yZdpLK4mLFy9aKea3MlhbMq9cEbWn77MqiGfPnlFycrKI"
        @"CJywWOEDBRjRUg14A28K6DugCmIru9ru378v6hO2MGyTgYKX7CCSHgOgz1t5igCqIDZv3izuz+w5c6hSpUrietlVoV79+jSJ"
        @"3YZS/PKm7+r2Wad2bYIL3ioCcesE79AlOrRvT8eOHbPaFVWxS//jD1Kw70qEgBYmTJxouSF/FoSSNlHIG/oOGShpv/8u4rUZ"
        @"q984bAlUtHv3XarMGqYEkIFyhld/CTp36iQpniNlY4Q8QgbKWTZWJGjEpnegozGb5xJABgoOZCWICKCdwhXflfgAWQLIQJHo"
        @"D3ny5KH8bMYGOooUKSJiETJQcGxvFVKFxSpdX5eTnnQhVkPBP1bx9OlTv7nirPJkVE567IDBwB9ZVS6N6Bm+k4wgQwJ+eCmZ"
        @"7mAHI0iR2PColJmZiUdA44rQCoVvRYEPT4Jz585JiudI2fNCHhG/pZQuXVrEbBq78wIdUh5x5qGULVtW1K/UHA4KMWMWhtc+"
        @"9lJLABkoEUK9HJYdvNOBigPs9b5x44aIPchAqeuBAbV06VJRQ/4svMwD3iCDIDZDbbVr1RLxCu/UHp4i5cqVE9XL7sIYrfBH"
        @"SI8dUU8pycdm1fiwRgIoVhMnTBA3KGlDWhYnarHjxol5ql69unp0qGpTbdu1k7arnnLNnDlTXC87KmAETBg/XuSZsvNh77sq"
        @"iJiYGPt70RPnm9OnTxd/BVEjJoUR1YdIujVr1piUNM6O6dhRzdCO/HDwCxe9J2jdujXN/fprv68Zp/78UxXCUQ5H8ASRkZHq"
        @"Woe6mqGBY3ZXiIqKolatWlHRokUNiyDkGOeOX3z+OUnVW0OCJi9xQDyO1wM4kT0VApro07ev1pI2IhDP0JAPRR2tUUTJY4eA"
        @"cYZhmMQhOFOnTqW7d+9qRPQJOFAR69gmOpqa8zF9bfaQS81iPT2kYU3igDo1NZV27tzpk1BnqNVpHBpViEMTAE0Q+DH1yy/V"
        @"YE2k9WjPW9K/ONYakSnA5UuXqCfHVl3ipxny5s1LFSpWpC5dulBsbKxZcS3fvgDiI2RyAIp0S9QIuUiMGj2apkyZouVmEcRt"
        @"jk9sxncjjE6wENixevVqqsbbDQAXOPZsK7Y/grn27NlDUnXeU71A652LBEbBftZA9fFU2hqBOvjiiHY3Avz/fXlOQVgAFpp/"
        @"WjxZQoymVAhooxYret27d0fSp4jlrVYvBBDPIgi8QHwSomGMgAi7yZMna1mIRcKQNwOmkadAdIsvUaNGDRo0aJATSSdBwEEb"
        @"Hx/vcoFDWNGRI0dUQlgY/8MB4Ag3cuXp8kRz1XPZnLd1XwER/PMTEghPR2RZI/SZuIIwa9Ys/Sst3Y2HKwLF9IBLfNOmTYS9"
        @"Hfe1wtnPgfA/6BhGwV/6umbp6jxCfRGl9xlv7yP5ZoERXAoCq/SQwYPJ6KQc2+EO3sYQGOYPYFv3Vj8xCiDT8+40NeyZGPbx"
        @"rELX5Eg4R+DiymiOsZSE6jjSkPwGL94AIQO4aOMOLgWBSlA6Vq1aZRgHga2tL2uj0pN0d8y4yvNGh6hStSqt5Og/Mye1W0GA"
        @"MUS3rv3xR8MT5oN8lxNBnpC2q6Hr7VVH8OCpIGBir1271qVpANp2uFwj7AXsTwSp9/vgA7fqbVl21JQvX57gHoeqfp2jeIsX"
        @"L07JP/9sJ+PRsz5H1SMiWALEieN6QuHChS1VM4zFNqqJDiXxJZDxrCbjIosRoArjT4/CwnNIfV17Wjoi+vfvT4jUhSpgFaZT"
        @"Q08I8wx6wwxuxOqWaPPBRVirl2mxpiGQ9Ku5c0VCQB9FgrALZfCQIerdhwa6EF57nuPTaicc6+l/W6EBfWUnx4b37t1bX9Vy"
        @"2iNBgDrMc8x9fAF3VwutdMKMW3f/nUFFtmy/S0ykH9gg9MSesbftsSBAAPs7vsCvfAf0CzbhcWLkCG99EaAXzAqcI2D0zePY"
        @"8d1s1XZ8425zLCP6zQuRz8CeZNv6pCQbX4u0hYeF2cJCQ23/Tkjwmv60adNUWuXffts2YsQIG98s4qXntdd09QQsb58i6XJh"
        @"mOsI7y1Tpoy0qmF5nF69xYthdkXs/A1GDdz3H++zRwAAAABJRU5ErkJggg==";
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

@property (nonatomic, strong) UISwitch *cloudSwitch;
@property (nonatomic, strong) UITextField *serverField;
@property (nonatomic, strong) UITextField *headerNameField;
@property (nonatomic, strong) UITextField *headerValueField;
@property (nonatomic, strong) UISwitch *autoPasteSwitch;
@property (nonatomic, strong) UISwitch *autoSendSwitch;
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
@property (nonatomic, strong) UITextField *triggerIconField;
@property (nonatomic, strong) UILabel *listTopSpacingLabel;
@property (nonatomic, strong) UIButton *listTopSpacingMinusButton;
@property (nonatomic, strong) UIButton *listTopSpacingPlusButton;
@property (nonatomic, strong) UILabel *headerButtonSpacingLabel;
@property (nonatomic, strong) UIButton *headerButtonSpacingMinusButton;
@property (nonatomic, strong) UIButton *headerButtonSpacingPlusButton;
@property (nonatomic, strong) UILabel *cloudConfigTitleLabel;
@property (nonatomic, strong) UIView *cloudConfigCard;
@property (nonatomic, strong) UIView *headerNameGroup;
@property (nonatomic, strong) UIView *headerValueGroup;
@property (nonatomic, strong) UIButton *headerExpandButton;
@property (nonatomic, assign) BOOL headerFieldsExpanded;
@property (nonatomic, strong) UILabel *cloudConfigFooterLabel;
@property (nonatomic, strong, nullable) UIBarButtonItem *saveButtonItem;
@property (nonatomic, strong, nullable) UIButton *githubButton;

@property (nonatomic, strong, nullable) NSTimer *stepperRepeatTimer;
@property (nonatomic, copy, nullable) NSString *stepperRepeatActionName;
@property (nonatomic, assign) NSUInteger stepperRepeatCount;
@property (nonatomic, strong) NSMutableArray<UIView *> *surfaceViews;
@property (nonatomic, strong) NSMutableArray<UILabel *> *primaryLabels;
@property (nonatomic, strong) NSMutableArray<UILabel *> *secondaryLabels;
@property (nonatomic, strong) NSMutableArray<UILabel *> *cloudFieldLabels;
@property (nonatomic, strong) NSMutableArray<UITextField *> *cloudTextFields;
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
    self.cloudFieldLabels = [NSMutableArray array];
    self.cloudTextFields = [NSMutableArray array];
    self.textFields = [NSMutableArray array];
    self.separators = [NSMutableArray array];

    [self cilp_buildInterface];
    [self cilp_loadConfiguration];
    [self cilp_registerForKeyboardNotifications];
    [self cilp_applyThemeForDarkTheme:[CilpConfig sharedConfig].darkTheme];
    [self cilp_updateCloudConfigurationVisibility];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self
                                                                          action:@selector(cilp_backgroundTapped)];
    tap.cancelsTouchesInView = NO;
    tap.delegate = self;
    [self.view addGestureRecognizer:tap];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self cilp_applyThemeForDarkTheme:[CilpConfig sharedConfig].darkTheme];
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

    [self cilp_addSectionTitle:@"行为与外观"];

    self.autoPasteSwitch = [[UISwitch alloc] init];
    self.autoPasteSwitch.accessibilityLabel = @"自动粘贴";

    self.autoSendSwitch = [[UISwitch alloc] init];
    self.autoSendSwitch.accessibilityLabel = @"自动发送";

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

    UIStackView *behaviorStack = [[UIStackView alloc] initWithArrangedSubviews:@[
        autoPasteRow,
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

    [self cilp_addSectionTitle:@"自定义入口图标"];

    self.triggerIconField = [self cilp_makeTextFieldWithAccessibilityLabel:@"触发按钮图标"
                                                             keyboardType:UIKeyboardTypeDefault];
    self.triggerIconField.placeholder = @"text.append";
    self.triggerIconField.returnKeyType = UIReturnKeyDone;
    UIView *triggerIconGroup = [self cilp_makeFieldRowWithTitle:@"入口图标" field:self.triggerIconField];
    UIView *triggerIconCard = [self cilp_makeCard];
    [self cilp_addSingleView:triggerIconGroup toCard:triggerIconCard];
    [self.contentStack addArrangedSubview:triggerIconCard];
    [self cilp_addFooter:@"输入 SF Symbol 7 图标名称；清空或填写无效名称时使用默认值。"
               afterView:triggerIconCard];

    self.listTopSpacingLabel = CilpSettingsLabel(@"8", [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium]);
    self.listTopSpacingLabel.textAlignment = NSTextAlignmentCenter;
    self.listTopSpacingLabel.accessibilityLabel = @"列表顶部间距";
    [self.primaryLabels addObject:self.listTopSpacingLabel];

    self.listTopSpacingMinusButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.listTopSpacingMinusButton.translatesAutoresizingMaskIntoConstraints = NO;
    UIImage *listMinusImage = [[UIImage systemImageNamed:@"minus"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    [self.listTopSpacingMinusButton setImage:listMinusImage forState:UIControlStateNormal];
    [self.listTopSpacingMinusButton addTarget:self
                                       action:@selector(cilp_decreaseListTopSpacing)
                             forControlEvents:UIControlEventTouchUpInside];
    self.listTopSpacingMinusButton.accessibilityLabel = @"减小列表顶部间距";

    self.listTopSpacingPlusButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.listTopSpacingPlusButton.translatesAutoresizingMaskIntoConstraints = NO;
    UIImage *listPlusImage = [[UIImage systemImageNamed:@"plus"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    [self.listTopSpacingPlusButton setImage:listPlusImage forState:UIControlStateNormal];
    [self.listTopSpacingPlusButton addTarget:self
                                      action:@selector(cilp_increaseListTopSpacing)
                            forControlEvents:UIControlEventTouchUpInside];
    self.listTopSpacingPlusButton.accessibilityLabel = @"增大列表顶部间距";

    UIView *listSpacingGroup = [self cilp_makeStepperRowWithTitle:@"列表顶部间距"
                                                     minusButton:self.listTopSpacingMinusButton
                                                      valueLabel:self.listTopSpacingLabel
                                                      plusButton:self.listTopSpacingPlusButton];

    UIView *listTopSpacingCard = [self cilp_makeCard];
    [self cilp_addSingleView:listSpacingGroup toCard:listTopSpacingCard];
    [self.contentStack addArrangedSubview:listTopSpacingCard];
    [self cilp_addFooter:@"调节列表内容与顶部的距离，数值范围 -24 到 40，默认值 8。"
               afterView:listTopSpacingCard];

    self.headerButtonSpacingLabel = CilpSettingsLabel(@"-3", [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium]);
    self.headerButtonSpacingLabel.textAlignment = NSTextAlignmentCenter;
    self.headerButtonSpacingLabel.accessibilityLabel = @"入口图标间距";
    [self.primaryLabels addObject:self.headerButtonSpacingLabel];

    self.headerButtonSpacingMinusButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.headerButtonSpacingMinusButton.translatesAutoresizingMaskIntoConstraints = NO;
    UIImage *minusImage = [[UIImage systemImageNamed:@"minus"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    [self.headerButtonSpacingMinusButton setImage:minusImage forState:UIControlStateNormal];
    [self.headerButtonSpacingMinusButton addTarget:self
                                            action:@selector(cilp_decreaseHeaderButtonSpacing)
                                  forControlEvents:UIControlEventTouchUpInside];
    self.headerButtonSpacingMinusButton.accessibilityLabel = @"减小入口图标间距";

    self.headerButtonSpacingPlusButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.headerButtonSpacingPlusButton.translatesAutoresizingMaskIntoConstraints = NO;
    UIImage *plusImage = [[UIImage systemImageNamed:@"plus"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    [self.headerButtonSpacingPlusButton setImage:plusImage forState:UIControlStateNormal];
    [self.headerButtonSpacingPlusButton addTarget:self
                                          action:@selector(cilp_increaseHeaderButtonSpacing)
                                forControlEvents:UIControlEventTouchUpInside];
    self.headerButtonSpacingPlusButton.accessibilityLabel = @"增大入口图标间距";

    UIView *spacingGroup = [self cilp_makeStepperRowWithTitle:@"入口图标间距"
                                                  minusButton:self.headerButtonSpacingMinusButton
                                                   valueLabel:self.headerButtonSpacingLabel
                                                   plusButton:self.headerButtonSpacingPlusButton];

    UIView *spacingCard = [self cilp_makeCard];
    [self cilp_addSingleView:spacingGroup toCard:spacingCard];
    [self.contentStack addArrangedSubview:spacingCard];
    [self cilp_addFooter:@"调节插件入口图标与其他按钮的整体间距，默认值 -3。"
               afterView:spacingCard];

    UIView *cloudCard = [self cilp_makeCard];
    self.cloudSwitch = [[UISwitch alloc] init];
    self.cloudSwitch.accessibilityLabel = @"启用云端";
    [self.cloudSwitch addTarget:self
                         action:@selector(cilp_cloudSwitchChanged)
               forControlEvents:UIControlEventValueChanged];
    UIView *cloudRow = [self cilp_makeSwitchRowWithTitle:@"启用云端" toggle:self.cloudSwitch];
    [self cilp_addSingleView:cloudRow toCard:cloudCard];
    [self.contentStack addArrangedSubview:cloudCard];
    [self cilp_addFooter:@"关闭时使用本地存储；开启后使用云端列表并上传到云端。" afterView:cloudCard];

    self.cloudConfigTitleLabel = [self cilp_addSectionTitle:@"云端配置"];
    self.cloudConfigTitleLabel.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightSemibold];

    self.serverField = [self cilp_makeTextFieldWithAccessibilityLabel:@"服务器地址"
                                                        keyboardType:UIKeyboardTypeURL];
    self.serverField.placeholder = nil;
    self.serverField.textContentType = UITextContentTypeURL;
    self.serverField.returnKeyType = UIReturnKeyNext;

    self.headerNameField = [self cilp_makeTextFieldWithAccessibilityLabel:@"Header Key 名称"
                                                             keyboardType:UIKeyboardTypeDefault];
    self.headerNameField.placeholder = nil;
    self.headerNameField.returnKeyType = UIReturnKeyNext;

    self.headerValueField = [self cilp_makeTextFieldWithAccessibilityLabel:@"Header Key 值"
                                                              keyboardType:UIKeyboardTypeDefault];
    self.headerValueField.placeholder = nil;
    self.headerValueField.returnKeyType = UIReturnKeyDone;

    UIView *serverGroup = [self cilp_makeFieldGroupWithTitle:@"服务器地址" field:self.serverField];
    self.headerNameGroup = [self cilp_makeFieldGroupWithTitle:@"Header Key 名称" field:self.headerNameField];
    self.headerValueGroup = [self cilp_makeFieldGroupWithTitle:@"Header Key 值" field:self.headerValueField];
    // Header 两个参数默认折叠，点服务器地址右侧的「展开」再显示。
    self.headerFieldsExpanded = NO;
    self.headerNameGroup.hidden = YES;
    self.headerValueGroup.hidden = YES;

    UIStackView *fieldsStack = [[UIStackView alloc] initWithArrangedSubviews:@[
        serverGroup,
        self.headerNameGroup,
        self.headerValueGroup,
    ]];
    fieldsStack.translatesAutoresizingMaskIntoConstraints = NO;
    fieldsStack.axis = UILayoutConstraintAxisVertical;
    fieldsStack.spacing = 14.0;

    self.cloudConfigCard = [self cilp_makeCard];
    [self.cloudConfigCard addSubview:fieldsStack];
    [NSLayoutConstraint activateConstraints:@[
        [fieldsStack.topAnchor constraintEqualToAnchor:self.cloudConfigCard.topAnchor constant:14.0],
        [fieldsStack.bottomAnchor constraintEqualToAnchor:self.cloudConfigCard.bottomAnchor constant:-14.0],
        [fieldsStack.leadingAnchor constraintEqualToAnchor:self.cloudConfigCard.leadingAnchor constant:16.0],
        [fieldsStack.trailingAnchor constraintEqualToAnchor:self.cloudConfigCard.trailingAnchor constant:-16.0],
    ]];
    [self.contentStack addArrangedSubview:self.cloudConfigCard];
    self.cloudConfigFooterLabel = [self cilp_addFooter:@"启用云端后填写；Header 参数默认折叠，点「展开」填写，名称和值可同时留空。"
                                             afterView:self.cloudConfigCard];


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

    [githubContainer addSubview:githubButton];
    [NSLayoutConstraint activateConstraints:@[
        [githubButton.centerXAnchor constraintEqualToAnchor:githubContainer.centerXAnchor],
        [githubButton.centerYAnchor constraintEqualToAnchor:githubContainer.centerYAnchor],
        [githubButton.widthAnchor constraintGreaterThanOrEqualToConstant:96.0],
        [githubButton.heightAnchor constraintEqualToConstant:44.0],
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

- (UIView *)cilp_makeFieldGroupWithTitle:(NSString *)title field:(UITextField *)field {
    UIView *group = [[UIView alloc] init];
    group.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *label = CilpSettingsLabel(title, [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium]);
    [self.primaryLabels addObject:label];
    if ([title isEqualToString:@"服务器地址"] ||
        [title isEqualToString:@"Header Key 名称"] ||
        [title isEqualToString:@"Header Key 值"]) {
        [self.cloudFieldLabels addObject:label];
        [self.cloudTextFields addObject:field];
    }
    [self.textFields addObject:field];

    [group addSubview:label];
    [group addSubview:field];

    if ([title isEqualToString:@"服务器地址"]) {
        self.headerExpandButton = [UIButton buttonWithType:UIButtonTypeSystem];
        self.headerExpandButton.translatesAutoresizingMaskIntoConstraints = NO;
        [self cilp_updateHeaderExpandButtonTitle];
        [self.headerExpandButton addTarget:self
                                    action:@selector(cilp_toggleHeaderFields)
                          forControlEvents:UIControlEventTouchUpInside];
        [group addSubview:self.headerExpandButton];
        [NSLayoutConstraint activateConstraints:@[
            [self.headerExpandButton.trailingAnchor constraintEqualToAnchor:group.trailingAnchor],
            [self.headerExpandButton.centerYAnchor constraintEqualToAnchor:label.centerYAnchor],
            [self.headerExpandButton.heightAnchor constraintEqualToConstant:28.0],
            [label.trailingAnchor constraintLessThanOrEqualToAnchor:self.headerExpandButton.leadingAnchor constant:-12.0],
        ]];
    }

    if (![title isEqualToString:@"服务器地址"]) {
        [label.trailingAnchor constraintEqualToAnchor:group.trailingAnchor].active = YES;
    }
    [NSLayoutConstraint activateConstraints:@[
        [label.topAnchor constraintEqualToAnchor:group.topAnchor],
        [label.leadingAnchor constraintEqualToAnchor:group.leadingAnchor],
        [field.topAnchor constraintEqualToAnchor:label.bottomAnchor constant:8.0],
        [field.leadingAnchor constraintEqualToAnchor:group.leadingAnchor],
        [field.trailingAnchor constraintEqualToAnchor:group.trailingAnchor],
        [field.bottomAnchor constraintEqualToAnchor:group.bottomAnchor],
        [field.heightAnchor constraintEqualToConstant:42.0],
    ]];

    return group;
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
    self.cloudSwitch.on = config.cloudEnabled;
    self.serverField.text = config.serverURLString;
    self.headerNameField.text = config.headerName;
    self.headerValueField.text = config.headerValue;
    self.autoPasteSwitch.on = config.autoPasteAfterCopy;
    self.autoSendSwitch.on = config.autoSendAfterPaste;
    self.autoSendDelayValue = config.autoSendDelay;
    [self cilp_updateAutoSendDelayLabel];
    self.darkThemeSwitch.on = config.darkTheme;
    self.blurRadiusValue = config.blurRadius;
    [self cilp_updateBlurRadiusLabel];
    self.panelTransparencyValue = config.panelTransparency;
    [self cilp_updatePanelTransparencyLabel];
    self.triggerIconField.text = config.triggerIconName;
    self.listTopSpacingLabel.text = [NSString stringWithFormat:@"%.0f", config.listTopSpacing];
    self.headerButtonSpacingLabel.text = [NSString stringWithFormat:@"%.0f", config.headerButtonSpacing];
    self.hideActionButtonsSwitch.on = config.hideActionButtons;
    self.hideListTitleSwitch.on = config.hideListTitle;
    self.replaceExpandButtonSwitch.on = config.replaceExpandButton;
    [self cilp_updateCloudConfigurationVisibility];
}

- (void)cilp_updateCloudConfigurationVisibility {
    BOOL enabled = self.cloudSwitch.isOn;
    self.cloudConfigTitleLabel.hidden = !enabled;
    self.cloudConfigCard.hidden = !enabled;
    self.cloudConfigFooterLabel.hidden = !enabled;

    for (UITextField *field in self.cloudTextFields) {
        field.enabled = enabled;
        field.alpha = enabled ? 1.0 : 0.55;
    }
    for (UILabel *label in self.cloudFieldLabels) {
        label.alpha = enabled ? 1.0 : 0.55;
    }
    if (!enabled) {
        BOOL editingCloudField = NO;
        for (UITextField *field in self.cloudTextFields) {
            if (field.isFirstResponder) {
                editingCloudField = YES;
                break;
            }
        }
        if (editingCloudField) {
            [self.view endEditing:YES];
        }
    }
}

- (void)cilp_updateHeaderExpandButtonTitle {
    // 胶囊小标签样式：浅蓝底 + 蓝字 + 箭头，无下划线。
    UIButtonConfiguration *configuration = [UIButtonConfiguration plainButtonConfiguration];
    configuration.title = self.headerFieldsExpanded ? @"收起" : @"展开";
    UIImageSymbolConfiguration *symbolConfiguration =
        [UIImageSymbolConfiguration configurationWithPointSize:10.0
                                                        weight:UIImageSymbolWeightSemibold];
    configuration.image = [UIImage systemImageNamed:
        self.headerFieldsExpanded ? @"chevron.up" : @"chevron.down"
                                  withConfiguration:symbolConfiguration];
    configuration.imagePlacement = NSDirectionalRectEdgeTrailing;
    configuration.imagePadding = 4.0;
    configuration.contentInsets = NSDirectionalEdgeInsetsMake(5.0, 10.0, 5.0, 10.0);
    configuration.baseForegroundColor = [UIColor systemBlueColor];
    configuration.background.backgroundColor =
        [[UIColor systemBlueColor] colorWithAlphaComponent:0.12];
    configuration.background.cornerRadius = 14.0;
    configuration.titleTextAttributesTransformer =
        ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
            NSMutableDictionary<NSAttributedStringKey, id> *result = [incoming mutableCopy];
            result[NSFontAttributeName] =
                [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
            return result;
        };
    self.headerExpandButton.configuration = configuration;
    self.headerExpandButton.accessibilityLabel =
        self.headerFieldsExpanded ? @"收起 Header 参数" : @"展开 Header 参数";
}

- (void)cilp_toggleHeaderFields {
    self.headerFieldsExpanded = !self.headerFieldsExpanded;
    if (!self.headerFieldsExpanded &&
        (self.headerNameField.isFirstResponder || self.headerValueField.isFirstResponder)) {
        [self.view endEditing:YES];
    }
    [self cilp_updateHeaderExpandButtonTitle];
    [UIView animateWithDuration:0.25 animations:^{
        self.headerNameGroup.hidden = !self.headerFieldsExpanded;
        self.headerValueGroup.hidden = !self.headerFieldsExpanded;
        [self.view layoutIfNeeded];
    }];
}

- (void)cilp_cloudSwitchChanged {
    [self cilp_updateCloudConfigurationVisibility];
}

- (void)cilp_darkThemeSwitchChanged {
    [self cilp_applyThemeForDarkTheme:self.darkThemeSwitch.isOn];
}

- (void)cilp_adjustListTopSpacing:(CGFloat)delta {
    CGFloat value = [self.listTopSpacingLabel.text doubleValue];
    if (!isfinite(value)) value = 8.0;
    value += delta;
    if (value < -24.0) value = -24.0;
    if (value > 40.0) value = 40.0;
    self.listTopSpacingLabel.text = [NSString stringWithFormat:@"%.0f", value];
}

- (void)cilp_decreaseListTopSpacing {
    [self cilp_adjustListTopSpacing:-1.0];
}

- (void)cilp_increaseListTopSpacing {
    [self cilp_adjustListTopSpacing:1.0];
}

- (void)cilp_adjustHeaderButtonSpacing:(CGFloat)delta {
    CGFloat value = [self.headerButtonSpacingLabel.text doubleValue];
    if (!isfinite(value)) value = -3.0;
    value += delta;
    if (value < -24.0) value = -24.0;
    if (value > 24.0) value = 24.0;
    self.headerButtonSpacingLabel.text = [NSString stringWithFormat:@"%.0f", value];
}

- (void)cilp_decreaseHeaderButtonSpacing {
    [self cilp_adjustHeaderButtonSpacing:-1.0];
}

- (void)cilp_increaseHeaderButtonSpacing {
    [self cilp_adjustHeaderButtonSpacing:1.0];
}

- (void)cilp_saveButtonTapped {
    [self.view endEditing:YES];

    BOOL cloudEnabled = self.cloudSwitch.isOn;
    NSString *serverURL = self.serverField.text ?: @"";
    NSString *headerName = self.headerNameField.text ?: @"";
    NSString *headerValue = self.headerValueField.text ?: @"";

    CGFloat listTopSpacing = [self.listTopSpacingLabel.text doubleValue];
    if (!isfinite(listTopSpacing)) listTopSpacing = 8.0;
    if (listTopSpacing < -24.0) listTopSpacing = -24.0;
    if (listTopSpacing > 40.0) listTopSpacing = 40.0;

    NSCharacterSet *whitespace = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    NSString *trimmedName = [headerName stringByTrimmingCharactersInSet:whitespace];
    NSString *trimmedValue = [headerValue stringByTrimmingCharactersInSet:whitespace];

    if (trimmedName.length > 0 || trimmedValue.length > 0) {
        if (trimmedName.length == 0 || trimmedValue.length == 0) {
            [self cilp_showAlertWithTitle:@"无法保存"
                                  message:@"Header Key 名称和值需要同时填写，或都留空。"];
            return;
        }
        if (![CilpConfig isValidHeaderName:trimmedName]) {
            [self cilp_showAlertWithTitle:@"无法保存"
                                  message:@"Header Key 名称包含无效字符。"];
            return;
        }
        if ([trimmedValue rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location != NSNotFound) {
            [self cilp_showAlertWithTitle:@"无法保存"
                                  message:@"Header Key 值包含换行或控制字符。"];
            return;
        }
    }

    if (cloudEnabled) {
        NSError *urlError = nil;
        NSURL *endpoint = [CilpConfig endpointURLForServerURLString:serverURL path:@"/api/list" error:&urlError];
        if (!endpoint) {
            [self cilp_showAlertWithTitle:@"无法保存"
                                  message:urlError.localizedDescription ?: @"服务器地址无效。"];
            return;
        }
    }

    NSString *triggerIconName = [self.triggerIconField.text stringByTrimmingCharactersInSet:
                                 [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (triggerIconName.length > 0 && ![UIImage systemImageNamed:triggerIconName]) {
        triggerIconName = @"";
    }

    [[CilpConfig sharedConfig] saveWithCloudEnabled:cloudEnabled
                                    serverURLString:serverURL
                                         headerName:headerName
                                        headerValue:headerValue
                               autoPasteAfterCopy:self.autoPasteSwitch.isOn
                               autoSendAfterPaste:self.autoSendSwitch.isOn
                                autoSendDelay:self.autoSendDelayValue
                                          darkTheme:self.darkThemeSwitch.isOn
                                         blurRadius:self.blurRadiusValue
                                panelTransparency:self.panelTransparencyValue
                                  triggerIconName:triggerIconName
                                hideActionButtons:self.hideActionButtonsSwitch.isOn
                                  listTopSpacing:listTopSpacing
                                  hideListTitle:self.hideListTitleSwitch.isOn
                             headerButtonSpacing:[self.headerButtonSpacingLabel.text doubleValue]
                             replaceExpandButton:self.replaceExpandButtonSwitch.isOn];
    [[CilpAPIClient sharedClient] invalidateListCache];

    [self cilp_applyThemeForDarkTheme:self.darkThemeSwitch.isOn];

    if (self.navigationController.viewControllers.count > 1) {
        [self.navigationController popViewControllerAnimated:YES];
    }

    [CilpToast showMessage:@"设置已保存"];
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
    self.listTopSpacingMinusButton.tintColor = buttonColor;
    self.listTopSpacingPlusButton.tintColor = buttonColor;
    self.headerButtonSpacingMinusButton.tintColor = buttonColor;
    self.headerButtonSpacingPlusButton.tintColor = buttonColor;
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
    if (textField == self.serverField) {
        [self.headerNameField becomeFirstResponder];
    } else if (textField == self.headerNameField) {
        [self.headerValueField becomeFirstResponder];
    } else if (textField == self.headerValueField || textField == self.triggerIconField) {
        [textField resignFirstResponder];
    } else {
        [textField resignFirstResponder];
    }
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
