#import "CilpSettingsViewController.h"
#import "CilpConfig.h"
#import "CilpTheme.h"
#import "CilpToast.h"

static UILabel *CilpSettingsLabel(NSString *text, UIFont *font) {
    UILabel *label = [[UILabel alloc] init];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.text = text;
    label.font = font;
    label.numberOfLines = 0;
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
@property (nonatomic, strong) UISwitch *autoCloseSwitch;
@property (nonatomic, strong) UISwitch *showKeyboardSwitch;
@property (nonatomic, strong) UISwitch *darkThemeSwitch;
@property (nonatomic, strong) UILabel *cloudConfigTitleLabel;
@property (nonatomic, strong) UIView *cloudConfigCard;
@property (nonatomic, strong) UILabel *cloudConfigFooterLabel;
@property (nonatomic, strong, nullable) UIBarButtonItem *saveButtonItem;
@property (nonatomic, strong, nullable) UIButton *githubButton;

@property (nonatomic, strong) NSMutableArray<UIView *> *surfaceViews;
@property (nonatomic, strong) NSMutableArray<UILabel *> *primaryLabels;
@property (nonatomic, strong) NSMutableArray<UILabel *> *secondaryLabels;
@property (nonatomic, strong) NSMutableArray<UILabel *> *cloudFieldLabels;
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

    [self cilp_addSectionTitle:@"云端同步"];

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
    UIView *headerNameGroup = [self cilp_makeFieldGroupWithTitle:@"Header Key 名称" field:self.headerNameField];
    UIView *headerValueGroup = [self cilp_makeFieldGroupWithTitle:@"Header Key 值" field:self.headerValueField];

    UIStackView *fieldsStack = [[UIStackView alloc] initWithArrangedSubviews:@[
        serverGroup,
        headerNameGroup,
        headerValueGroup,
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
    self.cloudConfigFooterLabel = [self cilp_addFooter:@"启用云端后填写；Header Key 名称和值可同时留空。"
                                             afterView:self.cloudConfigCard];

    [self cilp_addSectionTitle:@"行为与外观"];

    self.autoCloseSwitch = [[UISwitch alloc] init];
    self.autoCloseSwitch.accessibilityLabel = @"自动关闭浮窗";

    self.showKeyboardSwitch = [[UISwitch alloc] init];
    self.showKeyboardSwitch.accessibilityLabel = @"复制后关闭当前页面并唤出键盘";

    self.darkThemeSwitch = [[UISwitch alloc] init];
    self.darkThemeSwitch.accessibilityLabel = @"深色主题";
    [self.darkThemeSwitch addTarget:self
                             action:@selector(cilp_darkThemeSwitchChanged)
                   forControlEvents:UIControlEventValueChanged];

    UIView *autoCloseRow = [self cilp_makeSwitchRowWithTitle:@"自动关闭浮窗" toggle:self.autoCloseSwitch];
    UIView *showKeyboardRow = [self cilp_makeSwitchRowWithTitle:@"复制后关闭当前页面并唤出键盘"
                                                        toggle:self.showKeyboardSwitch];
    UIView *darkThemeRow = [self cilp_makeSwitchRowWithTitle:@"深色主题" toggle:self.darkThemeSwitch];
    UIView *separator1 = [self cilp_makeSeparator];
    UIView *separator2 = [self cilp_makeSeparator];

    UIStackView *behaviorStack = [[UIStackView alloc] initWithArrangedSubviews:@[
        autoCloseRow,
        separator1,
        showKeyboardRow,
        separator2,
        darkThemeRow,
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
    [self cilp_addFooter:@"复制条目后可自动关闭当前浮窗并唤出键盘；深色主题关闭时使用浅色主题。"
               afterView:behaviorCard];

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
    [self.cloudFieldLabels addObject:label];
    [self.textFields addObject:field];

    [group addSubview:label];
    [group addSubview:field];

    [NSLayoutConstraint activateConstraints:@[
        [label.topAnchor constraintEqualToAnchor:group.topAnchor],
        [label.leadingAnchor constraintEqualToAnchor:group.leadingAnchor],
        [label.trailingAnchor constraintEqualToAnchor:group.trailingAnchor],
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
    self.autoCloseSwitch.on = config.autoCloseAfterCopy;
    self.showKeyboardSwitch.on = config.showKeyboardAfterCopy;
    self.darkThemeSwitch.on = config.darkTheme;
    [self cilp_updateCloudConfigurationVisibility];
}

- (void)cilp_updateCloudConfigurationVisibility {
    BOOL enabled = self.cloudSwitch.isOn;
    self.cloudConfigTitleLabel.hidden = !enabled;
    self.cloudConfigCard.hidden = !enabled;
    self.cloudConfigFooterLabel.hidden = !enabled;

    for (UITextField *field in self.textFields) {
        field.enabled = enabled;
        field.alpha = enabled ? 1.0 : 0.55;
    }
    for (UILabel *label in self.cloudFieldLabels) {
        label.alpha = enabled ? 1.0 : 0.55;
    }
    if (!enabled) {
        [self.view endEditing:YES];
    }
}

- (void)cilp_cloudSwitchChanged {
    [self cilp_updateCloudConfigurationVisibility];
}

- (void)cilp_darkThemeSwitchChanged {
    [self cilp_applyThemeForDarkTheme:self.darkThemeSwitch.isOn];
}

- (void)cilp_saveButtonTapped {
    [self.view endEditing:YES];

    BOOL cloudEnabled = self.cloudSwitch.isOn;
    NSString *serverURL = self.serverField.text ?: @"";
    NSString *headerName = self.headerNameField.text ?: @"";
    NSString *headerValue = self.headerValueField.text ?: @"";

    if (cloudEnabled) {
        NSError *error = nil;
        NSURL *url = [CilpConfig endpointURLForServerURLString:serverURL path:@"/api/list" error:&error];
        if (!url) {
            [self cilp_showAlertWithTitle:@"无法保存"
                                  message:error.localizedDescription ?: @"请填写有效的服务器地址。"];
            return;
        }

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
    }

    [[CilpConfig sharedConfig] saveWithCloudEnabled:cloudEnabled
                                    serverURLString:serverURL
                                         headerName:headerName
                                        headerValue:headerValue
                                autoCloseAfterCopy:self.autoCloseSwitch.isOn
                             showKeyboardAfterCopy:self.showKeyboardSwitch.isOn
                                          darkTheme:self.darkThemeSwitch.isOn];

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
