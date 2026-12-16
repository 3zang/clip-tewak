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

static BOOL CilpActivateKeyboardInViewController(UIViewController *controller) {
    if (!controller || !controller.isViewLoaded) return NO;

    UITextView *textView = (UITextView *)CilpFindEditableView(controller.view, [UITextView class], 0);
    if (textView && textView.editable) {
        return [textView becomeFirstResponder];
    }

    UITextField *textField = (UITextField *)CilpFindEditableView(controller.view, [UITextField class], 0);
    if (textField && textField.enabled) {
        return [textField becomeFirstResponder];
    }
    return NO;
}

@implementation CilpManagerViewController

- (void)viewDidLoad {
    [super viewDidLoad];

    self.items = @[];
    [self buildInterface];
    [self configureNavigationItems];
    [self registerNotifications];
    [self applyTheme];
    [self reloadListClearingItems:YES];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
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
    [self.tableView registerClass:[UITableViewCell class]
           forCellReuseIdentifier:kCilpClipboardCellIdentifier];
    [self.view addSubview:self.tableView];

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

    UIImage *importImage = [[UIImage systemImageNamed:@"tray.and.arrow.up"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    UIBarButtonItem *importButton = [[UIBarButtonItem alloc] initWithImage:importImage
                                                                     style:UIBarButtonItemStylePlain
                                                                    target:self
                                                                    action:@selector(handleImportButton)];
    importButton.accessibilityLabel = @"导入剪贴板";
    importButton.accessibilityIdentifier = @"CilpImportButton";

    self.navigationItem.leftBarButtonItems = @[settingsButton, importButton];

    UIImage *closeImage = [[UIImage systemImageNamed:@"xmark"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    UIBarButtonItem *closeButton = [[UIBarButtonItem alloc] initWithImage:closeImage
                                                                    style:UIBarButtonItemStylePlain
                                                                   target:self
                                                                   action:@selector(closePanel)];
    closeButton.accessibilityLabel = @"关闭";
    closeButton.accessibilityIdentifier = @"CilpCloseButton";
    self.navigationItem.rightBarButtonItem = closeButton;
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
    [self reloadListClearingItems:NO];
}

- (void)reloadListClearingItems:(BOOL)clearItems {
    NSUInteger requestSequence = ++self.listRequestSequence;
    CilpConfig *config = [CilpConfig sharedConfig];

    self.navigationItem.title = config.cloudEnabled ? @"云端剪切板" : @"本地剪切板";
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
    [[CilpAPIClient sharedClient] fetchListWithCompletion:^(NSArray<NSString *> *items, NSError *error) {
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
    self.navigationItem.title = [self isCloudMode] ? @"云端剪切板" : @"本地剪切板";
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
    [self reloadListClearingItems:NO];
}

- (void)handleSettingsButton {
    CilpSettingsViewController *settings = [[CilpSettingsViewController alloc] init];
    if (self.navigationController) {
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
            [strongSelf reloadListClearingItems:NO];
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
    [self reloadListClearingItems:YES];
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
        [self reloadListClearingItems:NO];
    }
}

#pragma mark - 主题

- (void)applyTheme {
    BOOL darkTheme = [CilpConfig sharedConfig].darkTheme;

    [CilpTheme applyToViewController:self darkTheme:darkTheme];
    self.tableView.backgroundColor = [CilpTheme backgroundForDarkTheme:darkTheme];
    self.tableView.separatorColor = [CilpTheme separatorForDarkTheme:darkTheme];
    self.tableView.indicatorStyle = darkTheme ? UIScrollViewIndicatorStyleWhite : UIScrollViewIndicatorStyleBlack;
    self.refreshControl.tintColor = [CilpTheme secondaryTextForDarkTheme:darkTheme];
    self.stateLabel.textColor = [CilpTheme secondaryTextForDarkTheme:darkTheme];
    self.stateSpinner.color = [CilpTheme accentForDarkTheme:darkTheme];
    [self.tableView reloadData];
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
    cell.backgroundColor = [CilpTheme surfaceForDarkTheme:darkTheme];
    cell.contentView.backgroundColor = [CilpTheme surfaceForDarkTheme:darkTheme];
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
    [CilpToast showMessage:@"已复制到剪贴板"];

    CilpConfig *config = [CilpConfig sharedConfig];
    BOOL shouldShowKeyboard = config.showKeyboardAfterCopy;
    BOOL shouldClose = config.autoCloseAfterCopy || shouldShowKeyboard;

    if (shouldClose) {
        UIViewController *presenter =
            self.navigationController.presentingViewController ?: self.presentingViewController;

        [self closePanelWithCompletion:^{
            if (!shouldShowKeyboard) return;

            dispatch_after(
                dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)),
                dispatch_get_main_queue(), ^{
                    CilpActivateKeyboardInViewController(presenter);
                });
        }];
    }
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView
    trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)tableView;
    if ([self isCloudMode]) return nil;

    __weak CilpManagerViewController *weakSelf = self;
    UIContextualAction *deleteAction = [UIContextualAction
        contextualActionWithStyle:UIContextualActionStyleDestructive
                            title:@"删除"
                          handler:^(UIContextualAction *action, UIView *sourceView, void (^completionHandler)(BOOL)) {
        (void)action;
        (void)sourceView;
        CilpManagerViewController *strongSelf = weakSelf;
        BOOL removed = NO;
        if (strongSelf && indexPath.row < (NSInteger)strongSelf.items.count) {
            removed = [[CilpLocalStore sharedStore] removeTextAtIndex:(NSUInteger)indexPath.row];
            if (removed) {
                [CilpToast showMessage:@"已删除"];
            }
        }
        completionHandler(removed);
    }];
    deleteAction.backgroundColor = [CilpTheme destructiveColor];
    deleteAction.image = [[UIImage systemImageNamed:@"trash"]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];

    return [UISwipeActionsConfiguration configurationWithActions:@[deleteAction]];
}

@end
