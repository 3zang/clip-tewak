#import "CilpLocalStore.h"

NSNotificationName const CilpLocalStoreDidChangeNotification = @"com.oaife.cilptweak.localStoreDidChange";

static NSString * const kCilpLocalItemsKey = @"com.oaife.cilptweak.localItems";

static void CilpNotifyLocalStoreChanged(void) {
    void (^notify)(void) = ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:CilpLocalStoreDidChangeNotification object:nil];
    };

    if ([NSThread isMainThread]) {
        notify();
    } else {
        dispatch_async(dispatch_get_main_queue(), notify);
    }
}

@implementation CilpLocalStore

+ (instancetype)sharedStore {
    static CilpLocalStore *sharedStore;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sharedStore = [[self alloc] init];
    });
    return sharedStore;
}

- (NSArray<NSString *> *)items {
    id stored = [[NSUserDefaults standardUserDefaults] objectForKey:kCilpLocalItemsKey];
    if (![stored isKindOfClass:[NSArray class]]) return @[];

    NSMutableArray<NSString *> *items = [NSMutableArray array];
    for (id value in (NSArray *)stored) {
        if ([value isKindOfClass:[NSString class]]) {
            [items addObject:(NSString *)value];
        }
    }
    return [items copy];
}

- (CilpLocalAddResult)addText:(NSString *)text {
    if (![text isKindOfClass:[NSString class]]) return CilpLocalAddResultEmpty;

    NSString *trimmed = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) return CilpLocalAddResultEmpty;

    NSMutableArray<NSString *> *items = [[self items] mutableCopy];
    if ([items containsObject:text]) return CilpLocalAddResultDuplicate;

    [items insertObject:text atIndex:0];
    [[NSUserDefaults standardUserDefaults] setObject:[items copy] forKey:kCilpLocalItemsKey];
    CilpNotifyLocalStoreChanged();
    return CilpLocalAddResultAdded;
}

- (BOOL)removeTextAtIndex:(NSUInteger)index {
    NSMutableArray<NSString *> *items = [[self items] mutableCopy];
    if (index >= items.count) return NO;

    [items removeObjectAtIndex:index];
    [[NSUserDefaults standardUserDefaults] setObject:[items copy] forKey:kCilpLocalItemsKey];
    CilpNotifyLocalStoreChanged();
    return YES;
}

- (BOOL)removeText:(NSString *)text {
    if (![text isKindOfClass:[NSString class]]) return NO;

    NSMutableArray<NSString *> *items = [[self items] mutableCopy];
    NSUInteger index = [items indexOfObject:text];
    if (index == NSNotFound) return NO;

    [items removeObjectAtIndex:index];
    [[NSUserDefaults standardUserDefaults] setObject:[items copy] forKey:kCilpLocalItemsKey];
    CilpNotifyLocalStoreChanged();
    return YES;
}

@end
