#import "CilpConfig.h"

NSString * const CilpErrorDomain = @"com.oaife.cilptweak";
NSNotificationName const CilpConfigDidChangeNotification = @"com.oaife.cilptweak.configDidChange";

static NSString * const kCilpCloudEnabledKey = @"com.oaife.cilptweak.cloudEnabled";
static NSString * const kCilpServerURLKey = @"com.oaife.cilptweak.serverURL";
static NSString * const kCilpHeaderNameKey = @"com.oaife.cilptweak.headerName";
static NSString * const kCilpHeaderValueKey = @"com.oaife.cilptweak.headerValue";
static NSString * const kCilpAutoPasteAfterCopyKey = @"com.oaife.cilptweak.autoPasteAfterCopy";
static NSString * const kCilpCursorToStartAfterPasteKey = @"com.oaife.cilptweak.cursorToStartAfterPaste";
static NSString * const kCilpAutoSendAfterPasteKey = @"com.oaife.cilptweak.autoSendAfterPaste";
static NSString * const kCilpAutoSendDelayKey = @"com.oaife.cilptweak.autoSendDelay";
static NSString * const kCilpDarkThemeKey = @"com.oaife.cilptweak.darkTheme";
static NSString * const kCilpBlurRadiusKey = @"com.oaife.cilptweak.blurRadius";
static NSString * const kCilpPanelTransparencyKey = @"com.oaife.cilptweak.panelTransparency";
static NSString * const kCilpTriggerIconNameKey = @"com.oaife.cilptweak.triggerIconName";
static NSString * const kCilpHideActionButtonsKey = @"com.oaife.cilptweak.hideActionButtons";
static NSString * const kCilpListTopSpacingKey = @"com.oaife.cilptweak.listTopSpacing";
static NSString * const kCilpHideListTitleKey = @"com.oaife.cilptweak.hideListTitle";
static NSString * const kCilpHeaderButtonSpacingKey = @"com.oaife.cilptweak.headerButtonSpacing";
static NSString * const kCilpReplaceExpandButtonKey = @"com.oaife.cilptweak.replaceExpandButton";
static NSString * const kCilpVoiceEnabledKey = @"com.oaife.cilptweak.voiceEnabled";
static NSString * const kCilpFishAPIKeyKey = @"com.oaife.cilptweak.fishAPIKey";
static NSString * const kCilpFishBaseURLKey = @"com.oaife.cilptweak.fishBaseURL";
static NSString * const kCilpFishModelKey = @"com.oaife.cilptweak.fishModel";
static NSString * const kCilpFishVoiceIDKey = @"com.oaife.cilptweak.fishVoiceID";
static NSString * const kCilpFishVoiceNameKey = @"com.oaife.cilptweak.fishVoiceName";
static NSString * const kCilpVoicePrefixPatternKey = @"com.oaife.cilptweak.voicePrefixPattern";
static NSString * const kCilpVoiceAutoRecordKey = @"com.oaife.cilptweak.voiceAutoRecord";

static NSString *CilpTrimmedString(NSString * _Nullable value) {
    if (![value isKindOfClass:[NSString class]]) return @"";
    return [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

static NSError *CilpConfigError(NSInteger code, NSString *message) {
    return [NSError errorWithDomain:CilpErrorDomain
                               code:code
                           userInfo:@{NSLocalizedDescriptionKey: message ?: @"配置无效"}];
}

@implementation CilpConfig

+ (instancetype)sharedConfig {
    static CilpConfig *sharedConfig;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sharedConfig = [[self alloc] init];
    });
    return sharedConfig;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [[NSUserDefaults standardUserDefaults] registerDefaults:@{
            kCilpCloudEnabledKey: @NO,
            kCilpServerURLKey: @"",
            kCilpHeaderNameKey: @"",
            kCilpHeaderValueKey: @"",
            kCilpAutoPasteAfterCopyKey: @NO,
            kCilpCursorToStartAfterPasteKey: @NO,
            kCilpAutoSendAfterPasteKey: @NO,
            kCilpAutoSendDelayKey: @0.5,
            kCilpDarkThemeKey: @YES,
            kCilpBlurRadiusKey: @0.0,
            kCilpPanelTransparencyKey: @0.0,
            kCilpTriggerIconNameKey: @"",
            kCilpHideActionButtonsKey: @NO,
            kCilpListTopSpacingKey: @8.0,
            kCilpHideListTitleKey: @NO,
            kCilpHeaderButtonSpacingKey: @(-3.0),
            kCilpReplaceExpandButtonKey: @NO,
            kCilpVoiceEnabledKey: @NO,
            kCilpFishAPIKeyKey: @"",
            kCilpFishBaseURLKey: @"https://api.fish.audio",
            kCilpFishModelKey: @"s2.1-pro-free",
            kCilpFishVoiceIDKey: @"",
            kCilpFishVoiceNameKey: @"",
            kCilpVoicePrefixPatternKey: @"^/",
            kCilpVoiceAutoRecordKey: @YES,
        }];
    }
    return self;
}

- (BOOL)cloudEnabled {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kCilpCloudEnabledKey];
}

- (NSString *)serverURLString {
    NSString *stored = [[NSUserDefaults standardUserDefaults] stringForKey:kCilpServerURLKey];
    return [CilpConfig normalizedServerURLString:stored];
}

- (NSString *)headerName {
    NSString *stored = [[NSUserDefaults standardUserDefaults] stringForKey:kCilpHeaderNameKey];
    return CilpTrimmedString(stored);
}

- (NSString *)headerValue {
    NSString *stored = [[NSUserDefaults standardUserDefaults] stringForKey:kCilpHeaderValueKey];
    return CilpTrimmedString(stored);
}

- (BOOL)autoPasteAfterCopy {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kCilpAutoPasteAfterCopyKey];
}

- (BOOL)cursorToStartAfterPaste {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kCilpCursorToStartAfterPasteKey];
}

- (void)saveCursorToStartAfterPaste:(BOOL)cursorToStartAfterPaste {
    [[NSUserDefaults standardUserDefaults] setBool:cursorToStartAfterPaste
                                            forKey:kCilpCursorToStartAfterPasteKey];
    [[NSNotificationCenter defaultCenter] postNotificationName:CilpConfigDidChangeNotification object:self];
}

- (BOOL)autoSendAfterPaste {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kCilpAutoSendAfterPasteKey];
}

- (NSTimeInterval)autoSendDelay {
    NSTimeInterval value = [[NSUserDefaults standardUserDefaults] doubleForKey:kCilpAutoSendDelayKey];
    if (!isfinite(value)) return 0.5;
    if (value < 0.0) value = 0.0;
    if (value > 8.0) value = 8.0;
    return round(value * 2.0) / 2.0;
}

- (BOOL)darkTheme {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kCilpDarkThemeKey];
}

- (CGFloat)blurRadius {
    CGFloat value = [[NSUserDefaults standardUserDefaults] doubleForKey:kCilpBlurRadiusKey];
    if (!isfinite(value)) return 0.0;
    if (value < 0.0) value = 0.0;
    if (value > 30.0) value = 30.0;
    return round(value * 10.0) / 10.0;
}

- (CGFloat)panelTransparency {
    CGFloat value = [[NSUserDefaults standardUserDefaults] doubleForKey:kCilpPanelTransparencyKey];
    if (!isfinite(value)) return 0.0;
    if (value < 0.0) value = 0.0;
    if (value > 100.0) value = 100.0;
    return round(value);
}

- (NSString *)triggerIconName {
    return CilpTrimmedString([[NSUserDefaults standardUserDefaults] stringForKey:kCilpTriggerIconNameKey]);
}

- (BOOL)hideActionButtons {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kCilpHideActionButtonsKey];
}

- (CGFloat)listTopSpacing {
    CGFloat value = [[NSUserDefaults standardUserDefaults] doubleForKey:kCilpListTopSpacingKey];
    if (!isfinite(value)) return 8.0;
    if (value < -24.0) return -24.0;
    if (value > 40.0) return 40.0;
    return value;
}

- (BOOL)hideListTitle {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kCilpHideListTitleKey];
}

- (CGFloat)headerButtonSpacing {
    CGFloat value = [[NSUserDefaults standardUserDefaults] doubleForKey:kCilpHeaderButtonSpacingKey];
    if (!isfinite(value)) return -3.0;
    if (value < -24.0) return -24.0;
    if (value > 24.0) return 24.0;
    return value;
}

- (BOOL)replaceExpandButton {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kCilpReplaceExpandButtonKey];
}

- (BOOL)voiceEnabled {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kCilpVoiceEnabledKey];
}

- (NSString *)fishAPIKey {
    return CilpTrimmedString([[NSUserDefaults standardUserDefaults] stringForKey:kCilpFishAPIKeyKey]);
}

- (NSString *)fishBaseURLString {
    NSString *stored = CilpTrimmedString([[NSUserDefaults standardUserDefaults] stringForKey:kCilpFishBaseURLKey]);
    return stored.length > 0 ? [CilpConfig normalizedServerURLString:stored]
                             : @"https://api.fish.audio";
}

- (NSString *)fishModel {
    NSString *stored = CilpTrimmedString([[NSUserDefaults standardUserDefaults] stringForKey:kCilpFishModelKey]);
    return stored.length > 0 ? stored : @"s2.1-pro-free";
}

- (NSString *)fishVoiceID {
    return CilpTrimmedString([[NSUserDefaults standardUserDefaults] stringForKey:kCilpFishVoiceIDKey]);
}

- (NSString *)fishVoiceName {
    return CilpTrimmedString([[NSUserDefaults standardUserDefaults] stringForKey:kCilpFishVoiceNameKey]);
}

- (NSString *)voicePrefixPattern {
    NSString *stored = [[NSUserDefaults standardUserDefaults] stringForKey:kCilpVoicePrefixPatternKey];
    return stored.length > 0 ? stored : @"^/";
}

- (BOOL)voiceAutoRecord {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kCilpVoiceAutoRecordKey];
}

- (void)saveVoiceEnabled:(BOOL)voiceEnabled
              fishAPIKey:(NSString *)fishAPIKey
       fishBaseURLString:(NSString *)fishBaseURLString
               fishModel:(NSString *)fishModel
      voicePrefixPattern:(NSString *)voicePrefixPattern
         voiceAutoRecord:(BOOL)voiceAutoRecord {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setBool:voiceEnabled forKey:kCilpVoiceEnabledKey];
    [defaults setObject:CilpTrimmedString(fishAPIKey) forKey:kCilpFishAPIKeyKey];
    NSString *baseURL = CilpTrimmedString(fishBaseURLString);
    [defaults setObject:baseURL.length > 0
        ? [CilpConfig normalizedServerURLString:baseURL]
        : @"https://api.fish.audio" forKey:kCilpFishBaseURLKey];
    NSString *model = CilpTrimmedString(fishModel);
    [defaults setObject:model.length > 0 ? model : @"s2.1-pro-free"
                 forKey:kCilpFishModelKey];
    NSString *pattern = voicePrefixPattern.length > 0 ? voicePrefixPattern : @"^/";
    [defaults setObject:pattern forKey:kCilpVoicePrefixPatternKey];
    [defaults setBool:voiceAutoRecord forKey:kCilpVoiceAutoRecordKey];
    [[NSNotificationCenter defaultCenter] postNotificationName:CilpConfigDidChangeNotification object:self];
}

- (void)saveCloudEnabled:(BOOL)cloudEnabled
         serverURLString:(NSString *)serverURLString
              headerName:(NSString *)headerName
             headerValue:(NSString *)headerValue {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setBool:cloudEnabled forKey:kCilpCloudEnabledKey];
    [defaults setObject:[CilpConfig normalizedServerURLString:serverURLString]
                 forKey:kCilpServerURLKey];
    [defaults setObject:CilpTrimmedString(headerName) forKey:kCilpHeaderNameKey];
    [defaults setObject:CilpTrimmedString(headerValue) forKey:kCilpHeaderValueKey];
    [[NSNotificationCenter defaultCenter] postNotificationName:CilpConfigDidChangeNotification object:self];
}

- (void)saveLayoutTriggerIconName:(NSString *)triggerIconName
                   listTopSpacing:(CGFloat)listTopSpacing
              headerButtonSpacing:(CGFloat)headerButtonSpacing {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSString *iconName = CilpTrimmedString(triggerIconName);
    if (iconName.length > 0 && ![UIImage systemImageNamed:iconName]) iconName = @"";
    [defaults setObject:iconName forKey:kCilpTriggerIconNameKey];
    if (!isfinite(listTopSpacing)) listTopSpacing = 8.0;
    listTopSpacing = MAX(-24.0, MIN(40.0, listTopSpacing));
    [defaults setDouble:listTopSpacing forKey:kCilpListTopSpacingKey];
    if (!isfinite(headerButtonSpacing)) headerButtonSpacing = -3.0;
    headerButtonSpacing = MAX(-24.0, MIN(24.0, headerButtonSpacing));
    [defaults setDouble:headerButtonSpacing forKey:kCilpHeaderButtonSpacingKey];
    [[NSNotificationCenter defaultCenter] postNotificationName:CilpConfigDidChangeNotification object:self];
}

- (void)saveFishVoiceID:(NSString *)voiceID voiceName:(NSString *)voiceName {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setObject:CilpTrimmedString(voiceID) forKey:kCilpFishVoiceIDKey];
    [defaults setObject:CilpTrimmedString(voiceName) forKey:kCilpFishVoiceNameKey];
    [[NSNotificationCenter defaultCenter] postNotificationName:CilpConfigDidChangeNotification object:self];
}

+ (NSString *)normalizedServerURLString:(NSString *)input {
    NSString *trimmed = CilpTrimmedString(input);
    if (trimmed.length == 0) return @"";

    if ([trimmed rangeOfString:@"://"].location == NSNotFound) {
        trimmed = [@"https://" stringByAppendingString:trimmed];
    }

    NSRange schemeRange = [trimmed rangeOfString:@"://"];
    NSUInteger minimumLength = schemeRange.location == NSNotFound ? 0 : NSMaxRange(schemeRange);
    while (trimmed.length > minimumLength && [trimmed hasSuffix:@"/"]) {
        trimmed = [trimmed substringToIndex:trimmed.length - 1];
    }
    return trimmed;
}

+ (NSURL *)endpointURLForServerURLString:(NSString *)serverURLString
                                    path:(NSString *)path
                                   error:(NSError **)error {
    NSString *normalized = [self normalizedServerURLString:serverURLString];
    if (normalized.length == 0) {
        if (error) *error = CilpConfigError(CilpErrorInvalidConfiguration, @"服务器地址不能为空。");
        return nil;
    }

    NSURLComponents *components = [NSURLComponents componentsWithString:normalized];
    NSString *scheme = components.scheme.lowercaseString;
    BOOL validScheme = [scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"];
    if (!components || components.host.length == 0 || !validScheme) {
        if (error) *error = CilpConfigError(CilpErrorInvalidConfiguration,
                                            @"服务器地址无效，请填写 http:// 或 https:// 开头的地址。");
        return nil;
    }
    if (components.query.length > 0 || components.fragment.length > 0) {
        if (error) *error = CilpConfigError(CilpErrorInvalidConfiguration,
                                            @"服务器地址不能包含查询参数或锚点。");
        return nil;
    }

    NSString *cleanPath = path.length > 0 ? path : @"/";
    if (![cleanPath hasPrefix:@"/"]) {
        cleanPath = [@"/" stringByAppendingString:cleanPath];
    }

    NSString *fullURLString = [normalized stringByAppendingString:cleanPath];
    NSURL *url = [NSURL URLWithString:fullURLString];
    if (!url || url.host.length == 0) {
        if (error) *error = CilpConfigError(CilpErrorInvalidConfiguration, @"无法生成有效的接口地址。");
        return nil;
    }
    return url;
}

+ (BOOL)isValidHeaderName:(NSString *)name {
    if (![name isKindOfClass:[NSString class]] || name.length == 0) return NO;
    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:
        @"!#$%&'*+-.^_`|~0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"];
    return [name rangeOfCharacterFromSet:[allowed invertedSet]].location == NSNotFound;
}

- (void)saveWithCloudEnabled:(BOOL)cloudEnabled
             serverURLString:(NSString *)serverURLString
                  headerName:(NSString *)headerName
                 headerValue:(NSString *)headerValue
        autoPasteAfterCopy:(BOOL)autoPasteAfterCopy
        autoSendAfterPaste:(BOOL)autoSendAfterPaste
             autoSendDelay:(NSTimeInterval)autoSendDelay
                   darkTheme:(BOOL)darkTheme
                    blurRadius:(CGFloat)blurRadius
             panelTransparency:(CGFloat)panelTransparency
               triggerIconName:(NSString *)triggerIconName
             hideActionButtons:(BOOL)hideActionButtons
               listTopSpacing:(CGFloat)listTopSpacing
               hideListTitle:(BOOL)hideListTitle
          headerButtonSpacing:(CGFloat)headerButtonSpacing
          replaceExpandButton:(BOOL)replaceExpandButton {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setBool:cloudEnabled forKey:kCilpCloudEnabledKey];
    [defaults setObject:[CilpConfig normalizedServerURLString:serverURLString] forKey:kCilpServerURLKey];
    [defaults setObject:CilpTrimmedString(headerName) forKey:kCilpHeaderNameKey];
    [defaults setObject:CilpTrimmedString(headerValue) forKey:kCilpHeaderValueKey];
    [defaults setBool:autoPasteAfterCopy forKey:kCilpAutoPasteAfterCopyKey];
    [defaults setBool:autoSendAfterPaste forKey:kCilpAutoSendAfterPasteKey];
    if (!isfinite(autoSendDelay)) autoSendDelay = 0.5;
    if (autoSendDelay < 0.0) autoSendDelay = 0.0;
    if (autoSendDelay > 8.0) autoSendDelay = 8.0;
    autoSendDelay = round(autoSendDelay * 2.0) / 2.0;
    [defaults setDouble:autoSendDelay forKey:kCilpAutoSendDelayKey];
    NSString *iconName = CilpTrimmedString(triggerIconName);
    if (iconName.length > 0 && ![UIImage systemImageNamed:iconName]) {
        iconName = @"";
    }
    [defaults setBool:darkTheme forKey:kCilpDarkThemeKey];
    if (!isfinite(blurRadius)) blurRadius = 0.0;
    if (blurRadius < 0.0) blurRadius = 0.0;
    if (blurRadius > 30.0) blurRadius = 30.0;
    [defaults setDouble:round(blurRadius * 10.0) / 10.0 forKey:kCilpBlurRadiusKey];
    if (!isfinite(panelTransparency)) panelTransparency = 0.0;
    if (panelTransparency < 0.0) panelTransparency = 0.0;
    if (panelTransparency > 100.0) panelTransparency = 100.0;
    [defaults setDouble:round(panelTransparency)
                 forKey:kCilpPanelTransparencyKey];
    [defaults setObject:iconName forKey:kCilpTriggerIconNameKey];
    [defaults setBool:hideActionButtons forKey:kCilpHideActionButtonsKey];
    if (!isfinite(listTopSpacing)) listTopSpacing = 8.0;
    if (listTopSpacing < -24.0) listTopSpacing = -24.0;
    if (listTopSpacing > 40.0) listTopSpacing = 40.0;
    [defaults setDouble:listTopSpacing forKey:kCilpListTopSpacingKey];
    if (!isfinite(headerButtonSpacing)) headerButtonSpacing = -3.0;
    if (headerButtonSpacing < -24.0) headerButtonSpacing = -24.0;
    if (headerButtonSpacing > 24.0) headerButtonSpacing = 24.0;
    [defaults setDouble:headerButtonSpacing forKey:kCilpHeaderButtonSpacingKey];
    [defaults setBool:hideListTitle forKey:kCilpHideListTitleKey];
    [defaults setBool:replaceExpandButton forKey:kCilpReplaceExpandButtonKey];

    [[NSNotificationCenter defaultCenter] postNotificationName:CilpConfigDidChangeNotification object:self];
}

- (NSURL *)endpointURLForPath:(NSString *)path error:(NSError **)error {
    return [CilpConfig endpointURLForServerURLString:self.serverURLString path:path error:error];
}

- (BOOL)applyHeadersToRequest:(NSMutableURLRequest *)request error:(NSError **)error {
    NSString *name = CilpTrimmedString(self.headerName);
    NSString *value = CilpTrimmedString(self.headerValue);

    if (name.length == 0 || value.length == 0) {
        return YES;
    }
    if (![CilpConfig isValidHeaderName:name]) {
        if (error) *error = CilpConfigError(CilpErrorInvalidHeaderName,
                                            @"Header Key 名称包含无效字符，请填写常见的 HTTP Header 名称。");
        return NO;
    }
    if ([value rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location != NSNotFound) {
        if (error) *error = CilpConfigError(CilpErrorInvalidHeaderName,
                                            @"Header Key 值包含换行或控制字符。");
        return NO;
    }

    [request setValue:value forHTTPHeaderField:name];
    return YES;
}

@end
