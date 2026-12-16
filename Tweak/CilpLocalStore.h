#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSNotificationName const CilpLocalStoreDidChangeNotification;

typedef NS_ENUM(NSInteger, CilpLocalAddResult) {
    CilpLocalAddResultAdded = 0,
    CilpLocalAddResultDuplicate,
    CilpLocalAddResultEmpty,
};

@interface CilpLocalStore : NSObject

+ (instancetype)sharedStore;

- (NSArray<NSString *> *)items;
- (CilpLocalAddResult)addText:(nullable NSString *)text;
- (BOOL)removeTextAtIndex:(NSUInteger)index;
- (BOOL)removeText:(NSString *)text;

@end

NS_ASSUME_NONNULL_END
