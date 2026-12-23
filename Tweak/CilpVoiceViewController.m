#import "CilpVoiceViewController.h"
#import "CilpConfig.h"
#import "CilpFishClient.h"
#import "CilpTheme.h"
#import "CilpToast.h"
#import "CilpVoiceReplacer.h"
#import <AVFoundation/AVFoundation.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

#pragma mark - 小工具

static UILabel *CilpVoiceLabel(NSString *text, CGFloat size, UIFontWeight weight) {
    UILabel *label = [[UILabel alloc] init];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.text = text;
    label.font = [UIFont systemFontOfSize:size weight:weight];
    label.numberOfLines = 0;
    return label;
}

static UITextField *CilpVoiceField(NSString *placeholder, BOOL secure) {
    UITextField *field = [[UITextField alloc] init];
    field.translatesAutoresizingMaskIntoConstraints = NO;
    field.placeholder = placeholder;
    field.secureTextEntry = secure;
    field.borderStyle = UITextBorderStyleNone;
    field.layer.cornerRadius = 8.0;
    field.layer.cornerCurve = kCACornerCurveContinuous;
    field.font = [UIFont systemFontOfSize:15.0];
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.clearButtonMode = UITextFieldViewModeWhileEditing;
    field.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 1)];
    field.leftViewMode = UITextFieldViewModeAlways;
    return field;
}

#pragma mark - 音色列表

@interface CilpVoiceListViewController : UIViewController
    <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate>
@end

@interface CilpVoiceListViewController ()
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UISegmentedControl *segmentedControl;
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) NSMutableArray<CilpFishVoice *> *voices;
@property (nonatomic, assign) NSInteger pageNumber;
@property (nonatomic, assign) BOOL hasMore;
@property (nonatomic, assign) BOOL loading;
@property (nonatomic, assign) BOOL forceRefreshMyVoices;
@property (nonatomic, strong, nullable) AVPlayer *samplePlayer;
@end

@implementation CilpVoiceListViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"选择音色";
    self.voices = [NSMutableArray array];
    self.pageNumber = 1;

    self.segmentedControl =
        [[UISegmentedControl alloc] initWithItems:@[@"我的音色", @"公开音色"]];
    self.segmentedControl.translatesAutoresizingMaskIntoConstraints = NO;
    self.segmentedControl.selectedSegmentIndex = 0;
    [self.segmentedControl addTarget:self
                              action:@selector(segmentChanged)
                    forControlEvents:UIControlEventValueChanged];
    [self.view addSubview:self.segmentedControl];

    self.searchBar = [[UISearchBar alloc] init];
    self.searchBar.translatesAutoresizingMaskIntoConstraints = NO;
    self.searchBar.placeholder = @"搜索音色";
    self.searchBar.delegate = self;
    self.searchBar.searchBarStyle = UISearchBarStyleMinimal;
    [self.view addSubview:self.searchBar];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero
                                                  style:UITableViewStyleInsetGrouped];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    [self.tableView registerClass:[UITableViewCell class]
           forCellReuseIdentifier:@"CilpVoiceCell"];
    UIRefreshControl *refresh = [[UIRefreshControl alloc] init];
    [refresh addTarget:self action:@selector(pullToRefresh)
      forControlEvents:UIControlEventValueChanged];
    self.tableView.refreshControl = refresh;
    [self.view addSubview:self.tableView];

    self.spinner = [[UIActivityIndicatorView alloc]
        initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    self.spinner.translatesAutoresizingMaskIntoConstraints = NO;
    self.spinner.hidesWhenStopped = YES;
    [self.view addSubview:self.spinner];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.segmentedControl.topAnchor constraintEqualToAnchor:safe.topAnchor constant:12],
        [self.segmentedControl.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [self.segmentedControl.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [self.searchBar.topAnchor constraintEqualToAnchor:self.segmentedControl.bottomAnchor constant:8],
        [self.searchBar.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],
        [self.searchBar.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],
        [self.tableView.topAnchor constraintEqualToAnchor:self.searchBar.bottomAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.spinner.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [self.spinner.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
    ]];
    [self applyTheme];
    [self reloadVoices];
}

- (void)applyTheme {
    BOOL dark = [CilpConfig sharedConfig].darkTheme;
    [CilpTheme applyToViewController:self darkTheme:dark];
    self.tableView.backgroundColor = [CilpTheme backgroundForDarkTheme:dark];
    self.spinner.color = [CilpTheme accentForDarkTheme:dark];
    [self.tableView reloadData];
}

- (void)segmentChanged {
    [self reloadVoices];
}

- (void)closeVoicePicker {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    [self reloadVoices];
}

static NSString * const kCilpFavoriteVoicesKey = @"com.oaife.cilptweak.favoriteVoices";
static NSString * const kCilpMyVoicesCacheKey = @"com.oaife.cilptweak.myVoicesCache";

- (NSDictionary *)dictionaryFromVoice:(CilpFishVoice *)voice {
    return @{
        @"id": voice.voiceID ?: @"",
        @"title": voice.title ?: @"",
        @"desc": voice.voiceDescription ?: @"",
        @"sample": voice.sampleAudioURLString ?: @"",
        @"author": voice.authorName ?: @"",
        @"tasks": @(voice.taskCount),
    };
}

- (CilpFishVoice *)voiceFromDictionary:(NSDictionary *)dict {
    CilpFishVoice *voice = [[CilpFishVoice alloc] init];
    voice.voiceID = dict[@"id"];
    voice.title = dict[@"title"];
    voice.voiceDescription = dict[@"desc"];
    NSString *sample = dict[@"sample"];
    voice.sampleAudioURLString = sample.length ? sample : nil;
    NSString *author = dict[@"author"];
    voice.authorName = author.length ? author : nil;
    voice.taskCount = [dict[@"tasks"] integerValue];
    return voice;
}

- (NSMutableArray<CilpFishVoice *> *)favoriteVoices {
    NSArray *stored = [[NSUserDefaults standardUserDefaults]
        arrayForKey:kCilpFavoriteVoicesKey];
    NSMutableArray<CilpFishVoice *> *result = [NSMutableArray array];
    for (NSDictionary *dict in stored ?: @[]) {
        if ([dict isKindOfClass:[NSDictionary class]]) {
            [result addObject:[self voiceFromDictionary:dict]];
        }
    }
    return result;
}

- (BOOL)isFavoriteVoice:(CilpFishVoice *)voice {
    for (CilpFishVoice *favorite in [self favoriteVoices]) {
        if ([favorite.voiceID isEqualToString:voice.voiceID]) return YES;
    }
    return NO;
}

- (void)toggleFavoriteVoice:(CilpFishVoice *)voice {
    NSMutableArray<CilpFishVoice *> *favorites = [self favoriteVoices];
    BOOL removed = NO;
    for (NSInteger i = (NSInteger)favorites.count - 1; i >= 0; i--) {
        if ([favorites[(NSUInteger)i].voiceID isEqualToString:voice.voiceID]) {
            [favorites removeObjectAtIndex:(NSUInteger)i];
            removed = YES;
        }
    }
    if (!removed) [favorites insertObject:voice atIndex:0];
    NSMutableArray<NSDictionary *> *stored = [NSMutableArray array];
    for (CilpFishVoice *favorite in favorites) {
        [stored addObject:[self dictionaryFromVoice:favorite]];
    }
    [[NSUserDefaults standardUserDefaults] setObject:stored
                                              forKey:kCilpFavoriteVoicesKey];
    [CilpToast showMessage:removed ? @"已取消收藏" : @"已收藏到我的音色"];
}

/// 我的音色 = 收藏（本地）+ 自己克隆的音色（本地缓存），搜索在本地过滤。
- (void)showMyVoicesFromCache {
    [self.voices removeAllObjects];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (CilpFishVoice *favorite in [self favoriteVoices]) {
        [self.voices addObject:favorite];
        [seen addObject:favorite.voiceID ?: @""];
    }
    NSArray *cached = [[NSUserDefaults standardUserDefaults]
        arrayForKey:kCilpMyVoicesCacheKey];
    for (NSDictionary *dict in cached ?: @[]) {
        if (![dict isKindOfClass:[NSDictionary class]]) continue;
        CilpFishVoice *voice = [self voiceFromDictionary:dict];
        if ([seen containsObject:voice.voiceID ?: @""]) continue;
        [self.voices addObject:voice];
        [seen addObject:voice.voiceID ?: @""];
    }
    NSString *keyword = [self.searchBar.text
        stringByTrimmingCharactersInSet:
            [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (keyword.length > 0) {
        NSMutableArray<CilpFishVoice *> *filtered = [NSMutableArray array];
        for (CilpFishVoice *voice in self.voices) {
            if ([voice.title containsString:keyword] ||
                [voice.authorName containsString:keyword]) {
                [filtered addObject:voice];
            }
        }
        self.voices = filtered;
    }
    self.hasMore = NO;
    [self.tableView reloadData];
    [self.tableView.refreshControl endRefreshing];
}

- (void)pullToRefresh {
    // 下拉才强制从云端更新我的音色缓存。
    self.forceRefreshMyVoices = YES;
    [self reloadVoices];
}

- (void)reloadVoices {
    self.pageNumber = 1;
    BOOL selfOnly = self.segmentedControl.selectedSegmentIndex == 0;
    BOOL hasCache = [[NSUserDefaults standardUserDefaults]
        objectForKey:kCilpMyVoicesCacheKey] != nil;
    if (selfOnly && hasCache && !self.forceRefreshMyVoices) {
        // 我的音色默认读本地缓存，不拉云端。
        [self showMyVoicesFromCache];
        return;
    }
    [self.voices removeAllObjects];
    [self loadVoices];
}

- (void)loadVoices {
    if (self.loading) return;
    self.loading = YES;
    [self.spinner startAnimating];
    BOOL selfOnly = self.segmentedControl.selectedSegmentIndex == 0;
    __weak CilpVoiceListViewController *weakSelf = self;
    [[CilpFishClient sharedClient]
        fetchVoicesWithSearchText:selfOnly ? @"" : self.searchBar.text
                         selfOnly:selfOnly
                       pageNumber:self.pageNumber
                       completion:^(NSArray<CilpFishVoice *> *voices,
                                    BOOL hasMore, NSError *error) {
        CilpVoiceListViewController *strongSelf = weakSelf;
        strongSelf.loading = NO;
        [strongSelf.spinner stopAnimating];
        [strongSelf.tableView.refreshControl endRefreshing];
        if (error) {
            [CilpToast showMessage:error.localizedDescription];
            if (selfOnly) [strongSelf showMyVoicesFromCache];
            else [strongSelf.tableView reloadData];
            return;
        }
        if (selfOnly) {
            // 自己克隆的音色写入本地缓存，之后默认读缓存。
            NSMutableArray<NSDictionary *> *stored = [NSMutableArray array];
            if (strongSelf.pageNumber > 1) {
                NSArray *old = [[NSUserDefaults standardUserDefaults]
                    arrayForKey:kCilpMyVoicesCacheKey];
                [stored addObjectsFromArray:old ?: @[]];
            }
            for (CilpFishVoice *voice in voices ?: @[]) {
                [stored addObject:[strongSelf dictionaryFromVoice:voice]];
            }
            [[NSUserDefaults standardUserDefaults] setObject:stored
                                                      forKey:kCilpMyVoicesCacheKey];
            strongSelf.forceRefreshMyVoices = NO;
            [strongSelf showMyVoicesFromCache];
            if (strongSelf.voices.count == 0) {
                [CilpToast showMessage:@"还没有音色，可在公开音色里左滑收藏，或上传音频克隆"];
            }
            return;
        }
        [strongSelf.voices addObjectsFromArray:voices ?: @[]];
        strongSelf.hasMore = hasMore;
        [strongSelf.tableView reloadData];
        if (strongSelf.voices.count == 0) {
            [CilpToast showMessage:@"没搜到音色，换个关键词试试"];
        }
    }];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.voices.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"CilpVoiceCell"
                                                            forIndexPath:indexPath];
    CilpFishVoice *voice = self.voices[(NSUInteger)indexPath.row];
    BOOL dark = [CilpConfig sharedConfig].darkTheme;
    cell.backgroundColor = [CilpTheme surfaceForDarkTheme:dark];
    cell.contentView.backgroundColor = [CilpTheme surfaceForDarkTheme:dark];

    UIListContentConfiguration *content = [cell defaultContentConfiguration];
    content.text = voice.title.length ? voice.title : @"未命名音色";
    content.textProperties.color = [CilpTheme primaryTextForDarkTheme:dark];
    NSMutableArray<NSString *> *details = [NSMutableArray array];
    if ([self isFavoriteVoice:voice]) [details addObject:@"★ 已收藏"];
    if (voice.authorName.length) [details addObject:voice.authorName];
    if (voice.taskCount > 0) {
        [details addObject:[NSString stringWithFormat:@"使用 %ld 次", (long)voice.taskCount]];
    }
    if (voice.voiceDescription.length) [details addObject:voice.voiceDescription];
    content.secondaryText = [details componentsJoinedByString:@" · "];
    content.secondaryTextProperties.color = [CilpTheme secondaryTextForDarkTheme:dark];
    content.secondaryTextProperties.numberOfLines = 2;
    cell.contentConfiguration = content;

    BOOL selected = [voice.voiceID isEqualToString:[CilpConfig sharedConfig].fishVoiceID];
    cell.accessoryType = selected ? UITableViewCellAccessoryCheckmark
                                  : UITableViewCellAccessoryNone;
    if (voice.sampleAudioURLString.length > 0) {
        UIButton *playButton = [UIButton buttonWithType:UIButtonTypeSystem];
        [playButton setImage:[UIImage systemImageNamed:@"play.circle"]
                    forState:UIControlStateNormal];
        playButton.tag = indexPath.row;
        [playButton addTarget:self
                       action:@selector(playSample:)
             forControlEvents:UIControlEventTouchUpInside];
        [playButton sizeToFit];
        cell.accessoryView = playButton;
    } else {
        cell.accessoryView = nil;
    }
    return cell;
}

- (void)playSample:(UIButton *)button {
    if (button.tag < 0 || button.tag >= (NSInteger)self.voices.count) return;
    CilpFishVoice *voice = self.voices[(NSUInteger)button.tag];
    NSURL *url = [NSURL URLWithString:voice.sampleAudioURLString ?: @""];
    if (!url) return;
    self.samplePlayer = [AVPlayer playerWithURL:url];
    [self.samplePlayer play];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    CilpFishVoice *voice = self.voices[(NSUInteger)indexPath.row];
    [[CilpConfig sharedConfig] saveFishVoiceID:voice.voiceID voiceName:voice.title];
    [CilpToast showMessage:[NSString stringWithFormat:@"已选择音色：%@", voice.title]];
    if (self.navigationController.viewControllers.count > 1) {
        [self.navigationController popViewControllerAnimated:YES];
    } else {
        [self dismissViewControllerAnimated:YES completion:nil];
    }
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView
    trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.row >= (NSInteger)self.voices.count) return nil;
    CilpFishVoice *voice = self.voices[(NSUInteger)indexPath.row];
    BOOL favorite = [self isFavoriteVoice:voice];
    BOOL selfOnly = self.segmentedControl.selectedSegmentIndex == 0;
    if (selfOnly && !favorite) return nil;
    __weak CilpVoiceListViewController *weakSelf = self;
    UIContextualAction *action = [UIContextualAction
        contextualActionWithStyle:UIContextualActionStyleNormal
                            title:favorite ? @"取消收藏" : @"收藏"
                          handler:^(UIContextualAction *act, UIView *sourceView,
                                    void (^completionHandler)(BOOL)) {
        [weakSelf toggleFavoriteVoice:voice];
        if (selfOnly) [weakSelf showMyVoicesFromCache];
        else [weakSelf.tableView reloadData];
        completionHandler(YES);
    }];
    action.backgroundColor = [UIColor systemOrangeColor];
    action.image = [UIImage systemImageNamed:favorite ? @"star.slash" : @"star.fill"];
    return [UISwipeActionsConfiguration configurationWithActions:@[action]];
}

- (void)tableView:(UITableView *)tableView
    willDisplayCell:(UITableViewCell *)cell
    forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (self.hasMore && !self.loading &&
        indexPath.row >= (NSInteger)self.voices.count - 5) {
        self.pageNumber += 1;
        [self loadVoices];
    }
}

@end

#pragma mark - 语音合成菜单页

@interface CilpVoiceViewController () <UIDocumentPickerDelegate>
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIStackView *contentStack;
@property (nonatomic, strong) UISwitch *enabledSwitch;
@property (nonatomic, strong) UISwitch *autoRecordSwitch;
@property (nonatomic, strong) UITextField *apiKeyField;
@property (nonatomic, strong) UITextField *baseURLField;
@property (nonatomic, strong) UITextField *modelField;
@property (nonatomic, strong) UITextField *prefixField;
@property (nonatomic, strong) UILabel *currentVoiceLabel;
@property (nonatomic, strong, nullable) AVPlayer *testPlayer;
@property (nonatomic, assign) BOOL busy;
@property (nonatomic, strong) UIButton *saveButton;
@property (nonatomic, strong) UIButton *cloneButton;
@property (nonatomic, strong) UIButton *testButton;
@property (nonatomic, strong) UILabel *hintLabel;
@property (nonatomic, strong) UILabel *voiceTitleLabel;
@property (nonatomic, strong) UIImageView *chevronView;
@end

@implementation CilpVoiceViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"语音合成";
    [self buildInterface];
    [self loadConfiguration];
    [self applyTheme];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.navigationController.navigationBarHidden = NO;
    [self loadConfiguration];
    [self applyTheme];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    // 返回上一级前自动保存，开关和填写内容不用再点保存。
    if (self.enabledSwitch) [self saveConfigurationSilently];
}

- (void)switchChanged {
    [self saveConfigurationSilently];
}

- (UIView *)cardWithRows:(NSArray<UIView *> *)rows {
    UIView *card = [[UIView alloc] init];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.layer.cornerRadius = 12.0;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.clipsToBounds = YES;
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:rows];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 0;
    [card addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:card.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
    ]];
    return card;
}

- (UIView *)switchRowWithTitle:(NSString *)title toggle:(UISwitch *)toggle {
    UIView *row = [[UIView alloc] init];
    row.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *label = CilpVoiceLabel(title, 15, UIFontWeightRegular);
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

- (UIView *)fieldGroupWithTitle:(NSString *)title field:(UITextField *)field {
    UIView *group = [[UIView alloc] init];
    group.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *label = CilpVoiceLabel(title, 13, UIFontWeightMedium);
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

- (UIButton *)actionButtonWithTitle:(NSString *)title
                               icon:(NSString *)icon
                             action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    [button setTitle:title forState:UIControlStateNormal];
    [button setImage:[UIImage systemImageNamed:icon] forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    button.layer.cornerRadius = 12.0;
    button.layer.cornerCurve = kCACornerCurveContinuous;
    [button.heightAnchor constraintEqualToConstant:50].active = YES;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)buildInterface {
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

    self.enabledSwitch = [[UISwitch alloc] init];
    self.autoRecordSwitch = [[UISwitch alloc] init];
    [self.enabledSwitch addTarget:self
                           action:@selector(switchChanged)
                 forControlEvents:UIControlEventValueChanged];
    [self.autoRecordSwitch addTarget:self
                              action:@selector(switchChanged)
                    forControlEvents:UIControlEventValueChanged];
    // 当前音色行
    UIView *voiceRow = [[UIView alloc] init];
    voiceRow.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *voiceTitle = CilpVoiceLabel(@"当前音色", 15, UIFontWeightRegular);
    self.currentVoiceLabel = CilpVoiceLabel(@"未选择", 15, UIFontWeightRegular);
    self.currentVoiceLabel.textAlignment = NSTextAlignmentRight;
    UIImageView *chevron = [[UIImageView alloc]
        initWithImage:[UIImage systemImageNamed:@"chevron.right"]];
    chevron.translatesAutoresizingMaskIntoConstraints = NO;
    [voiceRow addSubview:voiceTitle];
    [voiceRow addSubview:self.currentVoiceLabel];
    [voiceRow addSubview:chevron];
    [NSLayoutConstraint activateConstraints:@[
        [voiceRow.heightAnchor constraintGreaterThanOrEqualToConstant:52],
        [voiceTitle.leadingAnchor constraintEqualToAnchor:voiceRow.leadingAnchor constant:16],
        [voiceTitle.centerYAnchor constraintEqualToAnchor:voiceRow.centerYAnchor],
        [self.currentVoiceLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:voiceTitle.trailingAnchor constant:12],
        [self.currentVoiceLabel.trailingAnchor constraintEqualToAnchor:chevron.leadingAnchor constant:-6],
        [self.currentVoiceLabel.centerYAnchor constraintEqualToAnchor:voiceRow.centerYAnchor],
        [chevron.trailingAnchor constraintEqualToAnchor:voiceRow.trailingAnchor constant:-16],
        [chevron.centerYAnchor constraintEqualToAnchor:voiceRow.centerYAnchor],
        [chevron.widthAnchor constraintEqualToConstant:12],
    ]];
    UITapGestureRecognizer *voiceTap =
        [[UITapGestureRecognizer alloc] initWithTarget:self
                                                action:@selector(openVoiceList)];
    [voiceRow addGestureRecognizer:voiceTap];

    UIView *switchCard = [self cardWithRows:@[
        [self switchRowWithTitle:@"启用语音合成" toggle:self.enabledSwitch],
        [self switchRowWithTitle:@"合成后自动发送" toggle:self.autoRecordSwitch],
        voiceRow,
    ]];
    [self.contentStack addArrangedSubview:switchCard];

    self.apiKeyField = CilpVoiceField(@"fish.audio API Key", NO);
    self.baseURLField = CilpVoiceField(@"https://api.fish.audio", NO);
    self.baseURLField.keyboardType = UIKeyboardTypeURL;
    self.modelField = CilpVoiceField(@"s2.1-pro-free", NO);
    self.prefixField = CilpVoiceField(@"^/", NO);
    UIView *configCard = [self cardWithRows:@[
        [self fieldGroupWithTitle:@"API Key" field:self.apiKeyField],
        [self fieldGroupWithTitle:@"反代地址" field:self.baseURLField],
        [self fieldGroupWithTitle:@"模型" field:self.modelField],
        [self fieldGroupWithTitle:@"输入框前缀正则" field:self.prefixField],
    ]];
    [self.contentStack addArrangedSubview:configCard];

    UILabel *hint = CilpVoiceLabel(
        @"评论输入框以匹配前缀正则的文本开头时（如 /你好），点发送会自动合成语音并发送；"
         "前缀会被去掉，只合成后面的文字。模型默认 s2.1-pro-free，可改成其它 fish.audio 模型；"
         "反代地址填你自己的转发地址，留空用官方 https://api.fish.audio。",
        13, UIFontWeightRegular);
    [self.contentStack addArrangedSubview:hint];

    UIButton *registerButton = [self actionButtonWithTitle:@"去注册 Fish 申请 API Key"
                                                      icon:@"person.crop.circle.badge.plus"
                                                    action:@selector(openFishRegistration)];
    [self.contentStack addArrangedSubview:registerButton];

    UIButton *cloneButton = [self actionButtonWithTitle:@"上传音频克隆音色"
                                                   icon:@"waveform.badge.plus"
                                                 action:@selector(startCloneUpload)];
    [self.contentStack addArrangedSubview:cloneButton];

    UIButton *testButton = [self actionButtonWithTitle:@"测试合成"
                                                  icon:@"play.circle"
                                                action:@selector(startTestSynthesis)];
    [self.contentStack addArrangedSubview:testButton];

    UIButton *diagnosticButton = [self actionButtonWithTitle:@"复制诊断信息"
                                                          icon:@"stethoscope"
                                                        action:@selector(copyDiagnostic)];
    [self.contentStack addArrangedSubview:diagnosticButton];

    UIButton *saveButton = [self actionButtonWithTitle:@"保存"
                                                  icon:@"checkmark.circle.fill"
                                                action:@selector(saveConfiguration)];
    [self.contentStack addArrangedSubview:saveButton];
    self.saveButton = saveButton;
    self.cloneButton = cloneButton;
    self.testButton = testButton;
    self.hintLabel = hint;
    self.voiceTitleLabel = voiceTitle;
    self.chevronView = chevron;
    for (UITextField *textField in @[self.apiKeyField, self.baseURLField,
                                     self.modelField, self.prefixField]) {
        [textField addTarget:self
                      action:@selector(switchChanged)
            forControlEvents:UIControlEventEditingDidEnd];
    }
}

- (void)loadConfiguration {
    CilpConfig *config = [CilpConfig sharedConfig];
    self.enabledSwitch.on = config.voiceEnabled;
    self.autoRecordSwitch.on = config.voiceAutoRecord;
    self.apiKeyField.text = config.fishAPIKey;
    self.baseURLField.text = config.fishBaseURLString;
    self.modelField.text = config.fishModel;
    self.prefixField.text = config.voicePrefixPattern;
    [self refreshCurrentVoice];
}

- (void)refreshCurrentVoice {
    CilpConfig *config = [CilpConfig sharedConfig];
    self.currentVoiceLabel.text = config.fishVoiceName.length
        ? config.fishVoiceName
        : (config.fishVoiceID.length ? config.fishVoiceID : @"未选择");
}

- (void)applyTheme {
    BOOL dark = [CilpConfig sharedConfig].darkTheme;
    [CilpTheme applyToViewController:self darkTheme:dark];
    UIColor *surface = [CilpTheme surfaceForDarkTheme:dark];
    UIColor *field = [CilpTheme fieldBackgroundForDarkTheme:dark];
    UIColor *primary = [CilpTheme primaryTextForDarkTheme:dark];
    UIColor *secondary = [CilpTheme secondaryTextForDarkTheme:dark];
    for (UIView *card in self.contentStack.arrangedSubviews) {
        if ([card isKindOfClass:[UIButton class]]) {
            card.backgroundColor = surface;
            [(UIButton *)card setTitleColor:primary forState:UIControlStateNormal];
            [(UIButton *)card setTintColor:[CilpTheme accentForDarkTheme:dark]];
        } else if (card == self.hintLabel) {
            self.hintLabel.textColor = secondary;
        } else {
            card.backgroundColor = surface;
        }
    }
    for (UITextField *textField in @[self.apiKeyField, self.baseURLField,
                                     self.modelField, self.prefixField]) {
        textField.backgroundColor = field;
        textField.textColor = primary;
    }
    self.voiceTitleLabel.textColor = primary;
    self.currentVoiceLabel.textColor = secondary;
    self.chevronView.tintColor = secondary;
    // 卡片内标签统一主文字色
    [self paintLabelsInView:self.contentStack color:primary except:self.hintLabel];
}

- (void)paintLabelsInView:(UIView *)view color:(UIColor *)color except:(UILabel *)except {
    if ([view isKindOfClass:[UILabel class]] && view != except &&
        view != self.currentVoiceLabel) {
        ((UILabel *)view).textColor = color;
    }
    for (UIView *subview in view.subviews) {
        [self paintLabelsInView:subview color:color except:except];
    }
}

#pragma mark - 操作

- (void)saveConfiguration {
    NSString *pattern = self.prefixField.text.length ? self.prefixField.text : @"^/";
    NSError *error = nil;
    [NSRegularExpression regularExpressionWithPattern:pattern options:0 error:&error];
    if (error) {
        [CilpToast showMessage:@"前缀正则无效，请检查后再保存"];
        return;
    }
    [[CilpConfig sharedConfig] saveVoiceEnabled:self.enabledSwitch.isOn
                                     fishAPIKey:self.apiKeyField.text
                              fishBaseURLString:self.baseURLField.text
                                      fishModel:self.modelField.text
                             voicePrefixPattern:pattern
                                voiceAutoRecord:self.autoRecordSwitch.isOn];
    [self.view endEditing:YES];
    [CilpToast showMessage:@"语音合成设置已保存"];
}

- (void)copyDiagnostic {
    [UIPasteboard generalPasteboard].string =
        [[CilpVoiceReplacer shared] diagnosticText];
    [CilpToast showMessage:@"诊断信息已复制"];
}

+ (void)presentVoicePickerFromViewController:(UIViewController *)presenter {
    if (!presenter) return;
    if ([CilpConfig sharedConfig].fishAPIKey.length == 0) {
        [CilpToast showMessage:@"请先在语音合成里填写 fish.audio API Key"];
        return;
    }
    CilpVoiceListViewController *list = [[CilpVoiceListViewController alloc] init];
    UINavigationController *navigation =
        [[UINavigationController alloc] initWithRootViewController:list];
    navigation.modalPresentationStyle = UIModalPresentationPageSheet;
    if (@available(iOS 15.0, *)) {
        UISheetPresentationController *sheet = navigation.sheetPresentationController;
        if (sheet) {
            sheet.detents = @[
                [UISheetPresentationControllerDetent mediumDetent],
                [UISheetPresentationControllerDetent largeDetent],
            ];
            sheet.prefersGrabberVisible = YES;
        }
    }
    navigation.overrideUserInterfaceStyle =
        [CilpConfig sharedConfig].darkTheme ? UIUserInterfaceStyleDark
                                           : UIUserInterfaceStyleLight;
    list.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"关闭"
                                         style:UIBarButtonItemStylePlain
                                        target:list
                                        action:@selector(closeVoicePicker)];
    [presenter presentViewController:navigation animated:YES completion:nil];
}

- (void)openVoiceList {
    [self saveConfigurationSilently];
    CilpVoiceListViewController *list = [[CilpVoiceListViewController alloc] init];
    [self.navigationController pushViewController:list animated:YES];
}

/// 进音色列表/克隆前先把当前填写存下来，免得 API Key 还没保存就请求失败。
- (void)saveConfigurationSilently {
    [[CilpConfig sharedConfig] saveVoiceEnabled:self.enabledSwitch.isOn
                                     fishAPIKey:self.apiKeyField.text
                              fishBaseURLString:self.baseURLField.text
                                      fishModel:self.modelField.text
                             voicePrefixPattern:self.prefixField.text
                                voiceAutoRecord:self.autoRecordSwitch.isOn];
}

- (void)openFishRegistration {
    UIAlertController *alert = [UIAlertController
        alertControllerWithTitle:@"提示"
                         message:@"fish.audio 需要自备代理才能访问，请先开好代理再打开注册页。注册后到 API Keys 页面创建 Key，填回这里即可。"
                  preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消"
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"打开注册页"
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        NSURL *url = [NSURL URLWithString:@"https://fish.audio/auth/signup"];
        [[UIApplication sharedApplication] openURL:url options:@{}
                                 completionHandler:nil];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)startCloneUpload {
    [self saveConfigurationSilently];
    if ([CilpConfig sharedConfig].fishAPIKey.length == 0) {
        [CilpToast showMessage:@"请先填写 fish.audio API Key"];
        return;
    }
    UIDocumentPickerViewController *picker;
    if (@available(iOS 14.0, *)) {
        picker = [[UIDocumentPickerViewController alloc]
            initForOpeningContentTypes:@[UTTypeAudio] asCopy:YES];
    } else {
        picker = [[UIDocumentPickerViewController alloc]
            initWithDocumentTypes:@[@"public.audio"]
                           inMode:UIDocumentPickerModeImport];
    }
    picker.delegate = self;
    picker.allowsMultipleSelection = NO;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller
    didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *audioURL = urls.firstObject;
    if (!audioURL) return;
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:@"克隆音色"
                                            message:@"给音色起个名字；音频对应的文字可填可不填，不填服务器会自动识别。建议用 10–30 秒干净人声。"
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"音色名称";
        field.text = audioURL.lastPathComponent.stringByDeletingPathExtension;
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"音频对应的文字（可选）";
    }];
    __weak CilpVoiceViewController *weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"取消"
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"开始克隆"
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        NSString *title = alert.textFields.firstObject.text;
        NSString *text = alert.textFields.lastObject.text;
        [weakSelf cloneVoiceWithTitle:title audioURL:audioURL text:text];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)cloneVoiceWithTitle:(NSString *)title audioURL:(NSURL *)audioURL text:(NSString *)text {
    if (self.busy) return;
    self.busy = YES;
    [CilpToast showMessage:@"正在上传音频克隆音色…"];
    __weak CilpVoiceViewController *weakSelf = self;
    [[CilpFishClient sharedClient] createVoiceWithTitle:title
                                               audioURL:audioURL
                                                   text:text
                                             completion:^(CilpFishVoice *voice,
                                                          NSError *error) {
        CilpVoiceViewController *strongSelf = weakSelf;
        strongSelf.busy = NO;
        if (error || !voice) {
            [CilpToast showMessage:error.localizedDescription ?: @"克隆失败"];
            return;
        }
        [[CilpConfig sharedConfig] saveFishVoiceID:voice.voiceID voiceName:voice.title];
        [strongSelf refreshCurrentVoice];
        [CilpToast showMessage:[NSString stringWithFormat:@"音色克隆成功：%@", voice.title]];
    }];
}

- (void)startTestSynthesis {
    [self saveConfigurationSilently];
    if ([CilpConfig sharedConfig].fishAPIKey.length == 0) {
        [CilpToast showMessage:@"请先填写 fish.audio API Key"];
        return;
    }
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:@"测试合成"
                                            message:@"输入要合成的文字，合成后会播放试听，并设为待命语音（录一小段即可发送）。"
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"要合成的文字";
    }];
    __weak CilpVoiceViewController *weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"取消"
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"合成"
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        [weakSelf testSynthesizeText:alert.textFields.firstObject.text];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)testSynthesizeText:(NSString *)text {
    if (self.busy) return;
    self.busy = YES;
    [CilpToast showMessage:@"正在合成语音…"];
    __weak CilpVoiceViewController *weakSelf = self;
    [[CilpFishClient sharedClient] synthesizeText:text
                                       completion:^(NSString *audioPath,
                                                    NSTimeInterval duration,
                                                    NSError *error) {
        CilpVoiceViewController *strongSelf = weakSelf;
        strongSelf.busy = NO;
        if (error || audioPath.length == 0) {
            [CilpToast showMessage:error.localizedDescription ?: @"合成失败"];
            return;
        }
        [[CilpVoiceReplacer shared] armReplacementAudioAtPath:audioPath];
        strongSelf.testPlayer = [AVPlayer playerWithURL:[NSURL fileURLWithPath:audioPath]];
        [strongSelf.testPlayer play];
        [CilpToast showMessage:@"合成成功，正在试听；回评论区录一小段即可发送"];
    }];
}

@end
